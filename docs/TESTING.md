# How we test this mod

This is the standard for every change, whoever makes it, a person or a model. In
short: change something, run the quick level, repeat; run the merge level once
before a pull request is merged; leave the long battles to the full level.

```bash
python tests/loop.py            # quick: after every change
python tests/loop.py merge      # before a merge
python tests/loop.py full       # overnight, or before a release
```

Each says `OK` or `NOT OK` at the end, what failed, how long it took and what did
**not** run. Exit code 0: everything that was asked for ran and passed. 1:
something failed. 2: it could not test (no game, not enough memory).

## The three levels

| Level | When | What runs | Time |
|---|---|---|---|
| quick | after every change | lint, `hemtt check`, check of the test missions, the tests for the changed files, the saved battle situations if the change touches the general's planning | a minute or two, a little more when the changed tests are longer |
| merge | once before a merge | the same, every test of up to 40 s, more tests for the changed files, the small battle for 5 minutes with the watcher | about half an hour, longer when long tests changed |
| full | overnight, before a release | everything: long tests, whole battles, tests with headless clients | hours |

- `--dry-run` shows what would run and how long it takes, `--only t_army,t_qrf`
  runs just these, `--base <commit>` compares with another commit than the
  default branch.
- On a PC without Arma 3 `python tests/loop.py --no-game` runs the checks that
  need no game. GitHub does the same for every push. That is **not** a test of the
  change in the game: say so in the pull request.

## What you need

Windows with Git Bash, Python 3.12, [HEMTT](https://hemtt.dev) in the version of
`.github/workflows/sqf-and-hemtt.yml`, and Arma 3 with its dedicated server
(`arma3server_x64.exe` in the game folder).

| Variable | Meaning | If not set |
|---|---|---|
| `ARMA` | the game folder | looked up in Steam's library folders |
| `AIC_PORT` | port of the test server | 2422 |
| `AIC_KEEP_FREE_GB` | memory that has to stay free; below it the test server is not started, or stopped | 3 |
| `AIC_SERVER_ARGS` | more start options for the test server | none |

The test server takes 2.6 to 3.8 GB of memory, most on Altis. It stays on between
runs, which is what makes the quick level quick, and ends by itself after 30
minutes without work. `python tests/server.py stop` ends it at once, for example
before you play. When memory gets short the server stops, the loop waits up to
five minutes for it and goes on with the tests that were cut short.

Tests with a line `// needs:` go through `tests/run-arma-tests.sh`: always on port 2402,
only while no other Arma server runs on the PC, and without the memory limit.

Several working copies can test at the same time, each with its own `AIC_PORT`
(at least 100 apart). Leave about 1 GB more free than a server needs when it
starts: it grows while it runs.

## Which test for which change

1. **Repairing a fault:** first a test that shows it, red, then the repair. Keep
   the log line of the red run for the pull request. Without the red run nobody
   knows whether the test can find the fault at all.
2. **The general decides wrongly** (who attacks, who stays, what is reserved): a
   saved situation, `tests/missions/aic_situations.Stratis`. It builds up a moment
   of a battle and asks for the orders. Seconds instead of a battle of 25 minutes.
   A battle that went wrong can be recorded: `tests/missions/common/situation.sqf`.
3. **One function:** a test in `tests/missions/aic_regression.VR`, under a minute.
4. **Driving, flying, houses, explosions:** only the game itself can show it. A
   test on the map it needs. Start near, wait for the event and not for a time,
   stop when the result is clear (`AIC_T_put`, `AIC_T_shortcut` and
   `AIC_T_quickFnc` in `tests/missions/common/harness.sqf`).
5. **Whole battles** are the last check, not the way to find out where something
   breaks. The watcher (`tests/missions/common/watch.sqf`) ends them at the first
   sign of trouble and says what it saw. If a battle finds a fault, write a short
   test or a situation for it, so that no battle has to find it again.

A test of more than a minute needs a reason in its first comment. If it needs
headless clients or another mod, it says so in a line of its own under that
comment: `// needs: HC=1` or `// needs: MODS=@ace`. Every test is named in the
README, and `python tests/choose-tests.py --table` writes `tests/README.md` anew.
Every test has its time in `tests/minutes.tsv` (`python tests/loop.py --only
t_new --measure`): one without a time counts as three minutes, and the quick and
the merge level leave it out. That is how an old fault got past a test that finds
it in 24 seconds. `tests/lint-sqf.py` insists on the time.

A test that is red because of a fault nobody has repaired yet gets the line `// open:
F44` with its entry in [REVIEW_TRACKER.md](REVIEW_TRACKER.md). Quick and merge
leave it out and say so; `full` and `--only` run it. Take the line out with the
repair: the lint insists on that once the entry is closed. It is for faults with an
entry, not for a test that is red now and then.

## Does the loop still find anything?

`python tests/prove.py` puts old, repaired bugs back in, one at a time, and notes
which level catches each one: [tests/old-bugs](../tests/old-bugs/README.md). A bug
counts as caught when a test is red twice with it and green without it. Run it
after a change to the loop, to the choice of tests or to the harness. When a
player or a battle finds a bug that quick and merge had missed, add its patch
there together with the test that would have caught it.

On 2026-12-24 the first round caught 10 of 15. The five others got a short test, a
measured time or a rule of `tests/lint-sqf.py`, and F38 was added afterwards: all 16
are caught now, 13 of them by the quick level. So take the 16 as "none of these comes
back", and 10 of 15 as the better guess for a bug nobody has seen yet.

## What a result is worth

- **A run that was cut short, or a test that never ran or printed no result, is not a pass.** The
  tools say so. Do not write "tested" for it.
- Do not loosen a check to make it green. If the test is wrong, say what is wrong
  with it and show it with the log.
- A test that is red now and then teaches everybody to look away: repair it at
  once. The usual reasons are two times compared for being exactly equal
  (`time == x`: give it a few seconds), a measurement that goes on after the
  event it was for, and a wait with a fixed length.
- A new rule in the mod can make an old test ask for the wrong thing. Then the
  test changes in the same pull request as the rule, with the reason.
- Name in the pull request what did not run. Someone has to know it.
- The server keeps no old state: every run begins with a fresh mission. If a test
  passes in the loop and fails in `tests/run-arma-tests.sh` or the other way
  round, that is a fault of the loop. Report it.

## The parts

| File | What it does |
|---|---|
| `tests/loop.py` | the one command |
| `tests/server.py` | the test server that stays on: `start`, `run`, `status`, `stop` |
| `tests/choose-tests.py` | which tests a change needs |
| `tests/aic_results.py` | reads a log, the same way for everybody |
| `tests/prove.py`, `tests/old-bugs/` | old bugs put back in |
| `tests/run-arma-tests.sh` | the ordinary run: builds the mod, starts a fresh server, headless clients and other mods |
| `tests/lint-sqf.py`, `tests/check-missions.py` | checks without the game |
| `tests/missions/common/` | harness, situations, watcher and the server's side of the loop |

### How the server takes changed code

Three rules of the engine shape it (tested on a dedicated server, 2.22, with
`-filePatching`):

- A file it has read stays open and remembered: it cannot be overwritten, and
  reading it again gives the old text.
- A name it has asked for before the file was there stays "missing" until the
  next mission starts.
- A new file under a new name is found at once.

So every round of changes goes into a new numbered folder, the includes point to
that folder, and the server looks for its next order under a name made from the
clock, a new name four times a second. A fresh mission takes about a second, a
fresh server about fifteen.
