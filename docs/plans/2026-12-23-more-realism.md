# More realism, steps 20 to 29: plan — 2026-12-23

Owner: Claude (Opus 5.6). The maintainer asked on 2026-12-23 for twelve more hours of fixes and more realistic behaviour. It follows [steps 1 to 19](2026-12-22-large-battles.md). Same rules: one branch and pull request per step, a setting that turns it off, an in-game test, no slower in the large battle, existing mission settings keep working.

**State (2026-12-23):** all ten steps have landed, see I11 in the [tracker](../REVIEW_TRACKER.md#i11). Steps 30 to 44 are in [an army that moves together](2026-12-23-moving-together.md).

What is missing today was checked in the source with steps 1 to 19 applied.

| Step | What | Missing today |
|---|---|---|
| 20 | **Tanks and infantry together.** In towns, tanks and APCs move behind a squad and stop when it stops. Armour without infantry does not drive into a town, it fires from outside. | Vehicles and squads each follow their own waypoints; armour without infantry attacks straight into the town. |
| 21 | **Securing a captured place.** Squads search the buildings the enemy held, the defence faces the way the enemy went, and worn-out attackers are relieved by fresh squads. | Attackers get a defence order and stay; no building is searched; nobody is relieved. |
| 22 | **Convoy escorts.** Supply convoys get an armed vehicle when one is free. The commander remembers where vehicles were ambushed and sends later convoys another way. | Trucks drive alone, the route is always the engine's shortest. |
| 23 | **Mine clearing.** Engineers clear mines their side has found on its roads. Vehicles stop short of a known field until it is cleared. | Mines are laid, but nobody looks for them. |
| 24 | **Life in a garrison.** With no enemy near, part of a squad is on watch and the rest is off duty by its building. Small foot patrols walk the streets, the watch changes. At an alarm everybody goes to his post. | Every man stands at his post day and night. |
| 25 | **Observation posts.** Two or three men on high ground outside a held place watch the approaches, report early and fall back. | Sentries stand at the edge of the place; nobody is farther out. |
| 26 | **Pursuit.** When an enemy place falls or a force breaks, fresh fast groups follow for a limited time and distance. | After a success the operation pauses; nobody follows. |
| 27 | **Night.** Vehicles near the enemy drive without lights. Squads without night vision use hand flares, and the commander prefers night attacks when his men can see and the enemy's cannot. | Only artillery flares, and towns wait for dusk whoever has night vision. |
| 28 | **Drones.** Drones scout ahead of attacks and watch the front; their operators stay in cover. | Drone crews are treated like any other crew. |
| 29 | **Command post.** The HQ is a real place with a staff. If it is overrun or destroyed, orders and reports are slow until a new one is set up. | The HQ is a point on the map; losing it only moves the point. |

The order can change when a test or a review shows that something else matters more.
