#!/usr/bin/env python3
"""Puts old, repaired bugs back into the mod, one at a time, and notes whether tests/loop.py catches them.

    python tests/prove.py               # every patch of tests/old-bugs, writes tests/old-bugs/README.md
    python tests/prove.py F35 gunship   # those whose file name holds one of these
    python tests/prove.py --no-game     # only: does each patch still apply, and which tests would run

The working copy (with what is not committed yet) is copied to
.hemttout/prove/copy and made a git repository of its own, so that only the bug
differs from it. "quick" runs on the copy, then "merge" if quick passed. A bug
counts as caught when something fails that does not fail without it: the
checks have to pass on the clean copy before the first patch, and in-game
tests that failed are run once more without the bug (they must pass) and with it (they must fail again). The server of the copy
uses the same port as yours: stop yours first ("python tests/server.py stop").

A patch is a unified diff with a few lines before it: "ID:", "Player saw:",
"Repaired in:" (commit), "Invented:" (yes for a bug that never was in the mod),
"Files:". Exit code 0: all done and at least eight in ten caught (--no-game:
all apply); 1: not so; 2: it could not test.
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import shutil
import stat
import subprocess
import sys
import time

TESTS = pathlib.Path(__file__).resolve().parent
REPO = TESTS.parent
PATCHES = TESTS / "old-bugs"
README = PATCHES / "README.md"
COPY = REPO / ".hemttout" / "prove" / "copy"
RETRIES = 2  # more tries for a bug that could not be tested, after RETRY_S s each
RETRY_S = 90
HEADS = ("ID", "Player saw", "Repaired in", "Invented", "Files")


def patch_head(path: pathlib.Path) -> dict[str, str]:
    """The lines before the diff, by their names."""
    text = path.read_text(encoding="utf-8").replace("\r\n", "\n")
    head = text.split("\ndiff --git ", 1)[0]
    return {m[1]: m[2].strip() for m in re.finditer(r"(?m)^([A-Z][\w ]*?): *(.*)$", head)}


def patch_files(path: pathlib.Path) -> list[str]:
    return re.findall(r"(?m)^\+\+\+ b/(\S+)", path.read_text(encoding="utf-8"))


def git(where: pathlib.Path, *args: str, data: bytes | None = None, check: bool = True) -> subprocess.CompletedProcess:
    # (in a git hook the environment names the repository it runs for, and that goes before -C)
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    run = subprocess.run(["git", "-C", str(where), *args], input=data, capture_output=True, env=env)
    if check and run.returncode:
        raise SystemExit("git " + " ".join(args) + ": " + run.stderr.decode("utf-8", "replace").strip())
    return run


def stop_server(copy: pathlib.Path) -> None:
    if (copy / "tests" / "server.py").is_file():
        subprocess.run([sys.executable, str(copy / "tests" / "server.py"), "stop"], cwd=copy, capture_output=True, timeout=300)


def remove(folder: pathlib.Path) -> None:
    """rmtree that also takes git's read-only files."""

    def retry(function, path, _):
        os.chmod(path, stat.S_IWRITE)
        function(path)

    if folder.exists():
        shutil.rmtree(folder, onexc=retry)


def make_copy(source: pathlib.Path, copy: pathlib.Path) -> None:
    listed = git(source, "ls-files", "-z", "--cached", "--others", "--exclude-standard").stdout.decode("utf-8")
    remove(copy)
    for name in filter(None, listed.split("\0")):
        if (source / name).is_file():
            (copy / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / name, copy / name)
    crlf = git(source, "config", "--get", "core.autocrlf", check=False).stdout.decode().strip() or "false"
    git(copy, "init", "-q")
    git(copy, "config", "core.autocrlf", crlf)
    git(copy, "config", "core.safecrlf", "false")
    git(copy, "add", "-A")
    git(copy, "-c", "user.name=prove", "-c", "user.email=prove@localhost", "-c", "commit.gpgsign=false", "commit", "-q", "--no-verify", "-m", "clean")


def reset(copy: pathlib.Path) -> None:
    git(copy, "checkout", "-q", "--", ".")
    git(copy, "clean", "-fdq")  # (ignored folders stay: the server's state in .hemttout)


def apply(copy: pathlib.Path, patch: pathlib.Path) -> str:
    """Puts the bug in; returns what git says when it does not fit."""
    data = patch.read_bytes().replace(b"\r\n", b"\n")
    run = git(copy, "apply", "--whitespace=nowarn", "-", data=data, check=False)
    return run.stderr.decode("utf-8", "replace").strip() if run.returncode else ""


def loop(copy: pathlib.Path, level: str, *options: str) -> tuple[int, dict]:
    """tests/loop.py of the copy: its exit code and its --json."""
    out = copy / ".hemttout" / "prove.json"
    out.parent.mkdir(exist_ok=True)
    out.unlink(missing_ok=True)
    command = [sys.executable, str(copy / "tests" / "loop.py"), level, "--base", "HEAD", "--json", str(out), *options]
    code = subprocess.run(command, cwd=copy).returncode
    doc = json.loads(out.read_text(encoding="utf-8")) if out.is_file() else {}
    # (a loop that wrote no result has tested nothing, whatever it says)
    return (code, doc) if doc else (2, {"could_not": [f"loop.py ended with {code} and wrote no result"]})


def faults(doc: dict) -> dict[tuple[str, str], set[str]]:
    """{(what, kind): the tests to run again for it}: comparable between a run with the bug and one without."""
    out: dict[tuple[str, str], set[str]] = {(c["name"], "check"): set() for c in doc.get("checks", []) if c["status"] == "FAIL"}

    def add(what: str, kind: str, tests) -> None:
        out.setdefault((what, kind), set()).update(tests)

    for entry in doc.get("results", []):
        r, tests = entry["result"], entry["tests"]
        for c in r["checks"]:
            if c["status"] == "FAIL":
                add(c["test"], "FAIL", [c["test"]])
        for name in r.get("silent", []):
            add(name, "without a result", [name])
        if r["stopped"] == "memory":
            continue
        for name in r["missing"]:
            add(name, "never ran", [name])
        # (an error is the same one without its time of day and its numbers, whatever ran beside it)
        for error in r["errors"]:
            text = " ".join(line.strip() for line in error.split("\n")[:2])
            add(re.sub(r"\d+", "#", re.sub(r"^\d+:\d\d:\d\d ", "", text)), "script error", tests)
        for alarm in r["alarms"]:
            add(alarm.split("|")[0], "alarm", tests)
        if r["stopped"] or not r["done"]:
            add(",".join(sorted(tests)), "cut short", tests)
    return out


def show(found) -> str:
    return "; ".join(f"{name if len(name) <= 80 else name[:77] + '...'} ({kind})" for name, kind in sorted(found))


def catch(copy: pathlib.Path, patch: pathlib.Path, red: set[str] | None = None) -> dict:
    """{"level", "by", "seconds"}: who caught the bug of this patch; level "missed" or "not tested".

    red: tests found to fail without any bug too; they are left out, and new ones are added.
    """
    red = set() if red is None else red
    total = 0.0
    for level, stop in (("quick", False), ("merge", True)):
        while True:
            reset(copy)
            why = apply(copy, patch)
            if why:
                return {"level": "does not apply", "by": why.split("\n")[0], "seconds": 0}
            code, doc = loop(copy, level, *(["--first-fail"] if stop else []), *(["--skip", ",".join(sorted(red))] if red else []))
            total += doc.get("seconds", 0)
            if code == 2:
                return {"level": "not tested", "by": "; ".join(doc.get("could_not", []))[:200], "seconds": total}
            if code != 1:
                break
            with_bug = faults(doc)
            reset(copy)
            # what a check without the game says needs no second run: main() has seen it pass without a bug
            found = {f for f in with_bug if f[1] == "check"}
            # a failed row first: the rest (script errors, never ran, cut short) often only follows from it
            rows = {f for f in with_bug if f[1] == "FAIL"}
            unsure = ""
            for kind in filter(None, (rows, set(with_bug) - rows - found)):
                tests = sorted(set().union(*(with_bug[f] for f in kind)))
                # (a new server, as the run with the bug had: what comes only once must be able to come again)
                stop_server(copy)
                code, clean = loop(copy, level, "--only", ",".join(tests))
                if code == 2 or clean.get("could_not"):
                    unsure = "no complete run without the bug to compare with"
                    continue
                sure = kind - set(faults(clean))
                if sure:
                    # and a second time with the bug: what is red once by chance (a busy computer) was not its doing
                    tests = sorted(set().union(*(with_bug[f] for f in sure)))
                    apply(copy, patch)
                    stop_server(copy)
                    code, again = loop(copy, level, "--only", ",".join(tests))
                    reset(copy)
                    if code == 2 or again.get("could_not"):
                        unsure = "no complete second run with the bug"
                        continue
                    sure &= set(faults(again))
                found |= sure
                if sure:
                    break
            if found:
                return {"level": level, "by": show(found), "seconds": doc.get("seconds", 0)}
            if unsure:
                return {"level": "not tested", "by": unsure, "seconds": total}
            print(f"{patch.stem}: what failed in {level} fails without the bug too, or only once with it: {show(with_bug)}", flush=True)
            if not stop:
                break
            # (it stopped there: on with the tests that come after it)
            new = {name for name, _ in rows} - red
            red |= new
            stop = bool(new)
    return {"level": "missed", "by": "-", "seconds": total}


def read_rows() -> dict[str, list[str]]:
    """The results that stand in the README, by patch."""
    if not README.is_file():
        return {}
    rows = (line.strip().strip("|").split(" | ") for line in README.read_text(encoding="utf-8").split("\n") if line.startswith("| "))
    return {r[0].strip(): [c.strip() for c in r] for r in rows if len(r) == 7}


def write_readme(results: dict[str, dict]) -> None:
    old = read_rows()
    rows = []
    for patch in sorted(PATCHES.glob("*.patch")):
        head = patch_head(patch)
        done = results.get(patch.stem)
        if done:
            found = [done["level"], done["by"].replace("|", "/").replace("\n", " "), f"{done['seconds']:.0f}"]
        else:
            found = old.get(patch.stem, [""] * 7)[4:]
            found = found if any(found) else ["not run yet", "-", "-"]
        what = head.get("Player saw", "").replace("|", "/") + (" (invented)" if head.get("Invented") == "yes" else "")
        rows.append([patch.stem, head.get("ID", ""), what, head.get("Repaired in", ""), *found])
    caught = sum(r[4] in ("quick", "merge") for r in rows)
    text = [
        "# Old bugs, put back in",
        "",
        "Written by `python tests/prove.py`; do not change the table by hand. Each patch puts a repaired bug back into",
        "today's code. \"Level\" is the first level of tests/loop.py that failed because of it, \"s\" how long that run",
        "took. `python tests/prove.py --no-game` says whether the patches still fit.",
        "",
        f"Caught: {caught} of {len(rows)} (quick {sum(r[4] == 'quick' for r in rows)}, merge {sum(r[4] == 'merge' for r in rows)}).",
        "",
        "| Patch | ID | What a player saw | Repaired in | Level | Caught by | s |",
        "|---|---|---|---|---|---|---|",
        *["| " + " | ".join(r) + " |" for r in rows],
        "",
    ]
    README.write_text("\n".join(text), encoding="utf-8", newline="\n")


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("names", nargs="*", help="patches whose file name holds one of these (default: all)")
    p.add_argument("--no-game", action="store_true", help="only whether they apply and what would run")
    a = p.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    patches = [f for f in sorted(PATCHES.glob("*.patch")) if not a.names or any(n.lower() in f.name.lower() for n in a.names)]
    if not patches:
        print("no such patch")
        return 2

    stop_server(COPY)
    make_copy(REPO, COPY)
    results: dict[str, dict] = {}
    try:
        if a.no_game:
            bad = 0
            for patch in patches:
                reset(COPY)
                why = apply(COPY, patch)
                if why:
                    print(f"{patch.stem}: DOES NOT APPLY: {why}")
                    bad += 1
                    continue
                for level in ("quick", "merge"):
                    out = COPY / ".hemttout" / "prove.json"
                    out.parent.mkdir(exist_ok=True)
                    out.unlink(missing_ok=True)
                    command = [sys.executable, str(COPY / "tests" / "loop.py"), level, "--base", "HEAD", "--dry-run", "--json", str(out)]
                    run = subprocess.run(command, cwd=COPY, capture_output=True)
                    if run.returncode or not out.is_file():
                        print(f"{patch.stem}: loop.py {level} --dry-run failed: {run.stderr.decode('utf-8', 'replace')[-600:]}")
                        bad += 1
                        break
                    steps = json.loads(out.read_text(encoding="utf-8"))["steps"]
                    names = [t for s in steps for t in s["tests"]]
                    seconds = sum(s["seconds"] for s in steps)
                    listed = ", ".join(names) if level == "quick" else f"{len(names)} tests"
                    print(f"{patch.stem:32} {level}: {listed or 'no in-game test'} ({seconds} s)")
            print(f"{'OK' if not bad else 'NOT OK'}: {len(patches) - bad} of {len(patches)} patches apply")
            return 1 if bad else 0

        print("== without any bug: the checks")
        code, doc = loop(COPY, "quick")
        if code != 0:
            print("the checks do not pass without a bug, nothing to prove: " + "; ".join(doc.get("failures", []) + doc.get("could_not", [])))
            return 2
        red: set[str] = set()
        for patch in patches:
            print(f"\n######## {patch.stem}", flush=True)
            done = catch(COPY, patch, red)
            for _ in range(RETRIES):
                if done["level"] != "not tested":
                    break
                # (most often another program needs the memory just now)
                print(f"{patch.stem}: could not be tested ({done['by']}), again in {RETRY_S} s", flush=True)
                stop_server(COPY)
                time.sleep(RETRY_S)
                done = catch(COPY, patch, red)
            results[patch.stem] = done
            print(f"== {patch.stem}: {done['level']}, {done['seconds']:.0f} s: {done['by']}", flush=True)
            write_readme(results)
    finally:
        if not a.no_game:
            stop_server(COPY)

    print()
    for name, done in results.items():
        print(f"{name:32} {done['level']:12} {done['seconds']:5.0f} s  {done['by'][:100]}")
    caught = sum(d["level"] in ("quick", "merge") for d in results.values())
    print(f"caught {caught} of {len(results)}")
    if red:
        print(f"red without any bug, to be repaired: {', '.join(sorted(red))}")
    if len(results) < len(patches) or any(d["level"] == "not tested" for d in results.values()):
        return 2
    return 0 if caught * 10 >= len(results) * 8 and all(d["level"] != "does not apply" for d in results.values()) else 1


if __name__ == "__main__":
    raise SystemExit(main())
