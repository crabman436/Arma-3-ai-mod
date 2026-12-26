#!/usr/bin/env python3
"""Which in-game tests a change needs, and how long they take.

    python tests/choose-tests.py                          # what this branch and the working copy change
    python tests/choose-tests.py --base <commit>          # what changed since <commit>
    python tests/choose-tests.py addons/main/functions/orders/fn_lookoutWatch.sqf ...
    python tests/choose-tests.py --minutes 60 ...         # as many as fit into 60 min (30)
    python tests/choose-tests.py --why ...                # with the reasons
    python tests/choose-tests.py --table                  # writes tests/README.md
    python tests/choose-tests.py --measure <file.rpt ...> # reads the times into tests/minutes.tsv

It reads the code, it does not know what a test really proves. A test counts
for a function that it calls, that its first comment names, whose setting it
switches, whose states it looks at, or (less) that calls the changed one; what
half of all tests use says little. For a changed line in script_component.hpp
or fn_defaultSettings.sqf the functions that use the constant or read the
setting count as changed. A changed test is always taken, and so is a test
whose data changed (a file under tests/ that it names). A changed file of a
mission counts for its tests, a changed helper in missions/common for the tests
that use what it defines, a changed config of the mod for the tests that name
what stands in the changed lines. tests/loop.py takes its tests from here.

Tried on the commits so far that changed code and a test together: from the
code alone it had that test among its first five in two of three cases and in
its 30 minutes in four of five. The misses were commits that changed ten files
and more: run the whole mission for those.
"""

from __future__ import annotations

import argparse
import collections
import math
import pathlib
import re
import statistics
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
TESTS = REPO / "tests"
MISSIONS = TESTS / "missions"
FUNCTIONS = REPO / "addons" / "main" / "functions"
CONSTANTS = "addons/main/script_component.hpp"
SETTINGS = "addons/main/functions/core/fn_defaultSettings.sqf"
MINUTES = TESTS / "minutes.tsv"
DEFAULT_BRANCH = "origin/claude/arma3-ai-coordination-qilgd4"
# not in the default run (tests/run-arma-tests.sh)
EXTRA = ("aic_stress.Altis", "aic_battle.Altis")
# the whole commander at work, from the first plan to a place taken
WHOLE = ("t_assault", "t_support", "t_soak", "t_close")
LONG_RUN = 45.0  # min for a test nobody has timed in a battle mission
UNKNOWN = 3.0  # min for any other one nobody has timed
# missions whose tests take a few seconds each, timed or not
QUICK_MISSIONS = {"aic_situations.Stratis": 0.06}
# the general's planning: these folders and functions, and whatever the replayed planning cycle of the saved
# situations (AIC_T_sitCycle) calls, down to PLANNING_DEPTH calls below its own steps
PLANNING_DIRS = ("strategy", "intel")
PLANNING_FUNCTIONS = ("AIC_fnc_commanderCycle", "AIC_fnc_defaultSettings")
PLANNING_CYCLE = REPO / "tests" / "missions" / "common" / "situation.sqf"
PLANNING_DEPTH = 2


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")


def code_of(text: str) -> str:
    """The text without comments (strings that hold // are rare here and harmless)."""
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"(?m)(^|\s)//.*$", " ", text)


def header_of(text: str) -> str:
    lines = []
    for line in text.split("\n"):
        if not line.startswith("//"):
            if lines or line.strip():
                break
            continue
        lines.append(line[2:].strip())
    return " ".join(lines)


def calls(text: str) -> set[str]:
    return set(re.findall(r"AIC_fnc_\w+", text))


def words(text: str) -> set[str]:
    return set(re.findall(r'"([A-Za-z]\w{2,})"', text))


class Test:
    def __init__(self, path: pathlib.Path, listed: bool):
        text = read(path)
        self.name = path.stem
        self.mission = path.parent.parent.name
        self.listed = listed
        self.header = header_of(text)
        code = code_of(text)
        self.calls = calls(code)
        self.named = calls(self.header)
        for more in re.findall(r"AIC_fnc_\w+((?:\s*/\s*[a-z]\w+)+)", self.header):
            self.named |= {"AIC_fnc_" + w for w in re.findall(r"[a-z]\w+", more)}
        self.words = words(code) | words(self.header)
        self.constants = set(re.findall(r"\bAIC_[A-Z][A-Z0-9_]+\b", code))
        self.helpers = set(re.findall(r"\bAIC_T_\w+", code))
        self.idents = set(re.findall(r"\bAIC_(?!fnc_|T_)\w+", code))
        self.text = text
        self.minutes = MIN.get(self.name)
        # "// needs: HC=1" or "// needs: MODS=@ace": only tests/run-arma-tests.sh can do that. With "(part)"
        # behind it only some rows need it, and the rest runs anywhere
        need = re.search(r"(?m)^//[ \t]*needs:[ \t]*(.+?)[ \t]*$", text)
        self.needs = need[1].replace("(part)", "").strip() if need else ""
        self.needs_part = bool(need and "(part)" in need[1])
        # "// open: F44": red because of that open entry of docs/REVIEW_TRACKER.md. quick and merge leave it out
        # (a check that is red for everybody is soon read by nobody), full and --only run it
        known = re.search(r"(?m)^//[ \t]*open:[ \t]*(F\d+)\b", text)
        self.open = known[1] if known else ""

    def cost(self) -> float:
        if self.minutes is not None:
            return self.minutes
        if self.mission in QUICK_MISSIONS:
            return QUICK_MISSIONS[self.mission]
        return LONG_RUN if self.mission == "aic_battle.Altis" else UNKNOWN

    def covers(self) -> str:
        first = re.split(r"(?<=[a-z0-9)\"%])\.\s+(?=[A-Z\"(])", self.header, maxsplit=1)[0].rstrip(".")
        return first if len(first) <= 230 else first[:226].rsplit(" ", 1)[0].rstrip(",;:") + " ..."


def load_minutes() -> dict[str, float]:
    if not MINUTES.exists():
        return {}
    rows = (line.split("\t") for line in read(MINUTES).split("\n") if line and not line.startswith("#"))
    return {r[0]: float(r[1]) for r in rows}


def load_tests() -> list[Test]:
    out = []
    for mission in sorted(p for p in MISSIONS.iterdir() if (p / "tests").is_dir()):
        init = mission / "initServer.sqf"
        order = re.findall(r'"tests\\(t_\w+)\.sqf"', code_of(read(init))) if init.exists() else []
        files = {p.stem: p for p in (mission / "tests").glob("t_*.sqf")}
        for name in order + sorted(set(files) - set(order)):
            if name in files:
                out.append(Test(files[name], name in order))
    return out


class Mod:
    def __init__(self):
        self.code = {}
        for path in sorted(FUNCTIONS.rglob("fn_*.sqf")):
            self.code["AIC_fnc_" + path.stem[3:]] = code_of(read(path))
        self.path = {"AIC_fnc_" + p.stem[3:]: p for p in FUNCTIONS.rglob("fn_*.sqf")}
        self.settings = set(re.findall(r'\["(\w+)",', self.code.get("AIC_fnc_defaultSettings", "")))
        self.calls = {f: calls(c) - {f} for f, c in self.code.items()}
        self.callers = collections.defaultdict(set)
        for f, used in self.calls.items():
            for u in used:
                self.callers[u].add(f)
        self.words = {f: words(c) for f, c in self.code.items()}
        self.reads = {
            f: set(re.findall(r'"(\w+)"\]\s*call\s+AIC_fnc_getSetting', c)) & self.settings for f, c in self.code.items()
        }


def git(*args: str) -> str:
    run = subprocess.run(["git", "-C", str(REPO), *args], capture_output=True)
    if run.returncode:
        raise SystemExit("git " + " ".join(args) + ": " + run.stderr.decode("utf-8", "replace").strip())
    return run.stdout.decode("utf-8", "replace")


def default_branch() -> str:
    """The default branch as the clone knows it; one made without it falls back to the name."""
    run = subprocess.run(["git", "-C", str(REPO), "symbolic-ref", "--short", "refs/remotes/origin/HEAD"], capture_output=True)
    return run.stdout.decode("utf-8", "replace").strip() or DEFAULT_BRANCH


def changed_lines(base: str | None, path: str) -> str:
    if base is None:
        return ""
    return "\n".join(line[1:] for line in git("diff", "-U0", base, "--", path).split("\n") if re.match(r"[+-](?![+-])", line))


def changed_files(base: str | None = None) -> tuple[str, list[str]]:
    """The commit the branch and the working copy are compared with, and the files that differ, new ones too."""
    base = git("merge-base", "HEAD", base or default_branch()).strip()
    files = git("diff", "--name-only", "--no-renames", base).split("\n")
    files += git("ls-files", "--others", "--exclude-standard").split("\n")
    return base, list(dict.fromkeys(f for f in files if f))


def replayed(mod: Mod) -> set[str]:
    """The functions the saved situations run through (tests/missions/common/situation.sqf, AIC_T_sitCycle)."""
    if not PLANNING_CYCLE.is_file():
        return set()
    found = re.search(r"^AIC_T_sitCycle = \{\n(.*?)^\};", read(PLANNING_CYCLE), re.S | re.M)
    seen = set(re.findall(r"AIC_fnc_\w+", code_of(found.group(1)))) & set(mod.path) if found else set()
    new = set(seen)
    for _ in range(PLANNING_DEPTH):
        new = {g for f in new for g in mod.calls.get(f, ()) if g in mod.path} - seen
        seen |= new
    return seen


def planning(functions: list[str], mod: Mod) -> bool:
    """Whether one of these functions belongs to the general's planning."""
    if any(f in PLANNING_FUNCTIONS or (f in mod.path and mod.path[f].parent.name in PLANNING_DIRS) for f in functions):
        return True
    return bool(set(functions) & replayed(mod))


def rarity(sets: list[set[str]]) -> dict[str, float]:
    """How much a name says: 1 for a name in one set only, near 0 for one in half of them."""
    count = collections.Counter(x for s in sets for x in s)
    n = max(len(sets), 2)
    return {x: max(0.0, math.log(n / (1.6 * c)) / math.log(n / 1.6)) for x, c in count.items()}


def choose(files: list[str], base: str | None, tests: list[Test], mod: Mod):
    """[(score, test, reasons)], the best first, and what no test can be found for."""
    functions: dict[str, float] = {}
    names: set[str] = set()  # constants and settings that changed
    other = []
    taken: dict[tuple[str, str], str] = {}  # (mission, test) -> why it is taken in any case
    missions: dict[str, str] = {}  # mission whose files changed -> which
    helpers: set[str] = set()  # AIC_T_... that a changed helper defines
    idents: set[str] = set()  # AIC_... in the changed lines of a config
    for file in files:
        file = file.replace("\\", "/")
        path = pathlib.PurePosixPath(file)
        stem = path.stem
        in_mission = re.match(r"tests/missions/([^/]+)/(.+)$", file)
        if file == CONSTANTS or file == SETTINGS:
            text = changed_lines(base, file)
            if not text:
                other.append(file + " (which lines? give --base)")
            if file == CONSTANTS:
                found = set(re.findall(r"#define\s+(AIC_\w+)", text))
            else:
                found = set(re.findall(r'\["(\w+)",', text)) & mod.settings
            names |= found
            for f, c in mod.code.items():
                hit = any(re.search(rf"\b{n}\b", c) for n in found) if file == CONSTANTS else mod.reads[f] & found
                if hit:
                    functions.setdefault(f, 0.6)
        elif "AIC_fnc_" + stem[3:] in mod.code and file.startswith("addons/"):
            functions["AIC_fnc_" + stem[3:]] = 1.0
        elif in_mission and in_mission[2].startswith("tests/t_"):
            taken[(in_mission[1], stem)] = "the test itself changed"
        elif file.startswith("addons/") and not file.endswith("CfgFunctions.hpp"):
            text = changed_lines(base, file) or (read(REPO / file) if (REPO / file).is_file() else "")
            for f in calls(text) & set(mod.code):
                functions.setdefault(f, 1.0)
            idents |= set(re.findall(r"\bAIC_(?!fnc_)\w+", text))
            other.append(file)
        elif file.endswith("common/loop.sqf"):
            other.append(file + " (the server's side of tests/loop.py: any test tries it)")
        elif in_mission and in_mission[1] == "common":
            text = read(REPO / file) if (REPO / file).is_file() else ""
            helpers |= set(re.findall(r"\b(AIC_T_\w+)\s*=(?!=)", text))
            if file.endswith("common/harness.sqf"):
                other.append(file + " (every test uses it)")
        elif in_mission:
            missions[in_mission[1]] = path.name
        elif file.startswith("tests/") and path.suffix == ".sqf":
            for t in tests:
                if re.search(rf"\b{re.escape(stem)}\b", t.text):
                    taken[(t.mission, t.name)] = f"its data changed: {path.name}"
        elif file.endswith("run-arma-tests.sh"):
            other.append(file + " (every test uses it)")

    call_worth = rarity([t.calls | t.named for t in tests])
    word_worth = rarity([t.words for t in tests])
    code_worth = rarity(list(mod.words.values()))
    helper_worth = rarity([t.helpers for t in tests])
    ident_worth = rarity([t.idents for t in tests])
    out = []
    for t in tests:
        best = 0.0
        total = 0.0
        why = []
        mine = taken.get((t.mission, t.name))
        if mine:
            total, best = 100.0, 100.0
            why.append(mine)
        if t.mission in missions:
            total, best = total + 1.0, max(best, 1.0)
            why.append(f"its mission changed: {missions[t.mission]}")
        for worth, shared_names in ((helper_worth, helpers & t.helpers), (ident_worth, idents & t.idents)):
            for n in shared_names:
                score = 2 * worth.get(n, 0)
                total, best = total + score, max(best, score)
                if score > 0.5:
                    why.append(f"uses {n}")
        for f, weight in functions.items():
            score = 0.0
            short = f[8:]
            if f in t.named:
                score += 3 * max(call_worth.get(f, 0), 0.3)
                why.append(f"is about {short}")
            elif f in t.calls:
                score += 1.6 * call_worth[f]
                if call_worth[f] > 0.25:
                    why.append(f"calls {short}")
            stem = t.name[2:].replace("_", "").lower()
            if len(stem) >= 4 and (stem.rstrip("s") in short.lower()):
                score += 0.8
                why.append(f"bears the name of {short}")
            for s in mod.reads[f] & t.words:
                score += 0.8 * word_worth[s]
                if word_worth[s] > 0.4:
                    why.append(f'switches "{s}"')
            shared = sorted(((word_worth[w] * code_worth[w], w) for w in (mod.words[f] & t.words) - mod.settings), reverse=True)[:4]
            score += sum(v for v, _ in shared) * 0.45
            if shared and shared[0][0] > 0.45:
                why.append(f'looks at "{shared[0][1]}"')
            near = max((call_worth.get(g, 0) for g in mod.callers[f] if g in t.calls | t.named), default=0)
            if near and f not in t.calls:
                score += 0.7 * near
                if near > 0.3:
                    why.append(f"calls what calls {short}")
            total += weight * score
            best = max(best, weight * score)
        for n in names & (t.words | t.constants):
            total += 1.5
            best = max(best, 1.5)
            why.append(f"names {n}")
        # (one function it is really about says more than many it brushes)
        score = best + 0.15 * (total - best)
        if score > 0:
            out.append((score, t, list(dict.fromkeys(why))))
    out.sort(key=lambda r: (-r[0], r[1].cost()))
    return out, other, sorted(functions)


def pick(ranked, minutes: float, least: float = 0.35):
    """The best ones that fit into the time; one that does not fit leaves its place to shorter ones."""
    left = minutes
    got = []
    for score, t, why in ranked:
        if score < least:
            break
        if score >= 100 or t.cost() <= left:
            got.append((score, t, why))
            left -= t.cost()
    return got


def measure(paths: list[str]) -> None:
    times = collections.defaultdict(list)
    for path in paths:
        test = None
        start = 0
        checked = False  # (a test that found nothing to do here and was skipped says nothing about its time)
        for line in read(pathlib.Path(path)).split("\n"):
            m = re.match(r"\s*(\d+):(\d\d):(\d\d) AIC_TEST\|(RUN|SUMMARY)\|(.*)", line)
            if not m:
                checked = checked or bool(re.search(r"AIC_TEST\|\w+\|(PASS|FAIL)\|", line))
                continue
            now = int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3])
            if test and checked:
                times[test].append(((now - start) % 86400) / 60)
            name = re.search(r"(t_\w+)\.sqf", m[5])
            test = name[1] if m[4] == "RUN" and name else None
            start = now
            checked = False
    rows = save_minutes({t: statistics.median(v) for t, v in times.items()})
    print(f"{len(times)} tests timed, {rows} in {MINUTES.name}")


def save_minutes(times: dict[str, float]) -> int:
    """Puts these times (min) into tests/minutes.tsv, keeps the others; returns how many it holds then."""
    known = load_minutes()
    known.update(times)
    names = {t.name for t in load_tests()}
    rows = [f"{t}\t{known[t]:.1f}" for t in sorted(known) if t in names]
    text = "# test, minutes it takes in the middle (tests/choose-tests.py --measure)\n" + "\n".join(rows) + "\n"
    MINUTES.write_text(text, encoding="utf-8", newline="\n")
    return len(rows)


def table(tests: list[Test]) -> None:
    lines = [
        "# In-game tests",
        "",
        "Written by `python tests/choose-tests.py --table`: change the first comment of the test, or run",
        "`--measure` on the logs of a run, not this file. How to run them: README, \"Tests\". Which ones a",
        "change needs: `python tests/choose-tests.py`.",
        "",
    ]
    for mission in dict.fromkeys(t.mission for t in tests):
        mine = [t for t in tests if t.mission == mission]
        total = sum(t.cost() for t in mine)
        lines += [
            f"## {mission}",
            "",
            f"{len(mine)} test{'s' * (len(mine) > 1)}, {total:.0f} min" + (", not in the default run" if mission in EXTRA else "") + ".",
            "",
            "| Test | Min | What it is about |",
            "|---|---|---|",
        ]
        for t in mine:
            minutes = "?" if t.minutes is None else f"{t.minutes:.1f}"
            text = t.covers().replace("|", "\\|")
            lines.append(f"| {t.name}{'' if t.listed else ' (only with ONLY=)'} | {minutes} | {text} |")
        lines.append("")
    (TESTS / "README.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"{len(tests)} tests in tests/README.md")


MIN = load_minutes()


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("files", nargs="*", help="changed files, or .rpt logs for --measure")
    p.add_argument("--base", help="compare with this commit")
    p.add_argument("--minutes", type=float, default=30)
    p.add_argument("--why", action="store_true")
    p.add_argument("--table", action="store_true")
    p.add_argument("--measure", action="store_true")
    a = p.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if a.measure:
        measure(a.files)
        return 0
    tests = load_tests()
    if a.table:
        table(tests)
        return 0
    base = a.base
    files = a.files
    if not files:
        base, files = changed_files(base)
    if not files:
        print("nothing changed")
        return 0
    ranked, other, functions = choose(files, base, tests, Mod())
    got = pick(ranked, a.minutes)
    print(f"{len(files)} files changed, {len(functions)} functions concerned")
    if other:
        print("no test follows from: " + ", ".join(other))
    for mission in dict.fromkeys(t.mission for _, t, _ in got):
        mine = [(s, t, w) for s, t, w in got if t.mission == mission]
        print(f"\nMISSIONS={mission} ONLY={','.join(t.name for _, t, _ in mine)}   # {sum(t.cost() for _, t, _ in mine):.0f} min")
        if a.why:
            for s, t, w in mine:
                print(f"  {t.name:20} {t.cost():5.1f} min  {s:5.1f}  {'; '.join(w[:4])}")
    left = [t for s, t, _ in ranked if s >= 0.8 and t.name not in {g[1].name for g in got}]
    if left:
        print(f"\nnot in these {a.minutes:g} min: " + ", ".join(f"{t.name} ({t.cost():.0f})" for t in left[:12]) + (" ..." if len(left) > 12 else ""))
    if functions:
        print("\nthe whole commander at work: " + ", ".join(f"{t.name} ({t.cost():.0f})" for t in tests if t.name in WHOLE))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
