#!/usr/bin/env python3
"""Tests of tests/lint-sqf.py: does it still find the faults it is there for?

It copies the repository into a temporary folder, puts one fault for each
check into the copy and runs the linter there once. Every fault has to be
named, at its line; the lines in GOOD must not be. A new check in the linter
gets a line in BAD or EDITS here, and one in GOOD if it could be mistaken.

    python tests/test-lint.py
"""

from __future__ import annotations

import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent

# appended to this function of the mod, a line each: (code, what the linter says about it)
HOST = "addons/main/functions/core/fn_log.sqf"
BAD = [
    ("private _s1 = _this select 0;", "forbidden `_this select`"),
    ("_s2 = 1;", "unprivated local assignment `_s2`"),
    ("if (true) then {private _s3 = 1}; _s3 = 2;", "unprivated local assignment `_s3`"),
    ("[] spawn {_s1 = 2};", "unprivated local assignment `_s1`"),
    ('[] execVM "x.sqf";', "forbidden `execVM`"),
    ("0 = [] spawn {};", "forbidden `0 = `"),
    ('[objNull, "doMoev", [0, 0, 0]] call AIC_fnc_do;', "command `doMoev` is not in fn_cmdTable.sqf"),
    ('[objNull, "doMove"] call AIC_fnc_do;', "binary command `doMove` is missing its argument"),
    ('[objNull, "batch", [["doStop"], ["doFolow", objNull]]] call AIC_fnc_do;', "batch command `doFolow` is not in"),
    ('[objNull, "batch", [["batch", []]]] call AIC_fnc_do;', "nested `batch`"),
    ("[] call AIC_fnc_noSuchFunction;", "unknown function `AIC_fnc_noSuchFunction`"),
    ('[createHashMap, "agression"] call AIC_fnc_getSetting;', "unknown setting key `agression`"),
    ('[] remoteExec ["AIC_fnc_getSetting", 2];', "`AIC_fnc_getSetting` is not whitelisted"),
    ("private _s4 = objNull getAmmoOnPylon 1;", "nonexistent command `getAmmoOnPylon`"),
    ("[1] apply {_forEachIndex};", "`_forEachIndex` used"),
    ("if (true) then {private _s5 = 1; if (_s5 > 0) exitWith {}};", "terminal `exitWith`"),
    ('(createHashMap getOrDefault ["a", []]) pushBack 1;', "mutating detached default container"),
    ("private _s6 = daytime;", "non-canonical casing `daytime`"),
    ("private _s7 = [0, 1] select true;", "prefer `parseNumber`"),
    ("private _s8 = [0, 0, 0] findEmptyPosition [0, 80];", "findEmptyPosition"),
    ("[[0, 0, 0], 0, 50, 0, 0, 0.5, 0, [[[1, 1, 0], 50]]] call BIS_fnc_findSafePos;", "2-element [pos, radius]"),
    ("private _s9 = AIC_NO_SUCH_CONSTANT;", "AIC_NO_SUCH_CONSTANT"),
    ('AIC_ns set ["noSuchKeyOfNs", 1];', "AIC_ns key `noSuchKeyOfNs` is not documented"),
    ('{grpNull setVariable [_x, true]} forEach ["AIC_noCache", "AIC_keep"];', "copies group flags, but not"),
]
GOOD = [
    'private _g1 = "it is 0 = 1, _this select 0 and execVM"; // _g2 = daytime',
    "for \"_i\" from 0 to 1 do {_i = _i + 1};",
    "{private _g3 = _forEachIndex; _g3 = 1} forEach [1];",
    "private _g4 = 1; if (true) then {_g4 = 2} else {_g4 = 3};",
    '[objNull, "doStop"] call AIC_fnc_do;',
    '[createHashMap, "aggression"] call AIC_fnc_getSetting;',
    "private _g5 = [0, 0, 0] findEmptyPosition [0, 50];",
    '(createHashMap getOrDefault ["a", [], true]) pushBack 1;',
]
# faults in other files: (file, text, new text, what the linter says)
EDITS = [
    ("addons/main/CfgFunctions.hpp", "class getSetting {};", "class getSetting {}; class getSetting {}; class notOnDisk {};", "duplicate function 'core/getSetting'"),
    ("addons/main/CfgFunctions.hpp", None, None, "registers 'core/notOnDisk'"),
    ("addons/main/functions/core/fn_getSetting.sqf", "    Returns:", "    Gives:", "header missing `Returns` section"),
    ("addons/main/functions/core/fn_getCommander.sqf", "        0: SIDE - side", "        0: SIDE\n        1: SIDE - side", "the header describes 2"),
    ("addons/main/functions/core/fn_defaultSettings.sqf", None, "\nprivate _open = [1, 2;\n", "unclosed '['"),
    ("addons/main/functions/core/fn_defaultSettings.sqf", '["dropsApart", true]', '["dropsApart", false]', "the default of `dropsApart` is true there, but false"),
    ("addons/main/config.cpp", "class AIC_fnc_hcReport {", "class AIC_fnc_getCommander {}; class AIC_fnc_hcReport {", "`AIC_fnc_getCommander` is never called"),
    (".hemtt/project.toml", "minor = 0", "minor = 7", "Version mismatch"),
    ("addons/main/script_component.hpp", None, "\n#define AIC_SEED_UNUSED 1\n", "unused macro `AIC_SEED_UNUSED`"),
    ("README.md", None, "\n[nowhere](docs/NO_SUCH_FILE.md)\n", "link to `docs/NO_SUCH_FILE.md`"),
    ("tests/missions/aic_regression.VR/tests/t_seed_not_listed.sqf", None, "// nobody runs this\n", "t_seed_not_listed"),
    ("tests/missions/aic_regression.VR/tests/t_launcher_posts.sqf", "// open: F43", "// open: F41", "`// open: F41`, but docs/REVIEW_TRACKER.md has it as"),
    ("tests/missions/aic_regression.VR/tests/t_seed_not_listed.sqf", None, None, "t_seed_not_listed.sqf: no time in tests/minutes.tsv"),
]


def run(where: pathlib.Path) -> tuple[int, str]:
    out = subprocess.run([sys.executable, "-B", str(where / "tests" / "lint-sqf.py")], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return out.returncode, out.stdout.decode("utf-8", errors="replace")


def main() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        copy = pathlib.Path(tmp) / "repo"
        skip = shutil.ignore_patterns(".git", ".hemttout", "releases", "target", "dist", "__pycache__")
        shutil.copytree(REPO, copy, ignore=skip)

        host = (copy / HOST).read_text(encoding="utf-8").rstrip("\n") + "\n"
        first = host.count("\n") + 1
        lines = [code for code, _ in BAD] + GOOD
        # (a name that is not used otherwise, so that the lines do not get in each other's way)
        (copy / HOST).write_text(host + "\n".join(lines) + "\n", encoding="utf-8")
        for name, old, new, _ in EDITS:
            path = copy / name
            if new is None:
                continue
            text = path.read_text(encoding="utf-8") if path.exists() else ""
            if old is not None and old not in text:
                print(f"test-lint.py: {name} no longer holds {old!r}: change EDITS")
                return 1
            path.write_text(text.replace(old, new, 1) if old is not None else text + new, encoding="utf-8")

        code, output = run(copy)

    said: dict[int, list[str]] = {}
    for m in re.finditer(rf"^\s*{re.escape(HOST)}:(\d+):(.*)$", output, re.M):
        said.setdefault(int(m.group(1)), []).append(m.group(2).strip())
    faults = []
    for n, (line, expected) in enumerate(BAD, first):
        if not any(expected in text for text in said.get(n, [])):
            faults.append(f"not found: {line}\n    expected: {expected}\n    said: {said.get(n, 'nothing')}")
    for n, line in enumerate(GOOD, first + len(BAD)):
        if n in said:
            faults.append(f"false alarm: {line}\n    said: {said[n]}")
    for name, _, _, expected in EDITS:
        if expected not in output:
            faults.append(f"not found: the fault in {name}\n    expected: {expected}")
    if code == 0:
        faults.append("the linter returned 0")
    touched = {HOST} | {name for name, *_ in EDITS}
    others = [text for text in output.splitlines() if re.match(r"\s*[\w./-]+\.(?:sqf|hpp|cpp):\d+:", text) and not text.strip().startswith(tuple(touched))]
    if faults and others:
        faults.append("the linter also says this about files that are as they are in the repository (python tests/lint-sqf.py):\n    " + "\n    ".join(others[:5]))
    if faults:
        print(f"FAIL: {len(faults)} of {len(BAD) + len(GOOD) + len(EDITS)} cases")
        print("\n".join(faults))
        return 1
    print(f"OK: the linter finds {len(BAD) + len(EDITS)} faults of {len(BAD) + len(EDITS)}, no alarm at {len(GOOD)} good lines")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
