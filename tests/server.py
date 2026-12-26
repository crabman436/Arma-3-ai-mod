"""A dedicated server that stays on: takes changed SQF without a rebuild or a restart, runs tests, says what they said.

    python tests/server.py start [--mission M]
    python tests/server.py run --mission M --tests t_a,t_b [--fresh | --keep-mission] [--soak S] [--timeout S] [--json F]
    python tests/server.py status
    python tests/server.py stop

As a module: run_tests(mission, tests) -> aic_results.Result; raises ServerError (NoGame, NoMemory, Busy).

A round of changed files goes into a new folder <ARMA>/aic_loop_<port>/g<n>/, because the engine keeps what it
has read once. The server looks for its orders under names made of the clock (tests/missions/common/loop.sqf).
Each run loads the mission again (about a second), so that nothing is left of the run before.

A second Python process (the keeper) owns the server: it ends it when memory gets short, after 30 minutes
without an order, or on `stop`; if the keeper dies, Windows ends the server with it.

Environment: ARMA (game folder, else looked up in Steam's libraries), AIC_PORT (2422), AIC_KEEP_FREE_GB (3),
AIC_SERVER_ARGS (more arguments for the server).
"""

from __future__ import annotations

import argparse
import contextlib
import ctypes
import hashlib
import json
import os
import pathlib
import re
import secrets
import shlex
import shutil
import socket
import subprocess
import sys
import time
from collections.abc import Iterator

import aic_results

REPO = pathlib.Path(__file__).resolve().parent.parent
TESTS = REPO / "tests"
MISSIONS = TESTS / "missions"
MAIN = REPO / "addons" / "main"
STATE = REPO / ".hemttout" / "loop"
PROFILE = STATE / "profile"
MOD = STATE / "@aic_test"
EXE = "arma3server_x64.exe"
PBO_PREFIX = "\\z\\aic\\addons\\main\\"
# GB a server takes with a mission of this map
NEEDS = {"VR": 2.8, "Stratis": 3.0}
NEED_OTHER = 3.6
IDLE_LIMIT = 30 * 60
RUN_LIMIT = 5400


class ServerError(Exception):
    """The run could not be made. Nothing is known about the code."""


class NoGame(ServerError):
    """No Arma 3 server on this PC."""


class NoMemory(ServerError):
    """Starting the server would leave less memory free than AIC_KEEP_FREE_GB."""


class Busy(ServerError):
    """The port or this working copy's server is in use."""


def port() -> int:
    return int(os.environ.get("AIC_PORT") or 2422)


def keep_free() -> float:
    return float(os.environ.get("AIC_KEEP_FREE_GB") or 3)


def free_gb() -> tuple[float, float]:
    """Free RAM and free commit."""

    class Status(ctypes.Structure):
        _fields_ = [("length", ctypes.c_uint32), ("load", ctypes.c_uint32)] + [
            (n, ctypes.c_uint64) for n in ("phys", "availPhys", "page", "availPage", "virt", "availVirt", "availExt")
        ]

    status = Status()
    status.length = ctypes.sizeof(status)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status))
    return status.availPhys / 2**30, status.availPage / 2**30


def _windows_path(text: str) -> str:
    """Git Bash may hand /e/Games/... through."""
    m = re.match(r"^/([a-zA-Z])/(.*)$", text)
    return f"{m[1].upper()}:/{m[2]}" if m else text


def find_arma() -> pathlib.Path:
    given = os.environ.get("ARMA")
    if given:
        found = [pathlib.Path(_windows_path(given))]
    else:
        found = []
        with contextlib.suppress(OSError):
            import winreg

            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
                steam = pathlib.Path(winreg.QueryValueEx(key, "SteamPath")[0])
            libraries = [steam]
            vdf = steam / "steamapps" / "libraryfolders.vdf"
            if vdf.is_file():
                libraries += [pathlib.Path(p.replace("\\\\", "\\")) for p in re.findall(r'"path"\s+"([^"]+)"', vdf.read_text("utf-8", "replace"))]
            found = [lib / "steamapps" / "common" / name for lib in libraries for name in ("Arma 3", "Arma 3 Server")]
    for folder in found:
        if (folder / EXE).is_file():
            return folder
    raise NoGame(f"no {EXE} found; set ARMA to the game folder")


# ------------------------------------------------------------------ small files


def _read_json(path: pathlib.Path) -> dict:
    for _ in range(20):
        try:
            return json.loads(path.read_text("utf-8"))
        except FileNotFoundError:
            return {}
        except (OSError, ValueError):  # being written
            time.sleep(0.05)
    return {}


def _write_json(path: pathlib.Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(f".{os.getpid()}.tmp")
    tmp.write_text(json.dumps(data, indent=1), "utf-8")
    for attempt in range(20):
        try:
            os.replace(tmp, path)
            return
        except PermissionError:
            if attempt == 19:
                raise
            time.sleep(0.05)


@contextlib.contextmanager
def _locked(name: str, wait: float = 0) -> Iterator[bool]:
    """A lock that Windows gives back when its process dies, however it dies. Yields whether we have it."""
    import msvcrt

    STATE.mkdir(parents=True, exist_ok=True)
    with open(STATE / name, "a+b") as handle:
        until = time.time() + wait
        have = False
        while True:
            try:
                handle.seek(0)
                msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
                have = True
                break
            except OSError:
                if time.time() >= until:
                    break
                time.sleep(0.1)
        try:
            yield have
        finally:
            if have:
                handle.seek(0)
                msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)


def keeper_alive() -> bool:
    with _locked("keeper.lock") as free:
        return not free


def _digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _hash_files(files: list[pathlib.Path]) -> str:
    h = hashlib.sha256()
    for f in sorted(files):
        h.update(f.relative_to(REPO).as_posix().encode() + b"\0" + _digest(f.read_bytes()).encode() + b"\n")
    return h.hexdigest()


# ------------------------------------------------------------------ what is in the working copy


def function_files() -> dict[str, pathlib.Path]:
    """addons/main/functions/**/fn_*.sqf by path from addons/main, with backslashes."""
    return {str(f.relative_to(MAIN)).replace("/", "\\"): f for f in sorted((MAIN / "functions").rglob("fn_*.sqf"))}


def source_snapshot() -> dict:
    """What a build is made of, and what a running server cannot take."""
    addons = [f for f in (REPO / "addons").rglob("*") if f.is_file()]
    plain = [f for f in addons if not (f.suffix == ".sqf" and MAIN / "functions" in f.parents) and f.name not in ("script_component.hpp", "CfgFunctions.hpp")]
    extra = [REPO / "mod.cpp", *[f for f in (REPO / "extension").rglob("dist/*") if f.is_file()]]
    support = [MISSIONS / "common" / "loop.sqf"] + [
        f for m in mission_folders() for f in m.rglob("*") if f.is_file() and f.parent.name != "tests"
    ]
    cfg = MAIN / "CfgFunctions.hpp"
    return {
        "build": _hash_files(addons + [f for f in extra if f.is_file()]),
        "config": _hash_files(plain + [f for f in extra if f.is_file()]),
        "missions": _hash_files(support),
        "cfg": _cfg_lines(cfg.read_text("utf-8-sig")),
        "functions": {k: _digest(f.read_bytes()) for k, f in function_files().items()},
        "component": _digest((MAIN / "script_component.hpp").read_bytes()),
    }


def _cfg_lines(text: str) -> list[str]:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return [s for s in (re.sub(r"//.*", "", line).strip() for line in text.splitlines()) if s]


def _only_new_classes(built: list[str], now: list[str]) -> bool:
    """Whether CfgFunctions.hpp only got new plain entries (class name {};), which need no restart."""
    at = 0
    for line in now:
        if at < len(built) and line == built[at]:
            at += 1
        elif not re.fullmatch(r"class\s+\w+\s*\{\s*\}\s*;", line):
            return False
    return at == len(built)


def why_restart(built: dict, now: dict) -> str:
    if built["config"] != now["config"]:
        return "config of the mod changed"
    if built["missions"] != now["missions"]:
        return "a mission, or loop.sqf, changed"
    if not _only_new_classes(built["cfg"], now["cfg"]):
        return "CfgFunctions.hpp changed in more than a new function"
    if set(built["functions"]) - set(now["functions"]):
        return "a function of the build is gone"
    return ""


def mission_folders() -> list[pathlib.Path]:
    return sorted(m for m in MISSIONS.iterdir() if m.is_dir() and m.name != "common" and "." in m.name)


def installed_name(mission: str, on_port: int) -> str:
    name, map_name = mission.rsplit(".", 1)
    return f"{name}_{on_port}.{map_name}"


def need_gb(mission: str) -> float:
    return NEEDS.get(mission.rsplit(".", 1)[-1], NEED_OTHER)


def mission_tests(mission: str) -> list[str]:
    """The tests of a mission in the order its initServer.sqf has them; files it does not name last."""
    folder = MISSIONS / mission
    text = re.sub(r"/\*.*?\*/|//[^\n]*", "", (folder / "initServer.sqf").read_text("utf-8-sig"), flags=re.S)
    listed = [aic_results.stem(s) for s in re.findall(r'"(tests\\[^"]+\.sqf)"', text)]
    rest = re.sub(r'call compile preprocessFileLineNumbers "harness\.sqf";|\[\[.*?\]\]\s*call AIC_T_run;', "", text, flags=re.S)
    if rest.strip():
        raise ServerError(f"{mission}/initServer.sqf does more than start the tests; the server that stays on would leave that out")
    present = sorted(f.stem for f in (folder / "tests").glob("*.sqf"))
    return [t for t in listed if t in present] + [t for t in present if t not in listed]


# ------------------------------------------------------------------ the keeper: owns the server process


def _job_for(process: subprocess.Popen) -> object:
    """A Windows job that ends the process when the last handle on the job goes, so when we die."""
    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    k32.CreateJobObjectW.restype = ctypes.c_void_p
    k32.SetInformationJobObject.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_uint32]
    k32.AssignProcessToJobObject.argtypes = [ctypes.c_void_p, ctypes.c_void_p]

    class Basic(ctypes.Structure):
        _fields_ = [("a", ctypes.c_int64), ("b", ctypes.c_int64), ("LimitFlags", ctypes.c_uint32), ("c", ctypes.c_size_t),
                    ("d", ctypes.c_size_t), ("e", ctypes.c_uint32), ("f", ctypes.c_size_t), ("g", ctypes.c_uint32), ("h", ctypes.c_uint32)]

    class Extended(ctypes.Structure):
        _fields_ = [("basic", Basic), ("io", ctypes.c_uint64 * 6), ("memory", ctypes.c_size_t * 4)]

    job = k32.CreateJobObjectW(None, None)
    info = Extended()
    info.basic.LimitFlags = 0x2000  # kill on job close
    if not (job and k32.SetInformationJobObject(job, 9, ctypes.byref(info), ctypes.sizeof(info))
            and k32.AssignProcessToJobObject(job, int(process._handle))):  # type: ignore[attr-defined]
        process.kill()
        raise ServerError(f"cannot tie the server to its keeper (error {ctypes.get_last_error()})")
    return job


def remove_game_folders(folders: list[str]) -> list[str]:
    """Removes what we put into the game folder; returns what would not go."""
    left = folders
    for _ in range(20):
        for folder in left:
            shutil.rmtree(folder, ignore_errors=True)
        left = [f for f in left if os.path.exists(f)]
        if not left:
            break
        time.sleep(0.5)
    return left


def keep() -> int:
    """The keeper process: starts the server of launch.json and watches it until it has to end."""
    with _locked("keeper.lock", wait=5) as mine:
        if not mine:
            return 1
        launch = _read_json(STATE / "launch.json")
        for name in ("stop", "ended.json"):
            (STATE / name).unlink(missing_ok=True)
        (STATE / "touched").touch()
        process = subprocess.Popen(launch["command"], cwd=launch["cwd"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        job = _job_for(process)
        _write_json(STATE / "server.json", {"pid": process.pid, "keeper": os.getpid(), "port": launch["port"], "started": time.time()})
        reason = ""
        while not reason:
            time.sleep(1)
            ram, commit = free_gb()
            if process.poll() is not None:
                reason = "server ended"
            elif min(ram, commit) < launch["keep"]:
                reason = "memory"
            elif (STATE / "stop").exists():
                reason = "stopped"
            elif time.time() - (STATE / "touched").stat().st_mtime > IDLE_LIMIT:
                reason = "idle"
        if process.poll() is None:
            process.kill()
        process.wait(30)
        left = remove_game_folders(launch["folders"])
        _write_json(STATE / "ended.json", {"reason": reason, "free": free_gb(), "left": left, "time": time.time()})
        (STATE / "server.json").unlink(missing_ok=True)
        if not left:
            (STATE / "launch.json").unlink(missing_ok=True)  # nothing of ours is left to clear up later
        del job
        print(f"server ended: {reason}", flush=True)
    return 0


def _spawn_keeper() -> None:
    flags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP | subprocess.CREATE_NO_WINDOW
    command = [sys.executable, str(pathlib.Path(__file__).resolve()), "keep"]
    with open(STATE / "keeper.log", "ab") as log:
        options = dict(stdin=subprocess.DEVNULL, stdout=log, stderr=log, cwd=str(STATE), close_fds=True)
        try:
            # out of the job of whoever calls, so that the server outlives this command
            subprocess.Popen(command, creationflags=flags | subprocess.CREATE_BREAKAWAY_FROM_JOB, **options)
        except OSError:
            subprocess.Popen(command, creationflags=flags, **options)


# ------------------------------------------------------------------ start and stop


def stop_server() -> str:
    """Ends this working copy's server and removes its folders in the game folder. Returns what was done."""
    if not keeper_alive():
        launch = _read_json(STATE / "launch.json")
        left = []
        # a keeper that was killed cleans up nothing; on a port in use the folders are somebody else's by now
        if launch and not port_in_use(launch["port"]):
            left = remove_game_folders(launch["folders"])
            if not left:
                (STATE / "launch.json").unlink(missing_ok=True)
        (STATE / "server.json").unlink(missing_ok=True)
        return "no server of this working copy is running" + (f"; could not remove {left}" if left else "")
    (STATE / "stop").touch()
    until = time.time() + 60
    while keeper_alive():
        if time.time() > until:
            raise ServerError(f"the keeper does not end; its process is in {STATE / 'server.json'}")
        time.sleep(0.2)
    (STATE / "stop").unlink(missing_ok=True)
    return "server stopped"


def _build(snapshot: dict) -> None:
    """hemtt build, unless the build of exactly this is there."""
    record = STATE / "build.json"
    if _read_json(record).get("build") == snapshot["build"] and (MOD / "addons").is_dir():
        return
    record.unlink(missing_ok=True)
    hemtt = shutil.which("hemtt")
    if not hemtt:
        raise ServerError("hemtt is not on the PATH")
    done = subprocess.run([hemtt, "build"], cwd=REPO, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise ServerError("hemtt build failed:\n" + (done.stdout + done.stderr)[-3000:])
    shutil.rmtree(MOD, ignore_errors=True)
    shutil.copytree(REPO / ".hemttout" / "build", MOD)
    for dist in (REPO / "extension").glob("*/dist"):
        shutil.copytree(dist, MOD, dirs_exist_ok=True)
    _write_json(record, {"build": snapshot["build"]})


def _install(arma: pathlib.Path, on_port: int, password: str) -> list[str]:
    """Puts the order folder and a copy of every mission into the game folder."""
    loop_name = f"aic_loop_{on_port}"
    folders = [arma / loop_name] + [arma / "MPMissions" / installed_name(m.name, on_port) for m in mission_folders()]
    left = remove_game_folders([str(f) for f in folders])
    if left:
        raise Busy(f"cannot clear {left}; a server still has these open")
    (arma / loop_name / "q").mkdir(parents=True)
    for source in mission_folders():
        target = arma / "MPMissions" / installed_name(source.name, on_port)
        shutil.copytree(source, target, ignore=shutil.ignore_patterns("tests"))
        shutil.copy(MISSIONS / "common" / "loop.sqf", target)
        (target / "aicl").mkdir()
        (target / "aicl" / "fn_early.sqf").write_text('["early"] call compile preprocessFileLineNumbers "loop.sqf";\n', "utf-8")
        with open(target / "description.ext", "a", encoding="utf-8") as ext:
            ext.write('\nallowFunctionsRecompile = 1;\n'
                      'class CfgFunctions { class AICL { class loop { file = "aicl"; class early { preInit = 1; }; }; }; };\n')
        (target / "initServer.sqf").write_text(f'["serve", "{loop_name}", "{password}"] execVM "loop.sqf";\n', "utf-8")
    return [str(f) for f in folders]


def _rpt() -> pathlib.Path | None:
    logs = sorted(PROFILE.glob("*.rpt"), key=lambda p: p.stat().st_mtime)
    return logs[-1] if logs else None


def _read_log(path: pathlib.Path, offset: int) -> str:
    with open(path, "rb") as log:
        log.seek(offset)
        return log.read().decode("utf-8", "replace")


def _ended() -> str:
    return _read_json(STATE / "ended.json").get("reason", "server ended")


def port_in_use(number: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        try:
            probe.bind(("0.0.0.0", number))
        except OSError:
            return True
    return False


def _launch(mission: str, snapshot: dict) -> dict:
    """Starts the server with a mission and returns the new session."""
    arma, on_port = find_arma(), port()
    if port_in_use(on_port):
        raise Busy(f"port {on_port} is in use (another Arma server?); set AIC_PORT")
    ram, commit = free_gb()
    if min(ram, commit) - need_gb(mission) < keep_free():
        raise NoMemory(f"{ram:.1f} GB RAM and {commit:.1f} GB commit free; the server takes about {need_gb(mission)} GB and {keep_free()} GB must stay free")
    _build(snapshot)
    password = secrets.token_hex(12)
    folders = _install(arma, on_port, password)
    shutil.rmtree(PROFILE, ignore_errors=True)
    PROFILE.mkdir(parents=True)
    config = STATE / "server.cfg"
    config.write_text(
        f'hostname = "aic-loop";\npassword = "{password}";\nserverCommandPassword = "{password}";\nmaxPlayers = 4;\n'
        "persistent = 1;\nautoSelectMission = true;\nverifySignatures = 0;\nallowedFilePatching = 2;\n"
        f'class Missions {{ class Test {{ template = "{installed_name(mission, on_port)}"; difficulty = "Regular"; }}; }};\n',
        "utf-8",
    )
    command = [str(arma / EXE), f"-port={on_port}", "-name=aicloop", "-autoInit", "-filePatching", "-showScriptErrors",
               f"-config={config}", f"-profiles={PROFILE}", f"-mod={MOD}", *shlex.split(os.environ.get("AIC_SERVER_ARGS", ""), posix=False)]
    _write_json(STATE / "launch.json", {"command": command, "cwd": str(arma), "port": on_port, "keep": keep_free(), "folders": folders})
    session = {"port": on_port, "arma": str(arma), "password": password, "built": snapshot, "mission": mission,
               "missions": [m.name for m in mission_folders()], "id": 0, "round": 0, "runs": 0, "sent": {}, "touched": []}
    _write_json(STATE / "session.json", session)
    _spawn_keeper()
    started = time.time()
    while True:
        time.sleep(0.3)
        log = _rpt()
        if log and "AICL|UP" in _read_log(log, 0):
            break
        ended = _read_json(STATE / "ended.json")
        if ended and ended.get("time", 0) >= started:
            if ended["reason"] == "memory":
                raise NoMemory("the server was ended while it started: memory got short")
            raise ServerError(f"the server ended while starting ({ended['reason']}); log: {log}")
        if time.time() - started > 120:
            stop_server()
            raise ServerError(f"the server did not come up in 120 s; log: {log}")
    return session


def _ensure(mission: str, snapshot: dict, say: bool) -> dict:
    session = _read_json(STATE / "session.json")
    if keeper_alive():
        why = ""
        if not session or session.get("port") != port():
            why = "another port"
        elif mission not in session["missions"]:
            why = "a new mission"
        else:
            why = why_restart(session["built"], snapshot)
        if not why:
            more = need_gb(mission) - need_gb(session["mission"])
            if more > 0 and min(free_gb()) - more < keep_free():
                raise NoMemory(f"{mission} needs about {more:.1f} GB more than the running mission; too little is free")
            (STATE / "touched").touch()
            return session
        if say:
            print(f"restarting the server: {why}", file=sys.stderr)
    stop_server()
    return _launch(mission, snapshot)


# ------------------------------------------------------------------ a run


def common_files() -> list[pathlib.Path]:
    """What tests share and is sent like them: tests/missions/common but the server's own loop.sqf."""
    return sorted(f for f in (MISSIONS / "common").glob("*.sqf") if f.name != "loop.sqf")


def _sync(session: dict, mission: str, tests: list[str], snapshot: dict) -> tuple[list[list[str]], str, list[str], list[list[str]], list[str]]:
    """Writes what the server does not have yet into a new round folder. Returns the overlay [[function, file]],
    the harness file, the test files, the situations [[name, file]] and warnings."""
    built = session["built"]
    loop_name = f"aic_loop_{session['port']}"
    base = pathlib.Path(session["arma"]) / loop_name
    number = session["round"] + 1
    wrote = False

    def write(key: str, data: bytes) -> str:
        nonlocal wrote
        target = base / f"g{number}" / key.replace("\\", "/")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        wrote = True
        return f"{loop_name}\\g{number}\\{key}"

    def put(key: str, data: bytes) -> str:
        have = session["sent"].get(key)
        if have and have[0] == _digest(data):
            return have[1]
        path = write(key, data)
        session["sent"][key] = [_digest(data), path]
        return path

    component = None
    if snapshot["component"] != built["component"] or "main\\script_component.hpp" in session["sent"]:
        component = "\\" + put("main\\script_component.hpp", (MAIN / "script_component.hpp").read_bytes())

    def included(data: bytes) -> bytes:
        if component is None:
            return data
        return data.replace((PBO_PREFIX + "script_component.hpp").encode(), component.encode())

    files = function_files()
    changed = {k for k in files if component is not None or snapshot["functions"][k] != built["functions"].get(k)}
    # once changed, sent again even when changed back: a mission that is kept still holds the other version
    session["touched"] = sorted((set(session["touched"]) | changed) & set(files))
    overlay, placed = [], {}
    registered = {m[1] for line in snapshot["cfg"] if (m := re.match(r"class\s+(\w+)", line))}
    warnings = []
    for key in session["touched"]:
        path = put(f"main\\{key}", included(files[key].read_bytes()))
        name = files[key].stem.removeprefix("fn_")
        overlay.append([f"AIC_fnc_{name}", path])
        placed[key] = path
        if name not in registered:
            warnings.append(f"{key} is not in CfgFunctions.hpp: it runs here, but the built mod would not have it")

    def as_now(data: bytes) -> bytes:
        """A file that reads a function of the PBO by its path reads the changed one."""
        text = included(data)
        for key, path in placed.items():
            text = text.replace((PBO_PREFIX + key).encode(), path.encode())
        return text

    # the common files name each other ("situation.sqf"), so all of them go into one folder, again when one changed
    commons = {f.name: as_now(f.read_bytes()) for f in common_files()}
    state = _digest(b"".join(name.encode() + b"\0" + _digest(data).encode() for name, data in commons.items()))
    have = session["sent"].get("common")
    folder = have[1] if have and have[0] == state else f"{loop_name}\\g{number}\\common"

    def with_common(data: bytes) -> bytes:
        for name in commons:
            data = data.replace(f'"{name}"'.encode(), f'"{folder}\\{name}"'.encode())
        return data

    if not have or have[0] != state:
        for name, data in commons.items():
            write(f"common\\{name}", with_common(data))
        session["sent"]["common"] = [state, folder]

    sent_tests = [put(f"{mission}\\tests\\{t}.sqf", with_common(as_now((MISSIONS / mission / "tests" / f"{t}.sqf").read_bytes()))) for t in tests]
    situations = [[f"situations\\{f.name}", put(f"situations\\{f.name}", f.read_bytes())] for f in sorted((TESTS / "situations").glob("*.sqf"))]
    if wrote:
        session["round"] = number
    return overlay, f"{folder}\\harness.sqf", sent_tests, situations, warnings


def _sqf(value: object) -> str:
    """A value as parseSimpleArray reads it."""
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, str):
        return '"' + value.replace('"', '""') + '"'
    if isinstance(value, list):
        return "[" + ",".join(map(_sqf, value)) + "]"
    return repr(value)


def _tick_name(at: float) -> str:
    t = time.gmtime(at)
    return f"{t.tm_mday}_{t.tm_hour}_{t.tm_min}_{t.tm_sec}_{int(at % 1 * 4)}.sqf"


def _give(folder: pathlib.Path, order: str, log: pathlib.Path, offset: int, taken: str) -> None:
    """Puts an order under the names of the next quarter seconds until the server says it has it."""
    written: dict[str, pathlib.Path] = {}
    started = time.time()
    try:
        while True:
            now = time.time()
            for step in range(1, 13):
                name = _tick_name(now + step * 0.25)
                if name not in written:
                    tmp = folder / f"tmp_{len(written)}_{name}"
                    tmp.write_text(order, "utf-8")
                    written[name] = folder / name
                    with contextlib.suppress(OSError):
                        os.replace(tmp, written[name])
            time.sleep(0.1)
            if taken in _read_log(log, offset):
                return
            if not keeper_alive():
                raise ServerError(f"the server is gone: {_ended()}")
            if time.time() - started > 15:
                raise ServerError(f"the server takes no order; log: {log}")
    finally:
        for path in written.values():
            with contextlib.suppress(OSError):
                path.unlink()


def _short_paths(text: str) -> str:
    """Round folders out of a log, so that an error names the file of the working copy."""
    text = re.sub(r"aic_loop_\d+\\g\d+\\main\\", r"addons\\main\\", text)
    text = re.sub(r"aic_loop_\d+\\g\d+\\(common|situations)\\", lambda m: "tests\\missions\\common\\" if m[1] == "common" else "tests\\situations\\", text)
    return re.sub(r"aic_loop_\d+\\g\d+\\([^\\\s\"]+)\\tests\\", r"tests\\missions\\\1\\tests\\", text)


def run_tests(mission: str, tests: list[str], *, fresh: bool = False, timeout: float | None = None, soak: int | None = None,
              keep_mission: bool = False) -> aic_results.Result:
    """Runs tests of a mission (folder name under tests/missions) on the server that stays on, starting it if needed.

    The mission is loaded again for every run, so that no run sees what the one before left; keep_mission
    runs in the mission as it is (a second faster, not for results to rely on). fresh starts the server anew.
    """
    if not (MISSIONS / mission / "initServer.sqf").is_file():
        raise ServerError(f"no mission {mission} under {MISSIONS}")
    known = mission_tests(mission)
    wanted = list(dict.fromkeys(aic_results.stem(t) for t in tests if t.strip()))
    if not wanted:
        raise ServerError("no tests asked for")
    present = [t for t in known if t in wanted]
    for t in present:
        head = (MISSIONS / mission / "tests" / f"{t}.sqf").read_text("utf-8-sig", "replace")[:3000]
        # ("(part)": only some of its rows need that, and it skips them by itself)
        if (need := re.search(r"^// needs: (.*)$", head, re.M)) and "(part)" not in need[1]:
            raise ServerError(f"{t} needs {need[1].strip()}: run it with tests/run-arma-tests.sh")
    if not present:
        return aic_results.Result(done=True, missing=wanted)

    with _locked("run.lock") as mine:
        if not mine:
            raise Busy("another run uses this working copy's server")
        snapshot = source_snapshot()
        if fresh:
            stop_server()
        session = _ensure(mission, snapshot, say=True)
        try:
            overlay, harness, files, situations, warnings = _sync(session, mission, present, snapshot)
            for warning in warnings:
                print(f"warning: {warning}", file=sys.stderr)
            reload_mission = not (keep_mission and session["mission"] == mission and session["runs"])
            session["id"] += 1
            session["mission"] = mission
            number = session["id"]
            order = _sqf([number, installed_name(mission, session["port"]), reload_mission,
                          [soak or 240, 80, 1], overlay, harness, files, situations])
            log = _rpt()
            if not log:
                raise ServerError("the server has no log")
            # the first run takes in what the server said while it started
            offset = log.stat().st_size if session["runs"] else 0
            session["runs"] += 1
            _write_json(STATE / "session.json", session)
            (STATE / "touched").touch()
            _give(pathlib.Path(session["arma"]) / f"aic_loop_{session['port']}" / "q", order, log, offset, f"AICL|TAKE|{number}\r")
            return _wait(number, present, wanted, log, offset, timeout or RUN_LIMIT)
        except BaseException:
            # nobody knows what the server is doing now
            with contextlib.suppress(ServerError):
                stop_server()
            raise


def _wait(number: int, present: list[str], wanted: list[str], log: pathlib.Path, offset: int, timeout: float) -> aic_results.Result:
    started = touched = time.time()
    stopped = ""
    while True:
        time.sleep(0.1)
        text = _read_log(log, offset)
        if re.search(rf"AICL\|ENDED\|{number}\b", text):
            time.sleep(0.3)
            break
        if not keeper_alive():
            stopped = _ended()
            break
        now = time.time()
        if now - started > timeout:
            stopped = "timeout"
            stop_server()
            break
        if f"AICL|RUN|{number}" not in text and now - started > 90:
            stopped = "the mission did not start"
            stop_server()
            break
        if now - touched > 30:
            (STATE / "touched").touch()
            touched = now
    text = _read_log(log, offset)
    (STATE / "last.rpt").write_text(text, "utf-8", newline="")
    (STATE / "touched").touch()
    # what ran before the order was taken (the start of a mission that is loaded again) has no tests in it
    result = aic_results.parse(_short_paths(text), present)
    result.missing += [t for t in wanted if t not in present]
    if stopped:
        result.stopped = stopped
    return result


# ------------------------------------------------------------------ command line


def status() -> str:
    ram, commit = free_gb()
    session = _read_json(STATE / "session.json")
    server = _read_json(STATE / "server.json")
    lines = [f"free: {ram:.1f} GB RAM, {commit:.1f} GB commit (to keep free: {keep_free()})"]
    if keeper_alive():
        lines.append(f"server up: process {server.get('pid')}, port {session.get('port')}, mission {session.get('mission')}, "
                     f"{session.get('runs')} runs, up {time.time() - server.get('started', time.time()):.0f} s")
        if why := why_restart(session["built"], source_snapshot()):
            lines.append(f"the next run restarts it: {why}")
    else:
        ended = _read_json(STATE / "ended.json")
        lines.append("no server" + (f" (the last one ended: {ended['reason']})" if ended else ""))
    return "\n".join(lines)


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description="A dedicated server that stays on and runs tests.")
    commands = parser.add_subparsers(dest="command", required=True)
    start = commands.add_parser("start")
    start.add_argument("--mission", default="aic_regression.VR")
    run = commands.add_parser("run")
    run.add_argument("--mission", required=True)
    run.add_argument("--tests", required=True, help="names, separated by commas")
    run.add_argument("--fresh", action="store_true", help="start the server anew")
    run.add_argument("--keep-mission", action="store_true", help="do not load the mission again")
    run.add_argument("--soak", type=int)
    run.add_argument("--timeout", type=float)
    run.add_argument("--json", type=pathlib.Path, help="write the result here")
    for name in ("status", "stop", "keep"):
        commands.add_parser(name)
    args = parser.parse_args()
    try:
        if args.command == "keep":
            return keep()
        if args.command == "status":
            print(status())
        elif args.command == "stop":
            print(stop_server())
        elif args.command == "start":
            began = time.time()
            with _locked("run.lock") as mine:
                if not mine:
                    raise Busy("another run uses this working copy's server")
                _ensure(args.mission, source_snapshot(), say=True)
            print(f"server up after {time.time() - began:.1f} s")
        else:
            began = time.time()
            result = run_tests(args.mission, args.tests.split(","), fresh=args.fresh, keep_mission=args.keep_mission,
                               soak=args.soak, timeout=args.timeout)
            for check in result.of("PASS"):
                print(f"PASS {check.test}: {check.text}"[:300])
            print(result.report())
            print(f"answered after {time.time() - began:.1f} s")
            if args.json:
                args.json.parent.mkdir(parents=True, exist_ok=True)
                args.json.write_text(result.to_json(), "utf-8")
            return 0 if result.ok else 1
    except ServerError as error:
        print(f"{type(error).__name__}: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
