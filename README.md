# AI Commander (AIC)

An Arma 3 mod that adds an **AI general**: one commander per side takes control of
every AI group on that side and runs the war as a whole. It gathers intel from
everything its units know, decides on a posture, picks objectives, allocates
forces, issues waypoint orders, calls artillery and close air support, and keeps
the human players on its side informed over side chat.

Run one commander for a side to give your players a smart enemy, or one for each
side to let two AI generals fight each other.

- Vanilla SQF only. No CBA or ACE needed. Requires Arma 3 2.18 or newer (group event handlers).
- Runs on the server only, so it works in singleplayer, hosted and dedicated MP.
- Function tag `AIC`, PBO prefix `z\aic\addons\main`.

## Start here

For mission makers: one page to get a first battle going, in the order you need it.
Everything named here is explained further down.

1. **The mod.** Download the built mod and unpack it as the folder `@aic` (see
   "Installing"; the green **Code** button is not it). Add it as a local mod in the
   Arma 3 launcher, tick it and start the game.
2. **The map.** Open the editor on a map with towns, such as Altis or Stratis. Put a
   marker named `aic_base_west`, `aic_base_east` or `aic_base_guer` (Independent) where
   most troops of that side will stand: the headquarters. Without one it is the middle
   of all its groups, which can be an empty field. The towns near by are found without
   you. To say yourself where the fighting happens, place **AI Commander Objective**
   modules (Systems (F5) > Modules > AI Commander).
3. **The troops.** Place them in groups, as usual, most of them at the headquarters, and
   trucks, APCs or helicopters **with a crew** to carry them. Give a side at least five
   squads; for less there is "Small mission" below. The enemy needs troops too, with a
   general or without. Give yourself a soldier in a group of its own: groups led by a
   player, or with a player in them, are left alone.
4. **The module.** Place an **AI Commander** module for each side that gets a general
   (Systems (F5) > Modules > AI Commander). Choose the **Side** and, for this first test,
   tick Debug markers. The other fields can stay as they are.
5. **Play.** Start the mission from the editor and open the map: the markers show what
   the general knows and orders. What to expect is under "The first ten minutes" below.

**The fields that matter most** (all in the AI Commander module)

| Field | Default | What it decides |
|---|---|---|
| Aggression | 0.5 | How bold he is. At 0 two thirds of his ground forces stay back, at 0.5 half, at 1 a third. Above 0.5 he also attacks without twice the enemy's strength |
| Auto objectives | on | The size of the battle: up to 12 towns, villages and airports, those nearest to his headquarters, are fought for. Off: only what you placed |
| Manage garrisons | on | Every base and town he holds keeps a guard (a small army sends the guard of its base along when its main attack lacks men). Off: a small reserve stays at the headquarters, all others attack or patrol |
| Manage dynamic simulation | on | Fps: settled groups far from players and enemies are frozen. Leave it on in large battles |
| Headless clients | on | Fps: ground groups move to headless clients, if any are connected (see "Headless clients") |
| Dig in at held places | on | He builds roadblocks and gun nests, up to 400 objects a side |
| Think interval (s) | 30 | Less makes him react faster and costs more server time |
| Debug markers | off | Tick it for your first test: the map shows what he knows and orders, to every player |

**Small mission** (three or four squads a side): untick Auto objectives, Manage
garrisons and Dig in at held places, place one or two objectives, set Aggression to
0.7 or more. With garrisons on, the guard of the headquarters alone takes two squads.

**Supply convoys** only drive when a side has a second base. Trucks take fuel,
ammunition, spare parts and replacements from the main base to the other one.
Example: `aic_base_west` where most of the troops stand, `aic_base_west_front` some
kilometres nearer to the enemy, and two empty transport trucks with a driver at the
first (not ammunition or fuel trucks). The main base is the marker nearest to the
middle of all groups, whatever its name, so keep most of them at the first. Instead of
the second marker you can use an objective module with **Base / staging area** ticked,
where some of the side's troops stand. The second base keeps a guard, and the first
truck leaves only when it has less than half of something. With one base there is
nowhere to take the supplies; squads and vehicles still fill up there.

**The first ten minutes.** Orders go out within seconds. Guards walk into
houses, vehicles drive to their posts. Squads with more than 1200 m to go get on
trucks and helicopters, which takes two to three minutes. Important places are
scouted first, a place nobody holds is entered by one squad. The others gather
outside a town and go in together. In our test battles (about 45 groups a side,
towns 2 km away) the first town fell after 14 to 23 minutes. About half of the
army stays where it is. All these numbers come from our long test battles, not
from small missions.

**When nothing moves**, search the RPT log of the server for `[AIC]` (in the editor that
is your own game: the newest `.rpt` file in `%LOCALAPPDATA%\Arma 3`):

- Lines with `[AIC] CHECK:` first. Each names a mistake in the mission and what to
  write instead: a wrong setting or marker, no place to fight for, no groups and why.
  In the preview of the editor they are on the screen too.
- No line `Commander created for WEST: 46 groups, 5 objectives`: the mod is not
  loaded on the server, or the module waits for a trigger synced to it.
- 0 groups: wrong side, or every group has a player in it, is marked `AIC_exclude`
  or was made on a player's machine (Zeus).
- 1 objective: that is only his headquarters. Tick Auto objectives or place some.
- Both are there, but no attack: he has too few troops. A place the enemy holds takes
  10 to 14 soldiers at least, and twice the enemies he expects. Or he defends himself
  (`commander stance BALANCED -> DEFENSIVE`): give him more troops or more Aggression.
- In singleplayer, or when you host, `AIC_ns set ["debug", true];` in the debug
  console shows these lines in the chat too.

## Where to find what

| You want to | Read |
|---|---|
| get the mod and load it | [Installing](#installing) |
| place the modules, objectives and markers, or keep a group out | [Using it in Eden](#using-it-in-eden-modules) |
| start a general from a script, or talk to a running one | [Using it from script](#using-it-from-script) |
| turn something off or change it | [Settings](#settings) |
| know why the general does something | [Holding places](#holding-places), [Attacking](#attacking), [Transport and aircraft](#transport-and-aircraft), [Supply and repair](#supply-and-repair), [The men and their headquarters](#the-men-and-their-headquarters) |
| know what the last update changed | [What is new](#what-is-new) |
| know what does not work yet, or was never tried | [Known limits](#known-limits) |
| run large battles, use headless clients | [Large armies and speed](#large-armies-and-speed), [Headless clients](#headless-clients) |
| build, test or change the mod | [Working on the mod](#working-on-the-mod), [Building the PBO](#building-the-pbo) |

## Installing

The source code of this repository (the green **Code** button) is not a mod
Arma can load. Get the built mod folder `@aic` in one of two ways:

- **Download the latest build** (needs a GitHub account): open the
  [successful builds of the default branch](https://github.com/crabman436/Arma-3-ai-mod/actions/workflows/sqf-and-hemtt.yml?query=branch%3Aclaude%2Farma3-ai-coordination-qilgd4+is%3Asuccess),
  pick the newest one, download `aic-hemtt-build` at the bottom of its page and
  unpack it into a new folder named `@aic`. This build is not signed.
- **Build it yourself**: see "Building the PBO". The zip made by `hemtt release`
  has the folder `@aic` in it, signed and with its key. (Nobody has loaded this
  zip in the game yet.) The extension for Jev (`aic_jev`, Windows and Linux) is
  in it too.

`@aic` then holds `mod.cpp` and `addons/aic_main.pbo`. Put it into the Arma 3
folder, next to `arma3_x64.exe`, and load it:

- **Singleplayer or hosting from the game**: add the folder as a local mod in the
  Arma 3 launcher and tick it, or start the game with `-mod=@aic`.
- **Dedicated server**: start the server with `-mod=@aic`. Players need the mod
  too if the mission has the Eden modules in it; if the commander is started from
  script, only the server needs it. A server that checks signatures
  (`verifySignatures`) needs the signed build and its key from `@aic/keys` in the
  server's `keys` folder.

Then place an AI Commander module in the editor, as the section "Using it in
Eden (modules)" describes. The RPT log shows lines that begin with `[AIC]` once
a commander runs. This log is a text file, a new one for each start: the newest
`.rpt` in `%LOCALAPPDATA%\Arma 3` when you play or host, in the server's profile
folder (`-profiles=`) for a dedicated server.

## Features

- **Full-side command**: every AI group of the side (infantry, motorised,
  mechanised, armour, helicopters, planes, artillery, statics, naval) is
  registered and classified automatically. New groups such as reinforcements or
  respawns are picked up each cycle, and dead groups are dropped.
- **Intel picture**: enemy groups that the leader of one of its groups has
  recognised within 1500 m become contacts, at the place he thinks they are and
  after the time his report takes (`lateReports`).
  Contacts are forgotten after 5 minutes and grouped into threat clusters within
  500 m.
- **Posture**: OFFENSIVE, BALANCED or DEFENSIVE, based on own versus enemy
  combat power and the aggression setting.
- **Objectives**: from Eden modules, from `aic_obj*` map markers and, if you
  allow it, from towns, villages and airports near HQ. A side holds a place while
  it has more than twice as many men there as all others together; taking one
  needs at least three men. Each objective is scored every cycle.
- **Force allocation**: attacks are staffed until the attacking force has twice
  the local enemy strength, threatened objectives are defended, and damaged
  groups fall back, to the nearest place their side holds behind them if there
  is one. By default (`manageGarrisons` on) the `BASE_HQ` garrison and the home
  garrisons of towns and bases hold the ground; with `manageGarrisons` off a
  reserve defends HQ and spare groups patrol instead. Orders stay in place while
  they are still valid, so groups are not sent back and forth every cycle.
- **Orders**: attack (approach, then search and destroy), defend (hold, or
  garrison buildings for infantry, driven by the commander cycle without any
  extra scripts), patrol, retreat and reinforce. Groups that get stuck receive
  their orders again; a crew whose vehicle cannot move any more gets out and
  goes on without it (or is released when it was the leader's vehicle), a
  group that has not moved after three repeated orders is released for
  another job, and a group the engine left in combat behaviour long after
  its last contact is set back to the pace its order asks for.
- **Fire support**: artillery and mortars fire HE on the strongest fresh
  threat in range. The commander checks `inRangeOfArtillery` and refuses any
  mission with friendly units within 150 m (danger close), or where his own men
  on the move will be when the shells land. Missions are
  subject to a cooldown. All batteries in range fire before an assault, lift
  their fire when it goes in, and have planned targets on the ways into your
  places (`firePlan`, see "The fire plan").
- **Close air support**: armed helicopters and planes search and destroy at
  threat clusters, then return to loiter near HQ. Air tasking also has a
  cooldown.
- **Fast reaction**: the general thinks every 30 s, but when one of its groups
  runs into the enemy, or is shot down to the point where it should fall back,
  it thinks again within seconds (`replanOnContact`), so reinforcements,
  retreats and fire support don't wait for the next think step.
- **Wounded men**: many hits that would kill leave a man badly wounded. Medics
  get him up again, others bandage him and carry him to a collecting point
  behind the fight (`woundedPoint`), and a truck takes him to a base
  (`woundedCare`, see "The wounded, ammunition and prisoners").
- **Ammunition**: squads run low, fill up at a base or supply point or have a
  truck sent, and attack only with something left to fire (`squadAmmo`).
- **Surrender**: a broken squad that is surrounded and has nothing left to fire
  gives up; its men are driven off as prisoners or freed (`surrender`).
- **Air defences first**: anti-air weapons that keep the aircraft away are
  shelled or attacked before helicopters and planes go in (`airDefenceFirst`,
  see "Enemy air defences and guns").
- **Guns that move**: guns that shell somebody are located and shelled
  themselves, so batteries change position afterwards (`gunsMove`).
- **Ambushes and mines**: garrisons near the enemy send a team out to lie in
  wait at the road, and engineers mine it (`ambushes`, `layMines`, see
  "Ambushes, feints and early withdrawals"). Enemy mines are avoided and cleared
  (`clearMines`).
- **Lookouts** (off for now): three men of such a garrison lie outside the place
  and raise the alarm early (`lookouts`).
- **Command post**: the headquarters is a tent with a radio mast. While it is
  destroyed or taken, orders and reports are slow (`commandPost`).
- **Deception**: a feint at another place is meant to draw the enemy's reserve
  away from the main attack (`feints`), and an army on the defensive leaves a
  place it cannot hold before the enemy is there (`plannedWithdrawal`).
- **Tanks with infantry**: in towns part of the armour goes in close behind the
  squads and the rest fires from outside (`tanksWithInfantry`). Tanks and APCs
  attack in twos, one covers while the other moves (`armourPairs`).
- **After a capture**: the buildings are searched, the defence faces the way the
  enemy went, and worn-out squads are relieved (`secureCaptured`). Armed vehicles
  go after an enemy who leaves (`pursuit`).
- **Intruders**: a lone enemy car or a few men inside a place of ours are hunted
  down from two sides while the posts stay manned (`huntIntruders`).
- **Player reports**: short HQ messages in side chat about posture changes,
  objectives captured or lost, new major enemy forces, fire missions and CAS,
  delayed attack orders going out, reserves committed, failed or called-off
  assaults, waits for darkness, recon results and groups that broke ("An
  infantry element broke contact and fell back to rally"). An OFFENSIVE posture is announced as
  "we seize the initiative and maintain momentum, garrisons hold". Only players on the commander's
  side receive them, at most one situation report per 20 s, three items per
  message; the rest follow in the next ones ("(N more to follow)").
- **Debug map**: optional markers, seen by every player, show HQ, objectives
  (coloured by owner, with their score), threat clusters, each group's task and a line to its target.
- **A second opinion, if you want one**: with Jev, a decision model on the internet, the
  general asks for advice on when and where to attack. It is optional and needs a key of
  your own. By our estimate it costs about 1.5 US cents an hour for each general. Without
  it nothing is sent to anybody (see "Jev").

## What is new

The update of December 2026 changes the following. The name in brackets is the
setting that turns it off (`false`); everything not marked otherwise is on.
More about each one is in "Settings" and in the sections below.

In an attack:

- **Tanks with infantry** (`tanksWithInfantry`): in a town half of the tanks
  and APCs drive in close behind a squad, the others fire from outside.
- **Tanks in twos** (`armourPairs`): tanks and APCs attack in pairs, one covers
  while the other moves. Tanks carry squads only when nothing else can come.
- **Attacks that start together** (`hHour`): the attacks of one operation begin
  at the same time, and squads in helicopters land just before.
- **A fire plan** (`firePlan`): all batteries fire on a place before the
  assault and stop when the infantry goes in. An enemy who comes towards a held
  place gets shells on his way there.
- **Guns do not wait to be hit** (`gunsLeaveAtOnce`): a battery that has fired
  before an assault changes position at once. Another one lays the smoke; with
  a single battery it comes later or not at all. Off by default for now (see
  the known limits below).
- **The town in front first** (`frontTownsFirst`): a town that lies behind
  another one the enemy holds is attacked after it, not before.
- **Columns** (`orderOfMarch`): with `true` the vehicles of an attack set out
  together on the road, with the tanks in front if they can be. Off by default,
  and best left off for now: in five test battles 22 of 42 vehicles lost their
  column on the way and drove on alone.
- **A steady pace** (`steadyAssaults`): attacking squads walk on until an enemy
  is known near them, instead of creeping from cover to cover with nobody
  there.
- **A steady march** (`steadyMarch`): squads on a long way keep going when
  somebody shoots at them from far away.
- **Enough men or none** (`attackStrengthCheck`, `carefulWalkIns`,
  `marchWhileScouting`): an assault waits until it is strong enough, or turns
  round. A squad sent to a town that seems empty gets off its truck before it,
  and the main force sets out while a scout still looks.
- **Nobody goes in too early** (`waitForRest`): an assault also waits for
  squads on foot and vehicles that will be there within five minutes, and goes
  in with at least half of the force the general planned for it. Vehicles that
  are there first wait for the squads that march.
- **Ammunition before the attack** (`ammoBeforeAttack`): a squad with little
  left is filled up at the assembly area before its attack goes in. If no truck
  can come in time, it goes in behind the others.
- **The next attack** (`keepPressure`): while one town is being cleared the
  general gathers the force for the next one, and it leaves when the town has
  fallen.
- **On to the next town without a wait** (`briefWhileHolding`): the squads that
  took a town hear what comes next while they hold it, and set out after three
  minutes. The garrison stays.
- **Pursuit** (`pursuit`): armed vehicles go after an enemy who leaves a place
  that has just been taken.
- **Captured places** (`secureCaptured`): squads search the buildings, the
  defence turns to where the enemy went, and worn-out squads are relieved.

In a held place:

- **Ready from the start** (`readyFromStart`): what a side holds when its
  general starts has its sandbags, manned guns and mines within two minutes.
  Nothing appears where a player can see it.
- **Life in a garrison** (`garrisonLife`): where it is quiet half of a squad is
  off duty, sits by its building or walks the streets, and runs to its posts at
  an alarm.
- **Life in a base** (`baseLife`): crews sit beside their parked vehicles, and
  men kneel at a damaged one to repair it. The worse the damage, the longer it
  takes. Off by default for now. Its test has not passed in the game yet: in
  the last run some crews stayed in their seats or did not get back in. The
  causes found so far are repaired.
- **Lookouts** (`lookouts`): three men lie outside a place near the enemy and
  raise the alarm before he is there. Off by default for now.
- **Men at windows** (`windowPosts`): men in houses take places they can see
  out of, and each looks out of another side.
- **The right man at the right post** (`rolePosts`): riflemen man the static
  guns, a marksman stands sentry, machine gunners and men with launchers get
  the places towards the enemy, and the medic stays inside.
- **The launcher goes where the tank is** (`launcherPosts`): a man with a
  launcher goes to a window or roof from which he sees the enemy's vehicle,
  fires, and takes another place for the next rocket. He holds fire on the way
  there. This setting is off by default.
- **An early alarm** (`earlyAlarm`): teams in ambush and patrols report an
  enemy force that gathers up to 1000 m from a place. The men at their posts in
  houses do so only with `postsLookFar`, which is off by default for now (see
  the known limits below). Help sets out with the alarm, not when the first
  houses are lost.
- **The base of the enemy is known** (`knowEnemyBases`): if your mission marks
  it with `aic_base_west`, `aic_base_east` or `aic_base_guer`, ambushes and
  guns face it from the start and vehicles keep clear of it. Nobody attacks it
  because of that.
- **Guns stay manned** (`keepGunsManned`): when the man at a gun of an attacked
  place is dead or gone, another one takes it over after about 20 seconds. A
  mortar whose crew is dead gets two men of a squad near by after three minutes.
- **Defenders hold out in houses** (`holdHouses`): a squad in the houses of its
  own place stands more losses. When it has had enough it takes the next block
  or stays inside until the way out is free, instead of running over the
  fields. Off by default for now (see the known limits below).
- **The next town is reinforced after a loss** (`secondLine`): when a place is
  lost, the next one on the enemy's way gets squads from the bases and the rear
  at once.
- **A measured counter-attack** (`carefulCounters`): after a loss the general
  sends a scout first and sizes the counter-attack for who beat the garrison.
  If he is too weak for it, he attacks another place meanwhile.
- **Room to shoot** (`fieldOfFire`): vehicles on guard can take the place near
  by with the longest view to their front. Off by default for now: the test
  showed no gain (see the known limits below).
- **Vehicles stay at their posts** (`vehiclePostsFixed`): cars and APCs of a
  garrison no longer drive about in the town whenever an enemy is seen.
- **Squads take the nearest block** (`tradeBlocks`): squads sent into a large
  town no longer walk past each other to its far end.
- **Men run to their positions** (`runToPosts`): also when the fight has begun,
  unless the enemy is very close.
- **Intruders are hunted** (`huntIntruders`): a lone enemy car in a base is
  chased by an armed vehicle and a team with launchers, while all others stay
  at their posts.
- **Help comes together** (`helpTogether`): squads on their way to a place that
  falls gather outside and retake it together, instead of driving into it one
  by one.

On the road:

- **Roads round the enemy** (`safeRoads`): vehicles drive round places the
  enemy holds. If there is no such road, squads get off before him and walk.
- **No drive past the enemy** (`shutRoads`): if every road to an attack leads
  past another place the enemy holds, tanks, APCs and gun cars do not drive on.
  They gather before it or get another job.
- **Trucks where they are needed** (`ridesForAttack`): squads that help an
  attacked place get the trucks first, then those that attack. Meanwhile no
  truck fetches wounded who can wait, or tows. In calm times one truck, two of
  four or more, stands near the front.
- **Safer ways for helicopters** (`safeFlights`): transport helicopters also
  fly round the town that is attacked, and they pick up no squad with an enemy
  in sight.
- **Gunships keep their distance** (`gunshipsKeepAway`): attack helicopters
  fight from a side away from the enemy's other places, and do not come from
  the same side twice running. It has not saved one yet (see the known limits
  below).
- **Gunships for the assault** (`gunshipsWithAssault`): attack helicopters
  strike first for the assault that is going in, at enemies who stand clear of
  your own men.
- **Mortars get new shells** (`supplyMortars`): from an ammunition truck or
  from the store of a base. Until now each had only its first load.
- **Escorts** (`convoyEscorts`): an armed vehicle drives ahead of a supply
  truck, and convoys keep away from where others were attacked. Off by default
  for now.
- **Mines** (`clearMines`): vehicles stop short of enemy mines that have been
  seen, and an engineer clears them.

The men and the general:

- **Falling back together** (`fallBackTogether`): beaten squads gather at one
  spot while their neighbours cover them, and what is left of them becomes one
  squad.
- **Small teams go back to their squad** (`teamsGoHome`): men on an ambush or
  lookouts who have had enough join their squad again instead of falling back
  on their own.
- **Crews without a vehicle go home** (`crewsGoHome`): pilots, drivers and tank
  crews who have lost theirs no longer attack on foot. They go home and stay
  out of the attacks until they have a vehicle again: their own when it is
  repaired, or an empty one at the base.
- **Your squad waits for you** (`playerSquadWait`): a squad whose player is
  dead or has left stays his for 120 seconds (0: the general takes it at once).
  A player who takes over a garrison squad really has it.
- **Stores you can see** (`supplyDepots`): stacks beside the supply spots show
  what a base has in store. They can be blown up, and whoever takes the base
  gets what is really there.
- **A collecting point for the wounded** (`woundedPoint`): the wounded are
  carried to one place behind the fight, and one truck fetches several of them.
- **Help for the wounded who are alone** (`woundedSearch`): a badly wounded man
  with nobody near him gets a helper from up to 400 m away, a medic if there is
  one, when no enemy is known near by.
- **A command post** (`commandPost`): the headquarters is a tent with a radio
  mast. Destroy it, and orders and reports of that side take twice as long or
  more.
- **Scout drones** (`scoutDrones`): a soldier with a small drone in his
  backpack sends it up before the main attack, or when his place expects one.
- **A quick-reaction force that stays one** (`qrfKeepTime`): a group chosen for
  it keeps the job for 600 seconds, also when other vehicles leave its base (0:
  it loses the job at once).
- **At night** (`blackout`, `handFlares`): vehicles near the enemy drive
  without lights, and squads without night vision send up flares.

Without a setting:

- Fixed: a transport helicopter could stay on its pad for minutes instead of
  flying to its squad. The squad was ordered to get in too early, so the pilot
  waited for it while it walked all the way to him. Now the squad waits at the
  pickup and gets in when the helicopter is there.
- Enemy cars with a machine gun count as light armour: groups with anti-tank
  weapons are sent against them first.
- A place under attack counts as held by the enemy, also while nobody has seen
  who holds it. Vehicles on their way elsewhere drive round it and set nobody
  down in front of it.
- Scouts end their job and fall back when bullets pass close by them, also when
  the shooter is far away.
- Squads that take a place hold it for 3 minutes (worn ones for 7) from its
  capture on, not from when each of them walks in. The last ones are free for
  the next attack sooner.
- A force does not gather for an attack within 500 m of another place the enemy
  holds, unless there is no other way.
- With a large army the server does not stand still while a general gives his
  first orders. They go out in short pieces (`openingSlice`; 0: all at once).
- Mistakes in a mission are named: a wrong setting, marker or module gives a
  line `[AIC] CHECK:` in the log and in the preview of the editor, with what to
  write instead.
- With ACE3 supply trucks have something to give again. ACE empties them, so
  until now no vehicle was refuelled or rearmed. In a short test with ACE an
  ammunition truck filled up a squad and was filled again at the base. Repair,
  fuel and mortars have not been tried with ACE.
- Vehicles, shells and guns of other mods (RHS, CUP) are known by what they do,
  not by their names. Worked out from the config files of RHS and CUP, and
  checked in the game on samples from both in a short test, not in a battle;
  the main gun of some of their vehicles is still not seen (see the known
  limits below). The Slammer counts as a tank.
- A headless client placed at a base no longer keeps parked vehicles from being
  turned or freed. It counted as a player close by.
- Beaten squads no longer fall back to a place the general is just giving up.
- The log says who lacks fuel, ammunition or repair, when it came, and why a
  wounded man died.
- The advice of Jev has limits: it no longer sends the first squad in alone,
  holds new attacks back for more than 15 minutes at a time (`jevHoldMax`; 0:
  no limit), or calls off an attack that goes to plan.
- Fixed: a crew that had lost its driver, gunner or commander got new men at a
  base, but the dead one kept his seat. The new man now takes it, also the
  commander's in a wheeled APC.
- The reserve leaves sooner. It is told which town is next while the first one
  is being cleared, and makes ready while it waits.
- A place that got no fortifications at the start is dug in when it comes to
  lie at the front, or gets a garrison it did not have.
- Tanks and APCs that attack in twos stay closer together: no more than 80 m
  ahead of each other in a turn.
- With several generals only one thinks at a time. The others wait for him, 3
  seconds at most.
- A squad in a fight counts its ammunition every second cycle, so it may ask
  for more up to 30 seconds later.

### Known limits

- A broken squad that defends a town falls back as before: `holdHouses` (it
  stays in its houses instead) is off by default. It works in its test. In the
  one pair of battles we compared, 22 % of the men of broken squads were at
  their posts three minutes later (without it none). We had wanted 25 % before
  switching it on.
- A feint can come too near: in both battles we compared it lost one car and
  its crew, in one of them because the car drove up to the edge of the town.
  Whether feints draw the enemy's reserve away has not been shown yet.
- The alarm still comes mostly from the sentries, up to 700 m away. Teams in
  ambush and patrols report an enemy who gathers farther out. The men at their
  posts in houses do not search with field glasses by default (`postsLookFar`
  is off): in 43 minutes of the last test battle they raised one alarm that
  way. Measured in a trial with 1200 men, one look costs the server about 1.5
  ms for each squad while the enemy is far off, and about 4 ms when he is
  within reach.
- The search for a clearer place for vehicles on guard is off by default
  (`fieldOfFire`). In the test the places it chose saw farther along some
  lines, but not in more directions: of 13 directions across the front 4.9 were
  free for 80 m with it and without it.
- With `launcherPosts` on, a launcher operator fired from two different houses
  in the VR test. In towns he still needs a second window he can reach within
  60 m and see the vehicle from. The setting is off by default.
- Lookouts are off by default (`lookouts`). In the test the team goes out and
  lies down in the right place, but it did not notice a squad walking towards
  it, even at 180 m.
- Convoy escorts are off by default (`convoyEscorts`): after an attack on a
  convoy the next one can take the same road again without an escort, where
  that road runs far from the straight line between the two bases.
- Squads in a town now fall back when one or two men of a stronger enemy are seen.
  Whether they lose fewer men that way is not known yet; it needs a long battle.
- In a set-piece attack the machine-gun squad often reaches its place late: in one
  battle after 301 s, when the town fell after 381 s. Few men die of it: in three
  battles eight attackers on foot fell on the way into the first town.
- Large towns do not yet take back a lost block in practice (`defenceInDepth`).
  It is built, and its own test passes. In the one battle where we logged it a
  town lost five blocks in its last minutes, and after each of them no squad
  there was fit to be sent.
- Attack helicopters are still shot down. In the one long battle with
  `gunshipsKeepAway` on both were lost, as in the two battles without it (see
  "Close air support").
- An ambush can miss men on foot. In our tests it did not notice four men who
  passed 45 m and 50 m from its leader with `earlyAlarm` off, nor four who
  passed 71 m from him with `earlyAlarm` on, although it should open fire on
  men on foot within 90 m of him. And not every truck is stopped: in our tests
  3 of 7 at the ambush, 2 more shortly after it.
- A base whose only vehicles are tanks and a single APC or car has no
  quick-reaction force. The Slammer counts as a tank now, so this can happen to
  NATO too.
- A supply truck may wait up to ten minutes beside an empty machine gun of a
  base. (Read in the code, not seen in the game.)
- Other mods: apart from two short runs (fast ropes with ACE in November 2026,
  and one with ACE, RHS and CUP) all our tests run without any, the battles
  too. Mods that give squads orders of their own (LAMBS Danger, VCOM) work
  against the general: by their code, squad leaders start flanking moves or
  call for help by themselves. If ACE's distribution to headless clients is
  switched on, set `useHeadlessClients` to false, or both move the same squads.
  (Read in the code, not tried in the game.)
- A battery that has fired before an assault stays for its smoke, and the
  enemy's guns may hit it there. It can leave at once (`gunsLeaveAtOnce`), but
  that is off by default for now: while mortars are being carried the assault
  does not wait until their last shells are down, and its men may be 150 m from
  the target by then. (Read in the code, not seen in the game.)
- Do not count on riflemen to stop a vehicle. The game marks the rounds of
  rifles and light machine guns in 5.56 and 6.5 mm for use against men only, so
  a squad with nothing else may let even a lorry drive by. Launchers and guns
  of 7.62 mm and more are used against vehicles too. (Read in the game's
  config; it fits our ambush test, where a team let a lorry pass in four of
  seven runs.)
- Our dedicated test server crashed three times and hung once in about 14 hours
  of big battles with 500 to 1,200 men (last on 23 December 2026, 21:19), each
  time in the game's own memory management. The cause is not known; see R05 in
  `docs/REVIEW_TRACKER.md`.
- Saving and loading a singleplayer game has not been tested. The general may
  lose track of his squads after loading.
- Off by default as well: `baseLife` (its test has not passed yet) and
  `orderOfMarch` (columns fall apart on the way); see above.

## Using it in Eden (modules)

Both modules are under **Systems (F5) > Modules > AI Commander**.

1. Place an **AI Commander** module and pick the **Side** it commands. Set
   Aggression, the think interval and the support, objective, debug and report
   options.
2. Optionally place **AI Commander Objective** modules where the fighting
   should happen. Set a Name, Radius (m) and Priority (1 for a village,
   2 for a city, 3 for a capital; higher values attract more forces, from 2 on a
   place is scouted before an attack). **Garrison power** says how strong a guard
   the general keeps there while he holds the place (0: he decides). **Base /
   staging area** makes the place a base: a small guard stays, the other groups
   there are his reserve. You need not sync them to the commander module: every
   commander picks up every objective module.
3. Optionally sync a trigger to the commander module to activate it later.
   Deactivating the trigger removes the commander.
4. For a two-sided battle, place a second AI Commander module set to the other
   side. A side has one commander: the settings of a second module for the same
   side are ignored.

The tooltip of each checkbox says what the general does without it. The two Jev
fields do nothing without an extension and a key (see "Jev"). A line
`Jev unavailable` in the RPT log is no error.

**Power** is how strong a group counts: about 1 for each soldier, 3 for an armed
car, 6 for an APC, 10 for a tank or an attack helicopter.

Markers do the same without modules. One whose name starts with `aic_base_west`,
`aic_base_east` or `aic_base_guer` (Independent) is a base of that side, and the one
nearest to the middle of its troops is the headquarters. Markers whose name starts with
`aic_obj` (for example `aic_obj_airfield`) become objectives for every commander: the
marker's text is the name, `_p` and a number in the marker's name set the priority
(`aic_obj_bridge_p3`, otherwise 1.5), and an area marker sets the radius (its larger
half-size).

### Where to put your troops

Place your big armies at bases, not spread across the map: at an
`aic_base_<side>` marker or an objective module with "Base / staging area" ticked.
Give your towns sensible Priority or Garrison power values. At mission start the
general parks the base, so it costs almost nothing. It then draws on the base: it
refills towns, sends attack groups, and uses the base's trucks and helicopters to
move infantry around. You can put several bases near the front lines to shorten
the trips.

What he can do depends on what you give him. Every vehicle needs its crew:

| Place | He uses it for |
|---|---|
| trucks, APCs, transport helicopters | rides for squads. Without them everybody walks |
| mortars and artillery | fire before an assault and in front of his places, smoke, light at night |
| armed helicopters and planes | air strikes. Planes rearm at an airfield he holds |
| transport planes at an airfield he holds | paradrops and flights between two airfields |
| repair, fuel and ammunition trucks | supplying vehicles and aircraft. An ammunition truck also goes to squads |
| recovery vehicles (Bobcat), repair or transport trucks | towing damaged vehicles home. A tank needs a recovery vehicle on tracks |
| a medic in each squad | getting wounded men back on their feet |
| an engineer or explosives specialist in some squads | laying mines at an ambush, clearing the enemy's |
| a UAV operator with a small drone in the backpack | a look at the next target from above |
| empty static weapons in a town or base | his garrison mans them |

### Keeping groups out

To keep a group out of the general's hands, put this in the leader's init:

```sqf
(group this) setVariable ["AIC_exclude", true, true];
```

A drone on a player's UAV terminal is left alone without that.

To let the general command a group but keep it where you placed it (a
checkpoint, a tower), use this instead. It defends there, its men within 40 m, joins
no attack, and nobody is taken from it for another job. Inside a place its side holds
it counts as part of the garrison, but stays where it is. A truck
marked like this gives no rides, runs no errands and tows nothing; a tank does not
move, nor drive to a supply point: the supply truck comes to it. Aircraft are not
meant: they fly support and carry squads as before (one that is to stay on the ground
gets `AIC_exclude`, above). A squad that breaks falls back like any other. It returns to its
post when it is fit again and no enemy is within 500 m of it:

```sqf
(group this) setVariable ["AIC_hold", true, true];
```

When it takes up its positions its men also man the static weapons on its ground. Later a
man of it is sent to an empty one only when he is within 40 m of it.

These variables keep a group out of one thing only. They are set the same way:

| Variable | The group |
|---|---|
| `AIC_noSplit` | stays whole: no teams, no split from a truck or helicopter crew (see "Transport") |
| `AIC_noDynSim` | is never parked or woken (see "Parking with dynamic simulation") |
| `AIC_noCache` | is never stored as data (see "Unit caching") |
| `AIC_noHC` | stays on the server (see "Headless clients") |
| `AIC_keep` | is not deleted when it is empty. On a body or wreck: it is not cleaned up (see "Performance and cleanup") |

Groups led by a player are never commanded. With `excludePlayerGroups`
(default true), groups that contain any player are left alone too. A squad whose
player is dead, or has left the game, stays his for `playerSquadWait` seconds (120;
at least 30 s more than the mission's `respawnDelay`, up to ten minutes): he finds it
where he left it. After that the general takes it over, until a player leads it again.
A man a Zeus controls himself (remote control) counts as a player as long as he
does: his squad keeps what it was doing, gets no new orders, and is commanded again
when he lets go (`leaveZeusMen`).

AIC commands groups that are local to the server or to a connected headless
client, and hands ground groups to headless clients itself (see "Headless
clients"). Groups local to a player's machine (for example spawned by a Zeus
curator) are left alone. In single player and on a server you host yourself, what a
Zeus places is on the server, so the general commands it; set `AIC_exclude` on a
group to keep it for yourself.

## Using it from script

These run on the server only, for example from `initServer.sqf`. Take the lines you
need, not the whole block: its last lines stop the general again. If the side has a
general already, for example from a module, `AIC_fnc_createCommander` returns him
as he is and ignores your settings.

```sqf
// OPFOR general with default settings
[east] call AIC_fnc_createCommander;

// Aggressive BLUFOR general with debug markers and a faster think cycle
private _s = createHashMapFromArray [
    ["aggression", 0.8],
    ["debugMarkers", true],
    ["loopInterval", 20]
];
[west, _s] call AIC_fnc_createCommander;

// Read or change a live commander
private _cmd = [east] call AIC_fnc_getCommander;
if (count _cmd > 0) then {
    hint format ["Stance: %1, own power %2, enemy power %3",
        _cmd get "stance", _cmd get "ownPower", _cmd get "enemyPower"];
    (_cmd get "settings") set ["useArtillery", false];
};

// Add an objective at runtime
[_cmd, getMarkerPos "radio_tower", "Radio Tower", 200, 3, "MARKER"] call AIC_fnc_addObjective;

// Call a fire mission yourself (refuses danger-close targets)
[_cmd, myMortarGroup, getMarkerPos "target", 4] call AIC_fnc_fireMission;

// Make the general think again now (within replanMinInterval of its last cycle),
// for example from a trigger. The reason shows in the debug log.
[_cmd, "alarm at the airfield"] call AIC_fnc_requestReplan;

// Stop the general. Its groups keep their last orders.
[east] call AIC_fnc_removeCommander;

// Verbose logging to systemChat (always logged to the RPT with the [AIC] prefix)
AIC_ns set ["debug", true];
```

### Mod namespace `AIC_ns`

All mod-wide state lives in one global HashMap, `AIC_ns`, created by
`AIC_fnc_preInit` on every machine before mission init:

| Key | Type | Meaning |
|---|---|---|
| `"commanders"` | HashMap side -> commander | the running generals (use `AIC_fnc_getCommander`) |
| `"objectiveModules"` | array | `AIC_ModuleObjective` logics, picked up by commanders created later |
| `"debug"` | bool, default false | also echo `[AIC]` log lines to `systemChat` |
| `"version"` | string | mod version, `"1.0.0"` |
| `"defaultSettings"` | HashMap | the default settings, read only by `AIC_fnc_getSetting` |
| `"jev"` | HashMap | the Jev client state (extension availability, pending requests) |

Further keys are the command table, headless client data, the `"profile"` switch
and caches that functions fill when they need them; `CONTRACT.md` lists every
key and the function that owns it.

Read it with the accessor functions (`AIC_fnc_getCommander`, ...) or with
`AIC_ns getOrDefault [key, default]`. Type `AIC_ns` in the debug console to
inspect everything at once.

**Removed globals (since 1.0.0).** The loose globals of earlier builds no
longer exist and are no longer read. Scripts that used them must switch to
`AIC_ns`:

| Old global (removed) | Replacement |
|---|---|
| `AIC_commanders` | `AIC_ns get "commanders"`, or better `[side] call AIC_fnc_getCommander` |
| `AIC_objectiveModules` | `AIC_ns get "objectiveModules"` |
| `AIC_debug = true;` | `AIC_ns set ["debug", true];` |

The public function API (`AIC_fnc_createCommander`, `AIC_fnc_getCommander`,
`AIC_fnc_removeCommander`, ...) is unchanged.

## Settings

<a id="settings-for-parking-garrisons-and-transport"></a>

Pass any of these in the settings HashMap to `AIC_fnc_createCommander`, or
change them live through `[east, "feints", false] call AIC_fnc_setSetting`.

"In the module" is the name of the field in the AI Commander module.
Settings without a name
there keep their default if the general comes from a module.

To change a setting without a field, start the general from script with your settings instead
of placing his module, or change it once he runs, for example in `initServer.sqf`:

```sqf
waitUntil { sleep 1; count ([east] call AIC_fnc_getCommander) > 0 };
[east, "feints", false] call AIC_fnc_setSetting;
```

This is too late for what he does when he starts, such as `readyFromStart`.

### Settings: the general

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `loopInterval` | 30 | Think interval (s) | Seconds between commander cycles (minimum 5) |
| `replanOnContact` | true | Replan on contact | A group that meets the enemy, or is shot down to `retreatThreshold`, makes the commander run its next cycle early (see "Reacting between cycles") |
| `replanMinInterval` | 10 |  | Least seconds between the end of one cycle and an early cycle (minimum 5) |
| `aggression` | 0.5 | Aggression | 0..1, biases the stance toward attacking |
| `retreatThreshold` | 0.3 |  | Group strength below which the group falls back: a vehicle to its rally point (the nearest place its side holds behind it, else the HQ), a squad to a rally spot (see "Morale, rally points and reaction times") |
| `reserveRatio` | 0.2 |  | Only with `manageGarrisons` off: share of combat power kept back as a reserve to defend HQ (with garrisons on, the garrison of the HQ does this) |
| `excludePlayerGroups` | true |  | Never command groups that contain players |
| `leaveZeusMen` | true |  | A man a Zeus controls himself (remote control of the game or of Zeus Enhanced, whose source was read; not tested in the game together) counts as a player: his squad gets no orders until he lets go, and squads near him are not stored. Off: it is commanded all the time |
| `playerSquadWait` | 120 |  | Seconds a squad is left alone after its player died or left (longer when the mission's `respawnDelay` is); 0 = the general takes it at once |
| `autoObjectives` | true | Auto objectives | Add towns, villages and airports from the map as objectives (off: only modules, markers and bases count) |
| `maxAutoObjectives` | 12 |  | Maximum number of automatic objectives (the ones nearest HQ) |
| `objectiveRadius` | 300 |  | Default capture radius (m) |
| `frontPostures` | true |  | Each part of the front decides for itself: attack where it is strong although the army as a whole defends, hold where the enemy is stronger, pull back from a place that cannot be held (never from a base) |
| `operations` | true |  | The commander fights one operation at a time: a main attack, supporting attacks near it and a reserve, called off when losses get too high (off: the best targets are picked afresh every cycle; no feints, no attack prepared ahead as `keepPressure` does, and attacks do not wait for each other as with `hHour`) |
| `orderDelay` | 1.0 |  | Multiplier on the time planned orders take to reach the groups; 0 = at once (the old behaviour) |
| `commandPost` | true |  | The headquarters is a real place at the general's main base: a tent, a radio mast, a generator and two men. While it is destroyed or taken, orders and reports take at least twice as long (see "The command post"). Off: there is no such place, and nothing to lose |
| `lateReports` | true |  | What a squad sees reaches the commander 15 to 75 seconds later, with a rough position and strength; a squad that is wiped out first has told nobody, and old reports fade (off: he knows at once and exactly) |
| `readyFromStart` | true |  | What the side holds when its commander starts is dug in, mined and watched within two minutes, out of sight of players and only with no enemy within 1 km (what `fortifyObjectives`, `ambushes`, `layMines` and `lookouts` allow). Off: like places taken later |
| `reportToPlayers` | true | Report to players | Send HQ side-chat reports to players on the side |
| `debugMarkers` | false | Debug markers | Draw the commander's view on the map, for all players of all sides |

### Settings: holding places

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `manageGarrisons` | true | Manage garrisons | Distribute groups between owned objectives and bases (off: a reserve defends HQ, see `reserveRatio`, the others attack or patrol) |
| `garrisonPerPriority` | 8 |  | Desired garrison power per point of objective priority (a base's guard is twice this) |
| `garrisonsFitArmy` | true |  | On: an army too small to guard every place it holds guards its base and the most important ones only, and the other squads can attack. Off: every place asks for its full garrison, and a small army may never attack |
| `garrisonMovesPerCycle` | 2 |  | Maximum garrison transfers ordered per cycle |
| `garrisonManStatics` | true | Garrisons man static weapons | Infantry garrisons man empty static weapons in their area |
| `keepGunsManned` | true |  | Needs `garrisonManStatics`. In a place under attack a static weapon whose gunner is dead, or whose squad has left, gets another man within 100 m after about 20 s, and the men for the guns come from different squads. A mortar without a crew gets two men of a squad within 400 m after three minutes when no enemy is known within 500 m, and that twice at most (needs `dynamicSquads`). Off: it stays empty until a squad takes up its positions anew |
| `windowPosts` | true |  | Men in houses take positions from which they see out, and each looks out of his own side of the house; off: the highest positions, everybody faces the same way, a wall or not |
| `rolePosts` | true |  | In a garrison riflemen man the static weapons, a marksman or a rifleman stands sentry, machine gunners and men with launchers get the places towards the enemy, the medic stays inside; off: everybody as he comes |
| `launcherPosts` | false |  | Off for now (see the known limits under "What is new"). An anti-tank man of a garrison goes to a window from which he sees the enemy's vehicle, fires, and takes another one for the next rocket; off: he fires only at what passes his own window |
| `garrisonVehiclePosts` | true |  | Every vehicle of a garrison stands at a post of its own at the approaches of the place, mechanised squads dismount beside their APC (see "Bases and garrisons"); off: a vehicle group holds one road spot on the threatened side |
| `fieldOfFire` | false |  | Off for now (see the known limits under "What is new"). Needs `garrisonVehiclePosts`. At its post a vehicle stands where it can shoot: the spot near by with the most directions to its front free for 80 m, not one behind a house or a hedge. A post with fewer than 4 of 13 free is used last |
| `vehiclePostsFixed` | true |  | Needs `garrisonVehiclePosts`. Those vehicles take their posts once and stay: each has one other post, and goes there only when the threat has stayed on another side of the place for a minute and a half; in a large place three in four cars hold posts instead of patrolling. Off: all of them get new posts whenever the nearest threat is on another side |
| `holdHouses` | false |  | Off for now (see the known limits under "What is new"). A squad in the houses of its own place stands more losses than one in the open. When it breaks it takes the next block of the town, or stays in its houses until the way out is free (see "Morale, rally points and reaction times"); off: it runs like every other |
| `defenceInDepth` | true |  | Squads in a large town fall back block by block under heavy pressure and the reserve can counter-attack lost blocks (see "Bases and garrisons"); off: a squad holds its block until its strength is down to `retreatThreshold` |
| `runToPosts` | true |  | Men on their way to their positions run there also in a fight, unless an enemy is within 60 m; off: they go from cover to cover, which takes twice as long |
| `tradeBlocks` | true |  | Squads sent into a large town trade their blocks before they set out when that saves way (see "Bases and garrisons"); off: first come, first served |
| `spreadGroups` | true | Spread groups | Infantry groups that bunch up are spread out |
| `secondLine` | true |  | Needs `manageGarrisons`. When a place is lost the next one on the enemy's way gets squads from the bases and the rear at once, as many as the lost garrison had, for 20 minutes (see "Bases and garrisons"). Off: each place asks for itself, for the enemies seen near it |
| `plannedWithdrawal` | true |  | An army on the defensive leaves an outlying place in time, before a much stronger enemy is there. The strongest squad covers the others and follows (never from a base; needs `frontPostures`). Off: a place is given up only when it cannot be held any more |
| `earlyAlarm` | true |  | Whoever watches reports an enemy force that comes towards a place or gathers near it: teams in ambush and patrols too (with `postsLookFar` the men at their posts as well), not only sentries and lookouts, and help sets out with the alarm (see "Bases and garrisons"). Off: only sentries and lookouts raise the alarm, and help is sent for the enemies seen within 700 m of the place |
| `postsLookFar` | false |  | Off for now (see the known limits under "What is new"). With `earlyAlarm`: the men at their posts in houses search the ground with field glasses too, up to 1300 m, every 40 s: of each squad the three who see the most of the country |
| `lookouts` | false |  | Off for now (see the known limits under "What is new"). Three men of a garrison near the enemy lie outside the place where they see most of the ground on his side, raise the alarm when he comes and run home when he gets close |
| `huntIntruders` | true |  | A weak enemy inside a place of ours that has raised its alarm, an armed car for example, is hunted: an armed vehicle and a team with launchers go after him from two sides while the others stay at their posts (off: everybody stays at his post) |
| `ambushes` | true |  | A place near the enemy (a place he holds, or where he was seen in the last ten minutes) with three or more squads sends half a squad out to lie in wait at the road the enemy would come by (see "Ambushes, feints and early withdrawals"). Off: nobody goes out, and no mines are laid |
| `layMines` | true |  | An engineer (or explosives specialist) in a garrison that sends out an ambush mines the road with four anti-tank mines (needs `ambushes`). Vehicles of your side are let through |
| `clearMines` | true |  | Enemy mines on a road or in a place of yours, once they are seen or a vehicle has run onto one: vehicles stop short of them (five minutes at most) and a squad's engineer clears them. Mines that a side knows of when its commander starts are left alone |
| `useQRF` | true | Quick-reaction forces | Each held base keeps its best motorised / mechanised group ready as a quick-reaction force for attacks within 5 km (needs `manageGarrisons`; see "Phased assaults, reserves and quick-reaction forces") |
| `qrfMinVehicleGroups` | 2 |  | A base keeps its quick-reaction force only while at least this many motorised, mechanised or tank groups are at home there; a lone APC or armed car joins the attacks instead. Tanks count, but are never the force themselves |
| `qrfKeepTime` | 600 |  | Seconds a group stays the quick-reaction force of its base once it is chosen, also when fewer than `qrfMinVehicleGroups` are left there (0: it loses the job at once) |
| `helpTogether` | true |  | Squads sent to help a place that falls before they are there gather outside with the others and retake it together, or turn round when they are too few (see "Bases and garrisons"; needs `stagedAssaults`). Off: a squad that rides there gets off at the lost place by itself |
| `garrisonLife` | true |  | Where it is quiet, half of each garrison squad is off duty: men sit together beside their building, a pair walks the streets, then they change over. At an alarm everybody runs to his post |
| `garrisonLifeRange` | 1500 |  | `garrisonLife` and `baseLife` are only for places with a player within this many metres (0: for all places) |
| `baseLife` | false |  | Off for now, until its test has passed in the game. On: where it is quiet, the crews of parked armed vehicles sit beside them while the gunner keeps watch, and man them at an alarm or an order. Repairs are done by men kneeling beside the vehicle and take longer the worse the damage is. Only with a player within `garrisonLifeRange`; for the crews also with `useVehicleParks` and `spreadParking` on |
| `fortifyObjectives` | true | Dig in at held places | Garrisons dig in at every place the side holds |
| `fortifyRoadblocks` | true |  | ... with roadblocks on the roads in |
| `fortifyServicePoints` | true |  | ... and a refuel / rearm / repair point at bases and airfields |
| `fortifyMaxObjects` | 400 |  | Most objects one commander builds in a mission |
| `nearReserve` | false |  | Up to four squads that quiet places can spare wait about 1200 m behind the place nearest to the enemy and go in at once when it will not hold or falls (see "Bases and garrisons"). The reserve of an attack also helps a place within 5 km of the one it waits at. Off by default until battles have shown what it is worth |
| `garrisonPatrols` | 3 |  | How many squads hold a place for each one that patrols round it. A place with three to seven squads has one patrol, one with eight has two; with fewer than three all stay in. 0: every second squad patrols, from eight squads on one in four. Tried in no battle yet |
| `gunLossPause` | 300 |  | Seconds nobody is sent to a static weapon after two men were killed or badly wounded at it within five minutes. It ends early when the one who shot them is known to be out of the fight or far away, or when the attack is over. 0: the next man goes after about 20 s, however many have died there. Tried in no battle yet |
| `keepPosts` | true |  | A place that sends squads away sends those without posts first and those who man its static weapons last. When only patrols are left, one comes in and takes over the posts. After an alarm patrols go out again only while at least as many squads hold the place. A squad that turned round for an attack keeps its new posts afterwards when half of its men are at them. An empty static weapon gets a man when it is quiet too, after about half a minute; one that two men could not reach is left alone for ten minutes. Off: distance and kind of squad decide who goes, and the posts of those who left stay empty |
| `takeOver` | true |  | In a place just taken the garrison mans the static weapons the enemy left behind, and digs in as soon as nobody there is shot at and no enemy has been seen within about 300 m of it for two minutes. Off: his guns stand empty until they are cleared away, and digging in waits until the last enemy seen near the place is forgotten, five minutes |
| `settleIn` | true |  | The garrison of a place just taken is named at once: two to four whole squads of those already in it, by its size and by whether the enemy holds another place within 2.5 km. They stay until it is dug in, 15 minutes at most, and take the posts and the guns. All others are free for the next attack from the first minute, and those on foot take no posts, unless the enemy attacks the place. Vehicles are not counted for this garrison (`settleArmour`): they hold a post at the roads until they are needed. Needs `manageGarrisons`. Off: everybody who took it takes posts there for three minutes, then most of them leave |
| `settleArmour` | false |  | One IFV or tank of those that took a place stays with its garrison for 15 minutes, two if three or more are there, longer (30 minutes at most) while the enemy is near. Nothing is fetched for it, and the only one a side has goes on with the attack. Needs `settleIn`. Off: all of them may leave at once |

### Settings: attacking

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `stagedAssaults` | true | Staged assaults | Ground attacks on objectives gather in an assembly area first and come in on a broad front (off: each group attacks as it arrives; `suppressiveFire`, `nightAssaults`, `attackStrengthCheck`, `hHour` and `marchWhileScouting` then do nothing) |
| `attackStrengthCheck` | true |  | Needs `stagedAssaults`. An assault leaves its assembly area only with enough for what is known of the enemy by then. It waits for more, and turns round when none comes (see "Assaults"). Off: it goes in with whoever is there |
| `waitForRest` | true |  | Needs `stagedAssaults`. An assault waits at its assembly area also for squads on foot and vehicles on the road that will be there within five minutes, and goes in with at least half of the force the general planned for it (see "Assaults"). Off: it waits only for squads that ride |
| `hHour` | true |  | The attacks of an operation start together, the supporting ones shortly before the main one, and squads that come by helicopter land when their assault starts (see "Attacks that start together"). Off: each assault starts when its own force is there |
| `steadyAssaults` | true |  | Attacking squads walk in steadily until an enemy is known near them or their goal, then fight their way in from cover to cover (off: they move as under fire from their start line on, also with nobody there) |
| `steadyMarch` | true |  | Squads on a long way keep marching when they are only seen or shot at from far away, and march on after a fight; off: any contact ends the march for good |
| `suppressiveFire` | true |  | The groups on overwatch fire on the defenders while an assault goes in, instead of waiting for a target to show (see "Fire support with the assault") |
| `blockAssaults` | true |  | Assaults take a large town block by block instead of sweeping it from the edge to the middle (see "Phased assaults, reserves and quick-reaction forces") |
| `tanksWithInfantry` | true |  | In towns half of the tanks and APCs go in close behind a squad, the others fire from outside. Armour without infantry stays outside until more infantry comes or the place seems empty (off: vehicles go in by themselves) |
| `armourPairs` | true |  | Tanks and APCs that attack a place stay together in twos: they stand side by side on overwatch or go in behind the same squad, and near the place one covers while the other moves. Tanks carry squads only when nothing else can come (off: each goes by itself, and a tank with seats is one ride among others) |
| `dynamicSquads` | true | Dynamic squads | Squads split into teams to fit vehicles and to flank attacks, then merge again (off: squads stay whole) |
| `useRecon` | true | Reconnaissance | Before attacking an important objective with stale intel, send a small group to watch it first |
| `scoutDrones` | true |  | A man who carries a small drone in his backpack (a UAV operator with a Darter) sends it up before the main attack to look at the place, and in front of a place of yours that expects an attack. It comes back after ten minutes, or when his squad boards or falls back. Soldiers may shoot it down. Two at a time for each side; a side whose men carry none sends none |
| `marchWhileScouting` | true |  | The force sets out for a place far away while the scout still looks at it, and waits for his report at its assembly area (needs `useRecon` and `stagedAssaults`). Off: it stays at home until he has reported |
| `carefulWalkIns` | true |  | A squad sent to walk into a place thought empty gets off its ride 450 m short of it and stops when somebody holds it. The attack on it is then planned against a garrison (see "Attacks"); while the main attack is somewhere else the squad comes back. No squad goes on foot to an empty place behind places the enemy is known to hold when there is no way round them, none sets out past another place that nobody has looked at yet, and none follows alone where the last one broke or died on the way, until a scout has looked or 15 minutes have passed (no scout is sent for that to a place with priority below 2, so a small village can stay empty that long). Off: the ride goes on to the place, and the attack is sized for the few men seen there |
| `carefulCounters` | true |  | A place you have just lost is thought to be held by at least as many as its garrison had, less with time, until a scout has looked at it. A scout goes there before the counter-attack, also to a village (see "Bases and garrisons"). Off: the counter-attack is sized for the few enemies seen there |
| `frontTownsFirst` | true |  | A town that lies behind another one the enemy holds does not become the main attack before that one, also when it scores better or a squad is on its way there already. It can be a supporting attack at the same time |
| `knowEnemyBases` | true |  | The commander knows where the enemy's main base is when the mission marks it on the map (`aic_base_<side>`), not who is in it. Lookouts, ambushes and guns face it from the start and vehicles keep clear of it (see "Bases and garrisons"). Off: he learns where the enemy is only from sightings and objectives |
| `keepPressure` | true |  | The next attack is prepared while the first town is being cleared and leaves as one force when it falls. After a success without heavy losses it follows after a minute at most, and worn squads rest longer in the place they took (see "Attacks"). Off: the reserve goes in as soon as an attack goes well, and the whole army pauses for five minutes after it |
| `briefWhileHolding` | true |  | The squads that hold a town they have just taken hear in those 3 minutes what comes next, and set out when they are over. Its garrison is chosen first and stays. Nobody is told while the enemy attacks the town. Off: the delay of their order (`orderDelay`) begins only when the 3 minutes are over |
| `feints` | true |  | While the main attack of an operation is on its way, one or two squads that can be spared show themselves at another enemy place, fire at it and do not go in. That is meant to send the enemy's reserve the wrong way; it has not been shown yet that it does (needs `operations`) |
| `pursuit` | true |  | When a place is taken and the enemy is seen leaving it, up to three groups of armed vehicles, if together they are strong enough, go after him, 1.5 km and seven minutes at most |
| `secureCaptured` | true |  | After a capture two squads search the buildings, those where the enemy was seen first. The defence faces the way he went, and worn-out squads are relieved by a fresh one from a base and go back for new men |
| `nightAssaults` | true |  | Staged assaults on towns wait for the night when it is less than 30 minutes away and at least half of the attackers have night vision |
| `blackout` | true |  | At night vehicles near the enemy drive without lights |
| `handFlares` | true |  | At night a squad in a fight that is mostly without night vision sends up flares over the enemy, six for a night |
| `arriveTogether` | false |  | Needs `stagedAssaults`. Groups that would be at the assembly area long before the others, vehicles above all, set out later, and vehicles wait there out of sight of the place (see "Assaults"). Off until it has been compared in whole battles |
| `passTheTown` | false |  | Needs `briefWhileHolding` and `manageGarrisons`. A fresh squad still outside a town just taken goes on at once when those inside are the garrison the town wants. Off: it walks in first and holds the town with the others. With `settleIn` on, squads still on their way in are free anyway once the garrison is named; this setting then counts only where no squad on foot was named |
| `spareTroopsAttack` | false |  | On: troops that no place needs as its garrison join the attacks instead of waiting in a town (see "Attacks"). Off: a fixed share of the army stays back, whatever the places need |
| `wholeSquads` | true |  | The teams of a squad that was split for an attack are one squad again soon after the town has fallen, once they are out of the fight. Full squads go to the next attack before those that have shrunk to five men or fewer, and a team does not go without the other one if that is near and free. Off: teams count as whole squads and find together some minutes later |
| `walkRound` | true |  | Squads on foot on a long march go round the places the enemy is known to hold (off: they walk straight past them) |
| `safeAssembly` | true |  | Needs `stagedAssaults`. An attack gathers on a side of its target that can be reached without coming past other places the enemy holds or through the target, and squads on foot go round the target on their way there (`walkRound`) (off: only the assembly area itself keeps away from them) |
| `repairBeforeAttack` | true |  | An armed vehicle that needs a repair and can get one is not sent into a new attack before, nor used as a ride, for ten minutes at most (off: it goes along damaged) |

### Settings: artillery and air support

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `useArtillery` | true | Use artillery | Allow artillery fire missions, smoke and illumination (off: the guns get no fire orders) |
| `artyCooldown` | 120 |  | Seconds between fire missions, of each battery (with `firePlan` off: of the side; an answer to the enemy's guns does not count) |
| `firePlan` | true |  | Every battery has its own turn, all of them fire before an assault, the fire lifts when it goes in, and the ways into your places are planned targets (see "The fire plan"). Off: one battery fires per `artyCooldown` |
| `gunsMove` | true |  | Guns that fire are located within a minute and shelled by the enemy's guns, so batteries change position after every fire mission with high explosive (not after smoke or flares, and not while no enemy has guns): vehicles drive on, mortar crews carry their mortar (see "Enemy air defences and guns"). A battery answers the enemy's guns only when no assault waits for its fire or its smoke. Off: this commander's guns stay where they are and do not answer the enemy's |
| `gunsLeaveAtOnce` | false |  | Off for now (see the known limits under "What is new"). Needs `gunsMove`. A battery that has fired before an assault changes position at once; the smoke for the assault comes from another battery, with a single one later or not at all. Off: the battery waits for the smoke where it fired from |
| `useSmoke` | true |  | The guns lay a smoke screen on the near edge of the objective as an assault goes in, and in front of a squad that breaks (needs `useArtillery` and a battery with smoke rounds) |
| `useIllumination` | true |  | At night the guns fire illumination for infantry without night vision: over the objective of an assault going in, and over the enemy at a place of ours under attack (needs `useArtillery` and flare rounds) |
| `useAir` | true | Use aircraft | Use helicopters and planes: CAS, rides, paradrops and airlifts (off: they get none of these jobs) |
| `airCooldown` | 180 |  | Seconds between new CAS sorties (an aircraft already up goes straight on) |
| `casSkill` | 0.8 |  | Air crews on CAS are raised to this skill where lower (-1 leaves them) |
| `gunshipsKeepAway` | true |  | Attack helicopters fight from a side away from the enemy's other places and vehicles, fly round them and turn away outwards (off: straight in, at most 40 degrees to one side, only anti-air counts) |
| `gunshipsGoHome` | true |  | A gunship that is badly hit, out of ammunition or low on fuel breaks off and flies to its base at once. Off: it goes on, then circles until ten minutes after its order |
| `gunshipsWithAssault` | true |  | Aircraft strike at the place an assault goes in at before all other targets, and helicopters are kept for it at first (off: always at the strongest enemy known, wherever he is) |
| `airDefenceFirst` | true |  | The commander remembers known anti-air weapons. One that keeps his aircraft away, or stands near his next target, is shelled first (or attacked on the ground); helicopters and planes go in when it is destroyed or held down (see "Enemy air defences and guns"). Off: aircraft only stay away from anti-air weapons seen in the last few minutes |
| `planesWait` | true |  | A plane on the ground without a job stays parked until it gets one (off: its AI pilot starts up and taxies off by himself, and may wreck it) |
| `gunsKeepReserve` | true |  | While an assault is forming up, the guns that reach its place keep their last six rounds of high explosive each for the fire before it; only enemies near a place of ours get those too. Off: they fire at whatever is seen until nothing is left |

### Settings: transport

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `useTransport` | true | Use transport | Infantry ordered far away get a vehicle ride (off: they walk; no paradrops or airlifts either) |
| `splitPassengers` | true | Split passengers from crews | Passengers placed in the same group as a helicopter or truck crew get a squad of their own (group variable `AIC_noSplit` opts a group out). With an armed vehicle on the ground they stay one group, a mechanised squad; that goes for the BTR-K, BMP and Stryker too, whose gun was not seen before. Place the squad as a group of its own if it is to act without the vehicle |
| `transportMinDistance` | 1200 |  | Infantry orders farther than this (m) look for a transport |
| `transportSearchRadius` | 4000 |  | Maximum distance (m) between the infantry and a candidate transport |
| `ridesForAttack` | true |  | Needs `useTransport`; the truck near the front needs `manageGarrisons` too. While an attack needs the trucks (ten minutes per operation at most) none goes for wounded who can wait, or tows; the squad with the longest way rides first; an empty truck on its way home takes the next squad; free trucks drive to the squads that attack next and pick up those on the march; help for a place of its own under attack comes before all of that; in calm times one truck (two of four or more) stands near the front |
| `transportWaves` | true |  | Only with `walkFirst` or `ridesForAttack` off: a squad with more than 3 km to its attack waits for a vehicle to come back when that is faster than walking |
| `orderOfMarch` | false |  | Leave it off for now: in five test battles the columns of this version lost 22 of their 42 vehicles on the way to an attack, and those drove on alone. A better version is written, but it has not been tried in the game yet (see "Phased assaults, reserves and quick-reaction forces"). When it is on, the squads of an attack get on at one loading place and its vehicles go there in a column, armour first, with fixed distances; empty trucks drive home together (off: each vehicle sets out by itself as soon as it is loaded) |
| `safeRoads` | true |  | Vehicles with a long way to go drive round the places the enemy holds. If no road leads round them, squads get off before the enemy and walk the rest (off: everybody takes the shortest road) |
| `shutRoads` | true |  | Needs `safeRoads`. If every road to an attack leads past another place the enemy holds, tanks, APCs and gun cars do not drive past him: they assemble where the road is still safe, or the commander uses them for something else (off: they drive on) |
| `heliTransportDistance` | 3000 |  | Beyond this distance (m), helicopters are preferred (if `useAir`) |
| `heliHotLanding` | true |  | Transport helicopters land fast near the enemy: low, no hover, out and gone at once (see "Helicopter insertions: fast landings and fast rope") |
| `safeFlights` | true |  | Transport helicopters fly round every place the enemy holds, the town they attack too, and do not pick up a squad with the enemy in sight (off: only places well away from the pickup and the landing zone are flown round, and a squad is picked up unless an enemy is known within 400 m) |
| `useFastRope` | true |  | Fast-rope squads in where a helicopter cannot land |
| `fastRopeUseAce` | true |  | Use ACE3's fast rope when ACE is loaded and supports the helicopter |
| `useParadrop` | true | Paradrops | Transport planes at a held airfield drop squads by parachute on long trips (needs `useAir`) |
| `paradropDistance` | 3000 |  | Least trip (m) for a paradrop (at least 1000) |
| `useAirlift` | true |  | Fly squads between two held airfields on long or island-crossing trips (needs `useAir`) |
| `airliftDistance` | 6000 |  | Trips longer than this (m) go by plane; shorter ones only when they cross water |
| `hiddenPickup` | true |  | Nobody waits for a vehicle or gets in where a place the enemy holds looks on from less than 700 m from its edge: the squad goes on foot until it is out of sight and is picked up there (see "Phased assaults, reserves and quick-reaction forces"). Off: only enemies known within 400 m keep a vehicle away |
| `walkFirst` | true |  | A squad that gets a lorry from more than 300 m away sets off on foot at once and is picked up on the march, and nobody stands waiting until a lorry is free (see "Phased assaults, reserves and quick-reaction forces") |
| `dropBehind` | true |  | Trucks and APCs that bring squads to an attack stop behind its assembly area as seen from the place, and the assembly area is not moved nearer to the enemy to get into cover (see "Assaults"). Off: they stop on the side they come from, which can be the edge of the place |
| `dropsApart` | true |  | Trucks and APCs set squads down at least 60 m from each other, and not within 150 m of a place where shells have killed men of the side in the last three minutes: one on its way there stops short, and the squad walks the rest. Where a hill or a dip within 300 m hides the truck from the place that is attacked, it stops behind that. In a battle with 1,200 men 7 men were killed within about 100 m of such a point in 46 minutes, 50 in 31 minutes of an earlier battle without it (one battle each, and other things had changed in between; the hill or dip was not yet looked for). It costs about 90 m more to walk per ride. Off: several vehicles may stop at the same point |
| `safeWaiting` | true |  | Needs `safeRoads`. If every road leads past the enemy, errands and drives home wait until one is open, and armed vehicles wait and squads get off where he does not see their truck, or 700 m from the edge of the place (off: they drive on, squads get off on the road 300 m from its edge) |

### Settings: vehicles and supply

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `useVehicleParks` | true | Vehicle parks at bases | Vehicles that are not on guard are parked: at bases, and trucks in towns and villages too (off: armed vehicles at a base stand at its approaches like those of a town) |
| `spreadParking` | true |  | Parked vehicles are spread over the place on small sites (by buildings, along streets, in short rows) instead of standing in one motor pool |
| `freeStuckVehicles` | true |  | A vehicle stuck on something small (a runway light, a bollard) backs off; if that does not help and no player is within 200 m, it is set on clear ground beside it, at last on the nearest road |
| `vehicleRecovery` | true |  | Disabled vehicles are towed to a base once it is safe, repaired there and used again |
| `supplyPoints` | true |  | Supply trucks have fixed spots at their base; ground vehicles that run low drive to them, and to fuel stations and service points, instead of waiting for a truck (the spots need `useVehicleParks` and `spreadParking`) |
| `useSupplyTrucks` | true | Use supply trucks | Repair, fuel and ammo trucks are sent to vehicles that need them (off: they only serve vehicles that come to them, see `supplyPoints`) |
| `limitedSupplies` | true |  | Every base has a store of fuel, ammunition, spare parts and replacements. Supplies from outside reach only the main base; trucks take them on to the others, not along a road with enemies near it. What counts is the road that is driven, not the straight line between the bases. A side with one base has no convoys (see "Start here"). Off: bases never run out |
| `supplyDepots` | true |  | Stacks beside the supply spots of a base show how much ammunition, fuel and spare parts it has in store. They can be blown up, and who takes the base gets the rest (needs `limitedSupplies` and the supply spots, so `useVehicleParks` and `spreadParking`). Off: nothing to be seen, and each side has a store of its own at a base, 70 % full when it takes it |
| `supplyMortars` | true |  | Ammunition trucks drive to manned mortars that are low on high explosive or out of smoke shells; inside a held base they are filled up from its store, not while they fire or change position (off, or with `useSupplyTrucks` off: a mortar only has its first load) |
| `convoyEscorts` | false |  | Off for now (see the known limits under "What is new"). Needs `limitedSupplies`. An armed vehicle of the main base drives ahead of a supply convoy. In an ambush it stays and fights while the truck turns round. For the next 45 minutes convoys whose road leads past that place take another one, or go there only with an escort when there is none |
| `carefulTrucks` | true |  | Supply trucks at an aircraft: one place each, 15 km/h on the last 50 m, clear of wings, rotor and nose, and they wait for their turn (off: all drive at full speed to the nearer side of it) |

### Settings: the men

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `useMorale` | true | Morale | Groups have morale: losses and a fallen leader shake them, shaky groups get no new attacks, broken groups fall back to a rally point (see "Morale, rally points and reaction times") |
| `recoverBroken` | true |  | A broken squad falls back to a rally spot (a held place within 1.5 km, else about a kilometre from the threat), gathers for two minutes, and is picked up and taken home to the nearest base (see "Morale, rally points and reaction times") |
| `fallBackTogether` | true |  | Squads that break in the same fight gather at one spot and what is left of them becomes one squad there (both need `recoverBroken`); their neighbours cover them with fire while they leave (see "Morale, rally points and reaction times"); off: each falls back alone |
| `teamsGoHome` | true |  | Men sent out from their squad (an ambush, lookouts) who have had enough go back to it (see "Morale, rally points and reaction times"); off: they fall back about a kilometre on their own |
| `crewsGoHome` | true |  | A crew that has lost its vehicle (pilots, drivers, tank crews of up to four men) goes home like a broken group and takes no part in attacks until it has a vehicle again (needs `useMorale` and `recoverBroken`). Off: it fights on as infantry |
| `replaceLosses` | true |  | A group back at a base after a recovery gets its dead replaced by new men of its original classes, as long as the base has men in store (`limitedSupplies`) |
| `replaceLossesPerHour` | 24 |  | Most men a base replaces in an hour |
| `surrender` | true |  | A broken squad that is surrounded by a much stronger enemy and out of ammunition gives up. The prisoners are driven to one of the enemy's bases, or freed when their own side gets to them (see "The wounded, ammunition and prisoners"). Off: nobody gives up |
| `woundedCare` | true |  | Many hits that would kill a man leave him badly wounded instead. A medic gets him on his feet; without one he is bandaged, carried to the road and fetched by a truck (see "The wounded, ammunition and prisoners"). Off, or with ACE medical loaded: such a hit kills |
| `woundedPoint` | true |  | Needs `woundedCare`. The wounded of a fight are carried to one place behind it (up to 600 m), where one truck takes several of them. Off: they are carried to the nearest road and a truck comes for each place where one lies |
| `woundedSearch` | true |  | Needs `woundedCare`. A badly wounded man with nobody near him gets a helper from farther away: from his own squad up to 250 m, from one that holds, patrols or waits up to 400 m, when no enemy is known near by. Off: only men within 100 m look after him |
| `squadAmmo` | true |  | Squads run low on ammunition: they fill up at a base or supply point, or a truck brings it. Without any they are not sent to attack (see "The wounded, ammunition and prisoners"). Off: nobody looks at their ammunition |
| `ammoBeforeAttack` | true |  | A squad with little ammunition (below 40 %) is filled up at the assembly area before its attack goes in, and in a town it has just taken (below 70 %). The attack waits for the truck within its usual limits; if none can come, the squad goes in behind the others when there are two or more of them. Needs `squadAmmo`. Off: trucks go only to squads that hold, patrol or wait |
| `backInTheFight` | true |  | A beaten squad that has at least three quarters of its men (four or more) at the rally spot, mostly because others have joined it, need not go home: the general may use it from there. If the place it fell back from is ours by now it goes there. Nobody waits for a vehicle when the edge of the base is less than 800 m away (needs `recoverBroken`; see "Morale, rally points and reaction times") |

### Settings: speed and cleanup

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `manageDynSim` | true | Manage dynamic simulation | Park idle groups with dynamic simulation and wake them when needed |
| `dynSimWakeRange` | 1000 |  | A parked group wakes if an enemy is within this many metres of its leader |
| `dynSimDistance` | 0 |  | If greater than 0, sets `"Group" setDynamicSimulationDistance` at commander start (the engine default otherwise) |
| `cacheDistance` | 2500 |  | Needs `manageDynSim`. Parked squads this far (m) from every player and enemy are stored as data, their men come back at 0.75 x this distance; 0 = off (see "Unit caching") |
| `openingSlice` | 0.05 |  | Seconds of a commander's first orders in one frame. With a large army all of them in one frame would stop the server for a moment. 0: all in one frame |
| `garrisonHoldPath` | true |  | Garrison men who reached their spot hold it without pathfinding until the group is engaged or ordered (see "Garrison pathfinding") |
| `useHeadlessClients` | true | Headless clients | Hand ground groups to connected headless clients, so their AI runs on other CPU cores (see "Headless clients") |
| `manageCleanup` | true | Manage cleanup | Delete empty commanded groups, and old bodies and wrecks of the side |
| `cleanupDelay` | 300 |  | Seconds a body or wreck must have been dead before it is deleted |
| `cleanupPlayerDistance` | 500 |  | Nothing is deleted while a player is within this many metres |
| `cleanupMaxPerCycle` | 20 |  | Maximum bodies and wrecks deleted per commander cycle |
| `cycleSlice` | 0 |  | Seconds of its own a commander's cycle has in each frame (at most 0.05; try 0.005). All scripts of a mission share 3 ms a frame, so in a fight of a hundred groups a general can take many seconds to think. With this he takes his own time and is done sooner; the frames in which he thinks get longer by it, some by the longest step. 0: he shares the 3 ms |

### Settings for Jev

| Key | Default | In the module | Meaning |
|---|---|---|---|
| `jevEnabled` | true | Use Jev decision model | Ask the Jev decision model for judgment calls (module checkbox `UseJev`) |
| `jevWeight` | 0.6 | Jev weight | 0..1, how far the general follows the advice: 0 = ignore, 1 = follow fully (module attribute `JevWeight`) |
| `jevMinConfidence` | 0.3 |  | Answers below this confidence are ignored |
| `jevInterval` | 0 |  | Seconds between batches of questions (0 = every commander cycle, `loopInterval`) |
| `jevModel` | `jev-latest` |  | Model name sent to the API |
| `jevMaxPerMinute` | 30 |  | Rate guard: requests per minute on the whole server, all commanders together |
| `jevHoldMax` | 900 |  | Seconds the advice can hold back new attacks; then the general decides without it for 10 minutes (0 = no limit) |

## Large armies and speed

<a id="large-armies-parking-garrisons-and-transport"></a>

How groups that nobody needs right now are parked, what is cleaned up, and headless
clients.

A general can command far more groups than the server could normally simulate.
Groups with nothing important to do are parked. When the general needs them,
it wakes them up and moves them where they are needed: on foot, by truck, by APC
or by helicopter. When they arrive and settle into a garrison, it parks them
again.

### Parking with dynamic simulation

With `manageDynSim` on, the commander turns on Arma's dynamic simulation
system (`enableDynamicSimulationSystem true`) and switches it on or off per
group with `group enableDynamicSimulation`. A parked group is frozen by the
engine while no player is near it, so it costs almost no server time: no AI
thinking, pathfinding or physics. Hundreds of parked soldiers in towns and
bases cost little more than empty buildings. Players who come close still see
a normal, live garrison, because the engine wakes the group for them.

Each cycle the general parks a group when all of these hold:

- its task is IDLE, DEFEND or PATROL,
- it has arrived: it is within 100 m of its task position, or within 1.5 ×
  the objective radius of it with no waypoints left or more than 120 s into
  the task. A group still marching to a distant town is never parked on the
  way,
- infantry defending a town have finished moving into their building
  positions (or their time to walk there is over: one and a half minutes plus
  a second per metre), so nobody freezes in the street,
- its leader is not in COMBAT, and no enemy is near: no known contact and no
  enemy unit within `dynSimWakeRange` (surrendered or captured units don't
  count),
- it is not the last patrol of its place that is awake: one always stays awake
  as the eyes of the garrison. (A place without a patrol may be parked as a whole,
  see `garrisonPatrols`.)

It wakes a group when:

- it gets a moving task (ATTACK, REINFORCE, RETREAT, SUPPORT or a transport
  task), or
- a known enemy contact or threat cluster comes within `dynSimWakeRange`, or
- an enemy unit comes within `dynSimWakeRange` of its leader. Parked groups
  are blind, so the general checks for nearby enemies for them.

Every order goes through `AIC_fnc_issueOrder`, which wakes the group first, so
a parked group never gets an order it can't carry out. Fire missions and CAS
taskings wake the artillery or helicopter group first as well. Parked groups
are never treated as "stuck" by the order monitor. Helicopters in the air
are never parked. `AIC_fnc_removeCommander` wakes all its groups again, and a
group that leaves the general's command (excluded, joined by a player, changed
side, now local to a player's machine) is woken when it is released.

To keep a group out of this, for example a group whose dynamic simulation you
set yourself, set this variable on it:

```sqf
_myGroup setVariable ["AIC_noDynSim", true];
```

AIC then never parks or wakes that group, and `removeCommander` leaves its
setting alone. The general still commands it.

### Unit caching

A parked squad far from everybody still exists: the engine syncs it and
keeps its objects. Caching goes further. An infantry squad that is parked,
idle or garrisoned in place, calm for 5 minutes, and has no player, no
hostile unit and no known enemy within `cacheDistance` (2500 m) for 2
minutes, is stored as data: every man but the leader is deleted, with his
class, loadout, position, direction, damage, skill, training (medic,
engineer), rank and stance kept in the group record. The leader stays (frozen,
damage off), so the group, its
home and its orders stay valid and the planner keeps counting it at full
strength. Its stored men count as well when it is decided who holds a place, and
when losses are replaced and ammunition is filled up; nobody else gets their
rooms. When men of it are needed (for an ambush, as lookouts, to clear mines, for a
gun or a vehicle without a crew), it is brought back first. A team that was out
finds its squad again when it has been stored meanwhile.

The men come back where they stood the moment a player, a hostile unit or a
known enemy is within 0.75 x `cacheDistance`, or anything wakes the group
(an order, an alarm, the general's release). A watcher checks players and
hostile aircraft every 5 s between the cycles, so a helicopter cannot fly in
on a half-empty town. A squad on a headless client is taken back to the
server first. Vehicles, crews, patrols and groups with a player are never
cached, nor is a squad in which a man other than the leader has a variable name in
Eden: a mission that asks `alive officer1` would take him for dead. Men your
script only gave an event handler or an action are not recognised. To keep such a
group out of it:

```sqf
_group setVariable ["AIC_noCache", true];
```

### Garrison pathfinding

Pathfinding is one of the most expensive parts of a soldier's AI, and a man
in his window has nowhere to walk. Once a garrison man on foot reaches his
spot, AIC switches his pathfinding off (`disableAI "PATH"`); he still turns,
aims and shoots. The squad leader keeps his. Everybody gets it back at once
when the group is engaged (an enemy seen, a hit, fire nearby, a man killed),
gets any new order, leaves the general's command or is handed to a headless
client. After two minutes of calm the men still at their spots are
held again; a man who moved during the fight goes back to his spot first. Turn it
off with `garrisonHoldPath` false.

### Performance and cleanup

The 30 s commander cycle is a deliberate planner. Everything that is a
reaction uses engine event handlers instead, which cost nothing until the
event happens. Each commanded group gets them once
(`AIC_fnc_attachGroupEHs`, group variable `AIC_ehAttached`):

- group `EnemyDetected`, and unit/vehicle `Hit` and `FiredNear` (hostile
  shooter): a parked group wakes the instant it meets the enemy, and its
  record is stamped (`lastEngaged`) so it stays awake for 120 s. With
  `replanOnContact` on, a fresh contact also asks for an early cycle (see
  below);
- unit `Suppressed` (a hostile bullet passes within some 6 m, from any
  distance): a scout shot at from far away falls back, and a squad shot at in
  the dark gets a flare. It counts as no hit (`lastPassed`): a stray bullet
  calls off no pickup and starts no assault;
- group `UnitKilled` and vehicle `MPKilled`: the kill time is stored on the
  body or wreck (`AIC_killedAt`) and it is queued for cleanup (bodies only
  while their group is still commanded, so AI of a group that left command
  are never deleted by AIC);
- group `Empty`: the empty group leaves the commander's group list and is
  deleted at once (where it is local, otherwise on its owner). Its record is
  dropped at the start of the next cycle, never inside the handler, because
  the commander cycle may be paused in the middle of reading the records.

`AIC_fnc_cleanupCycle` runs after `monitorOrders` and deletes bodies and
wrecks of the commander's side that have been dead longer than
`cleanupDelay`, with no player within `cleanupPlayerDistance`, at most
`cleanupMaxPerCycle` per cycle.

To keep a body, wreck or group (a set piece, an intel item on a corpse), set
`AIC_keep`. For a weapon that lies beside a body, set it on the body: a marked
body is never deleted, but when a body goes, Arma itself deletes the weapon
beside it too, even a marked one (seen in one test run). That the weapon beside
a marked body stays has not been tested:

```sqf
_wreck setVariable ["AIC_keep", true];
```

### Headless clients

Arma runs every script and most of a unit's AI (pathfinding, combat, driving)
on one main thread of the machine the unit is local to. A headless client is
an extra Arma process without graphics; groups local to it are simulated
there, on its own core. With headless clients connected, AIC hands its ground
groups to them and keeps the planning on the server:

- `AIC_fnc_hcBalance` (each cycle, before the intel is gathered)
  moves INF, MOTOR, MECH and ARMOR groups that are local to the server to the
  headless client running the fewest units, at most 16 groups per side and
  cycle. Air, artillery, statics, boats, transport crews, supply and recovery
  vehicles, squads with men off duty, vehicles in a column and groups on a ride stay
  on the server. A squad also stays while its launcher operator is assigned a
  target or holds fire between posts.
  A group with `AIC_noHC` set stays too.
  When a headless client leaves, the engine gives its groups back to the
  server and AIC hands them out again. After every change of machine the men of
  a garrison are halted at their positions again, and a squad on the march is
  put back on it, as soon as the new machine has them (at most one cycle later
  when they come back to the server).
- Orders still come from the server. Every argument-local command AIC gives
  (`setBehaviour`, `doMove`, `orderGetIn`, `land`, ...) goes through
  `AIC_fnc_do`: run at once when the group is local, otherwise sent to its
  owner. Only the commands in `AIC_fnc_cmdTable` can be sent, and a headless
  client accepts them only from the server.
- AI knowledge exists only where a unit is local, so every 10 s each headless
  client reports what its groups' leaders know (the hostile targets they know,
  the last-seen time, the nearest enemy) and the server's intel uses that for
  them. Their engine events (contact, hits, losses, an emptied group) are
  forwarded to the server the same way.
- Squads on a headless client are not split into fire teams or merged
  with squads on another machine (the server's squads still are). A squad whose
  men are needed one by one (an ambush, lookouts, mines to clear, a crew for a
  towed vehicle, prisoners) comes back to the server first and stays there for
  three to five minutes.

To use it, place playable Headless Client entities (Eden: Systems > Logic
Entities > Virtual Entities > Headless Client), allow them in the server
config (headless clients count toward `maxPlayers`), and start one Arma
process per slot with the mod loaded, one after the other (a client that
connects while another still loads the map can give up):

```
headlessClients[] = {"127.0.0.1"};
localClient[] = {"127.0.0.1"};
```

```bash
arma3server_x64.exe -client -connect=127.0.0.1 -port=2302 -password=<server password> -mod=@aic
```

A mission whose `CfgRemoteExec` is in whitelist mode must also allow
`AIC_fnc_execCmd`, `AIC_fnc_groupEvent` and `AIC_fnc_hcReport` (the mod allows
them itself otherwise). Without headless clients, and in singleplayer,
everything runs on the server.

## Holding places

What a base, town or village gets when the general holds it.

### Bases and garrisons

With `manageGarrisons` on, every ground group belongs to a **home**: an owned
objective or a base. A town's garrison is the groups whose home is that town.
Each garrisoned objective has a **desired** garrison power:

- an objective module's `Garrison` attribute, if it is greater than 0,
- otherwise `priority × garrisonPerPriority`: with the default of 8 a village
  wants a squad, a city two and a capital three,
- a base wants two squads, `2 × garrisonPerPriority`,
- plus half the power of enemy threat clusters within 1500 m.

An army of a few squads cannot do that and attack as well. When its places want
more than the share of the army that stays back anyway (see "Attacks"), only the
most important ones get a garrison: first those with a `Garrison` attribute, then
bases, then by priority, until that share is used up (`garrisonsFitArmy`). Two places
that lie inside each other are guarded by the same squads. A place where an enemy
shows up still gets help.

Everything above the desired power is **surplus**. Surplus is what the general
can send elsewhere.

There are three kinds of bases:

- **`BASE_HQ`**: every commander has an implicit base at its HQ.
- **Base markers**: map markers named `aic_base_<side>...`, where `<side>` is
  `west`, `east`, `guer` or `civ`, for example `aic_base_east_airfield`.
  Each marker becomes a base for that side's commander only.
- **Objective modules with `IsBase` ticked**: the module's `Garrison`
  attribute sets the guard size there.

Each cycle the garrison system:

1. Gives every homeless group the nearest owned objective or base within
   1000 m as its home, otherwise `BASE_HQ`. Only at the start of the mission, a
   combat group farther away than that keeps the post you placed it at instead
   (see "Attacks"). This also runs right before the attack planner, so even on
   the first cycle town garrisons are known and not stripped for attacks. An
   idle group that is not at its home is sent there.
2. Looks for owned objectives below their desired power, for example a town
   whose troops were sent to an attack, or one that enemies are approaching.
3. Picks donor groups to refill them. It takes groups from bases first, then
   from the objectives with the largest surplus, then from the nearest ones.
   It never strips a garrison below its own desired power, and it never takes
   from an objective that has enemies within 1500 m.
4. Wakes each donor, orders it to DEFEND the town that needs it, and makes
   that town its new home. When the donor arrives and settles in, it is
   parked again. At most `garrisonMovesPerCycle` transfers are ordered per
   cycle, and a group that just moved to a new home stays there for at least
   10 minutes before it can be moved again, so short-lived threats don't make
   garrisons swing back and forth. Vehicles of a garrison that are away on a
   transport ride still count for their home, so lending a truck doesn't
   trigger a refill.

Infantry on DEFEND take real positions. A squad on foot runs to its place, and
from 350 m away every man goes straight to his own position:

- Each squad gets a **sector** of the town, the slice the other defenders
  cover least, so several squads spread around the place instead of stacking
  in its middle. The first squad takes the threatened side.
- A **large town** is divided into **blocks** 130 m wide. Every squad gets a
  block of its own while there are free ones, then a second squad joins the
  first on each. The first squads spread evenly over the town, later ones fill
  the gaps, and with a threat known its side fills first. Two objectives that
  overlap, such as a town and the HQ inside it, share the blocks, so their
  squads do not stack up. Before they set out, squads trade blocks when that
  saves way (`tradeBlocks`), so they do not walk past each other. A squad takes
  its positions within 80 m of the middle of its block.
- In a house every man gets a place he can **see out** of (`windowPosts`): high up
  and towards the side his squad watches, the next one out of another side of the
  house. Houses with nothing but walls in front of the men come last. When the
  alarm comes from a side a man cannot see, he keeps watching his own.
- **Who gets which place** goes by what he carries (`rolePosts`): riflemen man
  the static weapons, the marksman is a sentry on a roof, the machine gunner and
  the men with launchers get the first place of a house, towards the enemy, and
  a rifleman or the medic the one behind.
- **A tank on the next street** is on nobody's side of the house. With
  `launcherPosts` (off for now, see the known limits under "What is new"), when an armed
  vehicle was seen in the last minute within 500 m, one man of a squad with a
  launcher goes to the nearest free window or roof within 60 m that has a clear
  line to it, or takes aim at once if his own has. After his
  shot, or after 25 s in its view without one, he ducks and looks for another
  place. He alone holds fire on the way and while the commander searches for a
  free post. If a window proves unreachable, the next search skips it. He can
  fire again once he sees the vehicle from his new post and the squad allows it.
  If the search stops for a minute or the target is destroyed, he returns to his usual
  orders. Smoke blocks his view. This requires a squad on the server with no
  known enemy soldiers within 60 m of him.
- When the enemy is there while the men are still on their way to their windows
  and roofs, they **run** there (`runToPosts`) instead of creeping from cover to
  cover, unless he is within 60 m of them.
- A **large place with few houses** (an airfield: more than 200 m from its
  middle to the edge) is
  held in layers. The commander reads the place once: how far out the houses
  stand, which roads come in, where the open ground on the ring is. Each squad
  then gets a **post** of its own on its sector: most squads in the **belt** a
  little over halfway out, every fourth squad in the **core** as the reserve. A
  squad takes its positions within 80–150 m of its post. A village is still
  one area. Houses you have put there in the editor count like those of the map.
- Up to half of the group mans empty, armed static weapons in the area. During an
  attack another man takes over a gun whose gunner is dead or gone (`keepGunsManned`),
  and when it is quiet too (`keepPosts`). A gun at which two men were hit within five
  minutes is left alone for five (`gunLossPause`). In a town just taken the guns the enemy
  left behind are manned as well (`takeOver`).
  Who stays in a town just taken is settled at once (`settleIn`): two to four squads
  of those in it, the worn ones first. The others take no posts there and are free
  for the next attack.
  With `settleArmour` on, one or two of the armoured vehicles stay too, against the counter-attack.
  Mortars are left alone.
- A squad of four or more posts one **sentry**, seven or more two, in the
  highest position of the buildings at the edge of its ground on its sector
  (a tower or a roof beats the cottage next to the post), or on high ground
  with trees when there is no building. Sentries watch outward, and when one
  recognises an enemy the town's **alarm** goes: every group of the place
  wakes and is told about the sighting, the garrison stands to, and the
  defenders face that side until a threat cluster is known. It goes again
  every minute only while somebody still sees him: an enemy they only
  remember, or a vehicle with nobody alive in it, is no alarm.
- The rest spreads over the sector's buildings. Buildings are ranked by
  distance less height and size, so towers, office blocks and houses with a
  roof come first; two men per ordinary house, up to four in a big building,
  and never two houses side by side while others are free, so a squad covers
  a street rather than a single house. High positions and positions near the
  threat go first, and two groups never take the same spot.
- Whoever is left, or a whole group on open ground, spreads on a ring around
  its post next to whatever cover is close, crouched and facing out or
  towards the threat.
- Everybody stops the moment he gets to his position. A man who cannot get up to
  it is given another one in the same building or in one close by, twice at
  most. After a fight, once it has been calm for two minutes, everybody goes
  back to his position.
- Units watch the threat, and turn when it moves to another side of the town.

Vehicles of a garrison each get a **post of their own** (`garrisonVehiclePosts`):
a spot beside each road coming into the place, 20 m inside the ring and off
the road, facing out along it, the threatened side first; then open high
ground on the ring where no road comes in; then, in a large town, beside
a street in each block; whatever is left near the centre. A post is always one
the roads reach, with no wall or house in between, and off the road where there
is room, so that the others get past. With `fieldOfFire` (off for now, see the known
limits under "What is new") the vehicle takes, of the free spots near by, the one
with the most directions to its front free of houses, walls and trees. Anti-air vehicles and
the reserve stand near the middle.
They take their posts **once** (`vehiclePostsFixed`) and turn to the threat
where they stand. Each has one other post. Only when the threat has stayed on
another side of the place for a minute and a half and fewer than half of the
vehicles cover that side does one group at a time go round to its other post.
In a large place most cars hold posts from the start, one in four patrols.
Cars, APCs and tanks drive to their posts, stop, watch outward (or the threat)
and switch their engines off. A mechanised squad's men get out and take
positions in the buildings and cover round their APC; they get back in with
the next order. Trucks and other transport-only crews wait in the rear, do not
count as defenders and are never sent to fill another garrison.

A large town is **defended in depth** (`defenceInDepth`). A squad that is under
fire and faces twice the strength of the defenders around it, or is down to half
its men and outmatched, gives its block up: one man throws smoke and the squad
takes a block behind it, away from the enemy and never farther out. Between houses
it sees one or two of the men who shoot at it, so it takes every enemy squad it has
seen a man of for a whole one. The middle
of the town is held to the last. A lost block is **counter-attacked** as soon as
groups that are not in contact can bring one and a half times the strength of the
enemies in it, the reserve first: one in four vehicle groups waits near the
middle for this, and the squads in the core. If they can't, the next line holds.
When the enemy is gone, a squad takes the block over again. This needs no
settings in the mission; places without blocks (villages, airfields) are held as
before. In our long test battles no lost block has been counter-attacked yet (see
the known limits in "What is new"). In two of
them a town held by only three squads was overrun before it could do so.

Vehicles that are not on guard are **parked**, engines off, spread over the
place on small sites read from the map (`spreadParking`): at an air base or
another base in short rows of three or four near a building or a road and beside
the buildings, armour, trucks and light vehicles in rows of their own; in a town
beside the houses and on the verge of the streets; in a village one or two next
to a house. Nothing parks on a road or a runway, in front of a door or before
the gate of a hangar. Groups keep away from each
other, the vehicles of one group stand together. With `spreadParking` off, a
base has one motor pool instead: rows of places on open, flat ground.
Helicopters use the helipads of the base, then invisible ones on open ground.
In a base inside a town only trucks are parked; fighting vehicles take posts in
the streets.
A group keeps its place while it is away on a ride. When enemies come near,
armed vehicles leave the park for the threatened side, and return afterwards.

Patrols walk a route around the edge of the place, stopping to look around, and
armed cars also drive to the next owned objective and back. Tanks and APCs do
not patrol. Three groups hold the place for each one that patrols
(`garrisonPatrols`): a place with three to seven groups has one patrol, one with
eight has two. With one or two groups there all stay in, and infantry goes out only
when other infantry holds the place.

**Off duty** (`garrisonLife`). After five minutes without a contact or an alarm,
and with no enemy known within 1200 m, half of each garrison squad is off duty for
ten minutes, then the other half. Sentries, gunners and squad leaders stay at
their posts. The men sit together beside their building, away from the road (at
night they stay where they are), and one pair in each place walks the streets.
At an alarm everybody runs back to his post. This happens only where a player is
within `garrisonLifeRange` (1500 m).

**A base that lives** (`baseLife`, off by default for now). In the same quiet hours the crews of vehicles in
their parking places get out and sit down beside them for ten minutes. The gunner
stays in his seat and keeps watch, so an unarmed truck stays manned. At an alarm
or with a new order they run back in and the vehicle waits for them; whoever is not
aboard after about 20 s is put into his seat, and where no player can see it they are
aboard at once. A crew at rest can still be asked for a ride or as an escort. When
a repair truck and a damaged vehicle are together, the truck's crew and the vehicle's own
kneel beside it and work: 20 s for a scratch, two minutes for a wreck that
just about holds together. Without a player within `garrisonLifeRange` crews
stay aboard and a repair takes 20 s. (Damaged aircraft that fly home and
vehicles towed to the workshop are repaired without men beside them.)

**Lookouts** (`lookouts`, off for now, see the known limits under "What is new"). A place within 5 km of the enemy (a place he holds, or a
sighting in the last ten minutes), with nobody known close by and at least two
squads at home, sends three men of its biggest squad about 450 m out on his side.
They lie down where they see most of the ground there, hold their fire and
watch as far as 1300 m through their field glasses (by night 500 m with night
vision and 120 m without, less in fog). A squad that walks is made out sooner than one
that crouches or lies still. When the enemy comes towards the place they raise its
alarm, well before the sentries see him. They run home when they are shot at or he
is within 170 m, else they come back after 40 minutes. At most five teams are out
at once, and a place sends the next one ten minutes later.

**The enemy's main base** (`knowEnemyBases`). A staff knows from the map where the
enemy has his main base, though not who is there. So lookouts, ambushes and guns
face it from the first minute instead of waiting until somebody has been seen, a
town near it digs in on that side, and nobody drives past it, lands beside it or
gathers in front of it when there is another way. Only a base with a base marker of
the mission counts (`aic_base_<side>`), and only the main one, the HQ of the other
commander. An HQ the commander chose himself from where his groups stand stays
unknown. No attack is planned because of it: for that the place has to be an
objective.

**Who raises the alarm** (`earlyAlarm`). An attack begins a kilometre away, where the
enemy gets off his trucks and gathers. Teams in ambush and patrols look out for that
as well: every 40 s, with field glasses as far as 1300 m where nothing is in the way.
The men at their posts in houses do the same only with `postsLookFar`, which is off for
now (see the known limits under "What is new"). An enemy vehicle, or four men together, that comes towards the place
or stops within 1000 m of its edge raises the alarm of that place, without a shot.
One or two scouts do not, nor does an enemy who stands in a place of his own. The
general gets this report at once. The alarm goes to this place only, at most every four minutes
(sooner for an enemy on another side of it, more than 400 m from the one before),
and for the same squad again after a quarter of an hour, or when it has come 300 m nearer.

Help sets out with the alarm, too, not when the first houses are lost. Of a squad 900 m
away a man or two are seen, so the general takes every squad seen there for a whole one, and a
truck nobody has got off yet for a squad that is still aboard. If that is more than the
garrison can meet, the place asks for help, and he sends what is missing from the places
near by that can spare it, for as long as those squads are still seen there. For a single
squad nobody comes, nor for enemies who stand in a place of their own, nor for the last ones
inside a town that has just been taken. When two places report the same squads, only the one
they are nearer to asks for help against them.

When a threat cluster comes within 800 m of a garrisoned objective's edge, the
garrison **stands to**. Its patrols come in and take positions facing the
threat, no new patrols start, and armed vehicles on the wrong side of the town
move across. Once the threat has been gone for five minutes and the group has not
been engaged for two, the patrols go back out, as many as `garrisonPatrols` allows.

**Intruders** (`huntIntruders`). When a place has raised its alarm and the enemy
inside it is weak (one or two groups, no stronger than an APC and a few men, half
as strong as the garrison at most, nobody else within 800 m), somebody goes after
him instead of everybody watching him drive about: an armed vehicle, the
quick-reaction force first, and a team on foot, a small squad with launchers or
four men of the squad nearest to him, those with launchers first. Sentries and
men at static guns never leave, and the rest of the squad keeps its positions. The team goes up to 150 m
from him, closer if something is in the way, and lets him come; the vehicle comes from another side. A machine-gun car
is not sent against an APC, and one of the two alone goes only if it can deal
with him alone (a team against an APC: with two launchers). They know only of
those who have been seen. When a hunt costs a group, nobody else goes for five
minutes. When he is dead and nobody else is about, it is all clear and the
alarm is over. The hunt also ends when he has left the place by 400 m, has not been
seen for a minute and a half, or after eight minutes. Then the hunters go back to
their posts, the team to its squad.

The attack planner follows the same rules. A group settled in a garrison is
only sent to attack or reinforce if its home can spare it. Groups that have no
job in the plan stay where they are instead of being sent on patrol, and the
HQ reserve is replaced by the `BASE_HQ` garrison. A group that captured its
attack objective stays and DEFENDs it. A group whose attack or reinforcement
is called off goes back to DEFEND its home (or the town it was reinforcing).
Groups sent to reinforce a threatened town count as incoming for it, so the
garrison system doesn't send extra donors to the same threat.

**A reserve close behind the front** (`nearReserve`, off by default) is for a side that does not attack: an
attack keeps a reserve of its own. One squad for every ten groups of the side, four at most and none below 20 groups,
waits about 1200 m behind the place nearest to the enemy: in another place you hold there, else in cover near a
road. They come one a minute from places that have more than they need, the nearest first, never from a
quick-reaction force or a post of its own. When the enemy at that place is stronger than its garrison, or it falls, they all go in at
once and are help like any other from then on. New ones follow ten minutes later. While
they stand there the place is not given up as early. Another place has to be in front for five minutes before they move.
When the general starts an attack they become its reserve. They can also help a nearby place
if the available defenders, including the reserve, can meet at least 60% of the requested strength.
When nobody is wanted there any more they go home.

**When a place is lost** the next one on the enemy's way gets squads from the rear at once
(`secondLine`). For 20 minutes it wants as many men as the lost garrison had when its fight began, on top of its own
guard, whatever is known of the enemy: whoever has beaten that garrison is at least as strong. When a scout
has looked at the lost place since, it wants no more than the enemy he found there. The next
one is the nearest place you hold within 5 km of the lost one, or the nearest where the
enemy already shows up in force. The squads come from the bases, which keep their guard, and from
places farther back; the towns beside the lost one keep theirs, and a group on a post of its own
stays there. Those who are there already
hold it instead of leaving for a counter-attack. A counter-attack that is under way goes on. When there
is none because the general is too weak, the RPT says so once. If the next place is a base,
nobody is sent: it has its guard and its squads.

**The counter-attack** is measured by who beat the garrison (`carefulCounters`). The men who were driven out
see little of the enemy, so the general assumes that the lost place is held by at least as many as its
garrison had, half of that after 15 minutes and nobody after 45: the enemy's main force moves on. First he
sends a scout, whatever the size of the place. When the scout has watched the place for his whole time, the
attack is sized for what is really there. If he comes back with the first enemies he saw, there are at least
these, and half of the assumed garrison still counts. If no scout can go or none comes back, he attacks only
with enough for the garrison he assumes. When he has too little for that, he goes for another place meanwhile,
if there is one, and comes back to this one after 15 minutes. A lost base stays his first aim, and it is not kept
waiting: when one of his men has seen the enemy inside it within the last five minutes no scout is needed, and
otherwise he waits four minutes for one at most. If he has too little for the garrison he assumes there, a scout
looks at the base meanwhile.

Help **comes together** (`helpTogether`). When the place falls before its help
is there, nobody goes on to it squad by squad: with half of what an attack on it
needs all of them, riding or on foot, gather at one assembly area and retake it
as one assault, which waits for more if it has to. Trucks and helicopters are
given the new destination on the way. With less, a ride turns round and sets its
squad down at the nearest place you hold. When a place is still fought over but
its men get fewer so fast that a squad would be too late, the general sends what
an attack would take, if he can spare it, and those who come too late wait
outside for each other and go in together. If he cannot, nobody waits: the help
goes in as it comes. An operation goes on meanwhile: a village that is retaken
gets what it needs and no more, and nobody of the force that gathers for the
next attack. The reserve of an operation stays the reserve. Damaged groups still
fall back: vehicles to their rally point (the nearest held place behind them,
else HQ), where they join its garrison, squads to a rally spot (see "Morale,
rally points and reaction times").

### Digging in

Once a place has been held for two minutes, with no enemy
known within its radius plus 600 m and a group of the side inside it, the
garrison digs in (`fortifyObjectives`), six objects every 45 s:

- **Roadblocks** on the roads leading in (bases 3, all other places 2,
  `fortifyRoadblocks`): striped concrete barriers on both shoulders, staggered,
  cones farther out and an HMG nest beside the road facing out. The lane stays
  open, so convoys of both sides still pass.
- **Nests** on the perimeter (0.8 x radius, at most 180 m, so the garrison
  mans them): HMG and GMG (3 at bases and airfields, 2 elsewhere) and one AT,
  on the highest free spots, the threat's side first, facing out behind a
  sandbag wall.
- **AA** inside bases (1) and airfields (2), a **watchtower** on the
  perimeter, a **service point** (fuel, vehicle ammunition, repair;
  `fortifyServicePoints`) on open ground inside, and a **camo net** over the
  vehicle park once it is laid out.

Nothing is put on water, roads, runways or taxiways, steep ground, or within
4 m of buildings, walls, trees, rocks or other objects, nor on the places
where vehicles park. Where somebody stands or a vehicle drives past, a piece
waits until the ground is free; if something stands there for good, the place is
done without it after about eight minutes. A crate of a depot waits too, and so
does a truck that is to be put straight into its parking place: two hulls set
into each other are thrown apart by the engine, and the crews die. What a player
could see appear is built last:
it waits for five minutes, then until he is 40 m away. The guns are the
side's own faction's static weapons from the loaded config (modded factions
too), with the vanilla guns as fallback. A new gun is manned at once by the
garrison (`garrisonManStatics`, at most half a squad on guns). Vehicles of
the side standing at the service point are refuelled, rearmed and repaired
step by step, at a base for as long as it has something in store
(`limitedSupplies`); ammunition from a store once a tenth of it is gone, and
again within 15 minutes only when it runs low. A side that takes a place over reuses the sandbags, barriers
and tower that stand there and replaces the other side's empty guns with its
own. A commander builds at most `fortifyMaxObjects` objects; every object
carries the variable `AIC_fortSide`.

**Ready from the start** (`readyFromStart`). What a side holds when its general
starts is not dug in slowly: whoever sat there before the first shot had days
for it. Everything above stands within two minutes, a few objects at a time,
with the gunners in their guns. The first ambush team of such a place, its mines
and its lookouts (if they are switched on) are where they belong instead of walking there. Nothing appears
within 50 m of a player or where he could see it. What was in sight all the time
is built later, like the camo net and the defences of places taken in the
battle. A place with an enemy within 1 km at that moment gets nothing of this: a
mission that begins in the middle of a fight stays one; one an enemy comes near
to within the two minutes gets nothing more. The men have to be there when the
general starts. That moment counts, not the start of the mission: a general you
create later makes ready what he holds then. If you do not want that, turn the
setting off for him.

With many places the objects are shared out: a quarter of `fortifyMaxObjects`
is kept for places taken later. Bases, airfields and then the places nearest to
the enemy get all of theirs from the first half of the rest, the others share
what is left, down to one gun behind sandbags each (400 objects are enough for
two bases, a town at the front and 40 more places). A place that got nothing is
dug in later when it matters: the towns in front of it are lost, or it gets a
garrison it did not have. That is done one place after the other and comes out
of that quarter, as long as there are objects left. Mines wait until no vehicle
of yours is still to come along that road.

Vehicle parks are laid out 7 m side by side with rows 13 m apart, off roads
and runways, and standing vehicles are turned to face out of the base when
no player is near. Infantry patrols go from cover to cover around the place;
at night they keep closer, stop longer and move in file.

### Ambushes, feints and early withdrawals

**Ambushes** (`ambushes`). A held place with the enemy within 6 km (a place of
his, or a sighting in the last ten minutes), but none known close by, and with at
least three squads at home sends half of its smallest squad out (all of it when it
is under eight men and mans no static gun). The others stay at their posts and
guns. If the squad has a man who fires at a lorry without being told to, he
goes along (the game's AI uses 5.56 and 6.5 mm rounds against men only, 7.62 mm and
rockets against vehicles too); but the last man of the place with an anti-tank
launcher stays there, except when a squad under eight goes as a whole. The team hides at the road the enemy would come by, 300 to 600 m outside,
and holds its fire until he is within 60 m of the chosen spot, or men on foot are
within 90 m of its leader. Men on foot may come nearer before it notices them (see
the known limits in "What is new"). A force three times as strong, or armour the
team has nothing against, is let through. After a minute and a half of fighting,
or with a third of its men lost, the team goes home; with no enemy in sight it
waits half an hour. At most four teams are out at once.

**Mines** (`layMines`). With an engineer or explosives specialist among the men
there, the road is also mined: four anti-tank mines across its whole width, once for each place, eight
fields in all. A field that was not finished stays as it is, with one mine or two. The mines are taken up while a vehicle of your side or an ally is
within 100 m, and
when the general is removed or switched off (until he is switched on again).

**Clearing mines** (`clearMines`). Mines count as known once a man of the side has
seen them or one of its vehicles has run onto one. Vehicles then stop about 110 m
short of those on a road or in a place of theirs, five minutes at most. An
engineer from a squad within 1 km goes there with two men and clears them, ten
seconds for each, as long as no enemy is known within 400 m. Without an engineer
in reach another squad does it and takes three times as long. At most two teams
are out at once. Mines the side knew of when its general started, and those of
its own and of friendly sides, are left alone.

**Feints** (`feints`, with `operations`). Once men are on their way to the main
attack of an operation, one or two squads that can be spared, up to a third of
the waiting reserve among them, show themselves at another enemy place nobody
attacks, 1.5 to 8 km from it. They stay 400 m from its edge, fire at it and do
not go in. After seven minutes, with a quarter of their men lost (the badly
wounded count too), or when a real
attack goes there, they go home. While the main attack is ready and waits for its
hour (`hHour`) they stay longer. One feint per operation.

**Early withdrawals** (`plannedWithdrawal`, with `frontPostures`). In the
DEFENSIVE posture the general gives up a place that is no base when a much
stronger enemy is within 2.5 km but not there yet, and there is a place behind
it to go to. With two or more infantry squads there, the strongest one stays
three minutes as a rear guard and then follows.

## Attacking

How an attack is planned, prepared and carried out, and what follows a capture.

### Attacks

The general divides his army. A share stays back as garrison and reserve: about
a third of the ground forces at `aggression` 1, half at 0.5, two thirds at 0.
The rest is the **attack force**. Garrisons never drop below what their place
needs; a small army guards fewer places instead (see "Bases and garrisons").
One exception: while the main attack of a small army (up to about five squads)
lacks men, nobody is sent anywhere else, and after two minutes its bases give
their guard for it. Not on the defensive, not when the enemy he knows of is half
as strong as his army, and a base keeps its guard when the enemies known within
800 m of it are a quarter as strong as that or more. A `Garrison` set in the
editor stays. With `spareTroopsAttack` (off by default) a
large army with few places keeps less: as much as those places want at
`aggression` 1, one and a half times that at 0.5, but at least half of the shares
above, at low `aggression` four fifths. The squads that nobody needs in a town go
along with the attack then. When the enemy comes near a place it wants more, and
more stays back, also when he is in it already and for three minutes after he
was last seen.

He concentrates it: at most three attacks on objectives at once in the
OFFENSIVE posture, two in BALANCED, or one per 100 power of attack force if that
is more (six at most). Each is brought up to twice the known threat and at least
a squad's worth of power, more on high-priority towns. In the OFFENSIVE posture
the rest of the attack force then joins in, a dozen groups per cycle (up to 48 in
the plan the battle starts with): the
largest attack, the main effort, takes the most. With `aggression` above 0.5 he
also attacks when he cannot bring twice the threat, down to even strength at 1.

A place nobody holds, with no enemy seen there, gets no attack: one squad walks
in and takes it, several places at a time. Its ride ends 450 m from the edge. If
somebody holds the place after all, the squad stops, and the attack is planned
against a squad and a half at least, however few men it has seen
(`carefulWalkIns`). While the main attack is somewhere else the squad comes back
instead, and the place waits for its turn. Important places (priority 2 or
more) are scouted first. Nobody sets out past such a place before a squad has seen
who is in it, for fifteen minutes at most: the nearer one is walked into first. When
there is nothing else to attack, the main force goes to the best of these places.

When most of the free groups are more than 1.5 km from a place that has to be
scouted, they march while the scout looks (`marchWhileScouting`). They wait for
his report at the assembly area, five minutes at most. If the enemy is there
before them, they assemble somewhere else.

After an operation that reached its aim without heavy losses the next one
starts after one minute instead of five, and a supporting attack still under
way becomes the main attack at once (`keepPressure`). Squads worn down below
75 % in strength or morale rest seven minutes in the place they took, the
others go on after three.

The next attack is prepared while the first town is still being cleared. Once
his men are inside and get on well, the general names the next aim, keeps the
reserve for it, adds fresh squads, and sends a scout. The reserve goes into the
first town after all when nothing moves there for four minutes, or when it
costs too much, also when his men have been thrown out again. Only when they are
out and three quarters of the losses that end the operation have been reached does
it stay back. A reserve whose own town is attacked defends it first. While a base of his is in enemy hands he names no next aim: retaking
the base comes first. When the town falls, those who took it hold it. The fresh force
sets out together as soon as it is strong enough, after four minutes at the
latest. A squad still more than 1000 m from the town when it falls goes to the
nearest place you hold, the town or the base it came from, and is free for the next
attack. Until the assault begins, others follow in groups instead of one squad
at a time. The vehicles are for this attack first: what is left of beaten squads
(half their men or fewer) waits for its ride home until the force has left.

Groups you placed more than 1000 m from any base or held town keep that post
until an attack needs them; mark them with `AIC_hold` (see "Using it in Eden
(modules)") to keep them out of attacks. An attack that is already being fought
keeps its place in the plan and goes on while three quarters of what it needs
can still be reached (or what an aggressive general would start it with, if that
is less), however long it has lasted. When an assault starts, the artillery and
aircraft take the defenders of that objective first for two minutes. If the
infantry sweeps the place without taking it, the vehicles on overwatch go in
after five minutes.

### Assaults

With `stagedAssaults` on, ground groups attacking an objective do not run at it
one by one. They gather in an **assembly area** about 750 m out, on the side
the first group comes from. It is not in front of another place the enemy holds,
and a side that can only be reached by coming past such a place, or through the target
itself, is taken only when no other will do (`safeAssembly`). Each group goes to its own lane there, with vehicles behind the infantry,
and transports drop their troops there: trucks stop behind it as seen from the enemy
(`dropBehind`), up to 250 m farther out. The assault starts when 70 % of its
power has arrived, three minutes after the first group got there, after eight
minutes in any case, or when a waiting group comes under fire and either at
least half the force is in place or the fire has lasted three minutes. When the side has artillery, the guns shell the
objective with six rounds each once half the force is at the assembly area, and
the assault waits until the last of them has landed (90 s if no gun gets to fire,
150 s at most; not when it is under fire or the staff says attack now).
An assault that has waited 30 minutes since it was planned goes
anyway, unless its groups are
still making their way there (then the 30 minutes count from the first
arrival); after an hour it goes in any case, with whoever is there. An
assault that goes straight in (no assembly area found) runs the same clocks
from the moment it was planned. The clocks of a running assault (reserve, escalation, abort) start
when its first assault group comes within 300 m of the objective's edge, at
the latest 15 minutes after it went in. Its time is up after 30 minutes on that
clock, but not while it is getting somewhere. It goes on for another 15 minutes
if in the last 15 its squads have reported more blocks of the town clear than
ever before. It also goes on if it has somebody inside the place who sees at most
70 % of the enemies seen there in the 15 minutes before (less, if it has lost
strength itself). After 45 minutes it ends in any case, in a town 40 seconds later
for each block (a large one with 49 blocks after about 78 minutes). A failed or called-off assault cancels
the attack orders still waiting for that objective, and HQ says so ("Assault
on X stalled - pulling back to rally and reorganize", "... called off - the attackers are
shaken"); the place is then left alone for a while.

The three minutes are for a force that is complete (`waitForRest`). A squad that
waits for its lorry or rides is waited for, unless the ride will take longer than
the wait may last, and so is a squad on foot or a vehicle that will be there
within five minutes, judged by how much nearer it came in the last minute or two. With less than a third of the force in place everybody is waited for who
can be there in time. Whoever does not come nearer is not. The wait is over after
eight minutes, or after twenty while less than half are there and more are
coming. These times start with the first squad on foot: an armed car is often
there ten minutes before the squads that march, and the attack would go in
without them. They start at the latest twenty minutes after the car, and at
once when no squad can be there by then. Shots at the assembly area end the wait as described above, if they
hit at least a quarter of the force that is there. One squad of many under
fire fights back where it stands and does not send in the others.

These times are for an assault that is **strong enough**
(`attackStrengthCheck`). It leaves the assembly area only with 85 % of what is
needed against the enemy known there by then. Half of it will do when the rest
is on its way and the men are shot at or have waited 20 minutes. Until then it
waits, and the planner sends whoever can be spared. If there are still too few
after ten minutes, counting those on their way, it turns round ("Assault on X
put off - it is held too strongly for now"). A big force does not wait for its
last lorry: with a quarter more in place than a full attack needs it goes in
three minutes after its first squad got there, and the others follow. With less
than half of the force there it waits all the same while more are coming.

**Arriving together** (`arriveTogether`, off for now). Cars and tanks need a third of
the time a squad needs on foot. Sent off at the same moment they stand at the assembly
area alone: in one of our test battles they were there 14 minutes before the attack began, and
four of six crews were dead by then. With this setting on the general reckons for each
group how long it needs (3 m/s on foot; by vehicle about 130 s per km as the crow flies,
and a minute to get in) and when enough of them can be there for the attack to begin. Who would be
early stays at his post, defends it if he has to, and sets out later, with a minute
in hand. He goes at once when the attack begins without him or those who are
there are shot at. Unless his own place is attacked meanwhile, nobody waits longer than 15 minutes, or more than five minutes beyond the time
reckoned first, so one squad that does not get on does not hold up the rest. A squad that finds
a ride goes at once, because its lorry has others to fetch. And vehicles wait up to
300 m further back at the assembly area, where a rise hides them from the place.

#### Attacks that start together

With `hHour` on, the assaults of one operation (`operations`) have a common hour.
The first force that could go in waits for the others: for the main attack eight
minutes, for a supporting attack that has somebody at its assembly area four
minutes. If the main attack waits for squads that are nearly there (`waitForRest`,
see above), the others wait as long as it does, 20 minutes after its first group
got there at the most; for a supporting attack that does so, eight minutes. A
supporting attack waits eight minutes for its own squads on foot, and longer
only for those who ride. Then all who are ready get their time: the supporting attacks go in 45
seconds before the main one, and the guns fire just before (the main attack
comes first, a supporting one gets half of the batteries). A force that is shot
at in its assembly area goes in at once, and the others with it. Whoever is not
ready by then starts later on his own.

Squads that go to an assault by helicopter wait aboard at the pickup until the
hour is set, and all helicopters take off so that the squads are on the ground
half a minute before it. The helicopters do not wait when an enemy comes
near, when other squads need them to come back for them, or for more than 20
minutes. If the hour is taken back while they are on the way (the assault has become
too weak, night falls), they turn round with everybody aboard and wait at the pickup
for the next one. Only a helicopter within 1 km of its landing zone flies on, and one whose
pickup or way back is no longer safe or that is low on fuel. When the assault is called off
altogether, they turn away in the same way and set their squads down at the place these
are to go back to, or at the pickup.

#### The assault goes in

Infantry then comes in at a walk, in line, on a broad front: each squad clears
the near half of the place on its lane, then sweeps through to the centre. It
walks on steadily as long as no enemy is known near it or its goal. With one
there it goes in as in a fight, from cover to cover and one man at a time, which is
slow but costs far fewer men. It does the same for its first three minutes at the
edge of a place the enemy owns, because the first burst comes from there. It is
back at a walk when nobody has been seen and nobody has shot at it for a minute
(`AIC_fnc_attackPace`, setting `steadyAssaults`). That does not always get it on
again: the game's squad leader often keeps his men on the attack after an enemy
who is gone. A
built-up place is taken by infantry: the planner picks infantry first, and
vehicles stop about 250 m outside to give fire support. They are sent in once the
infantry has swept the place, or after a long fight. On open ground
vehicles go in at a walk too. The squads that take a place hold it for 3
minutes (worn ones for 7, `keepPressure`) before the planner may send them on.
Meanwhile the general picks those who stay as the garrison, as many as the town
wants, and tells the others of the next operation (`briefWhileHolding`), so that
they set out when the time is over. With `passTheTown` on, fresh squads still outside a town that has
its garrison go on at once. While the enemy attacks the town, or an
alarm there is less than 2 minutes old, nobody is told of anything else and all
of them hold on, up to 7 minutes after they took it. An attack is a force seen
near the town at least half as strong as its garrison, not the few men who were
thrown out of it;
the reserve of an assault that had
no assembly area waits outside the place, beyond the fire-support line.

In a built-up place **tanks go in with infantry** (`tanksWithInfantry`). With two
or more groups of APCs or tanks, half of them go in from the start, each behind a
squad with at least three men on foot: about 40 m behind it on the road, at
10 km/h near it, and never ahead of it. The others fire from outside; when they
are sent in later, each goes with a squad too. Vehicles whose squad is gone join
another one, or drive back out when there is none. Armour without infantry stays
outside while the general looks for more. It goes in alone once nobody has been
seen in the place for three minutes; if that does not happen within 15 minutes,
the assault is called off.
A general who has no infantry at all sends his vehicles in by themselves.

Single tanks and APCs **work in twos** (`armourPairs`). Two of a kind that join the
same attack stay together: they wait at one spot of the assembly area and stand about
60 m apart on overwatch, or go in behind the same squad, the second one 60 m farther
back. From 500 m outside the place only one of them moves at a time, for 100 m or 45
seconds, while the other stands and covers it. On the way to overwatch the one behind
comes level with the other in its turn. Pairs are not split up, so of only two
vehicles both go in with the infantry. When one is lost the other looks for a new
partner with its next order. Groups with several vehicles of their own drive as you
placed them.

Long moves are **marches**. On a march the automatic combat mode is off, so a
column that spots a distant enemy keeps walking instead of crawling the last
kilometres, and vehicles stay on the roads in column with their lead vehicle
held back so the rest keep up. The march ends 400 m from the target, at the
assembly area, or as soon as the group is engaged or knows of enemies within
500 m, and everything goes back to normal.
A squad on foot is steadier than that (`steadyMarch`): being seen, or shot at
from far away, does not stop it. It ends its march for an enemy within 250 m (an
armed vehicle: 500 m) or when it loses a man, and then at once, so that the men
take cover. When there has been no such contact for 40 s it marches on.

Positions come from the engine's own terrain scoring: landing zones on open
flat ground, assembly areas in woods and folds, flanking points through cover,
motor pools on flat open ground. Vehicles on overwatch pick high ground that
has a line of sight to the town. A helicopter gets a spot with room for its
rotors: no trees, buildings or power lines near it, level ground, and at least
80 m to the next helicopter's spot. Helicopters land on their own helipad at the
landing zone and in the park, rather than on whatever pad is nearest.

Intel comes from one engine target query per group leader, so the general
knows what its troops have recognised, with the engine's own position errors.

Infantry does not move as one mass. Each group gets its own place: three lanes
side by side on an approach, then a second approach to one side and a third to
the other, then rows behind them. Groups from one base take different ways on a
long march, defending groups make for different parts of a town, and groups
falling back or reinforcing spread out around the place. With `spreadGroups` on,
three or more groups that still bunch up within 70 m walk 150 m apart, unless
they are in contact or taking up positions.

### Phased assaults, reserves and quick-reaction forces

**Phased assaults** (part of `stagedAssaults`). When a staged assault with
infantry goes in, every group gets a job:

- **Support by fire**: the vehicles with real weapons (in a town half of the
  armour goes in behind the squads instead, see "Assaults") and, with three or
  more infantry groups, one infantry team,
  the one with the most machine guns (or the smallest), take up an overwatch
  position about 250 m outside the objective and fire in support, on open
  ground as well as at a town.
- **Assault**: two thirds of the other infantry groups (rounded up), those
  already inside the objective (always assault, never reserve), then those
  at the assembly area and the strongest first, go in at a walk on a broad
  front.
- **Reserve**: the rest wait at the assembly area. (This is the reserve of the
  assault. The general's own reserve, which he may keep for the next attack, is
  described in "Attacks".) With fewer than three
  infantry groups there is no reserve (in practice it takes four: one is the
  machine-gun team and two thirds of two rounds up to two).

The reserve is committed when the assaulting groups (every attacking group
that is not support by fire or reserve, split fireteams included) are down to
60 % of their strength, when one of them gets inside the objective (to exploit
it; not one that was inside already when the assault began), when the Jev staff advises committing the reserve, or when the place has
not fallen ten minutes after the assault groups reached it; HQ reports
"Reserve committed on X" (with "on the staff's advice" when it was). A stalling assault sends in the reserve before it
sends the vehicles on overwatch in. Groups that arrive later simply attack.

A **large town is taken block by block** (`blockAssaults`), the same 130 m blocks
its defenders hold. Every squad that goes in takes the nearest block nobody has
cleared yet, so the assault starts all along the edge and works inwards. A block
counts as cleared once a squad has stood on it for half a minute with no enemy
seen within 80 m; the squad then goes for the next one. If enemies come back into
a cleared block, it has to be taken again. The reserve follows once two blocks
are cleared.

**Who has an order sets off at once** (`walkFirst`). A squad whose lorry is more than
300 m away does not stand and wait for it: it marches towards the assembly area, and
the lorry drives to the point where the two meet. If that would be in a place the enemy
holds or right beside one, it drives to where the squad is now, and a squad that walks
round such a place is met on its way round. Only when it is within 300 m does the
squad halt and get in; a second squad next to it that goes to the same place rides
along. With an enemy known near by nobody gets in: the lorry stops, the squad marches on,
and after three minutes the lorry drives home. No lorry comes when the squad is there sooner on
foot or would be nearly there when they meet, and a squad for which none is free marches as well and gets the first that is
free again. The attack itself still starts from the assembly area, with everybody
together. Helicopters and the vehicles of a garrison fetch squads where they stand,
as before.

**Nobody gets in under the enemy's eyes** (`hiddenPickup`). When a place the enemy is
known to hold looks at a squad from less than 700 m from its edge, no vehicle is
sent there and the squad does not wait for one: it sets off on foot. As soon as a hill
is between them or it is far enough away, it is picked up, if it still has more than
`transportMinDistance` to go (this needs `ridesForAttack`; without it the squad walks
all the way). The point where a lorry meets a squad on the march is chosen the same
way. Trees and houses are not counted as cover, and a squad in a place of your own is
picked up there as before.

A **long attack comes in waves** that fit the vehicles there are. With `walkFirst` or
`ridesForAttack` off (`transportWaves`) a squad with more than 3 km to go and no free vehicle waits
for one that is out, one squad per vehicle and up to 100 seconds per kilometre;
all others set off on foot at once. With less than half its force at the
assembly area and more on the way, the assault waits up to 20 minutes for the
next wave instead of 8. Squads that arrive after it has begun follow it in.

The **trucks are for the attack** first (`ridesForAttack`). From the moment the
next target is known no truck fetches wounded men who can wait or tows a broken
vehicle, for ten minutes per operation at most; after that one truck at a time
does. A man with less than ten minutes to live is always fetched. The squad with
the longest way rides first. One with less than half of that way walks, but sets
out up to four minutes later, so that it does not stand in front of the town
alone. An empty truck on its way home turns round for the next squad instead of
driving back to its base first. Free trucks think ahead: they drive to the
squads that will go to the next target and wait there on the road (five minutes
at most), and they pick up a squad that is already on the march with more than
2 km to go, if it gets there sooner that way than on foot. They do the same for squads
that walk from the rear to the next town after a loss.

**Help for a place under attack** comes before all of that. From the alarm on no
truck goes on an errand (ten minutes at most, dying men are still fetched), and
two trucks come forward to the squads next to that place. Squads that go there
on foot are picked up first, and an attack, or a squad that moves to another place,
leaves them the vehicle it was about to take. A squad does not wait for a truck if it
would be there sooner on foot.

In calm times one truck, with four or more of them two, **stands near the front**
instead of at the main base: with the reserve, with a quick-reaction force that is
not at the main base, or else at the quiet place with the most squads. The main
base always keeps one.

An attack can **set out in a column** (`orderOfMarch`, off by default for now:
in five test battles 22 of 42 vehicles lost their column on the way and drove on
alone. Without it each vehicle sets out by itself as soon as it is loaded). With
it on, the squads that ride walk to one loading place, spots beside a road at
the edge of their base that faces the target (a squad with more than 350 m to
walk, or at a place without room for it, is picked up where it is). The vehicles
that go to the same attack wait for each other, two minutes at most once the
first squad is aboard; what is not ready by then follows with the next column.
Once the attack has its hour nobody waits any more: what still loads then
follows by itself. Up to eight vehicles make a column: tanks in front, then
other armoured vehicles, trucks last, about 60 m apart at 50 km/h. The first
slows down when the others fall behind, and a vehicle that is stuck does not
hold up the rest. Under fire the column breaks up and everybody drives on. The
empty trucks go back together for the next lift.

**Roads round the enemy** (`safeRoads`). Before a vehicle sets out on a drive of a
kilometre or more, the commander checks whether its road leads past a place the
enemy holds. If it does, he looks for one that stays 300 m away from the edge of
every such place, up to two and a half times as long, and the vehicle takes that:
rides, columns, tanks and cars on their way to an attack or to a place they
defend, trucks for the wounded and with supplies, and all of them on their way
home. A column asks once for all its vehicles. If every road leads past the
enemy, squads get off before him and walk when it is no more than 2 km from
there (no truck picks them up again to take them past him). Tanks, APCs and gun
cars on their way to an attack do not drive past him either (`shutRoads`): a
launcher hits them from up to 600 m, and in one test battle three of five gun
cars were lost that way before the first squad had arrived. If the road is safe until close
to the target, they assemble there, off the road, and go in from that side. If
not, they are free again at once: the commander sends other troops to that attack
and may use the vehicles for the place that is in the way. What can wait waits
(`safeWaiting`): a truck gives up an errand and tries again when a place in the way
has fallen, after a quarter of an hour at the latest; a vehicle on its way home or to
a quiet place stays where it stood until a road is open or enemies come near, and an
armed one that was driving home may be used for something else. Armed vehicles that assemble
before the target do it where neither the target nor another place of the enemy can
see them, if there is such a spot within 300 m. Squads that get off before the enemy do
it beside their road where the ground hides the truck, or 700 m from the edge of the town:
trucks that stopped 300 m from it in the open were shot. If that is more than 1400 m from the
town they attack, the truck takes the best place within that distance. And roads stay 600 m away from the
edge of his main base instead of 300: vehicles that passed it closer were lost in
test battles. (Not if the mission has made an objective of that base: then it counts
like any other place.) Everybody else drives
on: squads on a ride that would have too far to walk, trucks
with wounded men or prisoners aboard or for a man who would die, and help for a place under attack.

**On foot round the enemy** (`walkRound`). A squad on foot on its way to an attack,
to a place it is to help or hold, or home does not walk past another place the
enemy is known to hold: it goes round, 300 m from the edge of it, by one point
beside it. It turns off on the way too, when it becomes known only then that the
place is held. The way round may be twice as long as the straight one, and 1500 m
longer at most; if there is none, the squad goes straight on. A town nobody has
reported as held is not avoided, unless the own side is about to attack it. The
target itself is never avoided. Feints, patrols, scouts, lookouts and ambushes go
where they are sent.

**Quick-reaction forces** (`useQRF`, with `manageGarrisons`). Every base the
general holds with at least two (`qrfMinVehicleGroups`) motorised, mechanised or
tank
groups that are at the base, at 70 % strength or more and not shaken keeps the
strongest of them that is not a tank as its quick-reaction force (QRF). Tanks
only count: a base with two tanks and one APC keeps the APC for it, one with
nothing but tanks has none. The QRF does not patrol, is
never moved to another garrison, never gives rides and never joins an attack or
a recon. It is the first to go after an enemy inside its own base
(`huntIntruders`). It comes on top of the
base's guard: the base keeps its full guard whether the QRF is home or out. When a place of ours within
5 km of its base is threatened, it is the first group sent to reinforce it,
and it leaves after 20 s instead of the usual order delay. It stays while the
place is contested; five minutes after the last enemy force near that place
was seen (at once if the enemy took it) it drives back to its base and is the
QRF again. A QRF
that breaks, retreats or gets a new home loses the role, and the base picks a
new one. If only the base's other vehicle groups leave, it keeps the job for
ten minutes (`qrfKeepTime`). While a place within its reach asks for help with an
alarm (`earlyAlarm`), a base with only one such group sends that one. A QRF never
leaves its base when no other squad is there to guard it.

#### Fire support with the assault

**Support by fire that fires** (`suppressiveFire`). The groups on overwatch do
not wait until a defender shows himself. Every cycle while an assault goes in,
each group on its overwatch spot puts suppressive fire on the defenders: the
known enemy contacts seen within the last 90 s inside the objective (the
contact's spot and up to three of its men or vehicles, as positions, not as
targets handed over), and, while nothing has been seen yet in the first 90 s
after GO, the edge of the objective facing the assault, the buildings there
first, so the overwatch opens up as the infantry steps off. Every armed vehicle
and every man of the machine-gun team take a target each in turn and fire a
burst every 8 s (measured on the dedicated server: a squad of seven fires about
200 rifle rounds a minute on the order; a vehicle's gunner takes the order but
fires nothing for the first minute and a quarter, so the general's watcher aims
the turret at the point itself and fires short bursts, from the coaxial machine
gun where the turret has one, until the AI gunner joins in). No fire goes on a
point with a friendly man or vehicle (players and allies included) within 60 m,
or past a friendly standing within 25 m of the line of fire. The fire stops
within a cycle of the assault ending and at once when the group gets a new order
(so a support-by-fire group sent in does not keep firing while it moves).

**Smoke** (`useSmoke`, with `useArtillery`). As an assault with infantry goes
in (and again when it stalls), the general asks for a smoke screen on the
near edge of the objective, two points 20 degrees either side of the
assault's axis at 85 % of the radius, between the defenders and the infantry
coming in. The first battery with smoke rounds and the range lays two rounds
a gun on each point, at most one screen every 150 s for the same assault.
Smoke does not use up the guns' turn at the enemy (`artyCooldown`); a screen
nobody has begun after 75 s comes too late and is dropped. A squad that breaks
with an enemy known within 1.5 km (but not closer than 110 m) gets a screen between it and him too. HQ
reports "Smoke screen: ..." to the players.

**Illumination** (`useIllumination`, with `useArtillery`). When it is dark,
the guns light a fight for men who cannot see in it: over the objective of
an assault in GO whose infantry going in is mostly without night-vision
goggles (checked on the men on foot), and over the enemy force at a place of
ours under attack (an enemy seen within the last two minutes) whose infantry
garrison is. One round every 75 s per place, one place per cycle, the
assault first. Troops with night vision get no light (it would help the
enemy as much). Illumination is never refused as danger close; smoke is
refused within 60 m of a friendly, HE within 150 m.

#### The fire plan

With `firePlan` (and `useArtillery`) the guns work together:

- every battery waits `artyCooldown` for its own next mission, not for those of
  the others. Two of them fire at the same enemy only when he is strong;
- before an assault all batteries in range fire on the place, shared out over
  the enemies known there. One whose turn comes while the force still waits
  joins in;
- when the assault goes in the fire lifts: no more shells on the place, and a
  battery fires on the road behind it, where help would come from. An assault
  that stalls calls the guns back for two minutes;
- each of your places has a planned target on the ways in. When a sentry
  raises the alarm, or enemies come near who are not yet located well, one
  battery fires three rounds a gun there, once in three minutes. Enemies who
  are seen well near a place of yours come before other targets;
- a side fires 40 rounds of high explosive a minute at most. With many guns
  each fires fewer. This goes with `artyCooldown`: with 240 instead of 120 it is
  40 rounds in two minutes, with 0 there is no limit.

#### Reacting between cycles

The event handlers (see "Performance and cleanup") only flip flags; reinforcing,
retreating and calling fire support are still decided by the commander cycle.
Without help, a squad that walks into an ambush could wait most of
`loopInterval` for that. With `replanOnContact` on (the default), the handler
asks for the next cycle to come early (`AIC_fnc_requestReplan`) when:

- the contact is **fresh**: the group had not met the enemy for 60 s before
  it. A long firefight asks once, not on every shot;
- the group has just been **shot down to `retreatThreshold`** (alive men
  against its starting size) while the general still thinks it is above it,
  so it is pulled back without waiting. Statics, artillery, boats, aircraft
  on a support task, transport rides and groups already retreating are left
  out. Vehicle damage alone doesn't count here; the next cycle sees it as
  before.

The loop then starts that cycle as soon as `replanMinInterval` seconds have
passed since the last cycle ended, so cycles never run back to back however
much fighting there is. After an early cycle the regular timer starts again
from there. One request is enough: further requests before the cycle starts
change nothing, and requests that come in while a cycle runs ask for the next
one. With `AIC_ns set ["debug", true]` the cycle-time log line says which
group's contact or losses started an early cycle.

The fast reaction costs one full cycle per request. On a very large army
whose cycle takes a long time (see the debug log), raise `replanMinInterval`
or switch `replanOnContact` off. Mission scripts can ask for an early cycle
themselves with `[_cmd, "reason"] call AIC_fnc_requestReplan`, whatever
`replanOnContact` says.

### After a capture

In the first half hour after a place has been taken the squads there secure it
(`secureCaptured`):

- **Search.** After a minute without contact up to two squads of four or more men
  go through the buildings, five each, those where the enemy was seen first. Three
  men go in, the others keep watch outside. One squad always stays on guard, so
  a squad that is alone there does not search. A contact breaks the search off;
  it goes on when it is calm again.
- **Facing.** The defence faces the way the enemies known within 2.5 km went. If
  none are known it faces the nearest place he holds.
- **Relief.** Four minutes after the capture, squads below 60 % of their strength
  may go back to a base for new men, one after the other. A squad leaves only when
  the others have 70 % of the power the place wants, or when a fresh squad from a
  base within 8 km has arrived for it (needs `recoverBroken` and `replaceLosses`).

**Pursuit** (`pursuit`). When the enemy is seen leaving the place within four
minutes of its capture, up to three groups of armed vehicles that are there go
after him, once for each capture. Together they have to be 1.3 times as strong as
what is known of him, and a squad has to be there to hold the place. They follow
him 1.5 km and seven minutes at most, and stay 600 m away from any place he holds.

### Reconnaissance, night and weather

**Reconnaissance** (`useRecon`). Before a new attack on an important
objective (priority 2 or more) that nobody has looked at for 15 minutes, the
general sends a scout first: the cheapest group that can be spared (a
motorised group before infantry, never a garrison below strength, never a
shaken group). It moves to a spot 600-900 m out on high ground at the edge of
the woods that can see the place, creeps the last stretch in stealth, unloads
its infantry and watches with weapons tight. The job ends after 4 minutes on
the spot, or as soon as it reports enemies it has seen there itself (the
estimate of the defenders is updated); HQ reports "Recon of X: N contacts",
"no hostile contact" or "scouts lost or driven off". A scout that has not reached its spot
within 15 minutes plus about 1.2 s per metre of the way gives up without a
report, and another may be sent; after two such failures the place counts as
looked at for 7.5 minutes after each one, so the attack goes ahead unscouted
(unless the staff holds it for old intel) and a place no scout reaches is
tried again at most once in that time. Scouts within 2 km are preferred, and a
scout whose way would pass close by the place makes a detour around it; a
scout that is shot at (not merely one that spots the enemy) or loses men falls
back to its rally point, and the contact is its report in the next cycle. One wiped
out on the job, or driven off before its report is in, counts as a look at the place
("scouts lost or driven off"), so no second scout walks into the same fire at once.
A recon is sent even to a place the general cannot attack yet, or while the staff
holds new attacks: scouting is how a wrong guess about its defenders is corrected.
The attack is planned on the next cycle after that (with `marchWhileScouting` the force is on its way by
then, see "Attacks"). At most two new scouts go out per cycle; with no
group to spare, the attack goes ahead unscouted.

**Night** (`nightAssaults`). An assault on a town that is ready to go while
night is less than 30 minutes away waits at the assembly area for the dark
(the map's sunset for the date, with time acceleration taken into account),
unless more than half of its infantry has no night vision.
It goes at once if it is shot at or the staff advises attacking now. At night
garrisons post twice the sentries at their edge (up to half of each group).
When night falls, a garrison that is awake and settled posts the extra
sentries on the far side of its sector (a change of the watch: the day
sentries and everybody else stay where they are), and the night watch stays
posted at dawn; parked garrisons keep their sentries until they are woken.

**Blackout** (`blackout`). At night vehicles drive without lights within 1.8 km of
an enemy seen in the last two minutes and within 2.5 km of a place he holds.

**Hand flares** (`handFlares`). At night a squad in a fight sends up a flare over an
enemy 40 to 300 m away when fewer than half of its men have night vision: one
every 45 seconds at most, six for the night, and none where another flare is
already burning.

**Weather.** No close air support in fog above 0.4 or rain above 0.6, and no
helicopter sorties in wind above 12 m/s. Aircraft already out on a sortie
when the weather closes in fly home, and helicopters give no rides in such
weather either (trucks and APCs do). Artillery fires in any weather.

### Enemy air defences and guns

**Air defences first** (`airDefenceFirst`). The general remembers every anti-air
vehicle and gun his troops have seen for 15 minutes, and men with shoulder-fired
launchers for 5. He deals with those that kept one of his aircraft away in the
last five minutes or stand within 2.5 km of a place he attacks:

- his guns fire on one of them per cycle, vehicles first (this does not use up
  their turn, `artyCooldown`);
- men with launchers keep their heads down meanwhile, so aircraft may pass for
  two minutes after the last shell; a vehicle has to be destroyed;
- a vehicle no gun reaches, or that is still there after three fire missions,
  is attacked by ground forces within 3 km (not in the DEFENSIVE posture).

This needs aircraft on his side and `useAir`.

**Guns that move** (`gunsMove`). A minute after a battery has fired high explosive,
every enemy commander with guns knows its position to about 50 m, and one of his
batteries in range answers with four rounds a gun: once in five minutes, and not
while an assault of his waits for its preparatory fire or its smoke. So a
battery changes
position after such a mission, as long as an enemy has guns to answer with (not
after smoke or flares): vehicles drive about 400 m, crews carry their mortar
120 m and set it up again. They stay close to their first position, and a battery that has
begun a smoke screen finishes it first. A battery that fired before an assault
stays for the assault's smoke, up to 40 seconds after its last shell has landed,
and may be hit there by the enemy's guns. Rocket launchers and other guns without
smoke rounds leave as soon as their last round has landed. With `gunsLeaveAtOnce` on (it is off
by default) it leaves at once too, and another one lays the smoke for the
assault. A side with a single battery then gets that smoke later, from the new
position, and now and then not at all: more than 75 seconds after the assault
went in it is no use any more. An assault that is ready while its only battery
is being carried calls for its fire all the same and waits for it, a minute and
a half at most if no shell has been fired by then, and no assault goes in before
the last shell of its fire is down. The enemy answers the guns
that fired last, and nobody after two minutes. Both settings are per commander: with
`gunsMove` off, his guns neither move nor answer.

## Transport and aircraft

Rides by truck and helicopter, paradrops, flights between airfields and air strikes.

### Transport

With `useTransport` on, an infantry group ordered to ATTACK, REINFORCE or
DEFEND farther than `transportMinDistance` away gets a ride if one is free:

- Candidates are MOTOR, MECH and HELI groups that are IDLE, DEFENDing or
  PATROLling, can move, are within `transportSearchRadius` of the infantry,
  and have enough free cargo and FFV seats for the whole group. Vehicles in
  a fight, or low on fuel, are not used. A garrison with enemies near it, or
  no vehicles to spare, keeps its fighting vehicles, while trucks and other
  transport-only crews always answer, from up to twice the radius. Vehicles
  at a base are preferred over those of a town.
- Nobody calls for a ride while under fire or with enemies known within
  400 m. A squad that comes under fire while its ride is still far away calls
  the ride off and fights.
- Infantry orders go out first each cycle, so an APC is still there when the
  squad next to it asks for a ride. A vehicle never leaves the pickup without
  its troops. After the drop, armed vehicles (APCs, IFVs, armed cars) that
  carried a squad into an attack, a reinforcement or a place to hold stay and
  fight with it. Unarmed crews go home at once, to be used again.
- Unarmed or lightly armed vehicles are preferred over IFVs, so fighting
  vehicles stay in the fight. A tank with room for troops carries them only when
  nothing else can come and no vehicle is worth waiting for (`armourPairs`).
- A helicopter that cannot land at its drop tries up to two other places near by,
  each away from the ones before. If none works its squads jump by parachute when it
  is high enough (after 5 minutes); else it brings them home, and the general plans
  with them again.
- Troops in an aircraft nobody flies any more (pilot dead, airframe destroyed) bail
  out by parachute when it is at least 75 m up. Below that they stay aboard.
- Beyond `heliTransportDistance`, helicopters are preferred (when `useAir` is
  on). Otherwise a ground vehicle is used: a near one, but rather an unarmed
  one, or one from a base, than an armed one a little nearer.

A squad placed in the same group as a helicopter or truck crew is split
off into its own group when the commander starts (`splitPassengers`): the
crew keeps the vehicle, the squad becomes infantry that can be flown in,
dropped off and fight as a unit while the vehicle leaves. Armed ground
vehicles with their squad (APCs, IFVs, tanks) are left as they are. A squad
that already sits in another group's vehicle gets its far orders as a ride
in that very vehicle, and dismounts for near orders. Put
`(group this) setVariable ["AIC_noSplit", true]` in a leader's init to keep
such a group together.

Helicopters do not land on objectives that are not yours: the LZ is about
450 m short of the target, on the side they come from. They fly around
enemy-held objectives and known enemies on the way, one detour per flight, and
move the LZ if it turns hot before they get there. Only what the general knows
about can be avoided. If a ride ends early, the log says why, where, and how
many were aboard.

With `dynamicSquads` on, a squad too big for any one vehicle splits into two or
three teams, but only if every team gets a vehicle of its own: it never leaves
half the squad on foot. A team that lands first waits at the drop for up to two
minutes for the others, unless it comes under fire, and the vehicle leaves
straight away. Squads of eight or more also split into two fireteams about
600 m from an attack target, when they are not in a fight and are clearly
stronger than what is known there: one team goes straight in, the other swings
around a flank. Teams merge again when they meet, in a town just
taken as soon as they are out of the fight (`wholeSquads`), and a group shot down to two
men joins a nearby group with room. Set `AIC_noSplit` on a group, as above, to
keep it out of all this.

### Several squads per helicopter

A squad ordered somewhere a helicopter ride is just being set up for, from
near the same pickup to near the same place, joins that ride instead of
waiting for a vehicle of its own, as long as the helicopter has the seats:
a Huron leaves with two squads, not one squad and eight empty seats. The
helicopter waits up to two minutes for its riders once the first squad is
aboard, sets everybody down at the same LZ, and goes home once the last
squad is out. Fast-rope rides take no riders.

Transport helicopters under way at the same time fly at heights 25 m apart, as
AI pilots do not avoid each other. Two helicopters never land on the same spot:
a ride's pickup and drop LZs keep 80 m from the LZs of the other rides under
way, and a helicopter whose LZ another transport helicopter is just landing on
or sitting on holds its landing until that one has gone.

### Transport crews

Crews of unarmed vehicles (trucks, transport helicopters without guns) are
transport-only: the general never sends them to attack, garrison a town or
patrol. This goes by the vehicle, so a lone passenger or a crew stepping out
changes nothing. Trucks head for the nearest base as soon as their squad is
out, wait there to be used again (refuelled when they get home), and never
drive off with somebody else's troops aboard. Helicopters fly to the nearest base after
each ride. A transport group with several vehicles is split into one group per
vehicle, so each can carry a squad. Helicopters armed only with door guns
are kept for rides too and are not used as close air support while
`useTransport` is on; gunships and planes do the strikes.

The vehicle drives or flies to the infantry, and the infantry boards it. The
driver or pilot is made leader of the vehicle's group for the ride if the leader
is not aboard (waypoints are followed by the leader, so a crew chief standing
outside would otherwise walk to the pickup while the helicopter stays put). The
vehicle then carries them to a drop point. Every minute each ride writes a
status line to the RPT (distance to the troops, landed or airborne, units
aboard), so a ride that does not progress can be read off the log. Trucks and
APCs stop about 250 m short of the destination, 400 m with enemies near it.
Helicopters land about 450 m short of it (300 to 600 m, as the ground allows),
or at the place itself when your side holds it, the squad is to hold or
reinforce it and no enemy is known near it. A helicopter that cannot land at its
landing zone (LZ; a town, a cluttered base) gets the LZ moved to a flatter spot
up to 400 m away, once at the pickup and up to twice at the drop. After the drop
the infantry carry out their real order, and the vehicle returns home (task
`RTB`) and is parked there again (a vehicle that can no longer move is released
as IDLE instead). If the vehicle is destroyed or the ride takes more than 15
minutes (longer for long trips), the infantry dismount and continue on foot, and
that group isn't offered another ride for 10 minutes. Helicopters on a transport
run are never used for CAS. Players on the side are told about each dispatch,
for example "Sending reinforcements to Kavala by helicopter", and about each
garrison move. With `debugMarkers` on, parked groups are drawn faded with a `Z`,
each ride gets a line to its drop point, and owned objectives show `G
present/desired` (red with `!` when the garrison is short).

So a general can, for example, keep a large parked force at a base, send a
couple of groups to attack, refill the town those groups left with a group
from the base, and fly a squad in by helicopter to reinforce a town under
attack. The rest of the army stays parked and costs nothing.

### Helicopters

Helicopters never take objectives: only an order from the transport system makes
one land away from a base, and aircraft do not count towards holding ground.
Transport helicopters land outside every objective, about 450 m short, and the
troops walk in, except at a place the side holds that the squad is to hold or
reinforce with no enemy known near it: there the helicopter puts the squad
down at the place itself (open ground there, else down the ropes). CAS
helicopters drop any old landing order when tasked, fly back to a base after
three minutes with nothing to do, and land in the helicopter park.

### Helicopter insertions: fast landings and fast rope

How a transport helicopter puts its squad down depends on where it is going:

- **Normal landing**, when nothing is known near the LZ.
- **Fast landing** (`heliHotLanding`), when a known enemy or threat is within
  900 m of the LZ, the squad is going into an attack, or it was under fire in
  the last minute. A landing turns fast on the way in, too, when contact shows
  up near the LZ or the helicopter is shot at. From 3 km out the helicopter
  flies low (40 m) and AWARE, so its door gunners can fire, but it never
  switches to COMBAT, which makes AI pilots break off and evade instead of
  landing. It is told to land from 900 m out instead of hovering first. As soon
  as it touches down the squad is ordered out; anyone still aboard after 8 s
  is put out. With the last man out it leaves at once, 1.5 km away from the
  enemy, and the squad goes to COMBAT and clears the LZ. A pickup near the
  enemy, or of a squad under fire, works the same way: in low, it lands at once
  and lifts off the moment everyone is aboard.
- **The way there and back** (`safeFlights`). The landing zone of an attack is
  outside the town, often on its far side. The helicopter flies round the town,
  300 m from its edge or more (less only when the landing zone itself is
  closer), and round the other places the enemy holds. No helicopter comes for
  a squad with a known enemy within 700 m, or in a place of ours with the enemy
  within 700 m of its edge; a truck may still come, or the squad walks. A
  helicopter that has not left its pad 90 s after its order gets the order once
  more (in our one try that did not get it off the ground), and after another
  90 s the ride is called off if the squad is still far from it.
- **Fast rope** (`useFastRope`), when there is no open, flat ground to land on
  near where the squad should be (a town, a forest, a held town to reinforce)
  and no known threat within 350 m of the spot. The helicopter flies to a spot
  with a clear drop straight down to the ground (a street, a yard, a clearing;
  never a roof, never water, nothing tall where the rotor turns). AI pilots
  stop well short of such a spot, so the last 200 m are flown for them: the
  helicopter is steered over the spot at its own height, then brought down
  to about 20 m above the ground and held there. Then the ropes go down (two
  to four, by airframe) and the men slide down them one after another at
  6 m/s. The ropes are let go once the last man is down and the helicopter
  leaves at once. Over a roof or water it tries another spot near by (three
  tries) before it gives up and lands instead. Men on a rope
  can be shot; if the helicopter is shot down, whoever is on a rope falls.
  - Rope points come from where ACE3 places them on the vanilla helicopters
    (Orca, Kajman, Mohawk, Huron, Taru), and from the cargo doors on any other
    helicopter. Each point is checked on the airframe itself, so that nobody
    slides into a skid or a sponson. Checked in the game on ten vanilla
    helicopters. Helicopters of other mods have not been tried; one built on a
    vanilla class (the Mi-8 and the CH-47F of RHS) can get points that do not
    fit its hull.
  - With **ACE3** loaded (`fastRopeUseAce`) and a helicopter ACE supports, ACE's
    own fast rope does it: ACE's ropes, pose and sounds, and a FRIES fitted
    first where ACE wants one. The squad stays one group. Men ACE leaves aboard
    (FFV seats) come down the vanilla way. Seen working in the game with the
    Ghost Hawk, in November 2026; not tried again with ACE since.

Mission scripts can choose the insertion themselves (parameter 7 of
`AIC_fnc_orderTransport`: `"LAND"`, `"HOT"`, `"ROPE"`, or `""` to let it
pick), or fast-rope any units out of a hovering helicopter:

```sqf
[_cmd, _heliGroup, _squad, _townPos, "DEFEND", _townPos, "", "ROPE"] call AIC_fnc_orderTransport;
[units _squad, _heli] call AIC_fnc_fastRope;
```

### Paradrops

A transport plane or VTOL (any plane with enough passenger seats, armed or
not) standing at an airfield the side holds can carry a squad on a long trip
(`useParadrop`, `useAir`, flying weather, trip longer than
`paradropDistance`; the squad within 1200 m of the plane, which is not in a
turnaround). The squad walks to the plane and boards where it stands; once
everybody is aboard the plane takes off and flies a run-in point, the drop
zone and a point beyond at 300 m. The drop zone is open ground 250 m short
of the target (600 m when the target is threatened), never water. Over it
the stick jumps, one man every 0.6 s. Every jumper gets a parachute of his
own, so nobody needs one equipped and backpacks are left alone. A plane that
flew past without dropping flies the run again. The plane is free as soon as
the last man is out and lands at the nearest held airfield, where it is
refuelled and rearmed like a CAS plane; the squad gets its order once
everybody is on the ground. Troops are never ordered out of a plane in the
air: an aborted ride, a lost transport or stragglers left inside jump too
(below 150 m they stay aboard and the plane lands first).

Mission scripts can drop any units themselves:

```sqf
[units _squad, _plane] call AIC_fnc_paradrop;
```

### Airlift

On a big map, Tanoa above all, a squad does not have to walk or drive across
the islands. When its trip is longer than `airliftDistance` (6 km) or crosses
water, the side holds an airfield within 2 km of it and another within 3 km of
where it is going, and an idle transport plane stands at the first one (any
plane with at least 8 cargo seats: Blackfish, Y-32, a modded C-130), the squad
is airlifted:

- it walks to the plane and boards; other squads ordered the same way within
  90 s board the same plane while there are seats, so one sortie carries a
  whole company if the plane is big enough;
- the plane takes off once everybody is aboard (squads that are not aboard
  after 7 minutes go on foot), flies to the far airfield and lands there (a
  VTOL straight down on the runway, any other plane on its approach);
- the squads get out and carry on with their orders from the airfield, and the
  plane is turned around there (refuelled, repaired) and free for the next
  lift;
- if the far airfield is lost on the way, the plane diverts to the airfield
  the side holds nearest the squads' destination; with none near, the squads
  jump over their destination by parachute.

### Close air support

CAS picks its targets like a pilot would: planes go for armour, gunships for
infantry and light vehicles, and nothing flies into a cluster with an anti-air
vehicle in it. Helicopters also stay away from clusters where a shoulder-fired
launcher was seen. No strike is sent with your own troops within 200 m of the
target. A plane flies an attack run from 2.5 km out through the target. A
helicopter does not fly over it but fights from a position 850 m short of it.
Both come in straight from where they are, or up to 40 degrees to one side if
there is less anti-air that way, go around known enemies, break off to the safer
flank and return to their loiter. A helicopter may go farther round, up to 120
degrees (`gunshipsKeepAway`): it looks for the side away from the enemy's other places
and from vehicles and static weapons seen lately, flies round those places on the
way there and back, turns away outwards, and does not come twice running from
the same side. It takes no side from which your own men are in the line of fire up
to 600 m behind the target; if there are some on every side, the one where they are
farthest off. That is where it is sent; the pilot does not always stay there. While an assault goes in, aircraft strike for it first
(`gunshipsWithAssault`): there a helicopter picks the strongest enemy with none of
your own men within 200 m. If they come nearer meanwhile, it leaves alone every enemy
with one of them within 160 m (200 m once it has fired unguided rockets), and breaks off when no other is left. From the preparatory
fire until 3 minutes after the start helicopters do not fly off to another place, unless
one of your own is under attack. If you want none of this, switch the setting off: then
they keep away from every group of enemies with your own men near it. The crew is told everything the general knows about
the target and pointed at the most valuable vehicle there. An aircraft already
up with ammunition left goes straight on to the next target instead of waiting
for the cooldown. Crews on CAS are raised to the `casSkill` setting.

`gunshipsKeepAway` chooses where attack helicopters attack from and where they
turn away to; it does not control how the game's pilot flies the attack itself.
In the one long battle we ran with it on, both attack helicopters were still
shot down, well off the route they were given and within 250 to 450 m of a
machine gun and an IFV. In the two battles without it both were lost as well.
Against an enemy with many anti-air teams expect to lose helicopters, or switch
`useAir` off (then helicopters and planes get no jobs at all, transport
included).

AI pilots fire guided missiles only at vehicles that show up warm and stand
within the server's object view distance, which is just 800 m on a dedicated
server that sets nothing else. So while a plane is on its attack run, parked
vehicles your troops have seen are marked for it, and a dedicated server's
object view distance is raised to nearly its view distance (1600 m by default)
and set back afterwards. With a longer view distance set by the mission, planes
fire from further away.

A plane that is out of ammunition, below 30 % fuel or damaged lands at an
**airfield the general holds**: any of the map's airfields within 500 m of an
owned objective or base, without a known enemy within 1 km of it (only a plane
all but out of fuel lands there anyway). It is assigned to that airfield, lands,
spends two minutes on the ground being rearmed, refuelled and repaired, and is
then available again. When supply trucks can come (see "Supply trucks"), they do it
instead: the plane is ready as soon as they are done. Without a held airfield it stays up as it is. Helicopters use
their parks and the supply trucks instead. One with more than 30 % damage flies
no more strikes until it is repaired. When no truck can come to it, a helicopter
at a base is repaired, refuelled and rearmed there after two minutes, or after
ten when there was a truck near that did not come.

### Anti-air vehicles

Anti-air vehicles protect the place they are at. The general never sends them
to attack, reinforce, patrol or give rides, or moves them to fill another
garrison. They hold the middle of their home and are never parked, so they can
see aircraft coming. They are recognised by their editor category or by
ammunition made only for air targets, so a modded vehicle without either counts
as an ordinary vehicle.

## Supply and repair

Fuel, ammunition and spare parts, and what happens to damaged vehicles.

### Supply trucks

(With **ACE3** loaded the game's own cargo of these trucks is empty: ACE takes it out, because its players
repair, refuel and rearm by hand. The commanders then keep a count of their own for each truck, so their
supply works as described here. What players take out of a truck with ACE is not taken off it. This has not been tried in the game with ACE yet.)

A vehicle needs supply when it has more than 30 % damage or can't move, less
than 25 % fuel, or most magazines empty. How it gets it depends on what it is:

- **Ground vehicles drive to a supply point** (`supplyPoints`). At a base each
  supply truck has a spot of its own: ammunition far out and away from
  everything parked, fuel (at a fuel station of the map if the base has one) and
  repairs nearer in. Vehicles that hold, patrol or wait, and have had no contact
  for two minutes, drive there from up to 4 km, take turns, get everything the
  truck has, go on to the next truck if they still need something, and return to
  the order they had. Only one group at a time leaves a town or village for
  this, and no point with enemies known within 400 m is used. Service points
  (see above) and the map's fuel stations in places the side holds count too.
  A base is not driven to for something its store has run out of (`limitedSupplies`);
  what stands beside its service point is still served there, step by step.
- **The trucks come to aircraft on the ground**, to vehicles that can't move or
  have no fuel, and to vehicles with no supply point in reach. Several trucks
  come to an aircraft at once when they carry different things. Each has a place
  of its own, on one side, on the other or behind the tail, clear of wings and
  rotor (`carefulTrucks`). They come up slowly, never past the nose; if there is no
  room yet, a truck waits 60 m away. When done they drive off as slowly and go back to their spots.
- **Ammunition trucks come to mortars** (`supplyMortars`) that are low on high
  explosive or have no smoke left; one inside a held base gets its shells out of
  the store there, without a truck. A mortar carries about 32 shells of the one
  and 8 of the other; without a truck it is silent once they are gone.

A truck that stops to help another vehicle on the way needs 20 seconds beside
that vehicle. If it switches to a different one, the 20 seconds start again.
Trucks use their cargo, a quarter per vehicle they drive to, and fill up again
at their base. They stay away from vehicles with enemies known within 400 m and
never carry troops. A crew that bailed out of a repaired vehicle gets back in.
With `supplyPoints` off the trucks drive to every vehicle; with
`useSupplyTrucks` off they go nowhere.

**Repair comes before the next attack** (`repairBeforeAttack`). An armed vehicle with more
than 30 % damage that holds, patrols or waits joins no new attack, takes no squad there
and does not scout until it is repaired. This holds only while the repair can really be had
(a supply point or a free repair truck in reach, no enemy known within 400 m, the place it is
at not under attack) and for ten minutes at most. It still defends. An attack that is too
weak without it waits or goes for another place, as it does without a squad whose morale is
shaken.

**Supply convoys** (`limitedSupplies`). A base that runs short of something gets
it from the main base, one truck at a time. The truck does not take a road with
enemies known near it. What counts is the road it really drives, also where that
bends far away from the straight line.

Convoys need **at least two bases of the same side**: the main base (the one
nearest to the headquarters) and another one, made with a second marker
`aic_base_<side>...` or an objective module with "Base / staging area" (`IsBase`)
ticked. Towns and airports that a side holds or takes are no bases. The main base
also needs a free transport truck; the same trucks carry the squads, so two are
better than one. The other base starts with 70 % of what it can store, and the first
truck leaves when it has less than half of something, so that can take a while.

With `convoyEscorts` (off for now, see the known limits under "What is new") convoys are safer:

- An armed vehicle drives about 50 m ahead of the truck: a motorised or
  mechanised group of the main base at 70 % strength or more, not its
  quick-reaction force, and only while no enemy threatens the base. A convoy that
  finds no escort goes without one.
- When they are attacked the escort stops and fights, four minutes at most, while
  the truck turns round.
- The place is remembered for 45 minutes. Convoys take another road past it, and
  past known enemies, up to two and a half times as long. With no other road they
  go past such a place only with an escort.

**Depots** (`supplyDepots`). What a base has in store can be seen. Beside each
supply spot stand up to five stacks: ammunition, fuel, spare parts. All five
mean a full store, and one goes for every fifth that has been used up. When a
convoy has unloaded they grow again. A stack that is blown up, or carried more
than 10 m away, takes its share of the store with it, the last one all that is
left. One that a truck has only pushed still counts, and is put back in its
place later. The store stays where it is when a base changes hands: whoever takes
the base has what is in it, provided the place is a base for that side too. Only
the replacements are each side's own. If nothing is left, the next convoy goes there first. Stacks stand behind the parked
supply truck, never on a road, in front of a vehicle or in its way, and they come
and go only where no player can see it (after five minutes it is enough that
nobody is within 40 m). There is nothing to take out of them by hand.

### Recovering disabled vehicles

With `vehicleRecovery` on, a ground vehicle that can't move any more, or whose
crew is dead, is brought home once it is safe: no contact and no enemies
known within 400 m for two minutes, no place the enemy holds beside it or
looking at it, and no attack of its side going in within 1200 m. A tower drives out to it, takes it on
two ropes and tows it to a parking place at the nearest base, at walking to
cycling pace. Recovery vehicles (Bobcat) go first, then repair trucks, then
empty transport trucks. A truck can tow cars and APCs; a tank needs a tracked
recovery vehicle. The crew rides along. Two minutes after it is home the vehicle
is repaired, refuelled and rearmed and gets orders again. If its crew is lost,
a crew that has lost its own vehicle and waits at that base takes it over
(tank crews a tank, anybody a truck); one on its way there is waited for, ten
minutes at most. Without such a crew the largest squad at the base gives up to
three men, as long as five stay in the squad. Aircraft are not towed, but one of
the side's own that stands empty at a base goes to pilots who have lost theirs. When enemies turn up on the way, the vehicle is left and
fetched later; on the way home only when they are ahead or the tower is shot at. Without a tower that can do it, a repair truck comes to the
vehicle instead. Burnt-out wrecks and vehicles that were empty from the start
are left alone, so are vehicles with a player in them and one a player drove last,
as long as it can move and that player lives (after a respawn it is free again). One
that had to be fetched goes to a crew that needs one once it is repaired. At most
three tows run at once. If the towing crew switches trucks or loses its driver,
the tow ends and the stranded crew is free again.

## The men and their headquarters

What losses, wounds and distance do to the troops.

### Morale, rally points and reaction times

**Morale** (`useMorale`; without it groups only fall back when they are down to
`retreatThreshold`). Every group has a morale between 0 and 1. It
follows the group's strength, minus 0.15 for a while after its leader fell,
0.1 for every tenth of the group killed in the last 10 minutes and 0.1 while it
is under fire, plus a little for skilled troops and for friends near by. Bad
news hits at once; morale comes back slowly, fastest when the group rests in a
place its side holds. A **shaky** group
(below 0.6) still defends but is not sent on new attacks or patrols, and
its men may flee. A **broken** group (below 0.35) runs: it falls back to its
rally point (really running only on the first 300 m, so it still gets
there), takes no orders for 10 minutes and is never pulled out of a
garrison, then rejoins the garrison where it rallied. A weakened squad that
has held a place of its side calmly for 10 minutes is reorganised: what is
left of it counts as a full squad again, so its morale can recover and it
returns to attack duty. Only infantry and ground vehicle groups that can
break have their fleeing set; aircraft, guns and transport crews keep the
mission maker's setting.

**In the houses** (`holdHouses`, off by default for now). A squad that has at least half of its men at
their posts in the houses, or on the guns, of a place its side holds stands
more: losses count half, being shot at does not count, and it gets 0.1 for the
walls. So a squad of eight gives in at about five dead, one in the open at
three. It does not run over the fields then. It takes the next block of the
town when there is one behind it, or stays at its posts, and nobody gives it
another job. It leaves for its rally spot only when nobody shoots at it, no
enemy is known within 200 m of it or within 300 m of its way, and no enemy
aircraft is about; in the dark half these distances do and aircraft do not
count. When nobody attacks any more it is an ordinary squad of the garrison
again. After its town has fallen the last men stay as well; once ten minutes
have passed without a shot they slip away in the dark, or give up by day
(`surrender`). A few men left in one house do not stop a town from changing
hands. A small place without blocks has no next block: its garrison leaves
together, and in time, when the place cannot be held (`frontPostures`,
`plannedWithdrawal`). A squad led by a player is left alone.

**Recovery** (`recoverBroken`). A broken squad does not just run. It falls back
to a **rally spot**: the nearest held place behind it if one is within 1.5 km,
else a spot of its own about a kilometre from the threat, in cover (forest,
trees, high ground) with no known enemy within 600 m. There it gathers for two
minutes, the men in whatever cover is around. Then the commander sends a vehicle
for it, a helicopter or a car or truck from the nearest base, any distance, and
the squad rides home to that base; with no vehicle free it asks again every two
minutes and walks once it has waited as long as the walk takes (half an hour at
most). Back at the base its dead are **replaced** (`replaceLosses`): new men of
the classes it was registered with join it, up to its original size, at most
`replaceLossesPerHour` men per base an hour, no more than the base has in store
(`limitedSupplies`) and never while an enemy is within 1.5 km of the base. From
there the garrison system has it again. A group given another job on the way is
left to it.

**Falling back together** (`fallBackTogether`). Squads that break in the same
fight, within 700 m and ten minutes of each other, go to the same rally spot.
While a squad gets away, up to two neighbours within 300 m that still hold fire
at the enemies seen last for 40 seconds: the machine guns first, four men of a
squad, or a vehicle's gun, never past or near men of their own. At the spot the
first ones there wait up to five minutes for the others, and what is left of two
squads becomes one when the smaller has lost half of its men or more. That squad
rides home in one lift and is filled up there: as one squad, so the men it was
short of when the two joined stay lost. Groups with `AIC_noSplit` are left as they are.

**Back in the fight** (`backInTheFight`). A squad at the rally spot does not always
have to go home. Has the town it fell back from fallen meanwhile, and nobody attacks
it, then half a squad goes there to its other half and is one squad with it again,
and a squad that is fit goes there too. Fit means three quarters of its men and at
least four, which is often so once others have joined it. If the town still holds
out, a fit squad stays at the spot for up to ten minutes and the general may send
it somewhere, but not into the attack it was beaten in while that goes on. None of
this happens in the first ten minutes after a squad broke. Who does go home sets
off on foot when the edge of the base is less than 800 m away, instead of waiting for
a vehicle.

**Back to the squad** (`teamsGoHome`). Three or four men on an ambush or as
lookouts have had enough after losing one or two, while the squad they come from
is in good order a few hundred metres behind them. They go back to it then, and
are one squad with it again when it is quiet. If the place is lost, or the enemy
is known to be between them and it, they fall back like any other squad.

**Rally points.** Vehicle groups that break, and all groups with `recoverBroken`
off, go to the nearest objective or base their side holds that is not under
threat and lies behind them, never towards the enemy (unless there is nothing
else) and never back to the place they are fleeing. Without one they go to the
HQ. Ground groups first move 300 m straight away from the threat before turning
towards the rally point.

**Reaction times** (`orderDelay`). The general's plans take time to reach the
troops: about 30 s plus 10 s per km from the HQ for a move, 90 s plus 10 s per
km for an attack or a recon, 20 s for a support job. Retreats, forced orders
and orders to defend a group's own home go out at once, and so does the whole
opening plan (a commander's first cycle: it was made before the battle; up to
48 groups set out for the main attack with it, a fifth of the force stays back
as the reserve). A
waiting order goes out when its time is up, also between two cycles. Until it
arrives the group carries on with what it was doing. A waiting order is
dropped when the group dies or breaks, when it gets a retreat, ride, recon or
attack order meanwhile, when the next plan no longer wants it (the planner
changed its mind, held the attack or released the group), and an attack order
when its objective has been taken or its last assault failed or was called
off (a staff hold works through the plan: a held attack is not planned, a
place scouted lately still is). Garrison routine (defend, patrol) does
not cancel a waiting order, and a group with an order waiting is not used as
a garrison transfer or a ride. A quick-reaction force is called like a
support job: 20 s, whatever the distance. The reserve that was told which town
is next makes ready while it waits (`keepPressure`): its order takes only what is
left of the time, counted from when it was told, and after a minute and a half it
leaves on the word. So do the squads that were told of the next operation while
they held the town they had taken (`briefWhileHolding`). Sent anywhere else they
need the whole time, like everybody
who hears of an attack only now. Players hear "Attack
on X: orders issued" when a delayed attack goes out. `orderDelay` scales all
of it; 0 gives every order at once.

### The command post

The general's headquarters is a real place (`commandPost`): a camo net, a table
with a radio, a radio mast and a generator, and two men of a squad at home there
as its staff. It stands in `BASE_HQ`, or, while that is lost, in the nearest base
(without a base, the nearest place) the side holds. It is out of action when

- the mast or the generator is blown up (it takes explosives),
- the staff is dead,
- an enemy is within 25 m of the table and nobody of its own side is, or
- the place is lost.

Until there is a new one, orders take two and a half times as long to reach the
groups (`orderDelay`) and reports twice as long to reach the general
(`lateReports`). The new one is set up in the place that is the headquarters by
then, after five minutes in which somebody of the side was there and no enemy
was known within 500 m. The players of the side hear of both from HQ. A side that
holds no place at all is led from the field after 15 minutes, as fast as before,
until it takes one again. Where there is no room for a tent the
headquarters works without one and cannot be blown up, and when no squad can
spare two men it works without a staff. On the debug map it is marked "CP".

### The wounded, ammunition and prisoners

**Wounded men** (`woundedCare`). Of the hits that would kill a man on foot, six
in ten leave him badly wounded on the ground instead (a very heavy hit, by
a shell for example, still kills). Nobody shoots at him there. He has left his squad and counts as a
loss at once, for its strength and its morale. What happens next depends on
who is within 100 m, as long as the helper's squad has not been hit for 20
seconds:

- a **medic** gets him on his feet. He goes back to his squad, or to another
  one near by;
- **anybody else** stops the bleeding and carries him to a road close by, or a
  little away from the enemy, but cannot do more.

When nobody is that near, one man comes from farther away (`woundedSearch`), a medic
if there is one: from the wounded man's own squad up to 250 m, or up to 400 m from
a squad that holds a place, patrols or waits. That squad must have been left alone for
45 seconds, and no enemy may be known within 150 m of the wounded man or of the way.

Those left lying are fetched by a truck from within 5 km, once no enemy is known
near them, but not in a town the enemy holds nor within 300 m of its edge. The wounded near each other share a **collecting point**
(`woundedPoint`): 120 m behind the assembly area of their attack, or in cover away
from the enemy, where a truck can come while the fight goes on. A squad with four
or more men left spares one of them at a time to carry the wounded there, 600 m at
most. The truck sets out when three men lie there or three minutes after the first
one, and goes on to others within 800 m while it has room. Men nobody carries are
fetched where they lie, after three minutes. At a base a man returns to his squad if it is there; otherwise he
joins the replacements the base has in store (`limitedSupplies`). A wounded man
nobody gets to dies after 10 minutes, a bandaged one after 30. One whom a player or
Zeus heals gets up within a few seconds and goes back to his squad. Players and
men in vehicles are hit as usual. With ACE medical loaded all this is off: ACE
decides who falls and who gets up. A man who lies unconscious counts for nothing
until he wakes up, and a leader who does is replaced by the next man. (Not tried in
the game with ACE yet.)

**Ammunition** (`squadAmmo`). What a man carries when his squad comes under
command is his full load. After every contact the general looks at what is left:

| Left | What happens |
|---|---|
| below 70 % | the squad fills up when it is at a held base (out of its store) or within 250 m of a supply point with ammunition |
| below 40 % | an ammunition truck from within 5 km is sent to it, one new one per cycle, and the squad counts for less in the plans |
| below 15 % | the squad is not sent into attacks |

Before an attack (`ammoBeforeAttack`) the truck also comes to a squad with less
than 40 % at the assembly area, and to squads with less than 70 % that hold a
town they have just taken, if it gets there before they go on. The attack waits
for a truck that is there in time: within 8 minutes after the first squad got
there, no longer than it may wait for its last squads. It does not wait when it
starts together with others, when the guns have begun their fire or when it is
shot at. If no truck comes in time, the squad goes in as the reserve, behind the
others, as long as two others go in; in a smaller attack it goes along with what
it has.

After such a truck was lost or had to turn back, no other one is sent to that
place (within 250 m) for ten minutes, and an attack does not wait for one.

**Prisoners** (`surrender`). A squad on foot gives up when all of this has been
so for 45 seconds: it is broken or down to 40 % of its men, its rifles are nearly
empty, the enemies seen within 300 m are three times as strong and stand on all
sides, and no other squad of its side is that near. The men put their weapons
down and wait. A truck of the enemy commander fetches them, and at one of his
bases they are gone for good. One you have tied up with ACE's cable ties is yours: no
truck takes him away and nobody frees him. Cut loose, he is a prisoner like the others
again within half a minute. Men of their own side who get within 60 m while no
captor is near free them; they join that squad, or are one of their own again when
only a player is there and their side has a general. Prisoners no truck has come for after 20 minutes are
taken off the map when no player is near. A squad with a player in it, or with
`AIC_hold` (see "Using it in Eden (modules)"), never surrenders.

## Jev: a decision model as the general's staff officer

[Jev](https://docs.typesafe.ai) (TypeSafe AI) is a *System One* decision
model: it writes no text, it answers typed questions about a situation with
calibrated probabilities in well under a second. The general uses it as a
staff officer. Every cycle it hands Jev a short summary of the battle and asks
for judgment calls; the answers arrive asynchronously and shape the next
cycle's decisions. The scripted heuristics stay in charge: the advice is
blended in with a weight, and without the extension, a key or a network the
general simply decides by his own rules.

**In two minutes:**

- *What it does:* it gives the general a second opinion on when to attack, wait,
  break off or send in the reserve, and on where to attack first. It gives no
  orders, moves nobody and writes no text; what it may change is limited (below).
- *Do you need it?* No. The mod is complete without it, and without it nothing is
  sent to anybody.
- *What it needs:* the extension file next to `mod.cpp`, an API key of TypeSafe
  and internet, all on the server only. Players need nothing. The steps are under
  [Installing the extension and the key](#installing-the-extension-and-the-key).
- *What it costs:* about 1 to 2 US cents an hour for each general, paid to
  TypeSafe by whoever owns the key ([Cost and privacy](#cost-and-privacy)).
- *How to see that it works:* `[AIC] Jev available` in the server's RPT, and with
  debug on a line `Jev advice: ...` with every new batch of answers.
- *How to turn it off:* `UseJev` in the module, `jevEnabled` false, or leave the
  extension file out.

### What the general asks

The situation summary (`AIC_fnc_jevState`; its lists are capped, so it does not
grow with the battle) holds: side,
stance, scripted baseline stance and aggression; own and known enemy power,
their ratio, the odds in a word and the enemy trend; the operation under way
(main and supporting attacks, losses, what comes next, whether its reserve is
still kept); how full the main base's store is; the wounded who wait for help;
where the enemy's bases are, if the map shows them; artillery and CAS readiness; groups by
type with average strength; losses in the last 10 minutes (units, vehicles,
groups); the eight best-scored objectives (owner, priority, distance and
bearing from HQ, our power inside and on the way, enemy power nearby, whether it
is to be held, attacked or given up, whether it is the next place behind a lost
one); the
five strongest threat clusters (power, types, distance to HQ and to the
nearest own objective, age of the sighting); the main assault (stage, time in
stage, attackers against defenders, how much of the force is in place, losses of its own groups since it was
planned, whether it waits for the night and why it is still staging, its
support-by-fire / assault / reserve groups and whether the reserve is held or
committed); the reserve holding the bases; the quick-reaction forces (home or
out); the scouts out or ordered and, per objective, how long ago it was last
scouted; average morale and the broken and shaky groups; groups in transit;
time of day, light, fog and rain; the age of the intel; and what the general
did with the previous advice.

The questions, with the rubric each answer is judged by:

| Id | Type | Question |
|---|---|---|
| `posture` | choice | Which posture should the commander adopt now? (`offensive` / `balanced` / `defensive`) |
| `attack_now` | yes/no | Given the odds, intel freshness, daylight and reserves, should the planned main attack be launched or continued now rather than waiting? |
| `break_off` | yes/no | Is the current attack failing badly enough that a competent commander would call it off and regroup? (only asked once it has lost 15 % of its force or made no progress for 15 minutes, and not while it waits for the night without a loss) |
| `commit_reserve` | yes/no | Should the current assault commit its reserve now (the reserve groups held back at its assembly area)? |
| `main_effort` | choice | Which objective should be the main effort? (over the five best-scored objectives; only asked with at least two candidates) |
| `risk` | score 0..3 | How risky is the current plan for this force? (Safe, Acceptable, Risky, Reckless) |
| `prep_fires` | yes/no | Should artillery deliver HE preparatory fires on the main objective before the assault steps off? (checks `arty_ready`) |
| `intel_stale` | yes/no | Is the picture of the enemy too stale or thin to commit forces on? (weighing the scouts already out and how recently each objective was scouted) |

### How the answers change its behaviour

Every use is scaled by `jevWeight` (0 = ignore the advice, 1 = follow it
fully) and only answers with confidence of at least `jevMinConfidence` count
(for yes/no questions the confidence is `abs(2p - 1)`).

- **Posture** shifts the stance value before the usual thresholds: offensive
  ×(1 + 0.5·w·c), defensive ×(1 − 0.5·w·c), balanced pulled toward the
  middle. The hysteresis stays.
- **Main effort**: that objective's score is multiplied by (1 + w·c), so the
  planner staffs it first and the assault forms there.
- **Commit the reserve**: in a running assault, p > 0.6 with confidence ≥
  0.4 sends the assault's own reserve groups in (HQ: "Reserve committed on X
  on the staff's advice", only when a group actually went). Besides, p > 0.5
  shrinks the share the planner keeps back by w·(2p − 1)·0.75 (never below
  5 %; with garrisons on, the bases' guard shrinks by the same share for that
  planning step); that cut announces nothing.
- **Hold**: `attack_now` below 0.4, `intel_stale` above 0.6, or `risk` of at
  least 2.5 with confidence 0.4 means no *new* attack is started that cycle.
  Attacks already under way continue, and scouts still go out. When the
  reason is old intel, scouts go to any objective whatever its priority, and
  a place scouted within the last 15 minutes is not held. A hold ends after 15
  minutes (`jevHoldMax`): then the general decides by his own checks alone for 10
  minutes, whatever the staff says.
- **Break off** (p > 0.6, confidence ≥ 0.4): the assault the staff was asked
  about is called off the way a failed one ends: its groups regroup at their
  home garrison (home more than 1.5 km away: at the nearest place their side
  holds, if that is less than half as far), the objective is left alone for 300 s, and no second abort
  happens within those 300 s (the place is then left alone for the usual
  failed-assault cooldown too). `attack_now` above 0.6 lets a staging assault
  go without waiting for its last groups, the scout, the night or the guns, once
  half of the force is at the assembly area and strong enough for the enemy known
  there.
- **Preparatory fires** (p > 0.6): while the main effort's assault is still
  forming up, the artillery shells its defenders (or the objective centre
  when no fresh contact is known there), with the usual cooldown and
  danger-close checks.
- **Reports**: when advice changes a decision the HQ message says so:
  "Attack on Agia Marina postponed - intel too old", "Assault on X aborted -
  staff assesses untenable, disengaging", "Reserve committed on X on the staff's
  advice".

### Installing the extension and the key

Arma cannot do HTTP from SQF, so a tiny native extension (`extension/aic_jev`,
Rust) posts the request on a background thread and hands the answer back
through the engine's `ExtensionCallback` event.

With the zip made by `hemtt release`, begin with step 3: the extension for both
systems and its licences are in it. The key is not.

1. Take the ready-made binary from `extension/aic_jev/dist`: `aic_jev_x64.dll`
   for Windows, `aic_jev_x64.so` for a Linux server. (To build it yourself, see
   `extension/aic_jev/README.md`.)
2. Put the binary in the mod folder root, next to `mod.cpp` (`@aic/`). If you
   pass the mod on with a binary, add `THIRD_PARTY_NOTICES.txt` from the same
   folder: the licences of the packages in it ask for that.
3. Give the server a TypeSafe API key, one of:
   - the environment variable `TYPESAFE_API_KEY`,
   - a file `aic_jev.key` (one line) in the game's working directory (the
     folder the server is started from),
   - at runtime: `"aic_jev" callExtension ["setKey", ["<key>"]]`, only from a
     file that stays on the server, such as an addon loaded with `-serverMod=`.

   **Never put the key into the mission**: not into `init.sqf`,
   `initServer.sqf`, `description.ext` or an init field. Every player who joins
   downloads the whole mission file, also the parts that only run on the
   server, and can read the key in it and use it at your cost. If you have
   already shared a mission with a key in it, make a new key at
   [TypeSafe](https://console.typesafe.ai/keys) and withdraw the old one.

   After setting or changing the key while the game runs,
   `[] call AIC_fnc_jevInit` on the server tries it at once.
4. Start the server. The RPT shows `[AIC] Jev available: <reason>` once a
   commander starts, or `[AIC] Jev unavailable: <reason>` when the extension
   or key is missing (the general then runs without advice). The same line
   comes when the service refuses the key or five requests in a row fail; the
   server then tries again after 1, 2, 4 ... at most 15 minutes and says `Jev
   answers again` when it is over.

Only the server needs the extension; clients need nothing.

**BattlEye.** On a PC where Arma runs with BattlEye, extensions that BattlEye has
not whitelisted are blocked
([callExtension](https://community.bistudio.com/wiki/callExtension) in the
Bohemia wiki, [SITREP #00109](https://dev.arma3.com/post/sitrep-00109)). We know
of no such approval for `aic_jev` and have not tried it in the game with BattlEye
on, so expect it to be blocked when you play alone or host from the game that
way. A blocked extension should do no harm: the RPT says `Jev unavailable:
extension not loaded` and the general runs without advice. On a dedicated Windows
server that did not have BattlEye turned off, the extension loads.

### Public API for mission makers

Anything can be asked about any state; answers arrive asynchronously, so a
script asks in one place and reads the answer later (next frame or later,
never by waiting on the call):

```sqf
// a yes/no question about an ambush site
private _q = createHashMapFromArray [
    ["ambush", createHashMapFromArray [
        ["type", "noul"],
        ["instructions", "Is this a good ambush site for a squad with two machine guns?"],
        ["criteria", createHashMapFromArray [
            ["true", "Covered firing positions, a single approach and an exit the enemy can't see"],
            ["false", "Open ground, several approaches or no way out"]
        ]]
    ]]
];
private _state = createHashMapFromArray [["road", "narrow valley road, forest both sides, 60 m to the treeline"]];
private _id = ["myTag", _state, _q] call AIC_fnc_jevAsk;   // request id, or -1 if Jev is unavailable

// later (next frame or later):
private _a = ["myTag"] call AIC_fnc_jevAnswers;             // empty HashMap (createHashMap) until answered (or older than 120 s)
if (count _a > 0) then {
    private _p = (_a get "ambush") get "value";              // probability 0..1
    diag_log format ["ambush site: %1 (confidence %2)", _p, (_a get "ambush") get "confidence"];
};
```

`AIC_fnc_jevAsk [tag, state, questions, model(optional)]` takes a string, an
array of strings or a HashMap as the state and a HashMap of question id →
question in the API shape (`noul`, `choice` with `criteria` key → description,
`score` with `criteria` as a list of levels). `AIC_fnc_jevAnswers [tag,
maxAge(optional, 120)]` returns a HashMap question id → `{"type", "value",
"confidence", "probs"}` plus `"_time"`, `"_latency"`, and `"_assault"`, or an empty HashMap.
A commander's current advice is in its HashMap under `"advice"`.

### Cost and privacy

TypeSafe charged $0.042 per million input tokens and nothing for the answers when
this was last checked (23 December 2026, for `jev-latest`; look at
[their documentation](https://docs.typesafe.ai) for today's price). A request has
up to about 10,000 characters, by our estimate some 3,000 tokens, also in a very
large battle: about **$0.00013 each**. A general who asks every 30 s sends 120 an
hour and costs **about 1.5 cents an hour**, two generals twice that. At most
`jevMaxPerMinute` (30) requests a minute leave the server, so even with many
generals it stays below about 25 cents an hour. `jevInterval` spaces the requests
out: 120 instead of 30 s costs a quarter. TypeSafe's console shows what was really
used.

`jev-latest` moves on when TypeSafe releases a new model. Who wants the same
answers for longer sets `jevModel` to a fixed version from their documentation.

The situation summary is sent to TypeSafe's API: unit counts and types, power
estimates, losses, the names you gave the objectives and their positions relative
to the HQ (distance and bearing, never map coordinates), the operation under way,
stores, wounded, threat clusters, time of day and
weather. No player names, no chat, no mission or server name; as with any request
on the internet TypeSafe sees the server's address, and the key tells whose account
it is. So put nothing private into the name of an objective.
Set `jevEnabled` to false (or leave the extension out) if that is not
acceptable for your server.

## Working on the mod

The [live review tracker](docs/REVIEW_TRACKER.md) records dated bugs, improvement
work, owners, fix commits, verification results, and history. Contributors and AI
models should start with [AGENTS.md](AGENTS.md) and the
[coordination and handoff guide](docs/MODEL_HANDOFF.md) before claiming work.
The [2026-11-03 review](docs/reviews/2026-11-03-initial-review.md) preserves the
original evidence; current status lives in the tracker.
[How the AI of Arma 3 moves and fights](docs/ARMA_AI_NOTES.md) says what the
game's own AI does, how we measured it, and what this mod does about it.

## Building the PBO

The source layout:

```
addons/main/            -> aic_main.pbo  (prefix z\aic\addons\main, see $PBOPREFIX$)
  config.cpp, CfgFunctions.hpp, CfgVehicles.hpp
  functions/<category>/fn_<name>.sqf
mod.cpp
.hemtt/project.toml
```

### HEMTT (recommended)

1. Install [HEMTT](https://hemtt.dev) (`winget install hemtt`, or download a
   release binary). CI uses a fixed version, set in
   `.github/workflows/sqf-and-hemtt.yml`.
2. From the repository root, run:
   - `hemtt check`: lint the config and SQF.
   - `hemtt build`: development build into `.hemttout/build`.
   - `hemtt release`: binarised, signed build and a zip in `releases/`.
   - `hemtt launch`: build and start Arma 3 with the mod loaded.
3. The finished mod folder `@aic` is inside `releases/aic-<version>.zip`:
   `addons/aic_main.pbo` with its signature, the key in `keys`, and `mod.cpp`.
   (`.hemttout/release` holds the same files without the folder `@aic`.)
   How to make and check a release is in [docs/RELEASE.md](docs/RELEASE.md).
   Nobody has loaded such a zip in the game yet.

### Regression tests and static checks

**Every change is tested the same way, with one command**
([docs/TESTING.md](docs/TESTING.md)): `python tests/loop.py` after every change,
`python tests/loop.py merge` before a merge, `python tests/loop.py full`
overnight or before a release. It runs the static checks and, on a test server
that stays on, the tests the change needs. The rest of this section says what
the checks and tests are.

Static checks (`python3 tests/lint-sqf.py`, also run in CI via
`.github/workflows/sqf-and-hemtt.yml`) validate balanced delimiters/quotes,
1:1 `CfgFunctions.hpp` registration, `private` scoping, headers, `AIC_fnc_do`
command whitelist entries, `AIC_fnc_*` references, `AIC_fnc_getSetting` keys,
`CfgRemoteExec` targets, `#include` prefixes, mission `initServer.sqf` wiring,
links and section names in the Markdown files, that every test is named in this
section, and
`bash -n tests/run-arma-tests.sh`. `hemtt check` parses the mod, and
`python3 tests/check-missions.py` lets HEMTT parse the scripts, `mission.sqm` and
`description.ext` of the test missions as well.

`tests/choose-tests.py` is what `tests/loop.py` takes its tests from. By itself
(`--base <branch>`) it names the tests a change needs, the most telling first,
within 30 minutes (`--minutes`); `tests/README.md` is
the table of all tests with their minutes and what they cover (written by
`--table`, not by hand).

`tests/run-arma-tests.sh` (Git Bash on Windows) is the ordinary run with a new
server for every mission; the loop uses it for tests with headless clients or
other mods. It runs `hemtt check` and
`hemtt build`, starts a local dedicated server (`arma3server_x64.exe -autoInit`)
for each mission in `MISSIONS` (default: `aic_regression.VR`,
`aic_scenarios.Stratis`, `aic_city.Altis`, and `aic_airlift.Tanoa`), and reports
from the RPT:

- `tests/missions/aic_regression.VR`: function and regression checks covering
  F01–F13 (`t_f01_danger_close`, `t_f02_park`, `t_f03_f04_surplus`, `t_f05_direct_go`,
  `t_f06_hq_capture`, `t_f07_antiair`, `t_f08_power`, `t_f09_cas_rearm` incl.
  `R01`, `t_f10_march`, `t_f11_split`, `t_f12_supply_abort`, `t_f13_markers`), mortars that get new shells (`t_mortar_ammo`)
  and F19 (`t_f19_air_reveal`),
  Jev client/advisor (`t_jev`), the Jev extension itself (`t_jev_ext`), how much Jev is told in a battle of 90
  groups a side (`t_jev_size`), `t_paradrop`, `t_replan`,
  `t_under_fire` (bullets that pass close by are noticed, and are no hit), `t_hc`, `t_path`,
  `t_cache`, `t_assault`, tanks in twos (`t_armour_pairs`), `t_posts`, a town built in the editor (`t_placed_houses`), `t_recover`, `t_lz`, `t_air_ways`, where gunships attack from (`t_gunship_ways`), what they do in an assault (`t_gunship_assault`), `t_support`,
  `t_i05_loadout` (per-vehicle loadout/AA cache invalidation and refresh, no anti-air vehicle without anti-air missiles),
  `t_other_mods` (guns, shells and vehicles told apart by their config, and which vehicles are armed; also those of RHS and CUP if they are loaded),
  `t_setidle`, `t_fires` (one battery per HE mission, vehicles' covering fire),
  `t_hc_march` (march resumed after a handover), `t_hc_fire` (fire at a
  marching squad on a client), `t_hc_two` (`HC=2`: two clients, one of them
  drops out), `t_player` (the headless
  client plays a soldier: F01, F10, F11 and F12 with a real player; all three need `HC=1`), `t_enemy_power`,
  `t_air_requests` (one fighter per aircraft, gunships before ground targets), `t_ride_phase`, `t_broken_ride`,
  `t_recover_base` (a base that falls with squads on their way to it), `t_flee_on` (a broken squad that ran its own way goes on to its rally spot),
  `t_crew_lost` (pilots and drivers without their vehicle go home instead of attacking on foot),
  `t_crew_vehicle` (they man an empty vehicle at the base before a squad gives men for it), `t_crew_shot` (a vehicle that waited for its driver drives again when he went down on the way),
  `t_held_driver` (the driver of a parked vehicle can walk when he has got out, and gets in again),
  `t_crew_seats` (which seats are the crew's: a dead commander is replaced, and a squad never gets his seat),
  `t_air_seats` (nobody changes seats in a helicopter that has lifted off),
  `t_fall_back` (squads beaten in the same fight fall back together), `t_back_in_fight` (squads that are fit again, or whose town has fallen, do not go home),
  `t_teams_home` (men sent out from their squad who have had enough go back to it), `t_asks_again` (men off duty and men who search a house go along when their squad gets a new order),
  `t_rally_intel`, field glasses (`t_scan`), a cycle with time of its own (`t_own_time`), the opening (`t_opening`), a large army (`t_army`), squads told to hold (`t_hold_post`, `t_hold_block`), operations
  (`t_operation`, `t_op_reserve`), attacks that keep moving (`t_tempo`), an empty
  place behind places the enemy holds (`t_walkin_way`), the side an attack
  assembles on when other places of the enemy are near (`t_safe_assembly`), an assault
  that waits for those who are nearly there (`t_wait_rest`), whose groups set out so
  that all arrive together (`t_arrive_together`), the truck that comes after a squad
  on the march (`t_meet_truck`), trucks and tanks told to stay where they are (`t_hold_vehicles`),
  from one town to the next (`t_next_attack`, `t_next_ready`) with whole squads
  (`t_whole_squads`), the towns in front before those
  behind them (`t_front_towns`), what
  follows an attack (`t_after_attack`), the plan a battle starts with
  (`t_first_plan`), an assault that goes on past its time while it is getting somewhere (`t_goes_on`) and the squads that follow while the first ones still ride (`t_keep_sending`), feints (`t_feint`) that stay where they are (`t_feint_stays`), the postures of the front
  (`t_postures`) and early withdrawals (`t_withdrawal`), a town that is being
  fought over (`t_contested`), late reports
  (`t_reports`), what a mission maker is told about his mistakes (`t_notes`), squads whose records a loaded game has lost (`t_after_load`),
  wounded men (`t_wounded`, `t_wounded_edges`, `t_player_treats`), helpers from farther away
  (`t_wounded_search`), what kept a medic from getting there (`t_medic_way`) and their collecting point (`t_wounded_point`), men who lie unconscious for another mod (`t_out_cold`),
  ammunition (`t_ammo`, before an attack `t_ammo_attack`), vehicles that are
  repaired before the next attack (`t_repair_first`), supply trucks with
  ACE3 (`t_truck_cargo`), surrender
  (`t_surrender`, `t_prisoners_left`), prisoners a player has tied up with ACE (`t_tied`), air defences (`t_airdefence`), a gunship that is hit and goes home (`t_hit_goes_home`), guns that move and answer
  (`t_guns`), what the guns do first (`t_support_first`), attack waves (`t_waves`), places at the edge of the map (`t_map_edge`), whom the trucks serve first (`t_rides_first`), help for a place under attack before everything else (`t_rides_help`), trucks that drive ahead and pick up squads on the march (`t_rides_ahead`), squads that set off on foot at once while their truck comes after them (`t_walk_first`) and the road where they meet (`t_meet_road`), a truck that stands near the front in calm times (`t_front_truck`), supply convoys (`t_convoy`), depots (`t_depots`), planes
  against a parked vehicle (`t_cas_vehicle`), vehicles that wait for their turn in
  a column (`t_column_turn`), a helicopter that cannot land
  (`t_f20_lz_home`), a squad joined into another (`t_emptied`), vehicles that
  keep each other waiting (`t_jam`),
  squads that trade blocks of a town to save way (`t_trade`),
  squads that keep marching under fire from far away (`t_steady`), squads on foot that go round a held place (`t_walk_round`),
  men who run to their positions in a fight (`t_post_run`), men who run to their positions in a fight (`t_post_run`), the man with the
  launcher who goes where he sees the APC (`t_launcher_posts`),
  groups that leave command (`t_letgo`), the engineer of an ambush whose squad gets another order (`t_mines_end`),
  sandbags and guns that do not appear before a player's eyes (`t_fort_unseen`),
  the Eden modules as a mission maker sets them (`t_module`), one for each side,
  run twice, switched off and beside a player (`t_module_sides`), what the players
  are told, and that nothing is lost or said twice (`t_messages`, needs `HC=1`),
  which group is a base's quick-reaction force and how long (`t_qrf`),
  squads in one heap that spread out (`t_spread`),
  what is taken away after a fight and what is not (`t_cleanup`),
  planes on the ground without a job (`t_planes_wait`),
  the commander's view on the map (`t_debug_markers`),
  what guns and aircraft spend their time on (`t_firesupport`), all batteries
  before an assault and in front of a held place (`t_fire_plan`), the last shells kept for an assault (`t_gun_reserve`),
  two attacks and a helicopter that arrive together (`t_h_hour`), one that turns round when
  the hour is taken back (`t_air_back`) or the whole attack is called off (`t_air_off`),
  help on its way to a place that falls (`t_help`), also when it has to gather elsewhere (`t_help_moves`),
  squads from the rear for the next place after a loss (`t_second_line`),
  the scout before a counter-attack (`t_careful_counter`), what the log says about the strength an attack needs (`t_need_note`),
  how much of the army stays back from the attacks (`t_spare_troops`),
  an army too small to guard every place it holds (`t_small_army`), squads that
  wait for the scout of their main attack (`t_main_squads`),
  an armed car in a base (`t_hunt`),
  an alarm that comes before the attack (`t_early_alarm`), for what the sentries see and not for what they
  remember (`t_sentry_news`; one who shoots unseen: `t_hidden_shooter`), and the help that
  sets out with it (`t_alarm_help`),
  guns that stay manned (`t_keep_guns`), a mortar that gets another crew (`t_mortar_crew`), a place that keeps its posts when it
  sends squads away (`t_keep_posts`),
  the guns left behind in a town just taken get men and it is dug in soon (`t_take_over`),
  who stays in a town just taken and who goes on at once (`t_settle_in`),
  how many squads of a place patrol (`t_patrol_share`),
  one or two armoured vehicles stay there as well (`t_settle_armour`),
  garrisons, the wounded, prisoners and towing with squads on a headless client
  (`t_hc_steps`, needs `HC=1`),
  squads that change to a headless client while their halves join, an order
  comes in or a truck drives after them (`t_hc_third`, needs `HC=1`),
  the command post (`t_command_post`),
  what a stored squad counts for (`t_stored`),
  a place that is dug in only when it matters (`t_fort_late`),
  nothing put down in the hull of a parked vehicle (`t_bodies`),
  garrison men who stop at their positions (`t_arrive`),
  and a two-commander `t_soak` for `SOAK` seconds.
- `tests/missions/aic_scenarios.Stratis`: airfield/village fortifications
  (`t_fortify`), full paradrop sortie (`t_para_flow`), a V-44 that stays
  where it has landed (`t_vtol_flow`), helicopter rides and
  refuelling (`t_heli_ride`, `t_heli_twice`, `t_heli_riders`), eight landings at
  once (`t_landings`), helicopter insertions (`t_ropes`, `t_fastrope`,
  `t_hot_lz`), and boats on every order (`t_boats`), driven with 20 s cycles.
- `tests/missions/aic_city.Altis`: large-town and airfield layered garrisons
  (`t_city`, `t_airfield`, `t_blocks`), their vehicles staying in their posts
  (`t_vehicle_posts`) where they have room to shoot (`t_field_of_fire`), men in
  houses who see out and stand where they are of use (`t_window_posts`,
  `t_role_posts`),  a town attacked and defended block by
  block (`t_sweep`, `t_defence`), squads that hold out in their houses
  (`t_hold_houses`), ambushes and mines (`t_ambush`), six lorries that do not get through
  (`t_ambush_lorries`),
  places that are ready when the battle begins (`t_ready`),
  tanks behind a squad (`t_tanks`),
  squads that walk steadily into an empty town, fight when somebody is there and go on afterwards (`t_pace`),
  a place just taken (`t_secure`),
  a supply convoy with an escort (`t_escort`),
  life in a quiet garrison (`t_life`),
  crews beside their parked vehicles and men at a repair (`t_base_life`),
  lookouts (`t_lookout`),
  the enemy's main base known from the map (`t_enemy_base`),
  vehicles after an enemy who leaves (`t_pursuit`),
  blackout and hand flares at night (`t_dark`),
  enemy mines on a road (`t_clear`),
  a town held by stored squads (`t_stored_town`),
  men a ride left behind (`t_stragglers`),
  scout drones (`t_drone`),
  squads with a man a Zeus controls himself (`t_zeus_men`),
  and vehicles at a base: parking (`t_parking`),
  supply points (`t_supply`), trucks at an aircraft (`t_apron`), towing (`t_tow`, `t_tow_ends`), taking a vehicle on
  the ropes in a busy battle (`t_hitch`), getting unstuck (`t_stuck`),
  going in behind the squad they carried (`t_ride_follow`), squads that go on
  from where they are set down (`t_set_down`) and trucks that stop behind the
  assembly area (`t_drop_behind`) and apart from each other
  (`t_drops_apart`), an attack that sets out in a
  column (`t_column`), roads round the enemy (`t_safe_road`), attacks with
  no safe road (`t_shut_road`), drives that wait for one (`t_safe_waiting`),
  a question for a road that the game leaves open (`t_no_answer`),
  squads that wait close behind the front (`t_near_reserve`) and
  vehicles that come to the squads they pick up (`t_pickup`), out of the
  enemy's sight (`t_pickup_view`).
- `tests/missions/aic_play.Stratis` (not in the default run): the small battle of
  a first try, 27 men against 24, set up in the editor with nothing but the
  modules. Both commanders give orders, the place between them is taken, the
  armies meet and somebody attacks (`t_play`, give it `SOAK=2400`). Nobody dies and
  nothing is wrecked by what the mod puts up; guns stand upright where they were
  planned and are manned (`t_nothing_blows_up`, also in `aic_city.Altis`; run it alone).
- `tests/missions/aic_situations.Stratis`: moments of real battles, built up again
  in seconds, and what the generals order then: the first cycle of a small battle
  (`t_sit_small_start`), its scout on the way to the main attack (`t_sit_main_scout`)
  and its main attack short of men after the first fight (`t_sit_main_short`). The
  recordings are in `tests/situations`.
- The battle watcher (`tests/missions/common/watch.sqf`) ends a test battle at the
  first sign of trouble and says what it saw; `t_watch` in `aic_regression.VR` checks it.
- `tests/missions/aic_airlift.Tanoa`: three squads flown by one Blackfish from
  Tanoa's main airport to the farthest airfield, delivered with their orders,
  and the plane turned around (`t_airlift`).
- `tests/missions/aic_stress.Altis` (load test, not in the default run): two
  armies of `GROUPS_PER_SIDE` groups each (default 80), server FPS without
  and with the commanders for `SOAK` seconds, the commanders' per-step cost,
  and one cycle per side measured unscheduled (`t_stress`).
- `tests/missions/aic_battle.Altis` (large battle, not in the default run): 113
  BLUFOR groups at the main airfield attack 102 independent groups in and
  around Kavala, 11.7 km away (`t_battle`; `t_targets` only compares two ways to
  ask squad leaders what they know). It reports numbers to compare one version with
  the next: how soon every group has an order, how many groups are out and
  attacking, how many defenders stand in their positions, squads standing on
  top of each other, ground taken, men left, FPS and the length of a cycle.
  `SOAK=900` shows the start, `SOAK=2700` the whole battle. Its second test,
  `t_close`, is a smaller battle (46 against 41 groups, four places 2 to 4 km
  from the airfield) in which everything the commander can do comes into play.
  `t_next_town` (`SOAK=840`) begins where that battle takes its first town and
  says for every group why it does not attack the next one. `t_slices` compares
  the first orders of 90 groups given in one frame and in slices.
  `t_supply_battle` (`SOAK=1000`) is about supply: 15 squads and 12 vehicles a
  side that start short of ammunition and fuel, some damaged, two unable to
  move, with a fuel, a repair and an ammunition truck at each base. It says who
  drove to a supply point, who had a truck or a tower sent, how long that took,
  and who never got what he needed and why.

`HC=N` also starts N headless clients on the same PC (every mission has three
slots), and `ONLY=<text>` runs only the test files whose name contains it. The
VR mission then checks that a squad is handed over, that commands, events and
intel cross between the machines, and the stress test reports how many groups
run on the headless clients and their FPS.

```bash
ARMA="/d/SteamLibrary/steamapps/common/Arma 3" SOAK=240 tests/run-arma-tests.sh
MISSIONS=aic_scenarios.Stratis tests/run-arma-tests.sh
MISSIONS=aic_stress.Altis SOAK=600 GROUPS_PER_SIDE=80 tests/run-arma-tests.sh
MISSIONS=aic_battle.Altis SOAK=2700 ONLY=t_battle tests/run-arma-tests.sh
MISSIONS=aic_battle.Altis SOAK=2700 ONLY=t_close tests/run-arma-tests.sh
MISSIONS=aic_battle.Altis SOAK=1000 ONLY=t_supply_battle tests/run-arma-tests.sh
HC=2 MISSIONS=aic_stress.Altis tests/run-arma-tests.sh
```

To see where a commander's time goes in your own mission, set
`AIC_ns set ["profile", true]`: every cycle logs its slowest steps, and the
commander key `"profile"` sums each step's calls, total and worst time.

It copies each mission (plus `tests/missions/common/*.sqf`) to
`<ARMA>/MPMissions/` and keeps the staged mod, server profiles and RPTs in
`.hemttout/arma-test`. It refuses to start while another dedicated server
runs and stops only the server it started. Checks that need DLC data or an
airfield the map lacks report `SKIP`. Exit code `0` means `DONE` was logged,
every executed check passed (`SKIP`s allowed), `ONLY=` (if set) matched at
least one test across the selected missions, every headless client (if `HC > 0`)
wrote an RPT, and no server or headless-client RPT has a script error (`1` on
test/RPT/match failures; `2` on preflight or missing server RPT).

### Arma 3 Tools: Addon Builder

1. Open **Arma 3 Tools > Addon Builder**.
2. Source directory: `addons\main`. Destination: `@aic\addons`.
3. In Options, set the **Addon prefix** to `z\aic\addons\main` and add `*.sqf`,
   `*.hpp` and `$PBOPREFIX$` to the list of files to copy directly.
4. Pack, then copy `mod.cpp` into `@aic`.
5. Start Arma with `-mod=@aic`. On a server, load the mod on the server. Clients
   need it too if you want the Eden modules, but all logic runs on the server.

## Architecture

All state lives in plain HashMaps, as specified in `CONTRACT.md`.
The mod namespace `AIC_ns` (one global HashMap) holds everything; its
`"commanders"` entry maps each side to a commander HashMap, which holds settings,
groups, group records (keyed by `hashValue group`), objectives (an array for
ordered iteration plus the `objectiveIndex` HashMap id -> record for
lookups, read with `AIC_fnc_getObjective`), contacts, threats, the current
plan and support timers.

`AIC_fnc_createCommander` builds that state and registers the side's groups.
It sets HQ to the side's `aic_base_<side>` marker nearest to the average
position of those groups (without such a marker: the average itself, moved
onto land if it falls into water), collects objectives, and
spawns `AIC_fnc_commanderLoop`. The loop calls `AIC_fnc_commanderCycle` every
`loopInterval` seconds, or earlier when a replan has been requested (see
"Reacting between cycles"). The first cycle runs in a few pieces at the start of
the mission (the plan, the orders, the garrisons, the rest), each in one go but
for the orders: they go out in slices of `openingSlice` seconds with a frame
between them, so a large army has its orders within a few seconds and the server
does not stand still for it; the later ones are spread over many
frames, and two generals do not think at the same time: one waits up to three
seconds for the other. The layout of the towns is worked out just before it, one place a frame
and for a second and a half at most. Each cycle runs these steps in order:

| # | Step | Function(s) | Result |
|---|---|---|---|
| 1 | Register | `registerGroups` | Picks up new AI groups and drops dead or excluded ones |
| 2 | Assess own forces | `updateGroups` (`classifyGroup`, `groupPower`) | Strength, morale and power per group, plus `ownPower` |
| 2a | Due orders | `drainOrders` | Issues previously queued orders whose delay expired during the sleep |
| 2b | Headless offload | `hcBalance` | Moves eligible ground groups to the headless client with fewest units (if `useHeadlessClients`) |
| 3 | Gather intel | `gatherIntel` | Enemy contacts from what friendly leaders (and HC reports) know, plus `enemyPower` |
| 4 | Cluster | `clusterThreats` | Threat clusters within 500 m, sorted by power |
| 4a | Air defences | `airDefenceCycle` | Known anti-air weapons are remembered, and those in the way shelled (if `airDefenceFirst`) |
| 5 | Objectives | `unitPicture`, `updateObjectives` | Owner of each objective from units in its radius |
| 5a | Command post | `commandPost` | The headquarters is set up, watched, and set up again when it was lost (if `commandPost`) |
| 6 | Advice | `jevAdvisor` (`jevState`, `jevAsk`, `jevAnswers`) | Last cycle's Jev answers become `advice` and the next batch of questions goes out (if `jevEnabled` and the extension is available), so the stance, the scores and the plan all act on the same batch |
| 6a | Stance | `determineStance` | Power ratio × aggression (plus Jev `posture` bias) gives OFFENSIVE, BALANCED or DEFENSIVE |
| 7 | Score | `scoreObjectives` | Priority, enemy ownership, distance and local threat |
| 7a | Front | `frontPostures` | Each objective gets its own posture: attack on local strength, hold, or give up a place that cannot be held (if `frontPostures`) |
| 7b | Operation | `operationCycle`, `pursuitCycle`, `huntCycle` | One main attack, supporting attacks near it and a reserve that goes where it goes well; ends when the aim is taken, the main attack fails or losses pass 30 to 50 % (by aggression). Vehicles go after an enemy who leaves a place just taken (if `pursuit`), and after a weak one inside a place of ours (if `huntIntruders`) |
| 7c | Town defence | `townDefence` | Squads in a town fall back block by block and counter-attack lost blocks (if `defenceInDepth`) |
| 7d | Help | `helpCycle` | Groups on their way to a place that has fallen or will not hold gather and go in together (if `helpTogether`) |
| 8 | Plan + orders | `garrisonCycle` (homes only), `allocateForces`, `queueOrder`, `drainOrders` | Assigns homes first, plans assignments (ATTACK, DEFEND, PATROL, RETREAT, RECON, ...), queues delayed orders (`orderDelay`, infantry first), and issues due orders through `issueOrder` |
| 9 | Garrisons & logistics | `garrisonCycle`, `manGuns`, `manMortars`, `garrisonLife`, `baseLife`, `transportCycle`, `ridesAhead`, `frontTrucks`, `secureCycle`, `recoverCycle`, `airliftCycle`, `towCycle`, `resupplyCycle`, `woundedCycle`, `surrenderCycle`, `squadAmmoCycle`, `convoyCycle`, `supplyCycle`, `depotCycle`, `needCycle`, `readyStart` (first cycle only), `fortifyCycle`, `ambushCycle`, `mineCycle`, `lookoutCycle`, `droneCycle`, `feintCycle` | Garrison refills and stand-to; men off duty where it is quiet, crews beside their parked vehicles; vehicle/helicopter transport rides; places just taken searched and worn-out squads relieved; broken-group rally/recovery/refills; inter-airfield plane airlifts; disabled vehicles towed home; vehicles that run low sent to a supply point; the wounded treated and fetched, prisoners taken, squads filled up with ammunition; convoys between bases (if `limitedSupplies`); repair/fuel/ammo supply trucks; objective fortifications/service points; ambush teams, mines laid and cleared, lookouts, scout drones and feints |
| 9a | Short ways | `tradeBlocks` | Squads just sent into a large town trade their blocks when that saves way (if `tradeBlocks`) |
| 10 | Follow-up | `freeVehicles`, `monitorOrders` (`setIdle`), `launcherPosts`, `assaultCycle` | Stuck vehicles freed, finished tasks reset to IDLE (`AIC_fnc_setIdle`), stuck groups re-issued, garrisons placed, and staged assaults started/escalated/called off |
| 10a | Squads | `teamCycle`, `spreadCycle` | Teams of one squad and remnants merge again, bunched-up infantry spreads out (if `dynamicSquads` / `spreadGroups`) |
| 10b | Cleanup | `cleanupCycle` | Old bodies and wrecks of the side, queued by the Killed handlers, are deleted (if `manageCleanup`) |
| 11 | Parking | `dynSimCycle` (`setGroupSim`) | Settled groups are parked with dynamic simulation, and needed or threatened ones are woken (if `manageDynSim`) |
| 11a | Unit caching | `cacheCycle` (`cacheGroup`, `uncacheGroup`) | Far idle/garrisoned infantry squads are stored as data and restored when players or enemies approach (if `cacheDistance` > 0) |
| 12 | Support | `counterBattery`, `supportCycle` (`fireMission`, `tasksAir`, `hasCombatAmmo`), `nightCycle` | Answers to the enemy's guns (if `gunsMove`), smoke screens, night illumination, preparatory fire, HE artillery and CAS from idle armed aircraft with combat ammo; at night vehicles without lights and hand flares (if `blackout` / `handFlares`) |
| 12a | Rearm | `rearmCycle` (`heldAirfield`, `hasCombatAmmo`, `setIdle`) | Planes out of combat ammo, low on fuel or damaged land at a held airfield, are restocked and return to IDLE |
| 13 | Present | `updateDebugMarkers`, `report` | Debug map markers (group labels show the task, strength, role QRF / SBF / RES and morale or BROKEN) and throttled side-chat reports |

Subsystems are split by folder, and each one owns the commander keys listed in
`CONTRACT.md`:

- **core**: lifecycle, settings, the loop and the Eden module glue.
- **groups**: registration, classification and power.
- **hc**: headless clients, and the commands that run where a group is local.
- **intel**: contacts, threats and objectives.
- **strategy**: stance, scoring and allocation.
- **orders**: waypoint construction and monitoring.
- **support**: artillery and CAS.
- **logistics**: dynamic simulation parking, garrisons and transport.
- **jev**: the Jev decision-model client (extension calls, JSON, the advisor).
- **ui**: reports, debug markers and colours.

Fixed values that several functions share (stuck timeout, re-issue
tolerances, near-HQ radii, the 1500 m threat radius, transport drop offsets,
the report throttle, the hostility threshold, ...) are `#define` constants in
`addons/main/script_component.hpp`, included by each function that uses them
with `#include "\z\aic\addons\main\script_component.hpp"`. User-tunable
values stay settings: `AIC_fnc_getSetting` returns the default whenever a
setting is missing or has the wrong type, so no function repeats a default.

The support step works like this. The commander walks the threat clusters from
strongest to weakest, and only considers clusters with a contact seen in the
last 120 s. For artillery, it looks for an ARTY group with a gun that has the
cluster inside `inRangeOfArtillery`. `fireMission` then picks the best HE-like
magazine from `getArtilleryAmmo` (no smoke, illumination, mines or guided
rounds), refuses the mission if any friendly unit is within 150 m, and calls
`doArtilleryFire`. For air, the commander picks the nearest armed HELI or PLANE
group that is idle, or is back on its loiter waypoint, has combat ammunition and
enough fuel. `tasksAir` reveals the known enemies at the target to it and gives
it a SAD waypoint followed by a LOITER waypoint near HQ. Arma forgets revealed
targets beyond the view distance, so `airReveal` shows them to the crew again
on the way in.

Reports go out through `AIC_fnc_sideMessage`, which sends
`[[side, "HQ"], text] remoteExec ["sideChat", side]`, so
only players on that side see them. Debug markers are created on the server with
`createMarker` under stable keys (`aic_dbg_<side>_<key>`), diffed against
cached state so local setters and the final global `setMarkerColor` commit run
only when new or changed, and stale markers are deleted when no longer drawn.
