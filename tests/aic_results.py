"""What a test run says: reads the lines of tests/missions/common/harness.sqf and the script errors out of a log (RPT).

Used by everything that runs tests (tests/server.py, tests/loop.py, tests/prove.py), so that all of them
judge a run in the same way:

    result = aic_results.parse(text)          # the log, or the part of it that belongs to this run
    result.ok                                 # every check passed, no script error, the run came to its end
    print(result.report())

Lines in the log, after the time of day:

    AIC_TEST|START|<map>|<version>            AIC_TEST|RUN|tests\\t_army.sqf
    AIC_TEST|ARMY|PASS|<what>                 AIC_TEST|ARMY|FAIL|<what>        AIC_TEST|ARMY|SKIP|<why>
    AIC_TEST|WATCH|ALARM|<kind>|<s>|<what>    AIC_TEST|SUMMARY|<pass>|<fail>   AIC_TEST|DONE

A test that is not there, or a run that was cut short, is never "ok".
"""

from __future__ import annotations

import dataclasses
import json
import re

LINE = re.compile(r"^\s*(\d+):(\d\d):(\d\d)\s+AIC_TEST\|(.*)$")
STATUS = ("PASS", "FAIL", "SKIP")
# as in tests/run-arma-tests.sh. The engine writes the line about deleted downloadable content at every
# start of a dedicated server, with or without the mod
ERROR = re.compile(
    r"Error in expression|Error position|Error Undefined|Error Generic|Error Type|Error Missing|Error Zero divisor"
    r"|Error Invalid number|Error Foreign|Error Local variable|Error Reserved variable|Error Bad vehicle type"
    r"|Error Not enough elements|Warning Message:|Preprocessor failed"
)
NOT_OURS = "it is dependent on downloadable content that has been deleted"
# the game's own vehicles: a display in one of them asks for a variable the engine does not know. It comes once,
# when a server loads the model for the first time, and looks like a script error but for its last line
MODEL = re.compile(r"unable to compile MFD condition '(.*)'")


def of_a_model(block: list[str]) -> int:
    """How many lines of a script error's block are the game's own fault in a model (0: it is a real error)."""
    for i, line in enumerate(block):
        if (m := MODEL.search(line)) and f"Error in expression <{m[1]}>" in block[0]:
            return i + 1
    return 0


@dataclasses.dataclass
class Check:
    test: str  # file it belongs to, without folder and ending: t_army
    id: str  # what the test calls itself: ARMY
    status: str  # PASS, FAIL or SKIP
    text: str


@dataclasses.dataclass
class Result:
    checks: list[Check] = dataclasses.field(default_factory=list)
    seconds: dict[str, float] = dataclasses.field(default_factory=dict)  # of every test that ran, in game time of day
    alarms: list[str] = dataclasses.field(default_factory=list)  # "<kind>|<s>|<what>" (tests/missions/common/watch.sqf)
    errors: list[str] = dataclasses.field(default_factory=list)  # script errors, each with the lines after it
    done: bool = False  # the run came to its end
    stopped: str = ""  # why it was cut short, if somebody knows: "memory", "timeout", "server ended"
    missing: list[str] = dataclasses.field(default_factory=list)  # asked for, never ran
    silent: list[str] = dataclasses.field(default_factory=list)  # ran to their end without a row: nothing was checked

    def of(self, status: str) -> list[Check]:
        return [c for c in self.checks if c.status == status]

    @property
    def ok(self) -> bool:
        return self.done and not (self.stopped or self.of("FAIL") or self.alarms or self.errors or self.missing or self.silent)

    def failed_tests(self) -> list[str]:
        return list(dict.fromkeys(c.test for c in self.of("FAIL")))

    def add(self, other: Result) -> None:
        """Takes in another run (another mission of the same check)."""
        self.checks += other.checks
        self.seconds.update(other.seconds)
        self.alarms += other.alarms
        self.errors += other.errors
        self.missing += other.missing
        self.silent += other.silent
        self.done = self.done and other.done
        self.stopped = self.stopped or other.stopped

    def cut_short(self, asked: list[str]) -> list[str]:
        """Of the tests asked for: the one that was running when the run was cut short, and those after it."""
        if self.done:
            return []
        last = list(self.seconds)[-1:]
        return [t for t in asked if t in last or t not in self.seconds]

    def go_on(self, rest: Result, again: list[str]) -> None:
        """Takes in the run of what this one did not get to (again: cut_short)."""
        self.checks = [c for c in self.checks if c.test not in again]
        self.seconds = {t: s for t, s in self.seconds.items() if t not in again}
        self.silent = [t for t in self.silent if t not in again]
        self.done, self.stopped, self.missing = True, "", []
        self.add(rest)

    def report(self, width: int = 400) -> str:
        out = []
        for c in self.of("FAIL"):
            out.append(f"FAIL {c.test}: {c.text}"[:width])
        for a in self.alarms:
            out.append(f"ALARM {a}"[:width])
        for e in self.errors[:20]:
            out.append("SCRIPT ERROR " + e.replace("\n", "\n    "))
        if len(self.errors) > 20:
            out.append(f"... and {len(self.errors) - 20} more script errors")
        for c in self.of("SKIP"):
            out.append(f"skipped {c.test}: {c.text}"[:width])
        if self.missing:
            out.append("never ran: " + ", ".join(self.missing))
        if self.silent:
            out.append("without a result: " + ", ".join(self.silent))
        if self.stopped:
            out.append(f"cut short: {self.stopped}")
        elif not self.done:
            out.append("the run did not come to its end")
        out.append(
            f"{'OK' if self.ok else 'NOT OK'}: {len(self.seconds)} tests, {len(self.of('PASS'))} passed, {len(self.of('FAIL'))} failed, "
            f"{len(self.errors)} script errors, {sum(self.seconds.values()):.0f} s"
        )
        return "\n".join(out)

    def to_json(self) -> str:
        return json.dumps({"ok": self.ok, **dataclasses.asdict(self)}, indent=1)


def stem(path: str) -> str:
    return re.split(r"[\\/]", path.strip())[-1].removesuffix(".sqf")


def parse(text: str, asked: list[str] | None = None) -> Result:
    """Reads a log. asked: the tests that should have run (their names); those that did not stand in .missing."""
    out = Result()
    lines = re.sub(r"\r+\n", "\n", text).split("\n")
    test, since, now = "", 0, 0

    def close() -> None:
        if test:
            out.seconds[test] = out.seconds.get(test, 0) + (now - since) % 86400

    skip_until = 0
    for i, line in enumerate(lines):
        m = LINE.match(line)
        if not m:
            if i >= skip_until and ERROR.search(line) and NOT_OURS not in line:
                # (the engine writes one error in several lines, each of which looks like one)
                block = [line.strip()]
                for more in lines[i + 1 : i + 7]:
                    if LINE.match(more) or not more.strip():
                        break
                    block.append(more.strip())
                if model := of_a_model(block):
                    skip_until = i + model
                    continue
                skip_until = i + len(block)
                out.errors.append("\n".join(block))
            continue
        now = int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3])
        part = m[4].split("|")
        if part[0] == "START":
            out.done = False  # (another mission in the same log: it has to come to its end as well)
        elif part[0] == "RUN":
            close()
            test, since = stem(part[1]), now
            out.seconds.setdefault(test, 0)
        elif part[0] == "SUMMARY":
            close()
            test = ""
        elif part[0] == "DONE":
            close()
            test = ""
            out.done = True
        elif part[0] == "WATCH" and len(part) > 2 and part[1] == "ALARM":
            out.alarms.append("|".join(part[2:]))
        elif len(part) > 2 and part[1] in STATUS:
            out.checks.append(Check(test, part[0], part[1], "|".join(part[2:])))
    if not out.done:
        close()
    if asked:
        out.missing = [t for t in map(stem, asked) if t not in out.seconds]
    said = {c.test for c in out.checks}
    ended = list(out.seconds) if out.done else list(out.seconds)[:-1]
    out.silent = [t for t in ended if t not in said]
    return out


def main() -> int:
    """python tests/aic_results.py <file.rpt ...>: the report of finished runs."""
    import pathlib
    import sys

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    bad = 0
    for name in sys.argv[1:]:
        result = parse(pathlib.Path(name).read_bytes().decode("utf-8", "replace"))
        print(f"== {name}\n{result.report()}")
        bad |= not result.ok
    return int(bad)


if __name__ == "__main__":
    raise SystemExit(main())
