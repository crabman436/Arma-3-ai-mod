#!/usr/bin/env python3
"""HEMTT check of the test missions.

`hemtt check` in the repository reads addons/ only, and tests/lint-sqf.py does
not parse SQF: a test with a missing semicolon or a broken mission.sqm passes
both and shows up on the server only. This puts the mod and, as one more addon,
the missions into .hemttout/test-check and runs `hemtt check` there. HEMTT then
parses every .sqf, mission.sqm and description.ext of the missions; it names
them addons/tests/missions/<mission>/... .

    python tests/check-missions.py
"""

from __future__ import annotations

import pathlib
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


def main() -> int:
    hemtt = shutil.which("hemtt")
    if hemtt is None:
        print("hemtt not found (https://hemtt.dev)", file=sys.stderr)
        return 2

    if STAGE.exists():
        shutil.rmtree(STAGE)
    (STAGE / ".hemtt").mkdir(parents=True)
    shutil.copy(REPO / ".hemtt" / "project.toml", STAGE / ".hemtt")
    shutil.copytree(REPO / "addons", STAGE / "addons")
    tests = STAGE / "addons" / "tests"
    shutil.copytree(REPO / "tests" / "missions", tests / "missions")
    (tests / "$PBOPREFIX$").write_text("z\\aic\\addons\\tests\n", encoding="utf-8")
    (tests / "config.cpp").write_text(CONFIG, encoding="utf-8")

    code = subprocess.run([hemtt, "check"], cwd=STAGE).returncode
    print("test missions: " + ("OK" if code == 0 else "errors, see above"))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
