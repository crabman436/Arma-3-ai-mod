# An army that moves together, steps 30 to 44: plan — 2026-12-23

Owner: Claude (Opus 5.6). It follows [steps 20 to 29](2026-12-23-more-realism.md). Same rules: one branch and pull request per step, a setting that turns it off, an in-game test, no slower in the large battle, existing mission settings keep working.

**State (2026-12-23):** steps 30 to 36 have landed, see I12 in the [tracker](../REVIEW_TRACKER.md#i12). Steps 37 to 42 have landed, see [I13](../REVIEW_TRACKER.md#i13). Steps 43 and 44 are not built.

## Steps 30 to 36

The question was what a player who watches a battle for an hour would still find unrealistic. The answers come from the logs of three battles of 45 minutes to an hour (`t_battle`, `t_close`) and were checked in the source with steps 20 to 29 applied. The battles are older than the fixes for attacks, fire support, stuck vehicles and rides (I11, F24). Measured with `t_close`, 45 minutes, about 45 groups a side, both runs next to each other: without steps 20 to 36 (`b35ad68d`) 128 reports of stuck vehicles, 4 attacks started, one town taken (after 14 minutes), WEST 144 of 251 men left, GUER 154 of 248; a cycle took 1.2 s (WEST) and 1.1 s (GUER); with them (`1a825343`) 15 reports of stuck vehicles, 3 attacks started, two towns taken (after 16 and about 38 minutes), WEST 182 of 251 men left, GUER 115 of 248; a cycle took 1.4 s and 1.2 s.

| Step | What | Seen in the logs | Size | State |
|---|---|---|---|---|
| 30 | **Order of march.** Squads mount at one loading place. Columns of four to eight vehicles, armour in front, a start time for each, fixed gaps, one road. The trucks go back together for the second lift. | Every vehicle drives alone and all leave together. 284, 304 and 569 reports of stuck vehicles in three battles; 28 of 85 land groups were out after 11 minutes, 54 after 21. | L, two pull requests: loading place and start times, then the column | built (one pull request) |
| 31 | **H-hour, and air assaults that belong to it.** Supporting attacks start shortly before the main one. The air assault waits at its pickup zone, flies in one wave and lands when the ground attack starts. | Each assault picks its own start: a supporting attack was called off six minutes before the main one began. Helicopter squads leave the second the plan is made; one landed alone, broke after two minutes, and the assault came five minutes after that. | M | built |
| 32 | **A fire plan.** All guns in range fire before an assault and lift when the infantry goes in. Places that are held have planned targets on the ways into them. | One battery per turn, one turn per side: eight mortars fire no more than one. A place under attack gets no priority. | M | built |
| 33 | **Garrison vehicles stay in prepared posts.** They take them once, before the battle, and have one other post each, reached by road. | 228 of 569 stuck reports are cars and APCs in the middle of the town they defend. 6 of 16, then 13 of 26, at the end 4 of 24 were in their posts. The first task is to find out what makes them move again. | M | built |
| 34 | **Armour in pairs, and no taxis.** Two tanks stay together, near the enemy one covers while the other moves. Tanks carry squads only when nothing else can come. Setting `armourPairs`. | 3 of 31 and 3 of 30 rides were tanks. In an assault each tank gets an overwatch place or a squad of its own. | S for the taxis, M for the pairs | built |
| 35 | **Falling back together.** The neighbours cover, the broken go back to one place, small remnants are put together there, one lift takes them home. | 29, 33 and 12 broken squads in the three battles; each went back alone, about 1000 m, and was fetched alone. | M | built |
| 36 | **A collecting point for the wounded.** Squads bring their wounded to a covered place behind the attack, one vehicle takes several. Setting `woundedPoint`. | A truck drives 2.9 km, later 3.4 km, for one wounded man each time, and turns back because of enemies on the road. | S to M | built |

None of them should cost measurable time in the commander's cycle, except step 30 (one loop per column every two to three seconds) and step 32 (more range checks; the shells themselves are the cost, so the rounds per side and minute are capped).

## How each is tested

- **30:** eight vehicles and six squads at a base, one target 3 km away. All leave in order, gaps stay between 30 and 150 m, nobody stands for more than 60 s, all arrive within 3 minutes of each other. In `t_close`: stuck reports and moved vehicles at most half of the new "before".
- **31:** two assaults and one helicopter squad: the starts lie within 90 s, the squad is on the ground at most 60 s before the start, and a limit ends the wait when one attack never gets ready.
- **32:** four mortars as four batteries: all four fire before the assault, none on the objective after GO, a reported group in front of a held place is fired at, own men within 150 m still stop it.
- **33:** eight vehicles in Kavala, ten minutes with alarms from one side: seven of eight in place after four minutes, at most one change of post each, no stuck report.
- **34:** `t_armour_pairs`: a truck farther away is taken before a tank; two single tanks in one assault stay within 150 m of each other and do not both move near the objective.
- **35:** three squads, two of them broken: same rally place, the third fires while they leave, remnants of three and four men end as one squad.
- **36:** `t_wounded_point`: three wounded men in two squads, one trip, all three aboard.

## Looked at and left out

- **"Assault planned" again and again on a town just taken:** an attack order for a place of our own is turned into its defence now.
- **Assembly areas in view of the enemy:** the search for them already prefers dead ground.
- **A main attack with a quarter of its force in place:** should be cured by "Attacks: enough force" (I11). If the new battle still shows it, step 30 is the cure.

## Steps 37 to 44

They come from the logs of three battles (`t_close`) before steps 30 to 36. The squads of those battles were riflemen only, without launcher or machine gun; since then the battles are fought by real squads.

| Step | What | Seen in the logs | Size | State |
|---|---|---|---|---|
| 37 | **The next attack is ready when the first is won.** While the first town is being cleared, the reserve and a scout prepare the next one. The next operation sets out as one force. What is left of beaten squads waits for its ride until then. | No assault started any more once the first town had fallen: for 23, 15 and 34 minutes, to the end of each battle. Squads set out one to three at a time. | M to L | built |
| 38 | **Places are ready when the battle begins.** What a side holds from the start is dug in, mined and watched within two minutes, not in sight of a player. | Digging started after two minutes, six objects every 45 s for the whole side. Two towns never got a sandbag, one of them the first to be attacked. | S | built |
| 39 | **A base that lives.** Crews rest beside their vehicles and mount at an alarm or an order. Repairs are done by men and take as long as the damage is bad. | Crews sat in their parked vehicles for the whole battle. A wreck was whole after 20 s with nobody working on it. | M | built |
| 40 | **Somebody goes after an intruder.** An armed vehicle and a team with launchers hunt him from two sides, the posts stay manned. | One armed car drove about in and beside a base for seven minutes: seven alarms, 5 to 11 groups told, nobody went after it. | S to M | built |
| 41 | **Roads round places the enemy holds.** If every road leads past the enemy, squads get off before him and walk. | For 7 of 72 rides on the ground even the straight line passes within 300 m of another enemy place. Three trucks were lost there. | M | built |
| 42 | **Reinforcements come together and in time.** Help that comes too late gathers outside and goes in together. | Squads went to a town one by one, the last after it had fallen. The counter-attack had not started 23 minutes later. | M | built, see [I13](../REVIEW_TRACKER.md#i13) |
| 43 | **Depots that show the store.** Stacks of crates and drums that shrink and grow with the store, can be blown up, and are booty. | A base counts its store, but a player sees only the three objects of the service point. | M | not built |
| 44 | **Support weapons on the last 800 m.** Anti-tank and machine-gun teams take a fire position first, the others cross under their fire. | Not to be judged from battles without launchers and machine guns; to be decided from a battle with real squads. | M | not built |

How each is tested:

- **37:** `t_next_attack`, `t_next_ready`: records set by hand; once it goes well at the main attack the next aim is known, and after the capture its orders leave together. `t_next_town`: a battle that begins where the long one takes its first town. In `t_close`: from "taken" to the next "starts" under 12 minutes.
- **38:** `t_ready`: a town and a base held from the start are dug in, mined and watched after 150 s; a place taken later is dug in slowly.
- **39:** `t_base_life`: after a quiet time the crews are out beside their vehicles; at an alarm or an order they are back in; a man kneels at a vehicle while it is repaired.
- **40:** `t_hunt`: an enemy car drives through a base; two groups go after it, the others keep their posts, and the hunters come back.
- **41:** `t_safe_road`: an enemy place on the direct road; the vehicles drive round it, or the squads get off before it.
- **42:** `t_help`: the town changes hands during the ride; nobody is set down at it, all gather and go in as one assault.
- **43:** the stacks differ with the store at 100 % and 20 %; one destroyed makes the store smaller; a convoy makes it grow.
- **44:** two squads against a house: the machine guns fire before the first man crosses the last 300 m.

The order can change when a test or a review shows that something else matters more.
