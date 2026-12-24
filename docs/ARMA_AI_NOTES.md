# How the AI of Arma 3 moves and fights

For people who write missions or mods, and for whoever works on this mod next. It
says what the engine does with its soldiers and drivers, how we know, and what
this mod does about it. Game version 2.22, December 2026.

How we know is always one of two things:

- **Measured**: in the game, on our own test server, without any other AI mod. The
  number of men, squads or battles is given. Where it says "one run", it is one
  run: it shows that something happens, not exactly how often.
- **Source**: the published description of a script command or event, an official
  changelog, or the configuration files of the game (see "Sources" at the end).

What players report and what we only think is in the list
"Not proven" near the end, not in the text. "Open" means that the mod does nothing
about it yet.

## The short version

1. `doMove` does not keep anybody anywhere. Give `doStop` when the man arrives.
2. The behaviour COMBAT makes a squad slow, with or without an enemy. It is also
   what keeps the squad alive when there is one.
3. After a contact many squads stay where they are, because their leader keeps
   attacking an enemy who is gone. Nothing we tried helps.
4. Some positions in buildings cannot be reached, and the engine does not say so.
5. A `doSuppressiveFire` is one burst, not a standing order.
6. Whatever you switch off for a man is on again when another machine takes him
   over.
7. Vehicles that are groups of their own do not make a column.
8. The light launcher of an ordinary squad has destroyed vehicles more than 600 m away.

## Single men

### A man who has arrived walks back

`doMove` is an order inside the group. When it is done, the leader calls the man
back into the formation.

- **Source:** the description of `doMove` says so and names `doStop` as the cure.
- **Measured:** 4 to 6 s after they had arrived all men were on their way back
  (one run on open ground, 7 or 8 men for each way of sending them). In a town 33 of
  56 men left their post again, most of them 6 to 14 s after they had reached it (one
  run). A script that looks every 30 s does not see that they were there.
- **The mod:** a watcher halts each man the moment he arrives
  (`orders/fn_postWatch.sqf`). In the same town 54 and 56 of 56 men were at their
  posts after 8 minutes (two runs), before that 23 (one run).

### What keeps a man in his place

Sixteen ways compared in one run, 7 or 8 men each, watched for two minutes.
Measured:

| Way | Men still there |
|---|---|
| `doMove`, then `doStop` when he arrives | all |
| `doMove`, then `disableAI "PATH"` when he arrives | all |
| `doMove` in a group of his own | all |
| `doMove`, `commandMove` or `setDestination` alone | none |
| `doStop` first, then `doMove` | none |
| `doFollow` himself, then `doMove` | none |
| the leader has no `MOVE` | none |
| `doStop`, then `moveTo` | nobody ever got there |
| the leader has no `COMMAND` | nobody ever got there |

- **Source:** a man under `doStop` may still turn, "and even move to a new position"
  when he sees fit, and he still obeys his leader's orders to attack. PATH off
  stops his legs for good, also when he should take cover.
- **The mod:** `doStop`, and PATH off as long as it is calm. At the first contact
  the men get PATH back (`garrisonHoldPath`, `orders/fn_garrisonPath.sqf`).

### Positions in buildings that nobody can reach

A position from `buildingPos` is not a promise. Measured in one town with 56 men,
three runs:

- The man ends up right below it, 0.3 to 0.5 m away on the map and 3.6 to 4.4 m too
  low, and the engine counts the move as done. Sending him again never helped (one of
  the runs).
- The engine drops the destination while he is still 20 to 60 m away. That happened
  in all three runs to the four men sent 18 m up in one tower. In another tower four of
  four men got to 17.7 m (two runs).

So it is a matter of the building, not of the height.

- **The mod:** a man who fails gets another position, and the mod remembers for the
  whole kind of building how high men can get (`orders/fn_nextPost.sqf`,
  `orders/fn_postReach.sqf`).

### How to see that a man will not arrive

`unitReady` alone does not tell. A man who gave up is "ready" too. Look at
`expectedDestination` as well: when it is no longer near the place, he is not going
there. For the men sent up that tower this showed after 15 to 18 s (one man: 27 s), for
men who stood right below their post after 70 to 130 s (measured, the same runs).
Since 2.18 `getUnitState` answers `INITFAILED`, `DELAY` or `REPLAN` when the search
for a way fails (source; we have not used it).

## Pace

### Behaviour decides how fast a man runs

Speed NORMAL or FULL, `forceSpeed` and stance make little difference. 100 m over open
ground, each man sent with `doMove`, 8 men for each row, one run. Measured:

| Setting | Time |
|---|---|
| AWARE, speed NORMAL or FULL | 21 s |
| SAFE, NORMAL or FULL; CARELESS, FULL | 23 s |
| COMBAT, NORMAL or FULL | 41 and 42 s |
| COMBAT, stance UP | 37 s |
| COMBAT, `forceSpeed` | 40 s |
| COMBAT, `disableAI "COVER"` | 68 s |
| COMBAT, `disableAI "FSM"` | 22 s |
| group in COMBAT, the man himself AWARE (`setCombatBehaviour`) | 22 s |
| AWARE, speed LIMITED | 70 s |

The last but one is the useful one: a single man can hurry while his squad stays in
COMBAT.

- **The mod:** crews who run back to their vehicles and men off duty who run to their
  posts are sent like that (`orders/fn_crewBack.sqf`, `orders/fn_lifeWatch.sqf`).
  So are men on their way to their positions in a fight, unless an enemy is close
  (`runToPosts`, `orders/fn_postRun.sqf`).

### Why COMBAT is slow

Source, the game's configuration (`CfgFSMs`, "Formation"): in COMBAT each man on foot
runs a small program. He looks for a covered way, goes there, hides, looks out and
moves on, with random pauses. In any other behaviour that part is left out. For the
leader the search for cover is set to 0, so he is the man most in the open. The danger
script that mods like to replace (`fsmDanger`) is empty for soldiers.

### One shot turns a march into a crawl

A group in AWARE or SAFE changes to COMBAT by itself on contact, unless AUTOCOMBAT is
off. One squad for each row walked 650 m past a machine gun team that fired from 350 m
beside the way. Nobody could be hurt, so this shows time, not losses. Measured, one run:

| Setting | Time |
|---|---|
| no enemy | 156 s |
| nothing changed (COMBAT after 8 s) | not there after 330 s |
| waypoint that forces its behaviour (`setWaypointForceBehaviour`) | 610 m after 330 s |
| AUTOCOMBAT off | 258 and 289 s |
| AUTOCOMBAT off, combat mode GREEN | 295 s |
| AUTOCOMBAT off, `enableAttack` false | 315 s |
| AUTOCOMBAT, TARGET and AUTOTARGET off: nobody shoots back | 160 s |

The last row costs something too: about twice as many bullets passed close by.

- **The mod:** AUTOCOMBAT is off on a long march (`orders/fn_setMarch.sqf`). A
  squad on foot ends its march only for an enemy within 250 m (an armed vehicle: 500 m)
  or when it loses a man, and marches on 40 s later (`steadyMarch`,
  `orders/fn_marchContact.sqf`). What that costs in men is not measured yet.

## Attack

### COMBAT is slow and right with an enemy, only slow without one

Eight men, 320 m of open ground or 350 m into a town, **nobody there**. Metres
covered in 200 s, mean of two squads for each number, one run. Measured:

| Behaviour and orders | open ground | into a town |
|---|---|---|
| seek and destroy, COMBAT, RED, LIMITED | 248 | 144 |
| the same with NORMAL speed | 213 | 150 |
| the same with YELLOW | 215 | 125 |
| the same with AWARE instead of COMBAT | 282 | 253 |
| plain move, AWARE, YELLOW, NORMAL | there after 71 and 90 s | there after 100 s |

In COMBAT a man moved 15 to 44 % of the time. Speed mode, combat mode and formation
made no difference that was larger than that between two squads of the same row.

The same way **against four men in position**, seven squads of eight for each row,
480 s, one run. Measured:

| The last 320 m | Men lost | Enemies killed | Squads that got there |
|---|---|---|---|
| COMBAT all the way | 9 of 56 | 22 of 28 | 6 of 7 |
| AWARE, COMBAT only until 20 s after the last shot | 35 of 56 | 19 of 28 | 4 of 7 |
| one team fires, the other runs round (our own script) | 48 of 56 | 4 of 28 | 1 of 7 |

The script had looked good in an earlier run with two squads. Two squads are not
enough to judge losses.

- **The mod:** squads walk in AWARE as long as no enemy is known near them, and are in
  COMBAT when one is, when they are shot at, and for up to three minutes at the
  edge of a place the enemy holds (`steadyAssaults`, `orders/fn_attackPace.sqf`).
  Against COMBAT all the way, one more run with nine and ten squads: 22 of 80 men
  lost instead of 26 of 72, and 9 of 10 squads there within eight minutes instead of
  4 of 9. Single squads lost between none and all eight men, so read the losses as
  "not worse".

### After a contact many squads do not get on

Squads on their way into a town were shot at by two men for 20 s, then the two were
gone. After 60 s the squads were back in AWARE. How much nearer they came to their
goal in the next two minutes. Measured, two runs, 10 and 5 squads for each row:

| What was done | Nearer (run 1) | Nearer (run 2) |
|---|---|---|
| nothing | 19 m | 19 m |
| waypoint taken up again (`setCurrentWaypoint`) | 22 m | |
| all told to follow the leader (`doFollow`) | 14 m | |
| the enemy forgotten (`forgetTarget`) | 13 m | |
| `forgetTarget`, then `doFollow` | | 6 m |
| `enableAttack` false, then `doFollow` | | 18 m |
| the same, `enableAttack` true again after 3 s | | 4 m |
| squads that had met nobody | 98 m | 116 m |

The reason: the leader has sent his men to attack (`currentCommand` is "ATTACK") and
keeps doing so although `knowsAbout` is 0 for the enemy. That was so in 458 of 557
looks at a man, and in none of 133 in squads that had met nobody. The leader is
often on the attack himself, so men who follow him do not get on either.

In whole battles it is worst for defenders. Two battles of 30 minutes, a look every
two minutes; "for nothing" means after an enemy nobody had seen for a minute.
Measured:

| Squads on foot with the order | Looks at a man | Sent to attack | For nothing |
|---|---|---|---|
| defend, the side under attack | 1336 and 1469 | 151 and 216 | 136 and 215 |
| defend, the attacking side | 880 and 745 | 8 and 2 | 8 and 2 |
| attack, the attacking side | 977 and 1158 | 65 and 56 | 49 and 46 |
| retreat, both sides | 101 and 211 | 26 and 40 | 20 and 29 |

- **The mod:** open. Six ways to call the men back were measured, none of them helps.

### Where the attackers are lost

Three battles of 30 to 45 minutes with real squads: all 192 dead of the attacking side,
crews included. The log gives the place to 100 m only. A place counts as under attack
until it falls, for 15 minutes at most. Measured:

| Where | Dead |
|---|---|
| on foot, less than 300 m from the middle of a place under attack | 0 |
| on foot, 300 to 800 m from it | 36, 29 of them in one battle |
| in trucks, cars and tanks | 35, 22 of them by launchers |
| on foot at a feint | 32 |
| in helicopters | 20 |
| in their own base | 11 |
| on foot at an assembly area, before the attack | 9 |
| on foot anywhere else | 49 |

So most are not lost on the last few hundred metres. Between the start of the attack and
the capture, the first town cost 1, 0 and 7 men on foot, and once the crew of an APC (3).

- **Waiting near another enemy place is dear.** An assembly area between two enemy
  villages, 363 and 387 m from their edges, cost 23 men in one battle.
- **So is being seen.** Two feints 200 m from the edge of a village cost 11 and 13 men. One
  machine gun shot eight of them each time, in 50 and in 90 s.
- Static guns, gun cars and APCs killed 161 men on foot in five battles, both sides: 144
  from up to 450 m, 16 from 450 to 600 m, one from farther away. Fewer men stand that far
  off, so this is no hit rate.
- **The mod:** the squads of an attack gather clear of the other places the enemy holds;
  whether that saves men is not measured yet. A feint still
  goes to 200 m from the edge; `feints` turns it off.
- **Mission makers** (our conclusion, not measured): let squads wait and get off their
  trucks 600 m or more from every enemy place with a machine gun, not only from the one
  they attack.

## Defence

### How long it takes until a town is manned

Walking takes the time. 56 men with 300 m to go on average, orders given at once.
Measured, first time each man reached his position:

- With the watcher that halts them half were there after 135 and 149 s, 90 % after 260
  and 289 s (two runs). In a straight line the middle man made 2.7 m/s, the slowest
  tenth about 1 m/s.
- Without it half were there after 153 s, and nine of the 56 never got there (one run).
- They stood still for only about 4 to 11 s of it.

**The mod:** squads swap their parts of the town before they set out when that saves way
(`tradeBlocks`, `orders/fn_tradeBlocks.sqf`); how much it saves is not measured yet. What
a side holds at the start is manned at once (`readyFromStart`).

### What kills defenders

All dead of the side under attack in four battles of 30 to 45 minutes, its counter-attacks
and reinforcements included. Measured; the distance is that of the middle half:

| Killed by | On foot | From | In a vehicle | On a static gun |
|---|---|---|---|---|
| infantry | 83 | 72 to 207 m | 42 | 0 |
| attack helicopter | 37 | 195 to 532 m | 27 | 2 |
| APC | 28 | 52 to 174 m | 12 | 3 |
| gun car | 23 | 144 to 468 m | 0 | 7 |
| mortar | 23 | 2.4 to 3.3 km | 0 | 0 |
| tank | 9 | 46 to 108 m | 0 | 0 |
| static gun | 1 | 146 m | 0 | 0 |
| not known, mostly bled to death | 59 | | 7 | 0 |

"Mortar" includes 15 men whose killer was a soldier more than 1000 m away: we take them
for mortar crews who had left their gun by then.

Infantry kills most, but one by one. Four or more dead on foot within 30 s happened six
times in the four battles, three of them by mortar.

- **Open:** the mod does not take men off the roofs or to the ground when shells fall.

### When a group gives up

The engine knows only fleeing: a group flees when its losses pass a share set by its
leader's courage or by `allowFleeing`, to friends or to a safe spot within 600 m. The
group as a whole flees, not single men (source). Squads that give up, gather and come
back are the mod's own (`useMorale`, `fallBackTogether`). With `holdHouses`, off by
default for now, a squad in the houses of its own place holds on longer
(`groups/fn_holdOut.sqf`).

### Men in windows

Three things set the stance of a man. The first one that has a say wins: the player's
command menu, `setUnitPos`, the engine's own programs with `setUnitPosWeak` (source).

- **The mod:** men in buildings get "UP". What that costs them is not measured yet.

## What a squad knows

- A squad knows at once what one of its men sees. Other squads do not. After 120 s
  without sight, or beyond the view distance, it is forgotten (source:
  `knowsAbout`). **The mod** keeps its own list of contacts for the whole side
  (`intel/fn_gatherIntel.sqf`).
- `reveal` can only raise what a squad knows, `forgetTarget` takes it away (source).
- The event `FiredNear` comes for shots from up to about 69 m only. `Suppressed` comes
  for every enemy bullet that passes close, from any distance (source). **The mod**
  uses both, and keeps "a bullet passed" apart from "we are under fire"
  (`groups/fn_attachGroupEHs.sqf`).

## Fire

### Suppression

- A bullet suppresses within 6 m of its path for rifles and machine guns of 5.56 to
  7.62 mm, 8 m for 12.7 mm, 10 to 12 m for autocannon, 2 m for pistols (source: game
  configuration).
- `doSuppressiveFire` is one burst of random length that cannot be stopped, and all
  men given in one call have to be of one group (source). **The mod** gives the order
  again every few seconds, and looks for its own men in the line of fire each time
  (`suppressiveFire`, `orders/fn_suppressWatch.sqf`).
- There is no command to find cover: `findCover` and `setHideBehind` do nothing
  (source).

### The difficulty of the server matters a lot

The skill of a man is multiplied by that of the difficulty. Skill and precision of the
AI are 0.5 and 0.2 on "low", 0.7 and 0.5 on "medium", 0.8 and 0.7 on "high" (source: game
configuration). `skillFinal` gives the result. **The mod** leaves the skills of the
squads as the mission set them.

### Launchers reach further than one thinks

In four long battles men with launchers destroyed 26 vehicles. Distance between
shooter and vehicle, measured; only hits are counted, not the shots that missed:

| Distance | Light launcher (one in every squad) | Heavy missile launcher |
|---|---|---|
| up to 300 m | 5 | 2 |
| 300 to 400 m | 6 | 0 |
| 400 to 500 m | 3 | 2 |
| 500 to 619 m | 7 | 1 |

Speed did not save them: of five gun cars that drove past two villages at 35 to 53 km/h
on average, three were lost within 40 s (one battle).

- **The mod:** vehicles drive round places the enemy holds (`safeRoads`). When there is no
  such road, armed vehicles on their way to an attack assemble in front of the place, or
  the commander uses them for something else (`shutRoads`).

## Vehicles

### Vehicles that are groups of their own do not keep a distance

Eight vehicles, each its own group, drove 2 km as a column, held together by a script
with `limitSpeed`. Measured, two versions, one run each:

- They were 30 to 150 m apart in 529 of 742 and in 347 of 660 looks, and between 4 and
  638 m at the worst.
- They did not take the same road: each group plans its own way, up to 323 m beside the
  planned one.
- One vehicle went from 7 to 65 km/h within 22 s. A correction every few seconds comes
  too late.

Inside one group the engine does it: followers drive over the points the front vehicle has
passed, and `setConvoySeparation`, set on every vehicle, keeps the distance. With less
than 10 m they often leave the road. In COMBAT and STEALTH wheeled vehicles care less for
roads anyway (source).

- **The mod:** columns are off (`orderOfMarch`). Whether one group, or one common path
  with `setDriveOnPath`, does better is open.

### A driver does not take the way you calculated

`calculatePath` gives only the first part of a long way, and its event comes twice
(source). Eight drivers were up to 249 m beside it on 2 km, five others up to 88 m
(measured, one run). Use it for the metres left, not for where a vehicle will be.

### They get stuck in the same few places

In a battle of 45 minutes there were 569 reports "is stuck" from 45 groups, and 171 of
them came from one spot in the middle of a town where the armour started (measured,
an older version of the mod). Backing off moved many of them only 1 or 2 m.

- **The mod:** a stuck vehicle backs off, and is then set on clear ground near by when no
  player is close (`freeStuckVehicles`, `orders/fn_freeVehicles.sqf`).
  Mission makers: do not start armour in the middle of a town.

### A pilot waits where he is as soon as somebody is told to get in

A helicopter whose squad has the order to get in does not fly to the squad; the squad
walks to it. In our battle logs 36 of 92 helicopters with a pickup more than 300 m away
stayed on the ground for 100 s or more. When the squad gets the order only once the
helicopter is there, it was 0 of 19 (measured; the versions behind some of the 92 are
not certain).

- **The mod:** squads wait beside the pickup and get in when the vehicle is there
  (`logistics/fn_rideGetIn.sqf`).

### A truck far from the front needs minutes until the squad is aboard

A truck needed about 230 s for 3.1 km as the crow flies; seven of eight men were aboard by
then. Another one needed about 400 s for 3.8 km to two squads, and almost three more
minutes until both were aboard (measured, two trucks, one battle). The squads wait all that
time.

- **The mod:** in calm times one truck, two of four or more, stands near the front, and
  the squads that help an attacked place are picked up first (`ridesForAttack`,
  `logistics/fn_frontTrucks.sqf`). Mission makers: put trucks where the squads are.

## Several machines

- `disableAI` counts on the machine on which it was given (source). From the server to a
  headless client we lost all of these: `disableAI` (PATH, MOVE, AUTOCOMBAT),
  `setUnitPos`, `forceWalk`, `doStop` and `forceSpeed`. `setCombatBehaviour`
  stayed. Men who had been halted walked 59 to 74 m in 40 s (measured, one run).
  Back on the server, what had been set there counted again.
- **The mod** gives all of it once more on the new machine (`hc/fn_hcSettle.sqf`).
- Dynamic simulation works on groups, not on single men (source).
- A server without players runs at 30 frames a second at most since 2.20 (source). If you
  measure on an empty server, 30 does not mean that it has time to spare.
- With the mission option `AIThinkOnlyLocal` a machine no longer knows what units of
  another one see: `knowsAbout` and `targets` stop working for them (source). Do not use
  it together with this mod and headless clients.

## Not proven

Reported by players, or our own guess. Please do not build on it without a test.

- A man told to stand "UP" does not duck, neither under fire nor when he reloads. (guess,
  from the order of the three things that set a stance)
- Fire on the wall beside a window suppresses like fire on the window. (guess, from the
  radius)
- After the leader's death a squad stands still for a while. (players)
- Five to ten close bullets suppress a man fully, and it is gone after 1 to 10 s.
  (players)
- Men with a launcher take it out, aim, and put it away again without firing. (players)
- Many long orders in one moment make groups set out late. (players)
- `calculatePath` finds no way for a car over more than about 7 km. (players)
- Combat mode YELLOW does not keep the leader from sending men to attack. (guess, from the
  battles above)
- Drivers do not plan a way round other vehicles that stand still. (guess)
- A driver keeps less to roads in AWARE than in SAFE. (guess)
- Vehicles jam because too many are sent through the same streets at once. (guess)
- Men in windows with PATH on leave them in COMBAT to look for cover. (guess)

## Sources

- Commands and events: the data set of the Bohemia Interactive community wiki kept by
  the ACE team, <https://github.com/acemod/arma3-wiki>, read in December 2026. The
  name of the command is the name of its page.
- Changelogs on <https://dev.arma3.com/post/>: `ai-path-following-improvements` (followers
  and `setConvoySeparation`, 1.64), `spotrep-00079` (roads in COMBAT, 1.82),
  `spotrep-00116` (`getUnitState`, 2.18), `spotrep-00118` (servers without players, 2.20).
- Configuration: `CfgFSMs`, `CfgAILevelPresets`, `CfgAmmo` and the soldier classes of the
  game.

What this mod is tested with is in the README, section "Regression tests and static
checks". The measurements above were made with probes that are not part of it.
