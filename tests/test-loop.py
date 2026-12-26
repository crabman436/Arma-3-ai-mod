#!/usr/bin/env python3
"""Tests of tests/loop.py, tests/prove.py, tests/choose-tests.py and tests/aic_results.py, without the game.

The server is a stand-in that answers with a made-up log, the checks are
stand-ins too. The one thing that must never happen is an OK for something
that did not run or did not pass.

    python tests/test-loop.py
"""

from __future__ import annotations

import contextlib
import importlib
import io
import json
import pathlib
import shutil
import sys
import tempfile
import types
import unittest
from unittest import mock

TESTS = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS))
import aic_results  # noqa: E402
import loop  # noqa: E402
import prove  # noqa: E402

choose = loop.choose


def log(*tests: str, fail: str = "", done: bool = True, extra: str = "") -> str:
    lines = ["10:00:00 AIC_TEST|START|VR|2.22"]
    for i, name in enumerate(tests):
        lines += [f"10:00:{i * 5:02} AIC_TEST|RUN|tests\\{name}.sqf", f"10:00:{i * 5 + 4:02} AIC_TEST|X|{'FAIL' if name == fail else 'PASS'}|a row of {name}"]
    if extra:
        lines.append(extra)
    if done:
        lines.append("10:00:59 AIC_TEST|DONE")
    return "\n".join(lines)


class ServerError(Exception):
    pass


class NoGame(ServerError):
    pass


class NoMemory(ServerError):
    pass


def stand_in(answer) -> types.ModuleType:
    """A tests/server.py whose run_tests is answer(mission, tests)."""
    server = types.ModuleType("server")
    server.ServerError, server.NoGame, server.NoMemory = ServerError, NoGame, NoMemory
    server.calls = []

    def run_tests(mission, tests, *, fresh=False, timeout=None, soak=None):
        server.calls.append((mission, list(tests), fresh, soak))
        return answer(mission, list(tests))

    server.run_tests = run_tests
    return server


def raising(error):
    def answer(mission, tests):
        raise error("no")

    return answer


def made(name: str, mission: str = "m.VR", minutes: float | None = 0.1, needs: str = "", part: bool = False, calls: set = frozenset(), known: str = ""):
    return types.SimpleNamespace(
        name=name, mission=mission, minutes=minutes, needs=needs, needs_part=part, calls=calls, open=known, cost=lambda: 3.0 if minutes is None else minutes
    )


class Results(unittest.TestCase):
    def test_a_whole_run_is_ok(self):
        self.assertTrue(aic_results.parse(log("t_a", "t_b"), ["t_a", "t_b"]).ok)

    def test_a_cut_log_is_not_ok(self):
        self.assertFalse(aic_results.parse(log("t_a", done=False), ["t_a"]).ok)

    def test_a_log_cut_in_its_second_mission_is_not_ok(self):
        self.assertTrue(aic_results.parse(log("t_a") + "\n" + log("t_b")).ok)
        self.assertFalse(aic_results.parse(log("t_a") + "\n" + log("t_b", done=False)).ok)

    def test_a_display_in_one_of_the_games_vehicles_is_no_script_error(self):
        lines = ["Error in expression <(ammo1+ammo2)>", "  Error position: <ammo1+ammo2)>", "  Error Undefined variable in expression: ammo1"]
        model, ours = "unable to compile MFD condition '(ammo1+ammo2)'", "Error in expression <_a + _b>"

        def errors(*said):
            return aic_results.parse(log("t_a", extra="\n".join(f"10:00:30 {l}" for l in said))).errors

        self.assertEqual(errors(*lines, model), [])
        self.assertEqual(len(errors(*lines)), 1)
        self.assertEqual(len(errors(*lines, model, ours)), 1)  # (one right after it still counts)
        self.assertEqual(len(errors(ours, *lines[1:], model)), 1)

    def test_a_missing_test_is_not_ok(self):
        result = aic_results.parse(log("t_a"), ["t_a", "t_b"])
        self.assertEqual(result.missing, ["t_b"])
        self.assertFalse(result.ok)

    def test_a_test_that_says_nothing_is_not_ok(self):
        silent = log("t_a", "t_b", "t_c").replace("10:00:09 AIC_TEST|X|PASS|a row of t_b\n", "")
        r = aic_results.parse(silent, ["t_a", "t_b", "t_c"])
        self.assertFalse(r.ok)
        self.assertEqual((r.silent, r.missing), (["t_b"], []))
        self.assertIn("t_b", r.report())
        # (one that says why it checks nothing has said something; the one a cut run stopped in is cut short, not silent)
        self.assertTrue(aic_results.parse(log("t_a").replace("|PASS|", "|SKIP|"), ["t_a"]).ok)
        cut = aic_results.parse("10:00:00 AIC_TEST|RUN|tests\\t_a.sqf", ["t_a"])
        self.assertEqual((cut.silent, cut.ok), ([], False))

    def test_fail_alarm_and_script_error_are_not_ok(self):
        self.assertFalse(aic_results.parse(log("t_a", fail="t_a")).ok)
        self.assertFalse(aic_results.parse(log("t_a", extra="10:00:30 AIC_TEST|WATCH|ALARM|stuck|30|a squad")).ok)
        self.assertFalse(aic_results.parse(log("t_a", extra="10:00:30 Error Undefined variable in expression: _x")).ok)


class Loop(unittest.TestCase):
    def run_loop(self, answer, steps=None, checks=(), only_refused=(), game=True, memory_again=False):
        todo = loop.Plan(steps=steps if steps is not None else [loop.Step("m.VR", [made("t_a"), made("t_b")])], refused=list(only_refused))
        runs = dict(checks)
        with (
            mock.patch.dict(sys.modules, {"server": stand_in(answer)}),
            mock.patch.object(loop, "checks_to_run", lambda: [(n, []) for n in runs]),
            mock.patch.object(loop, "run_check", lambda n, _: loop.CheckRun(n, runs[n], 0, ["a line"])),
            mock.patch.object(loop, "stop_server"),
            mock.patch.object(loop, "wait_for_memory", return_value=memory_again),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            outcome = loop.execute("quick", todo, game)
        return outcome

    @staticmethod
    def server_says(**kind):
        return lambda mission, tests: aic_results.parse(log(*tests, **kind), tests)

    def test_exit_0_only_when_all_ran_and_passed(self):
        outcome = self.run_loop(self.server_says(), checks=[("lint", "PASS")])
        self.assertEqual(outcome.code(), 0)
        self.assertIn("== OK", outcome.summary())

    def test_a_failed_row_is_1_and_named(self):
        outcome = self.run_loop(self.server_says(fail="t_b"))
        self.assertEqual(outcome.code(), 1)
        self.assertIn("t_b: FAIL a row of t_b", outcome.summary())
        self.assertIn("NOT OK", outcome.summary())

    def test_first_fail_stops_after_the_mission_with_the_failure(self):
        steps = [loop.Step(m, [made(t, m)]) for m, t in (("m.VR", "t_a"), ("n.VR", "t_b"), ("o.VR", "t_c"))]
        todo = loop.Plan(steps=steps)
        with mock.patch.dict(sys.modules, {"server": stand_in(self.server_says(fail="t_b"))}), mock.patch.object(loop, "checks_to_run", lambda: []), \
                contextlib.redirect_stdout(io.StringIO()):
            outcome = loop.execute("merge", todo, True, first_fail=True)
        self.assertEqual([s.mission for s, _ in outcome.results], ["m.VR", "n.VR"])
        self.assertEqual([n for n, _ in outcome.not_run], ["t_c"])
        self.assertEqual(outcome.code(), 1)

    def test_a_failed_check_is_1(self):
        self.assertEqual(self.run_loop(self.server_says(), checks=[("lint", "FAIL")]).code(), 1)

    def test_a_check_that_cannot_run_is_2(self):
        self.assertEqual(self.run_loop(self.server_says(), checks=[("hemtt check", "CANNOT")]).code(), 2)

    def test_a_test_the_server_does_not_report_is_1(self):
        # (the server's own result does not even say "missing")
        outcome = self.run_loop(lambda mission, tests: aic_results.parse(log(tests[0])))
        self.assertEqual(outcome.code(), 1)
        self.assertIn("never ran: t_b", outcome.summary())

    def test_a_cut_run_is_1_but_2_when_memory_stopped_it(self):
        self.assertEqual(self.run_loop(self.server_says(done=False)).code(), 1)

        def out_of_memory(mission, tests):
            result = aic_results.parse(log(tests[0], done=False), tests)
            result.stopped = "memory"
            return result

        outcome = self.run_loop(out_of_memory)
        self.assertEqual(outcome.code(), 2)
        self.assertIn("t_b", [n for n, _ in outcome.not_run])
        self.assertIn("not enough memory: ", outcome.summary())

    def test_a_test_that_says_nothing_is_1_and_named(self):
        silent = lambda mission, tests: aic_results.parse(log(*tests).replace("AIC_TEST|X|PASS|a row of t_b", "something else"), tests)
        outcome = self.run_loop(silent)
        self.assertEqual(outcome.code(), 1)
        self.assertIn("without a result: t_b", outcome.summary())

    def test_what_memory_cut_short_runs_again(self):
        asked = []

        def once_short(mission, tests):
            asked.append(list(tests))
            if len(asked) == 1:
                raise NoMemory("too little")
            # (the second try ends in the middle of t_b)
            result = aic_results.parse(log(*tests[:2], done=len(asked) > 2, fail="t_b" if len(asked) == 2 else ""), tests)
            result.stopped = "memory" if len(asked) == 2 else ""
            return result

        steps = [loop.Step("m.VR", [made("t_a"), made("t_b"), made("t_c")])]
        outcome = self.run_loop(once_short, steps=steps, memory_again=True)
        self.assertEqual(asked, [["t_a", "t_b", "t_c"], ["t_a", "t_b", "t_c"], ["t_b", "t_c"]])
        self.assertEqual(outcome.code(), 0, outcome.summary())
        self.assertEqual(sorted(outcome.results[0][1].seconds), ["t_a", "t_b", "t_c"])
        self.assertEqual(sorted(c.test for c in outcome.results[0][1].checks), ["t_a", "t_b", "t_c"])

    def test_no_game_and_no_memory_are_2_and_say_what_did_not_run(self):
        for error in (NoGame, NoMemory):
            outcome = self.run_loop(raising(error), steps=[loop.Step("m.VR", [made("t_a")]), loop.Step("n.Altis", [made("t_c", "n.Altis")])])
            self.assertEqual(outcome.code(), 2)
            self.assertEqual([n for n, _ in outcome.not_run], ["t_a", "t_c"])
            self.assertIn(error.__name__, outcome.summary())

    def test_no_game_on_request_is_0(self):
        outcome = self.run_loop(self.server_says(), game=False)
        self.assertEqual(outcome.code(), 0)
        self.assertIn("the game part did not run", outcome.summary())

    def test_asked_for_and_not_run_is_2(self):
        self.assertEqual(self.run_loop(self.server_says(), only_refused=["t_x: no test of this name"]).code(), 2)

    def test_json(self):
        doc = json.loads(self.run_loop(self.server_says(fail="t_a"), checks=[("lint", "PASS")]).to_json())
        self.assertEqual((doc["exit"], doc["ok"], doc["results"][0]["tests"]), (1, False, ["t_a", "t_b"]))
        self.assertEqual(prove.faults(doc), {("t_a", "FAIL"): {"t_a"}})

    def test_measure_keeps_what_skipped_tests_took(self):
        outcome = self.run_loop(self.server_says())
        outcome.results[0][1].checks[1].status = "SKIP"
        with mock.patch.object(choose, "save_minutes") as save:
            loop.measure(outcome)
        self.assertEqual(list(save.call_args[0][0]), ["t_a"])

    def test_fault_lines(self):
        self.assertEqual(loop.fault_lines("fine\nFAIL: 1 error\n  x.sqf:3: bad")[0], "FAIL: 1 error")
        self.assertIn("┌─ a.sqf:1", " ".join(loop.fault_lines("error[PE1]: bad\n   ┌─ a.sqf:1:2\nmore")))


class Planning(unittest.TestCase):
    def setUp(self):
        self.tests = [
            made("t_changed", minutes=0.1),
            made("t_near", minutes=0.2),
            made("t_long", minutes=2.0),
            made("t_small", "c.Altis", minutes=0.1),
            made("t_far", minutes=0.1),
            made("t_hc", needs="HC=1"),
            made("t_part", needs="HC=1", part=True),
            made("t_sit_one", loop.SIT_MISSION, minutes=None),
            made("t_play", "aic_play.Stratis", minutes=None),
            made("t_battle", "aic_battle.Altis", minutes=31.0),
        ]
        by = {t.name: t for t in self.tests}
        scores = {"t_changed": 100.0, "t_near": 3.0, "t_long": 2.5, "t_hc": 2.0, "t_small": 1.0, "t_part": 0.9}
        self.ranked = [(s, by[n], []) for n, s in sorted(scores.items(), key=lambda x: -x[1])]

    def names(self, level, planning=False, only=None):
        todo = loop.plan(level, self.tests, self.ranked, planning, True, only)
        return todo, [n for s in todo.steps for n in s.names]

    def test_quick_takes_changed_tests_and_what_fits(self):
        todo, names = self.names("quick")
        self.assertIn("t_changed", names)
        self.assertIn("t_near", names)
        self.assertNotIn("t_long", names)
        self.assertNotIn("t_hc", names)
        self.assertNotIn("t_sit_one", names)
        self.assertIn(("t_hc", "needs HC=1: not run here"), todo.not_run)
        self.assertIn("t_long", [n for n, _ in todo.not_run])

    def test_a_test_with_an_open_finding(self):
        next(t for t in self.tests if t.name == "t_changed").open = "F44"
        for level in ("quick", "merge"):
            todo, names = self.names(level)
            self.assertNotIn("t_changed", names)
            self.assertIn("F44", dict(todo.not_run)["t_changed"])
        self.assertIn("t_changed", self.names("full")[1])
        self.assertIn("t_changed", self.names("quick", only=["t_changed"])[1])

    def test_quick_budget(self):
        many = [made(f"t_{i}", minutes=0.1) for i in range(20)]
        got = loop.pick_quick(many, [(1.0, t, []) for t in many], False, True)
        self.assertLessEqual(sum(map(loop.seconds_of, got)), loop.QUICK_GAME_S)
        self.assertEqual(len(got), 7)

    def test_situations_when_the_planning_changed(self):
        self.assertIn("t_sit_one", self.names("quick", planning=True)[1])

    def test_a_change_no_test_is_about_still_runs_a_commander(self):
        general = made("t_general", calls={"AIC_fnc_createCommander", "AIC_fnc_commanderCycle"})
        self.assertEqual(loop.pick_quick(self.tests + [general], [], False, True), [general])
        self.assertEqual(loop.pick_quick(self.tests + [general], [], False, False), [])

    def test_grouped_by_mission(self):
        todo, _ = self.names("quick", planning=True)
        missions = [s.mission for s in todo.steps]
        self.assertEqual(len(missions), len(set(missions)))
        self.assertTrue(all(t.mission == s.mission for s in todo.steps for t in s.tests))
        self.assertEqual(missions[0], "m.VR")

    def test_merge_begins_with_the_change(self):
        todo, names = self.names("merge")
        self.assertEqual(len(names), len(set(names)))
        self.assertLess(names.index("t_near"), names.index("t_far"))

    def test_merge(self):
        todo, names = self.names("merge")
        for name in ("t_near", "t_far", "t_long", "t_small", "t_part", "t_changed"):
            self.assertIn(name, names)
        self.assertNotIn("t_battle", names)
        self.assertEqual((todo.steps[-1].names, todo.steps[-1].soak), (["t_play"], loop.BATTLE_SOAK))
        self.assertEqual(sum(n == "t_play" for n in names), 1)

    def test_full(self):
        todo, names = self.names("full")
        self.assertEqual(sorted(set(names)), sorted(t.name for t in self.tests))
        runner = [s for s in todo.steps if s.how == "runner"]
        self.assertEqual([(s.needs, s.names) for s in runner], [("HC=1", ["t_hc", "t_part"])])

    def test_a_whole_battle_is_for_full_also_when_its_file_changed(self):
        battles = [t for t in self.tests if t.name in ("t_battle", "t_play")]
        self.ranked = [(100.0, t, []) for t in battles] + self.ranked
        todo, names = self.names("quick")
        self.assertFalse({"t_battle", "t_play"} & set(names))
        self.assertLessEqual({"t_battle", "t_play"}, {n for n, _ in todo.not_run})
        todo, names = self.names("merge")
        self.assertNotIn("t_battle", names)
        self.assertEqual((names.count("t_play"), todo.steps[-1].soak), (1, loop.BATTLE_SOAK))
        self.assertIn("t_battle", {n for n, _ in todo.not_run})
        todo, names = self.names("quick", only=["t_battle"])
        self.assertEqual((names, todo.steps[0].soak), (["t_battle"], loop.LONG_SOAKS["t_battle"]))

    def test_only(self):
        todo, names = self.names("quick", only=["t_long", "t_nothing"])
        self.assertEqual(names, ["t_long"])
        self.assertEqual(todo.refused, ["t_nothing: no test of this name"])
        todo, names = self.names("quick", only=["t_hc"])
        self.assertEqual(names, [])
        self.assertTrue(todo.refused)


class Choosing(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tests = choose.load_tests()
        cls.mod = choose.Mod()

    def test_a_changed_test_is_taken(self):
        t = self.tests[0]
        ranked, _, _ = choose.choose([f"tests/missions/{t.mission}/tests/{t.name}.sqf"], None, self.tests, self.mod)
        self.assertEqual((ranked[0][1].name, ranked[0][0] >= 100), (t.name, True))

    def test_a_changed_function_finds_its_tests_and_is_planning(self):
        ranked, _, functions = choose.choose(["addons/main/functions/strategy/fn_allocateForces.sqf"], None, self.tests, self.mod)
        self.assertTrue(ranked)
        self.assertTrue(choose.planning(functions, self.mod))
        _, _, functions = choose.choose(["addons/main/functions/ui/fn_report.sqf"], None, self.tests, self.mod)
        self.assertFalse(choose.planning(functions, self.mod))

    def test_what_the_replayed_cycle_calls_is_planning(self):
        # (the garrison rule lies in another folder: F35 once slipped through the quick level)
        self.assertTrue(choose.planning(["AIC_fnc_garrisonStatus"], self.mod))
        self.assertLess(len(choose.replayed(self.mod)), len(self.mod.path) * 0.6)

    def test_the_situations_take_no_room_from_other_tests(self):
        near = [made(f"t_{i}", minutes=0.15) for i in range(3)]
        sits = [made(f"t_sit_{i}", loop.SIT_MISSION, minutes=0.3) for i in range(5)]
        got = loop.pick_quick(near + sits, [(2.0, t, []) for t in near], True, True)
        self.assertEqual({t.name for t in got}, {t.name for t in near + sits})

    def test_a_changed_mission_file_counts_for_its_tests(self):
        mission = self.tests[0].mission
        ranked, _, _ = choose.choose([f"tests/missions/{mission}/mission.sqm"], None, self.tests, self.mod)
        self.assertEqual({t.mission for _, t, _ in ranked}, {mission})

    def test_needs_line(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = pathlib.Path(tmp) / "m.VR" / "tests" / "t_x.sqf"
            path.parent.mkdir(parents=True)
            for text, expected in (("// about x\n// needs: HC=1\n", ("HC=1", False)), ("// x\n\n// needs: MODS=@ace (part)\n", ("MODS=@ace", True)), ("// x\n", ("", False))):
                path.write_text(text, encoding="utf-8")
                t = choose.Test(path, True)
                self.assertEqual((t.needs, t.needs_part), expected)
            path.write_text("// about x\n// open: F44\n", encoding="utf-8")
            self.assertEqual(choose.Test(path, True).open, "F44")


class Proving(unittest.TestCase):
    def test_every_patch_has_its_head(self):
        patches = sorted(prove.PATCHES.glob("*.patch"))
        self.assertGreaterEqual(len(patches), 10)
        for patch in patches:
            head = prove.patch_head(patch)
            self.assertEqual([h for h in prove.HEADS if not head.get(h)], [], patch.name)
            self.assertIn(head["Invented"], ("yes", "no"), patch.name)
            self.assertEqual(head["Files"].split(", "), prove.patch_files(patch), patch.name)
        ids = {prove.patch_head(p)["ID"] for p in patches}
        self.assertLessEqual({"F35", "F36", "F37"}, ids)

    @unittest.skipUnless(shutil.which("git"), "no git")
    def test_copy_apply_and_reset(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, copy = pathlib.Path(tmp) / "source", pathlib.Path(tmp) / "copy"
            source.mkdir()
            prove.git(source, "init", "-q")
            (source / "a.sqf").write_bytes(b"one\ntwo\n")
            patch = pathlib.Path(tmp) / "x.patch"
            patch.write_bytes(b"ID: X\n\ndiff --git a/a.sqf b/a.sqf\r\n--- a/a.sqf\r\n+++ b/a.sqf\r\n@@ -1,2 +1,2 @@\r\n one\r\n-two\r\n+three\r\n")
            prove.make_copy(source, copy)
            self.assertEqual(prove.apply(copy, patch), "")
            self.assertEqual((copy / "a.sqf").read_bytes().split(), [b"one", b"three"])
            self.assertTrue(prove.apply(copy, patch))  # (a second time it does not fit)
            prove.reset(copy)
            self.assertEqual((copy / "a.sqf").read_bytes().split(), [b"one", b"two"])
            prove.remove(copy)
            self.assertFalse(copy.exists())

    def test_a_copy_made_in_a_git_hook_leaves_the_repository_alone(self):
        # (git tells its hooks where the repository is, and every git they call would work on that one)
        with tempfile.TemporaryDirectory() as tmp:
            source, copy = pathlib.Path(tmp) / "source", pathlib.Path(tmp) / "copy"
            source.mkdir()
            prove.git(source, "init", "-q")
            (source / "a.sqf").write_bytes(b"one\n")
            with mock.patch.dict(prove.os.environ, {"GIT_DIR": (source / ".git").as_posix(), "GIT_WORK_TREE": source.as_posix()}):
                prove.make_copy(source, copy)
            self.assertTrue((copy / ".git").is_dir())
            self.assertNotEqual(prove.git(source, "rev-parse", "--verify", "-q", "HEAD", check=False).returncode, 0)
            prove.remove(copy)
            prove.remove(source)

    def catch(self, *answers):
        """prove.catch with loop.py answering these (exit code, failed checks, failed tests) one after another."""
        left = list(answers)
        self.options = []

        def fake(copy, level, *options):
            self.options.append(options)
            code, checks, tests, *could_not = left.pop(0)
            rows = [{"test": t, "status": "FAIL"} for t in tests]
            result = {"checks": rows, "missing": [], "alarms": [], "errors": [], "stopped": "", "done": True}
            return code, {"seconds": 5, "checks": [{"name": c, "status": "FAIL"} for c in checks], "results": [{"tests": tests, "result": result}] if tests else [], "could_not": could_not}

        with (
            mock.patch.object(prove, "loop", fake),
            mock.patch.object(prove, "apply", lambda *_: ""),
            mock.patch.object(prove, "reset", lambda *_: None),
            mock.patch.object(prove, "stop_server", lambda *_: None),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            done = prove.catch(pathlib.Path("."), pathlib.Path("x.patch"))
        self.assertEqual(left, [])
        return done["level"], done["by"]

    def test_who_caught_it(self):
        self.assertEqual(self.catch((1, ["lint"], [])), ("quick", "lint (check)"))
        self.assertEqual(self.catch((1, [], ["t_a"]), (0, [], []), (1, [], ["t_a"])), ("quick", "t_a (FAIL)"))
        self.assertEqual(self.catch((0, [], []), (1, [], ["t_b"]), (0, [], []), (1, [], ["t_b"])), ("merge", "t_b (FAIL)"))
        self.assertEqual(self.catch((0, [], []), (0, [], [])), ("missed", "-"))
        # a test that is red without the bug catches nothing
        self.assertEqual(self.catch((1, [], ["t_a"]), (1, [], ["t_a"]), (0, [], [])), ("missed", "-"))
        self.assertEqual(self.catch((2, [], []))[0], "not tested")
        # one that is red with the bug the first time only was red by chance
        self.assertEqual(self.catch((1, [], ["t_a"]), (0, [], []), (0, [], []), (0, [], [])), ("missed", "-"))
        self.assertEqual(self.catch((0, [], []), (1, [], ["t_a"]), (0, [], []), (0, [], []), (1, [], ["t_b"]), (0, [], []), (1, [], ["t_b"])), ("merge", "t_b (FAIL)"))
        self.assertEqual(self.options[4], ("--first-fail", "--skip", "t_a"))
        self.assertEqual(self.catch((1, [], ["t_a"]), (0, [], []), (1, [], [], "no memory"))[0], "not tested")
        # merge stopped at a test that is red anyway: it goes on without it
        self.assertEqual(self.catch((0, [], []), (1, [], ["t_a"]), (1, [], ["t_a"]), (1, [], ["t_b"]), (0, [], []), (1, [], ["t_b"])), ("merge", "t_b (FAIL)"))
        self.assertEqual(self.options[3], ("--first-fail", "--skip", "t_a"))
        self.assertEqual(self.catch((0, [], []), (1, [], ["t_a"]), (1, [], ["t_a"]), (0, [], [])), ("missed", "-"))
        # the run without the bug was cut short: that proves nothing, except for a check without the game
        self.assertEqual(self.catch((1, [], ["t_a"]), (1, [], [], "no memory"))[0], "not tested")
        self.assertEqual(self.catch((1, ["lint"], ["t_a"]), (1, [], [], "no memory")), ("quick", "lint (check)"))

    def test_the_same_script_error_at_another_time_and_in_another_group(self):
        def doc(time, tests):
            result = aic_results.parse(log(*tests, extra=f"{time} Error Undefined variable in expression: _x"), tests)
            return {"results": [{"tests": tests, "result": json.loads(result.to_json())}]}

        self.assertEqual(set(prove.faults(doc("10:00:30", ["t_a", "t_b"]))), set(prove.faults(doc("11:11:11", ["t_a"]))))

    def test_readme_keeps_earlier_results(self):
        with tempfile.TemporaryDirectory() as tmp:
            name = sorted(prove.PATCHES.glob("*.patch"))[0].stem
            with mock.patch.object(prove, "README", pathlib.Path(tmp) / "README.md"):
                prove.write_readme({name: {"level": "quick", "by": "t_a (FAIL) | x", "seconds": 41.2}})
                prove.write_readme({})
                self.assertEqual(prove.read_rows()[name][4:], ["quick", "t_a (FAIL) / x", "41"])
                self.assertIn("Caught: 1 of", prove.README.read_text(encoding="utf-8"))


if __name__ == "__main__":
    importlib.invalidate_caches()
    unittest.main(verbosity=1)
