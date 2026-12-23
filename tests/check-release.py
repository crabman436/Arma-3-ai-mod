#!/usr/bin/env python3
"""Is the zip of `hemtt release` a mod that somebody can put into Arma 3?

    hemtt release
    python tests/check-release.py [releases/aic-latest.zip]

One folder @aic with exactly the files that belong there, each function in the
PBO as source and compiled, the signature matches the key, the versions agree,
and no private key anywhere.
"""

from __future__ import annotations

import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

REPO = pathlib.Path(__file__).resolve().parent.parent
EXTENSION = ("aic_jev_x64.dll", "aic_jev_x64.so", "THIRD_PARTY_NOTICES.txt")
MAY_BE_THERE = {"@aic/LICENSE", "@aic/meta.cpp", "@aic/logo_ca.paa", "@aic/logo_co.paa"}  # HEMTT takes them along when they exist


def version() -> str:
    text = (REPO / ".hemtt" / "project.toml").read_text(encoding="utf-8")
    return ".".join(re.search(rf"(?m)^{part}\s*=\s*(\d+)", text).group(1) for part in ("major", "minor", "patch"))


def check(archive: pathlib.Path) -> list[str]:
    faults: list[str] = []
    name = f"aic_{version()}"
    pbo = "@aic/addons/aic_main.pbo"
    sign, key = f"{pbo}.{name}.bisign", f"@aic/keys/{name}.bikey"
    wanted = {pbo, sign, key, "@aic/mod.cpp", "@aic/README.md"} | {f"@aic/{f}" for f in EXTENSION}

    with zipfile.ZipFile(archive) as z, tempfile.TemporaryDirectory() as tmp:
        files = {i.filename for i in z.infolist() if not i.is_dir()}
        faults += [f"missing in the zip: {f}" for f in sorted(wanted - files)]
        faults += [f"does not belong into the zip: {f}" for f in sorted(files - wanted - MAY_BE_THERE)]
        if faults:
            return faults
        for f in EXTENSION:
            if z.read(f"@aic/{f}") != (REPO / "extension" / "aic_jev" / "dist" / f).read_bytes():
                faults.append(f"@aic/{f} is not the one in extension/aic_jev/dist")
        packed = z.read(pbo)
        for path in sorted((REPO / "addons" / "main" / "functions").rglob("fn_*.sqf")):
            inside = path.relative_to(REPO / "addons" / "main").as_posix().replace("/", "\\")
            for entry in (inside, inside + "c"):
                if entry.encode() + b"\0" not in packed:
                    faults.append(f"missing in the PBO: {entry}")
        z.extractall(tmp)
        hemtt = shutil.which("hemtt")
        if hemtt is None:
            return faults + ["hemtt not found: the signature was not checked"]
        run = subprocess.run(
            [hemtt, "utils", "verify", str(pathlib.Path(tmp) / pbo), str(pathlib.Path(tmp) / key)],
            cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        if run.returncode != 0 or b"Verified" not in run.stdout:
            faults.append("the signature does not fit the key:\n" + run.stdout.decode("utf-8", errors="replace"))
    return faults


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    archive = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else REPO / "releases" / "aic-latest.zip"
    if not archive.is_file():
        print(f"{archive} not found: run `hemtt release` first")
        return 2
    faults = check(archive)
    faults += [f"a private key lies in the project: {p}" for p in REPO.glob("*.*privatekey")]
    print("\n".join(faults) if faults else f"OK: {archive.name} is a complete, signed mod folder, version {version()}")
    return 1 if faults else 0


if __name__ == "__main__":
    raise SystemExit(main())
