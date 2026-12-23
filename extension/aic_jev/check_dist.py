#!/usr/bin/env python3
"""Do the binaries in dist/ belong to the sources?

dist/built-from.txt holds a hash of the sources and of each binary. The check
fails when one of them no longer matches: the sources were changed and dist/
still holds the old binaries, or the binaries were replaced without a record.

    python check_dist.py            check (CI does this, nothing is built)
    python check_dist.py --record   after new binaries were put into dist/
"""

from __future__ import annotations

import hashlib
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
RECORD = HERE / "dist" / "built-from.txt"
BINARIES = ("aic_jev_x64.dll", "aic_jev_x64.so")


def current() -> dict[str, str]:
    files = [HERE / "Cargo.toml", HERE / "Cargo.lock", HERE / ".cargo" / "config.toml"]
    files += sorted((HERE / "src").rglob("*.rs"), key=lambda p: p.relative_to(HERE).as_posix())
    sources = hashlib.sha256()
    for path in files:
        # git may check the text files out with CRLF
        text = path.read_bytes().replace(b"\r\n", b"\n")
        sources.update(f"{path.relative_to(HERE).as_posix()} {len(text)}\n".encode() + text)
    hashes = {"sources": sources.hexdigest()}
    for name in BINARIES:
        hashes[name] = hashlib.sha256((HERE / "dist" / name).read_bytes()).hexdigest()
    return hashes


def recorded() -> dict[str, str]:
    if not RECORD.is_file():
        return {}
    lines = [line.split() for line in RECORD.read_text(encoding="utf-8").splitlines()]
    return {line[1]: line[0] for line in lines if len(line) == 2}


def main() -> int:
    now, old = current(), recorded()
    changed = [name for name in now if now[name] != old.get(name)]
    if sys.argv[1:] == ["--record"]:
        same = [name for name in BINARIES if name not in changed]
        if "sources" in changed and same:
            print(f"note: the sources changed, but not {' and '.join(same)}. Right only if the change does not affect the build.")
        RECORD.write_text("".join(f"{h}  {name}\n" for name, h in now.items()), encoding="utf-8")
        print(f"recorded in {RECORD.relative_to(HERE).as_posix()}")
        return 0
    if changed:
        print(f"FAIL: dist/built-from.txt does not match: {', '.join(changed)}", file=sys.stderr)
        print(
            "Put the artifacts of the build-extension run for these sources into dist/, then run\n"
            "`python extension/aic_jev/check_dist.py --record` and commit both.",
            file=sys.stderr,
        )
        return 1
    print("OK: the binaries in dist/ belong to the sources")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
