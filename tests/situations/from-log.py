#!/usr/bin/env python3
"""Turns what AIC_T_sitRecord wrote into the log into situation files.

    python tests/situations/from-log.py <rpt file> [<name> ...] [--out <folder>]

Each recorded name (tests/missions/common/situation.sqf) becomes <folder>/<name>.sqf; without names all of
them. The default folder is the one this file is in. A record that was cut short is refused.
"""

from __future__ import annotations

import argparse
import pathlib
import re
import sys

LINE = re.compile(r"AIC_SIT\|([A-Za-z0-9_-]+)\|([LCE])\|(.*?)\r?$")


def read(text: str) -> dict[str, str]:
    """The files of a log, by name. The last record of a name counts."""
    open_: dict[str, list[str]] = {}
    counts: dict[str, int] = {}
    done: dict[str, str] = {}
    for line in text.split("\n"):
        found = LINE.search(line)
        if not found:
            continue
        name, kind, rest = found.groups()
        if kind == "E":
            rows = open_.pop(name, [])
            if counts.pop(name, -1) != int(rest):
                raise ValueError(f"{name}: {rest} lines written, not all of them are in the log")
            done[name] = "\n".join(rows) + "\n"
            continue
        # a comment line starts a record
        if kind == "L" and rest.startswith("// recorded"):
            open_[name] = []
            counts[name] = 0
        if name not in open_:
            raise ValueError(f"{name}: the log starts in the middle of a record")
        counts[name] += 1
        if kind == "L":
            open_[name].append(rest)
        else:
            open_[name][-1] += rest
    if open_:
        raise ValueError(f"not finished (the run was cut short?): {', '.join(sorted(open_))}")
    return done


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("log", type=pathlib.Path)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path(__file__).resolve().parent)
    args = parser.parse_args()
    try:
        files = read(args.log.read_text(encoding="utf-8", errors="replace"))
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    missing = [name for name in args.names if name not in files]
    if missing or not files:
        print(f"not in the log: {', '.join(missing) or 'any situation'}", file=sys.stderr)
        return 1
    for name, content in files.items():
        if args.names and name not in args.names:
            continue
        path = args.out / f"{name}.sqf"
        path.write_text(content, encoding="utf-8", newline="\n")
        print(f"{path}: {len(content.encode('utf-8'))} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
