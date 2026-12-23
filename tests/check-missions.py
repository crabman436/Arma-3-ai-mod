#!/usr/bin/env python3
"""HEMTT check of the test missions and the example missions (examples/).

`hemtt check` in the repository reads addons/ only, and tests/lint-sqf.py does
not parse SQF: a test with a missing semicolon or a broken mission.sqm passes
both and shows up on the server only. This puts the mod and, as one more addon,
the missions into .hemttout/test-check and runs `hemtt check` there. HEMTT then
parses every .sqf, mission.sqm and description.ext of the missions; it names
them addons/tests/missions/<mission>/... and addons/tests/examples/<mission>/... .

It also fails on what HEMTT finds about variables (.hemtt/lints.toml) in the
mod and the missions: read but never set, a wrong type for a command; in the
mod also set but never read, one name used twice in a scope, not private. In
the missions these three are left out: much of the code there is handed to
a helper that runs it, and HEMTT does not see what such code reads.

    python tests/check-missions.py
"""

from __future__ import annotations

import pathlib
import re
import shutil
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
STAGE = REPO / ".hemttout" / "test-check"

CONFIG = """class CfgPatches
{
    class AIC_tests
    {
        name = "AI Commander tests";
        author = "AIC";
        units[] = {};
        weapons[] = {};
        requiredVersion = 2.18;
        requiredAddons[] = {"AIC_main"};
    };
};
"""

# lint -> does it count in the missions too?
VARIABLES = {"L-S12": True, "L-S13": True, "L-S14": False, "L-S15": False, "L-S16": False}
MISSIONS = "addons/tests/"
# false alarms: (lint, end of the path, variable or command), each with its reason
KNOWN = {
    # read and set in blocks that are handed to _fnc_piece, which runs them
    ("L-S14", "core/fn_commanderCycle.sqf", "_fnc_prof"),
    ("L-S14", "core/fn_commanderCycle.sqf", "_proflast"),
    ("L-S16", "core/fn_commanderCycle.sqf", "_proflast"),
    # the engine sets it in every spawned script, HEMTT does not know it
    ("L-S13", "orders/fn_postWatch.sqf", "_thisscript"),
    # its answer arrives from a headless client; HEMTT remembers only the nil it was set to
    ("L-S12", "tests/t_hc_steps.sqf", "[b:select]"),
}


def variable_faults(output: str) -> list[str]:
    """The findings about variables in HEMTT's output that count, one line each."""
    faults = []
    seen = 0
    plain = re.sub(r"\x1b\[[0-9;]*m", "", output)
    for m in re.finditer(r"^\w+\[(L-S\d+)\]: ([^\n]*)\n\s*┌─ (\S+?):(\d+):\d+", plain, re.M):
        lint, text, path, line = m.groups()
        if lint not in VARIABLES or (path.startswith(MISSIONS) and not VARIABLES[lint]):
            continue
        seen += 1
        name = re.search(r"`([^`]+)`", text)
        known = (name.group(1) if name else "").lower()
        if any(lint == k[0] and path.endswith(k[1]) and known == k[2] for k in KNOWN):
            continue
        faults.append(f"{path}:{line}: {text} ({lint})")
    if not seen:
        faults.append("no finding about variables, not even the known ones: does HEMTT write them differently now?")
    return sorted(set(faults))


def main() -> int:
    hemtt = shutil.which("hemtt")
    if hemtt is None:
        print("hemtt not found (https://hemtt.dev)", file=sys.stderr)
        return 2

    if STAGE.exists():
        shutil.rmtree(STAGE)
    (STAGE / ".hemtt").mkdir(parents=True)
    for name in ("project.toml", "lints.toml"):
        shutil.copy(REPO / ".hemtt" / name, STAGE / ".hemtt")
    shutil.copytree(REPO / "addons", STAGE / "addons")
    tests = STAGE / "addons" / "tests"
    shutil.copytree(REPO / "tests" / "missions", tests / "missions")
    shutil.copytree(REPO / "examples", tests / "examples")
    (tests / "$PBOPREFIX$").write_text("z\\aic\\addons\\tests\n", encoding="utf-8")
    (tests / "config.cpp").write_text(CONFIG, encoding="utf-8")

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    run = subprocess.run([hemtt, "check", *sys.argv[1:]], cwd=STAGE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    output = run.stdout.decode("utf-8", errors="replace")
    if run.returncode != 0:
        print(output)
        print("test and example missions: errors, see above")
        return run.returncode
    faults = variable_faults(output)
    for fault in faults:
        print(fault)
    print("test and example missions: " + (f"{len(faults)} fault(s) with variables, the first: {faults[0]}" if faults else "OK"))
    return 1 if faults else 0


if __name__ == "__main__":
    raise SystemExit(main())
