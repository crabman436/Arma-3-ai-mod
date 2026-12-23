# Large battles and realism: plan — 2026-12-22

Owner: Claude (Opus 5.6). Goal set by the maintainer: large armies in which every group knows its task at once and moves to a position of its own, and which garrison, defend and attack believably. Records: I08 (steps 1–7), I09 (steps 8–10) and I10 (steps 11–19) in the [tracker](../REVIEW_TRACKER.md).

One pull request per step, stacked in this order and merged once its in-game tests pass and the numbers of the large-battle test (`tests/missions/aic_battle.Altis`) hold up. Every new behaviour has a setting to turn it off. Existing mission settings keep working.

## Built, in review

| Step | What | Pull request |
|---|---|---|
| 1 | Large-battle test and today's numbers | #31 (merged) |
| 2 | Every group has its order at the start | #32 |
| 3 | Garrison, reserve and attack force by the size of the army | #33 |
| 4 | Garrison a town block by block | #34 |
| 5 | Fall back and counter-attack in towns | #35 |
| 6 | Take towns block by block, attack in waves | #36 |
| 7 | F20, R03 and R04 | #37 |
| 8 | Spread-out parking | #38 |
| 9 | Supply trucks at fixed spots, vehicles come to them | #39 (draft) |
| 10 | Disabled vehicles are towed home and used again | #40 (draft) |

## Approved, not started

11. **A real operation.** One plan with a main attack, a smaller supporting attack and a reserve that goes where it is going well, called off when losses get too high. Each part of the front attacks, holds or pulls back by itself. Today everything is scored again every 30 seconds, and one strength ratio decides for the whole army.
12. **Late and imperfect reports.** What a squad sees reaches the commander after a delay, with rough numbers and positions, and old reports fade. A squad that is wiped out before it reports tells him nothing.
13. **Limited supplies.** Bases hold a stock of fuel, ammunition and replacements; convoys refill it, so a cut road matters.
14. **Wounded, medics and infantry ammunition.** Squads treat and carry back their wounded and run low on ammunition.
15. **Air defences first.** Known anti-air is suppressed or destroyed before aircraft go in.
16. **Artillery that moves** after a fire mission, before the answer comes.
17. **Ambushes and mines** on likely roads and on the ways into a held place.
18. **Deception and giving ground.** Feints that draw the reserve away, and a planned withdrawal to a better line.
19. **Surrender** of broken squads that are surrounded and out of ammunition.
