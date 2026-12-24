# Old bugs, put back in

Written by `python tests/prove.py`; do not change the table by hand. Each patch puts a repaired bug back into
today's code. "Level" is the first level of tests/loop.py that failed because of it, "s" how long that run
took. `python tests/prove.py --no-game` says whether the patches still fit.

Caught: 0 of 14 (quick 0, merge 0).

| Patch | ID | What a player saw | Repaired in | Level | Caught by | s |
|---|---|---|---|---|---|---|
| AIR-gunship-fires-over-own-men | AIR | A gunship attacks with your own men in its line of fire behind the target. | 9a97317ff | not run yet | - | - |
| F35-small-army-never-attacks | F35 | A small army (three squads a side) only guards its places and never attacks. | ae2f3325b | not run yet | - | - |
| F36-main-attack-squads-sent-away | F36 | A small army sends the squads of its main attack to another place while the scout is still out. | b60dd9310 | not run yet | - | - |
| F37-gun-set-up-in-a-house | F37 | A gun is set up inside a house, blows up and kills its gunner. | 7ffbb4a34 | not run yet | - | - |
| GARRISON-town-squad-does-not-fall-back | GARRISON | A squad in a town that is shot at by a whole enemy squad, of which it sees one man, does not fall back. | 93d64c224 | not run yet | - | - |
| MODULE-air-checkbox-ignored | MODULE | Air support switched off in the general's module stays on. (invented) | (none) | not run yet | - | - |
| PLAN-two-alarms-same-squads | PLAN | Two places in alarm both ask for help against the same enemy squads, and twice the force drives out. | 3eb5858da | not run yet | - | - |
| SCRIPT-fire-mission-out-of-range | SCRIPT | A fire mission at a target out of the guns' range ends in a script error on the screen. (invented) | (none) | not run yet | - | - |
| SENTRY-hidden-shooter-no-alarm | SENTRY | An enemy who shoots at a place without being seen again raises no alarm. | c5cf48529 | not run yet | - | - |
| SETTING-drops-not-apart | F30 | All trucks set their squads down at one drop point, where one mortar volley hits them. | ed0c4dbeb | not run yet | - | - |
| SUPPLY-truck-leaves-safe-way | SUPPLY | A supply truck that goes round the enemy drives straight through him when its target moves. | 14e0a69c3 | not run yet | - | - |
| TIME-air-cooldown-in-minutes | TIME | After its first air strike the general sends no aircraft again for three hours. (invented) | (none) | not run yet | - | - |
| TRANSPORT-seats-changed-in-flight | TRANSPORT | Men change seats in a helicopter that has lifted off, and one who finds no seat falls. | c81b6db07 | not run yet | - | - |
| WOUNDED-healed-man-stays-down | WOUNDED | A wounded man whom you heal stays lying down. | c8393cdc6 | not run yet | - | - |
