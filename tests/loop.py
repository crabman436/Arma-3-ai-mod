#!/usr/bin/env python3
"""The one command that tests the mod.

    python tests/loop.py                  # quick: the checks and about 45 s of game time, a minute or two
    python tests/loop.py merge            # about 20 min: every short test, the changed code's tests, the small battle
    python tests/loop.py full             # every test, the long battles too
    python tests/loop.py --dry-run        # what would run and how long it takes
    python tests/loop.py --only t_army,t_posts
    python tests/loop.py --base <commit>  # what has changed since <commit> (default: since the default branch)
    python tests/loop.py --no-game        # the checks only, for a PC without Arma (GitHub)
    python tests/loop.py --json out.json  # the result for another program
    python tests/loop.py --measure        # also writes the times of the tests into tests/minutes.tsv
    python tests/loop.py merge --first-fail  # stops at the first mission with a failure

The checks (tests/lint-sqf.py, hemtt check, tests/check-missions.py) run at the
same time, the tests beside them on the server that stays on (tests/server.py;
"python tests/server.py stop" ends it). Which tests: tests/choose-tests.py. A
test with a line "// needs: HC=1" or "// needs: MODS=..." runs in "full" only,
through tests/run-arma-tests.sh.

Exit code: 0 everything asked for ran and passed, 1 something failed, 2 it
could not test (no game, no memory, no HEMTT, a server somebody else holds).
"""

from __future__ import annotations

import argparse
import concurrent.futures
import dataclasses
import importlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time
import traceback

TESTS = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS))
import aic_results  # noqa: E402

choose = importlib.import_module("choose-tests")
REPO = TESTS.parent
LOGS = REPO / ".hemttout" / "loop"

LEVELS = ("quick", "merge", "full")
QUICK_GAME_S = 45  # game time of the quick level, s
SWITCH_S = 3  # what another mission costs, s
QUICK_LEAST = 0.35  # score (choose-tests) from which a test is about the change
QUICK_NAMED = 0.8  # score from which a test left out is worth naming
MERGE_SHORT = 0.7  # min: every test up to this long runs in "merge" (up to 1.0: 5 more tests, 4.5 min more)
MERGE_MINUTES = 5.0  # min more for the changed code's longer tests
BATTLE = ("aic_play.Stratis", "t_play")
BATTLE_SOAK = 300
SIT_MISSION = "aic_situations.Stratis"
# tests that read AIC_T_SOAK as their length, and the length they need (s): each runs by itself with it (the
# harness ends every test after 120 s more than that, 20 min at least)
LONG_SOAKS = {"t_battle": 2700, "t_close": 2700, "t_play": 2400, "t_next_town": 840, "t_stress": 600, "t_supply_battle": 1000}
CHECK_SECONDS = 10
MEMORY_TRIES = 3  # so often what a lack of memory cut short runs again, each time after at most MEMORY_WAIT_S s
MEMORY_WAIT_S = 300


def checks_to_run() -> list[tuple[str, list[str]]]:
    return [
        ("lint", [sys.executable, str(TESTS / "lint-sqf.py")]),
        ("hemtt check", [shutil.which("hemtt") or "hemtt", "check"]),
        ("test missions", [sys.executable, str(TESTS / "check-missions.py")]),
    ]


def fault_lines(output: str) -> list[str]:
    """The lines of a check's output that say what is wrong."""
    lines = [l.rstrip() for l in re.sub(r"\x1b\[[0-9;]*m", "", output).split("\n") if l.strip()]
    start = next((i for i, l in enumerate(lines) if l.startswith("FAIL")), None)
    if start is not None:
        return lines[start : start + 8]
    out = []
    for i, line in enumerate(lines):
        if re.search(r"^error\[|^error:|fault|errors, see above", line):
            out.append(line)
            out += [l for l in lines[i + 1 : i + 4] if "┌─" in l]
    return (out or lines[-8:])[:8]


@dataclasses.dataclass
class CheckRun:
    name: str
    status: str  # PASS, FAIL, or CANNOT (it could not run)
    seconds: float = 0.0
    lines: list[str] = dataclasses.field(default_factory=list)


def run_check(name: str, command: list[str]) -> CheckRun:
    start = time.monotonic()
    try:
        run = subprocess.run(command, cwd=REPO, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
    except (OSError, subprocess.TimeoutExpired) as e:
        return CheckRun(name, "CANNOT", time.monotonic() - start, [str(e)])
    output = run.stdout.decode("utf-8", "replace")
    seconds = time.monotonic() - start
    if run.returncode == 0:
        return CheckRun(name, "PASS", seconds)
    missing = run.returncode == 2 and "hemtt not found" in output
    return CheckRun(name, "CANNOT" if missing else "FAIL", seconds, fault_lines(output))


# ------------------------------------------------------------------ what runs


@dataclasses.dataclass
class Step:
    """One call: tests of one mission."""

    mission: str
    tests: list  # choose.Test
    how: str = "server"  # or "runner": tests/run-arma-tests.sh
    soak: int | None = None
    fresh: bool = False
    needs: str = ""  # runner only: "HC=1", "MODS=@ace"

    @property
    def names(self) -> list[str]:
        return [t.name for t in self.tests]

    def seconds(self) -> float:
        if self.soak is not None:
            return self.soak + 60.0
        return sum(seconds_of(t) for t in self.tests)

    def timeout(self) -> int:
        return int(180 + 1.6 * self.seconds())


@dataclasses.dataclass
class Plan:
    steps: list[Step] = dataclasses.field(default_factory=list)
    not_run: list[tuple[str, str]] = dataclasses.field(default_factory=list)  # (test, why)
    refused: list[str] = dataclasses.field(default_factory=list)  # asked for by name, and it will not run
    notes: list[str] = dataclasses.field(default_factory=list)


def seconds_of(test) -> float:
    return max(3.0, 60 * test.cost())


def here(test) -> bool:
    """Whether the server that stays on can run it (at least in part)."""
    return not test.needs or test.needs_part


def smoke(tests: list):
    """The cheapest test that runs a whole planning cycle of a commander: for a change no test is about."""
    whole = {"AIC_fnc_createCommander", "AIC_fnc_commanderCycle"}
    found = [t for t in tests if here(t) and whole <= t.calls and t.minutes is not None]
    return min(found, key=lambda t: (t.cost(), t.name), default=None)


def pick_quick(tests: list, ranked: list, planning: bool, mod_changed: bool) -> list:
    """The changed tests and the situation tests in any case, then the best that fit into QUICK_GAME_S."""
    got = [t for score, t, _ in ranked if score >= 100 and here(t)]
    if planning:
        got += [t for t in tests if t.mission == SIT_MISSION and t not in got and here(t)]

    def cost(chosen: list) -> float:
        # (the situations take a few seconds in all, and nothing is left out for them)
        chosen = [t for t in chosen if t.mission != SIT_MISSION]
        return sum(seconds_of(t) for t in chosen) + SWITCH_S * max(0, len({t.mission for t in chosen}) - 1)

    for least in (QUICK_LEAST, 0.0):
        for score, t, _ in ranked:
            if score > least and t not in got and here(t) and cost(got + [t]) <= QUICK_GAME_S:
                got.append(t)
        if got or not mod_changed:
            break
    if mod_changed and not got and smoke(tests):
        got.append(smoke(tests))
    return got


def pick_merge(tests: list, ranked: list) -> list:
    """Every short test, the changed tests, and the changed code's longer ones up to MERGE_MINUTES."""
    got = [t for t in tests if here(t) and t.cost() <= MERGE_SHORT and (t.mission, t.name) != BATTLE]
    got += [t for score, t, _ in ranked if score >= 100 and here(t) and t not in got]
    left = MERGE_MINUTES
    for score, t, _ in ranked:
        if score >= QUICK_LEAST and t not in got and here(t) and t.cost() <= left and t.name not in LONG_SOAKS:
            got.append(t)
            left -= t.cost()
    return got


def group(tests: list, picked: list, ranked: list) -> list[tuple[str, list]]:
    """[(mission, tests)]: the mission with the test that matters most first, inside it in the mission's order."""
    rank = {id(t): i for i, (_, t, _) in enumerate(ranked)}
    missions = sorted({t.mission for t in picked}, key=lambda m: (min(rank.get(id(t), len(rank)) for t in picked if t.mission == m), m))
    chosen = {id(t) for t in picked}
    return [(m, [t for t in tests if t.mission == m and id(t) in chosen]) for m in missions]


def plan(level: str, tests: list, ranked: list, planning: bool, mod_changed: bool, only: list[str] | None = None) -> Plan:
    out = Plan()
    every = tests
    if not only and level != "full":
        # (a whole battle is for full, or --only: also when the change is in the battle's own file)
        tests = [t for t in tests if t.name not in LONG_SOAKS]
        out.not_run += [(t.name, "a changed test, but a whole battle: full, or --only") for score, t, _ in ranked
                        if score >= 100 and t.name in LONG_SOAKS and not (level == "merge" and (t.mission, t.name) == BATTLE)]
        ranked = [r for r in ranked if r[1].name not in LONG_SOAKS]
        for t in (t for t in tests if t.open):
            out.not_run.append((t.name, f"red because of {t.open}, still open in docs/REVIEW_TRACKER.md: full, or --only"))
        tests = [t for t in tests if not t.open]
        ranked = [r for r in ranked if not r[1].open]
    if only:
        wanted = [t for t in tests if t.name in only]
        out.refused = [f"{n}: no test of this name" for n in only if n not in {t.name for t in wanted}]
        picked = [t for t in wanted if here(t)]
        others = [t for t in wanted if t.needs]
    elif level == "quick":
        picked = pick_quick(tests, ranked, planning, mod_changed)
        others = [t for score, t, _ in ranked if t.needs and score >= QUICK_LEAST]
        changed = sum(seconds_of(t) for score, t, _ in ranked if score >= 100 and here(t))
        if changed > 2 * QUICK_GAME_S:
            out.notes.append(f"the changed tests alone take about {changed / 60:.0f} min; --base <commit> compares with a newer state")
        for score, t, _ in ranked:
            if score >= QUICK_NAMED and here(t) and t not in picked:
                out.not_run.append((t.name, "more than quick has time for (merge)"))
    elif level == "merge":
        picked = pick_merge(tests, ranked)
        others = [t for t in tests if t.needs]
        longer = [t for t in tests if here(t) and t not in picked and (t.mission, t.name) != BATTLE]
        out.not_run += [(t.name, "longer than most and not about the change (full)") for t in longer]
    else:
        picked = [t for t in tests if here(t)]
        others = [t for t in tests if t.needs]

    battle = [t for t in picked if (t.mission, t.name) == BATTLE]
    if level == "merge":
        if not only:
            battle = [t for t in every if (t.mission, t.name) == BATTLE]
            if not battle:
                out.notes.append(f"there is no {BATTLE[0]} {BATTLE[1]}: no battle")
        picked = [t for t in picked if t not in battle]
    else:
        battle = []
    # (merge begins with what is about the change: a fault shows after minutes, not at the end)
    about = {id(t) for score, t, _ in ranked if score >= QUICK_LEAST} if level == "merge" else set()
    first, then = [t for t in picked if id(t) in about], [t for t in picked if id(t) not in about]
    for mission, chosen in group(tests, first, ranked) + group(tests, then, ranked):
        short = [t for t in chosen if t.name not in LONG_SOAKS]
        if short:
            out.steps.append(Step(mission, short))
        out.steps += [Step(mission, [t], soak=LONG_SOAKS[t.name]) for t in chosen if t.name in LONG_SOAKS]
    if battle:
        out.steps.append(Step(BATTLE[0], battle, soak=BATTLE_SOAK, fresh=True))

    if level == "full":
        for key in dict.fromkeys((t.mission, t.needs) for t in others):
            out.steps.append(Step(key[0], [t for t in others if (t.mission, t.needs) == key], how="runner", needs=key[1]))
    else:
        for t in others:
            why = f"needs {t.needs}: not run here" + (" (the rest of it runs)" if t.needs_part else "")
            out.not_run.append((t.name, why))
            if only and not t.needs_part:
                out.refused.append(f"{t.name}: needs {t.needs}, only 'full' can run it")
    return out


# ------------------------------------------------------------------ running it


def find_bash() -> str | None:
    """Git's bash: the one of Windows (WSL) cannot run the runner."""
    git = shutil.which("git")
    if os.name == "nt" and git:
        for up in pathlib.Path(git).resolve().parents:
            if (up / "bin" / "bash.exe").is_file():
                return str(up / "bin" / "bash.exe")
    return shutil.which("bash")


def stop_server() -> None:
    if (TESTS / "server.py").is_file():
        subprocess.run([sys.executable, str(TESTS / "server.py"), "stop"], cwd=REPO, timeout=300)


def run_runner(step: Step) -> tuple[aic_results.Result | None, str]:
    """(result, "") or (None, why it could not test)."""
    bash = find_bash()
    if not bash:
        return None, "no bash to run tests/run-arma-tests.sh"
    stop_server()  # (the runner wants to be the only server)
    env = dict(os.environ, MISSIONS=step.mission, ONLY=",".join(step.names), TIMEOUT=str(step.timeout()), HC="0", MODS="")
    for key, value in re.findall(r"(HC|MODS)=(\S+)", step.needs):
        env[key] = value
    try:
        server = importlib.import_module("server")
        finder = getattr(server, "find_arma", None) or getattr(server, "arma_dir", None)
        if "ARMA" not in env and callable(finder):
            env["ARMA"] = str(finder())
    except Exception:  # noqa: BLE001 (the runner has its own default, and says when there is no game)
        pass
    rpt = REPO / ".hemttout" / "arma-test" / f"last-{step.mission}.rpt"
    rpt.unlink(missing_ok=True)  # (never judge the log of an earlier run)
    LOGS.mkdir(parents=True, exist_ok=True)
    log = LOGS / f"runner-{step.mission}-{re.sub(r'[^A-Za-z0-9]', '_', step.needs)}.txt"
    with log.open("wb") as out:
        code = subprocess.run([bash, "tests/run-arma-tests.sh"], cwd=REPO, env=env, stdout=out, stderr=subprocess.STDOUT).returncode
    if code == 2 or not rpt.is_file():
        last = log.read_text(encoding="utf-8", errors="replace").strip().split("\n")[-1:]
        return None, f"run-arma-tests.sh ended with {code}: {''.join(last)} ({log.relative_to(REPO)})"
    result = aic_results.parse(rpt.read_text(encoding="utf-8", errors="replace"), step.names)
    if code != 0 and result.ok:
        result.errors.append(f"run-arma-tests.sh says not OK, see {log.relative_to(REPO)}")
    return result, ""


def run_step(step: Step) -> tuple[aic_results.Result | None, str]:
    if step.how == "runner":
        return run_runner(step)
    try:
        server = importlib.import_module("server")
    except ImportError as e:
        return None, f"tests/server.py cannot be loaded: {e}"
    try:
        result = server.run_tests(step.mission, step.names, fresh=step.fresh, timeout=step.timeout(), soak=step.soak)
    except server.ServerError as e:
        return None, f"{type(e).__name__}: {e}"
    except Exception as e:  # noqa: BLE001 (a fault of the server's code is no verdict about the mod)
        traceback.print_exc()
        return None, f"tests/server.py failed: {e!r}"
    # (whatever the server says: a test that did not run is missing)
    result.missing += [n for n in step.names if n not in result.seconds and n not in result.missing]
    return result, ""


def wait_for_memory(mission: str) -> bool:
    """Waits until a server for this mission fits in again."""
    server = importlib.import_module("server")
    end = time.monotonic() + MEMORY_WAIT_S
    while min(server.free_gb()) - server.need_gb(mission) < server.keep_free():
        if time.monotonic() > end:
            return False
        time.sleep(5)
    return True


def run_patiently(step: Step) -> tuple[aic_results.Result | None, str]:
    """run_step; what a lack of memory cut short runs once more when there is enough again."""
    result, why = run_step(step)
    for _ in range(MEMORY_TRIES):
        short = result.stopped == "memory" if result else why.startswith("NoMemory")
        again = result.cut_short(step.names) if result else step.names
        if step.how != "server" or not short or not again:
            break
        print(f"   memory got short: {len(again)} tests wait for it, {MEMORY_WAIT_S // 60} min at most", flush=True)
        stop_server()
        if not wait_for_memory(step.mission):
            break
        rest, said = run_step(dataclasses.replace(step, tests=[t for t in step.tests if t.name in again]))
        if result is None:
            result, why = rest, said
        elif rest is not None:
            result.go_on(rest, again)
    return result, why


@dataclasses.dataclass
class Outcome:
    level: str
    checks: list[CheckRun] = dataclasses.field(default_factory=list)
    results: list[tuple[Step, aic_results.Result]] = dataclasses.field(default_factory=list)
    cannot: list[str] = dataclasses.field(default_factory=list)  # why something asked for was not tested
    not_run: list[tuple[str, str]] = dataclasses.field(default_factory=list)
    notes: list[str] = dataclasses.field(default_factory=list)
    seconds: float = 0.0

    def failures(self) -> list[str]:
        """What failed, a line each."""
        out = []
        for c in self.checks:
            if c.status == "FAIL":
                out.append(f"{c.name}: " + "\n      ".join(c.lines))
        for step, r in self.results:
            out += [f"{c.test}: FAIL {c.text}"[:400] for c in r.of("FAIL")]
            out += [f"{step.mission}: ALARM {a}"[:400] for a in r.alarms]
            out += [f"{step.mission}: SCRIPT ERROR " + e.replace("\n", "\n      ")[:600] for e in r.errors[:5]]
            if r.silent:
                out.append(f"{step.mission}: without a result: {', '.join(r.silent)}")
            if r.stopped != "memory":
                if r.missing:
                    out.append(f"{step.mission}: never ran: {', '.join(r.missing)}")
                if r.stopped or not r.done:
                    out.append(f"{step.mission}: cut short: {r.stopped or 'the run did not come to its end'}")
        return out

    def could_not(self) -> list[str]:
        out = [f"{c.name}: " + "; ".join(c.lines[-2:]) for c in self.checks if c.status == "CANNOT"]
        out += self.cannot
        out += [f"{s.mission}: the server was stopped, not enough memory" for s, r in self.results if r.stopped == "memory"]
        return out

    def code(self) -> int:
        return 1 if self.failures() else 2 if self.could_not() else 0

    def summary(self) -> str:
        code = self.code()
        out = ["", f"== {'OK' if code == 0 else 'NOT OK'} ({self.level}, {self.seconds:.0f} s)"]
        ran = sum(len(r.seconds) for _, r in self.results)
        out.append(f"   {sum(c.status == 'PASS' for c in self.checks)}/{len(self.checks)} checks passed, {ran} in-game tests ran")
        for title, lines in (("failed", self.failures()), ("could not test", self.could_not())):
            if lines:
                out.append(f"{title}:")
                out += [f"   {l}" for l in lines[:20]]
                if len(lines) > 20:
                    out.append(f"   ... and {len(lines) - 20} more")
        if self.not_run:
            out.append("not run:")
            for why in dict.fromkeys(w for _, w in self.not_run):
                names = [n for n, w in self.not_run if w == why]
                out.append(f"   {why}: {', '.join(names[:12])}" + (f" ... ({len(names)} in all)" if len(names) > 12 else ""))
        out += [f"note: {n}" for n in self.notes]
        return "\n".join(out)

    def to_json(self) -> str:
        return json.dumps(
            {
                "level": self.level,
                "exit": self.code(),
                "ok": self.code() == 0,
                "seconds": round(self.seconds, 1),
                "checks": [dataclasses.asdict(c) for c in self.checks],
                "results": [{"mission": s.mission, "tests": s.names, "result": json.loads(r.to_json())} for s, r in self.results],
                "failures": self.failures(),
                "could_not": self.could_not(),
                "not_run": self.not_run,
            },
            indent=1,
        )


def execute(level: str, todo: Plan, game: bool, first_fail: bool = False) -> Outcome:
    start = time.monotonic()
    out = Outcome(level, not_run=list(todo.not_run), notes=list(todo.notes), cannot=list(todo.refused))
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        pending = [pool.submit(run_check, name, command) for name, command in checks_to_run()]
        steps = todo.steps if game else []
        if not game and todo.steps:
            out.notes.append("the game part did not run (--no-game)")
            out.not_run += [(n, "--no-game") for s in todo.steps for n in s.names]
        for i, step in enumerate(steps):
            print(f"-- {step.mission}: {', '.join(step.names[:8])}{' ...' if len(step.names) > 8 else ''}", flush=True)
            result, why = run_patiently(step)
            if result is None:
                out.cannot.append(f"the game part did not run for {step.mission}: {why}")
                # (no game, no memory or a server that is busy: the next mission would fare the same)
                rest = steps[i:] if step.how == "server" else [step]
                out.not_run += [(n, "the game could not run it") for s in rest for n in s.names]
                if step.how == "server":
                    break
                continue
            out.results.append((step, result))
            if result.stopped == "memory":
                out.not_run += [(n, "not enough memory") for n in result.cut_short(step.names)]
            print(result.report(), flush=True)
            if first_fail and Outcome(level, results=[(step, result)]).failures():
                out.not_run += [(n, "--first-fail: something had failed") for s in steps[i + 1 :] for n in s.names]
                break
        out.checks = [f.result() for f in pending]
    out.seconds = time.monotonic() - start
    return out


def describe(level: str, todo: Plan) -> str:
    out = [f"{level}: the checks ({', '.join(n for n, _ in checks_to_run())}), about {CHECK_SECONDS} s, at the same time as:"]
    for s in todo.steps:
        how = f"tests/run-arma-tests.sh {s.needs}" if s.how == "runner" else "server" + (f", soak {s.soak}" if s.soak else "")
        out.append(f"  {s.mission} ({how}), {len(s.tests)} tests, about {s.seconds() / 60:.1f} min")
        out.append("     " + ", ".join(t.name + ("" if s.soak else f" ({seconds_of(t):.0f} s)") for t in s.tests))
    if not todo.steps:
        out.append("  no in-game test")
    total = max(CHECK_SECONDS, sum(s.seconds() for s in todo.steps) + SWITCH_S * len(todo.steps))
    out.append(f"about {total:.0f} s ({total / 60:.1f} min) in all")
    for why in dict.fromkeys(w for _, w in todo.not_run):
        names = [n for n, w in todo.not_run if w == why]
        out.append(f"not run, {why}: {', '.join(names[:12])}" + (f" ... ({len(names)} in all)" if len(names) > 12 else ""))
    out += [f"cannot run: {r}" for r in todo.refused] + [f"note: {n}" for n in todo.notes]
    return "\n".join(out)


def measure(outcome: Outcome) -> str:
    """Writes the times of the tests that checked something into tests/minutes.tsv."""
    times = {}
    for _, r in outcome.results:
        checked = {c.test for c in r.checks if c.status != "SKIP"}
        if r.done and not r.stopped:
            times.update({t: s / 60 for t, s in r.seconds.items() if t in checked})
    if not times:
        return "--measure: no time to write"
    choose.save_minutes(times)
    return f"--measure: {len(times)} times written to tests/minutes.tsv"


def make_plan(level: str, base: str | None, only: list[str] | None, skip: list[str] | None = None) -> tuple[Plan, str, list[str]]:
    notes = []
    try:
        base, files = choose.changed_files(base)
    except SystemExit as e:
        if base:
            raise
        notes.append(f"no default branch to compare with ({e}): only what is not committed yet")
        base, files = choose.changed_files("HEAD")
    tests = [t for t in choose.load_tests() if t.name not in (skip or [])]
    mod = choose.Mod()
    ranked, other, functions = choose.choose(files, base, tests, mod)
    mod_changed = any(f.startswith("addons/") for f in files)
    planning = choose.planning(functions, mod) or bool({choose.SETTINGS, choose.CONSTANTS} & set(files))
    todo = plan(level, tests, ranked, planning, mod_changed, only)
    todo.notes += notes
    todo.not_run += [(n, "--skip") for n in skip or []]
    head = f"{len(files)} files changed since {base[:9]}, {len(functions)} functions of the mod concerned"
    return todo, head, files


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("level", nargs="?", choices=LEVELS, default="quick")
    p.add_argument("--dry-run", action="store_true", help="say what would run")
    p.add_argument("--only", help="these tests only, comma between them")
    p.add_argument("--skip", help="not these tests, comma between them")
    p.add_argument("--base", help="compare with this commit")
    p.add_argument("--json", metavar="F", help="write the result to this file")
    p.add_argument("--no-game", action="store_true", help="the checks only")
    p.add_argument("--first-fail", action="store_true", help="stop at the first mission with a failure")
    p.add_argument("--measure", action="store_true", help="write the times into tests/minutes.tsv")
    a = p.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    only, skip = ([n.strip() for n in names.split(",") if n.strip()] if names else None for names in (a.only, a.skip))
    try:
        todo, head, files = make_plan(a.level, a.base, only, skip)
    except SystemExit as e:  # (git says no)
        print(e)
        return 2
    print(head)
    if a.dry_run:
        print(describe(a.level, todo))
        if a.json:
            doc = {
                "level": a.level,
                "files": files,
                "steps": [{"mission": s.mission, "tests": s.names, "how": s.how, "seconds": round(s.seconds())} for s in todo.steps],
                "not_run": todo.not_run,
            }
            pathlib.Path(a.json).write_text(json.dumps(doc, indent=1), encoding="utf-8")
        return 2 if todo.refused else 0
    outcome = execute(a.level, todo, not a.no_game, a.first_fail)
    if a.measure:
        outcome.notes.append(measure(outcome))
    print(outcome.summary())
    if a.json:
        pathlib.Path(a.json).write_text(outcome.to_json(), encoding="utf-8")
    return outcome.code()


if __name__ == "__main__":
    raise SystemExit(main())
