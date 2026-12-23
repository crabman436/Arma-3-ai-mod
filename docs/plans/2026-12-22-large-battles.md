# Large battles and realism: plan — 2026-12-22

Owner: Claude (Opus 5.6). Goal set by the maintainer: large armies in which every group knows its task at once and moves to a position of its own, and which garrison, defend and attack believably. Records: I08 (steps 1–7), I09 (steps 8–10) and I10 (steps 11–19) in the [tracker](../REVIEW_TRACKER.md).

One pull request per step, stacked in this order and merged once its in-game tests pass and the numbers of the large-battle test (`tests/missions/aic_battle.Altis`) hold up. Every new behaviour has a setting to turn it off. Existing mission settings keep working.

## Landed

| Step | What | Pull request |
|---|---|---|
| 1 | Large-battle test and today's numbers | #31 (merged) |
| 2 | Every group has its order at the start | #32 (merged) |
| 3 | Garrison, reserve and attack force by the size of the army | #33 (merged) |
| 4 | Garrison a town block by block | #34 (merged) |
| 5 | Fall back and counter-attack in towns | #35 (merged) |
| 6 | Take towns block by block, attack in waves | #36 (merged) |
| 7 | F20, R03 and R04 | #37 (merged) |
| 8 | Spread-out parking | #38 (merged) |
| 9 | Supply trucks at fixed spots, vehicles come to them | #39 (merged) |
| 10 | Disabled vehicles are towed home and used again | #40 (merged) |
| 11 | A real operation: one main attack, a supporting attack and a reserve; each part of the front decides for itself | #43 (merged) |
| 12 | Late and imperfect reports | #44 (merged) |
| 13 | Limited supplies and convoys | #45 (merged) |
| 14 | Wounded, medics and infantry ammunition | #46 (merged) |
| 15 | Air defences first | #47 (merged) |
| 16 | Artillery that moves after a fire mission | #48 (merged) |
| 17 | Ambushes and mines | #51 (merged) |
| 18 | Feints and planned withdrawal | #52 (merged) |
| 19 | Surrender and prisoners | #53 (merged) |

Steps 20 to 29 are in [more realism](2026-12-23-more-realism.md).
