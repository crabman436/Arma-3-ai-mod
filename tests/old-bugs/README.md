# Old bugs, put back in

Written by `python tests/prove.py`; do not change the table by hand. Each patch puts a repaired bug back into
today's code. "Level" is the first level of tests/loop.py that failed because of it, "s" how long that run
took. `python tests/prove.py --no-game` says whether the patches still fit.

Caught: 16 of 16 (quick 13, merge 3).

| Patch | ID | What a player saw | Repaired in | Level | Caught by | s |
|---|---|---|---|---|---|---|
| AIR-gunship-fires-over-own-men | AIR | A gunship attacks with your own men in its line of fire behind the target. | 9a97317ff | quick | t_gunship_ways (FAIL) | 56 |
| F35-small-army-never-attacks | F35 | A small army (three squads a side) only guards its places and never attacks. | ae2f3325b | quick | t_sit_main_scout (FAIL); t_sit_main_short (FAIL); t_sit_small_start (FAIL); t_small_army (FAIL) | 82 |
| F36-main-attack-squads-sent-away | F36 | A small army sends the squads of its main attack to another place while the scout is still out. | b60dd9310 | quick | t_sit_main_scout (FAIL) | 146 |
| F37-gun-set-up-in-a-house | F37 | A gun is set up inside a house, blows up and kills its gunner. | 7ffbb4a34 | merge | t_nothing_blows_up (FAIL) | 482 |
| F38-winner-does-not-take-the-base | F38 | The side that won the first fight of a small battle guards its places and does not go for the other one's base. | 5735d6ffe | quick | t_sit_main_short (FAIL) | 141 |
| F41-empty-base-still-refuels | F41 | A base that has run out of fuel still refuels every vehicle at its service point. | 67f58148f | merge | t_fortify (FAIL) | 85 |
| GARRISON-town-squad-does-not-fall-back | GARRISON | A squad in a town that is shot at by a whole enemy squad, of which it sees one man, does not fall back. | 93d64c224 | merge | t_defence (FAIL) | 113 |
| MODULE-air-checkbox-ignored | MODULE | Air support switched off in the general's module stays on. (invented) | (none) | quick | lint (check) | 18 |
| PLAN-two-alarms-same-squads | PLAN | Two places in alarm both ask for help against the same enemy squads, and twice the force drives out. | 3eb5858da | quick | t_alarm_help (FAIL) | 222 |
| SCRIPT-fire-mission-out-of-range | SCRIPT | A fire mission at a target out of the guns' range ends in a script error on the screen. (invented) | (none) | quick | script error; t_airdefence (FAIL); test missions (check) | 65 |
| SENTRY-hidden-shooter-no-alarm | SENTRY | An enemy who shoots at a place without being seen again raises no alarm. | c5cf48529 | quick | t_hidden_shooter (FAIL) | 34 |
| SETTING-drops-not-apart | F30 | All trucks set their squads down at one drop point, where one mortar volley hits them. | ed0c4dbeb | quick | lint (check) | 264 |
| SUPPLY-truck-leaves-safe-way | SUPPLY | A supply truck that goes round the enemy drives straight through him when its target moves. | 14e0a69c3 | quick | t_f12_supply_abort (FAIL) | 79 |
| TIME-air-cooldown-in-minutes | TIME | After its first air strike the general sends no aircraft again for three hours. (invented) | (none) | quick | t_air_requests (FAIL) | 64 |
| TRANSPORT-seats-changed-in-flight | TRANSPORT | Men change seats in a helicopter that has lifted off, and one who finds no seat falls. | c81b6db07 | quick | t_air_seats (FAIL) | 257 |
| WOUNDED-healed-man-stays-down | WOUNDED | A wounded man whom you heal stays lying down. | c8393cdc6 | quick | t_player_treats (FAIL) | 52 |
