# In-game tests

Written by `python tests/choose-tests.py --table`: change the first comment of the test, or run
`--measure` on the logs of a run, not this file. How to run them: README, "Tests". Which ones a
change needs: `python tests/choose-tests.py`.

## aic_airlift.Tanoa

1 test, 10 min.

| Test | Min | What it is about |
|---|---|---|
| t_airlift | 10.5 | airlift (AIC_fnc_airliftFor / airliftCycle): three squads ordered to a place near a far airfield share one transport plane at their airfield, it flies them there, lands, they get their order, the plane is turned around ... |

## aic_battle.Altis

6 tests, 101 min, not in the default run.

| Test | Min | What it is about |
|---|---|---|
| t_targets | 0.8 | targets: two ways to ask what a squad leader knows about the enemy, in the armies of the battle test |
| t_battle | 31.5 | battle: a whole army attacks a town held by another army. 113 BLUFOR groups at the main airfield, 102 independent groups in Kavala, 11.7 km apart (the size and mix of a real mission; vanilla units, no fixed-wing aircraft) |
| t_close | 33.4 | close: a battle in which everything meets. 46 BLUFOR groups at the main airfield attack four places 2 to 4 km away that 41 independent groups hold, both with every part of the commander switched on (feints, reserves ... |
| t_supply_battle | 17.5 | supply in a battle: 15 squads, 12 vehicles and a transport helicopter a side, a fuel, a repair and an ammunition truck at each base |
| t_next_town | 15.0 | next town: what the attacker does once he has his first town |
| t_slices | 3.0 | slices: the opening of a large army gives its orders in several short frames (setting "openingSlice") |

## aic_city.Altis

51 tests, 202 min.

| Test | Min | What it is about |
|---|---|---|
| t_city | 4.8 | a layered garrison of Kavala: six squads, two pairs of armed cars and a mechanised squad defend the capital; the squads spread over the town in a belt with a reserve in the core, take tall buildings and roofs, the vehicles ... |
| t_blocks | 4.8 | a big garrison of a town: 24 squads and 14 vehicles hold Kavala, a third of them "the HQ" whose circle lies inside the town |
| t_window_posts | 2.5 | men in houses see out (setting "windowPosts", AIC_fnc_bestPost, AIC_fnc_lookOut): the positions six squads get in each of four places, with the setting (west) and without it (east), asked with a measure of its own: does a man ... |
| t_role_posts | 0.1 | who gets which place in a garrison (setting "rolePosts", AIC_fnc_manRole): a real squad of eight with two machine guns to man, the threat in the east |
| t_defence | 2.3 | the fight for a town block by block (AIC_fnc_townDefence): twelve squads and four car pairs hold Kavala; a strong force breaks into one outer block |
| t_vehicle_posts | 4.2 | garrison vehicles stay in their posts (setting "vehiclePostsFixed"): five cars and three Gorgons in Kavala, the commander's garrison steps every 28 s, an attack from the east that for a moment seems to come from the south |
| t_field_of_fire | 1.1 | posts of vehicles with room to shoot (setting "fieldOfFire"): the posts at the approaches and on the outposts of a city, two villages and the air base, as they were and with the clearer place near by; what three vehicles of ... |
| t_sweep | 0.6 | a town taken block by block (AIC_fnc_sweepBlocks): six squads assault Kavala; each goes for a block of its own at the edge, a block without enemies counts as cleared once a squad has stood on it, the squad then goes on to the ... |
| t_tanks | 7.5 | tanks and infantry together (setting "tanksWithInfantry", AIC_fnc_closeSupport): in a town half of the armour goes in behind a squad and never ahead of it, the rest fires from outside; without infantry it stays outside until ... |
| t_pace | 5.4 | an attack keeps its pace: squads that go into a town (AIC_fnc_orderAssault) walk in steadily while nobody is there, are in COMBAT at the edge of a place the enemy owns (for a while), when he is known at their goal or shoots ... |
| t_ride_follow | 4.3 | the APC that carried a squad to a place thought empty (AIC_fnc_transportReturn): it goes in behind the squad, never far ahead of it; when its squad was never aboard and is far away it goes home instead of driving in alone |
| t_rides_ahead | 4.6 | trucks think ahead (AIC_fnc_ridesAhead): once the next aim is known a free truck drives from the base to a squad that will be sent there, waits with it and takes it when the order comes; a squad that marches to its attack on ... |
| t_walk_first | 10.4 | whoever has an order sets off on foot at once and the truck comes after him (setting "walkFirst") |
| t_meet_road | 0.1 | the road where a truck meets a squad on the march (setting "walkFirst", AIC_fnc_meetDrive): the nearest one within 300 m, but not one right beside a place the enemy holds |
| t_front_truck | 4.3 | in calm times a truck stands near the front (AIC_fnc_frontTrucks): one of two, at the place with the most squads, and the main base keeps the other; it drives there, parks and is the one a squad there gets; when the place is ... |
| t_set_down | 5.3 | squads set down for an attack go on towards it, not back after the vehicle that brought them (AIC_fnc_transportCycle, AIC_fnc_orderAssault): two in trucks that drive home, one with an APC, half a squad on a tank, all for the ... |
| t_drop_behind | 5.1 | trucks set squads down behind the assembly area, not at the edge of the place that is attacked (setting "dropBehind", AIC_fnc_dropBehind) |
| t_drops_apart | 1.8 | vehicles set squads down apart from each other, and not where shells have just killed men (setting "dropsApart", AIC_fnc_dropApart, AIC_fnc_dropShort) |
| t_column | 6.0 | order of march (AIC_fnc_loadingPlace, AIC_fnc_joinColumn, AIC_fnc_columnWatch): six squads with a vehicle each and two tanks leave the airfield for Stavros, 2.3 km away |
| t_safe_road | 4.8 | roads round the places the enemy holds (setting "safeRoads", AIC_fnc_safeRoads): a truck with a squad, an armed car and a truck for the wounded go from the airfield to a place 2 to 4 km away |
| t_shut_road | 5.0 | no road to an attack but past other places the enemy holds (setting "shutRoads", AIC_fnc_safeRoads): the map of the battle in which five gun cars were lost that way |
| t_no_answer | 2.1 | the game gives no road to a question (AIC_fnc_safeRoute, AIC_fnc_enginePath), as it does now and then for one it answers the next time: it is asked again at once, and that there was no answer is forgotten after AIC_ROUTE_AGAIN s |
| t_safe_waiting | 5.3 | no road but past places the enemy holds, for drives that can wait (setting "safeWaiting", AIC_fnc_safeRoads): the map of t_shut_road, where every road from the airfield to a spot behind Stavros and Lakka leads past one of them |
| t_near_reserve | 0.1 | a reserve close behind the front (setting "nearReserve", AIC_fnc_nearReserve), with the towns of a battle in which Athira fell while 16 squads stood in a place 4.7 km away: 20 squads hold Athira, Lakka, Stavros and Neochori ... |
| t_pickup_view | 3.0 | nobody is picked up where a place the enemy holds looks on (setting "hiddenPickup", AIC_fnc_placeSees) |
| t_secure | 7.9 | a place just taken (setting "secureCaptured", AIC_fnc_secureCycle): its buildings are searched, the defence faces the way the enemy went, a worn-out squad is relieved |
| t_escort | 3.0 | an armed vehicle goes with a supply convoy (setting "convoyEscorts", AIC_fnc_escortFor / escortWatch): it drives ahead, and in an ambush it fights while the truck turns round |
| t_life | 4.4 | a quiet garrison (setting "garrisonLife", AIC_fnc_garrisonLife / lifeWatch): half of the squad off duty, a pair in the streets, everybody back at his post at an alarm |
| t_base_life | 3.0 | a base that lives (setting "baseLife", AIC_fnc_baseLife / crewWatch / crewBack / repairStart) at the main air base: the crews of parked vehicles rest beside them, man them at an alarm and with an order; a damaged truck is ... |
| t_lookout | 7.7 | lookouts (setting "lookouts", AIC_fnc_lookoutCycle / lookoutWatch): three men on high ground outside the place, an early alarm, home again when the enemy is close |
| t_enemy_base | 0.1 | the enemy's main base is known from the map (setting "knowEnemyBases", AIC_fnc_enemyBases): three squads hold Athira, 2 km from the airfield where the other side has its base marker and nobody has been seen |
| t_hold_houses | 0.4 | men in the houses of their own town hold on (setting "holdHouses", AIC_fnc_inHouses, AIC_fnc_holdOut): with three of eight dead a squad in the open runs, one in its houses does not |
| t_pursuit | 3.0 | pursuit (setting "pursuit", AIC_fnc_pursuitCycle / pursueWatch): vehicles at a place just taken go after the enemy who leaves it, not too far, and come back |
| t_dark | 0.9 | night (settings "blackout", "handFlares", AIC_fnc_nightCycle): no lights near the enemy, flares for a squad without night vision |
| t_clear | 4.3 | enemy mines on a road (setting "clearMines", AIC_fnc_mineCycle, mineHold, clearMines): a truck stops short of them, a squad's engineer clears them, the truck drives on |
| t_drone | 2.6 | scout drones (setting "scoutDrones", AIC_fnc_droneCycle / droneWatch / droneEnd): nobody has one, nobody sends one; a man with a Darter in his backpack looks at the place of the main attack, his squad reports what it sees ... |
| t_airfield | 2.4 | a layered garrison of the main airport: three squads and two vehicles hold a place with few houses: the vehicles stand apart on the ring, off the runway, the squads are not all in the middle |
| t_stuck | 5.1 | stuck vehicles (AIC_fnc_freeVehicles): trucks that start right at the runway lights of the main air base, where drivers got stuck for good, and one with lights in front of its bumper |
| t_parking | 3.0 | spread parking (AIC_fnc_parkPlaces, AIC_fnc_parkVehicles): the main air base, a town, a village |
| t_supply | 17.8 | supply points (AIC_fnc_supplyPoints, AIC_fnc_resupplyCycle, AIC_fnc_supplyCycle) at the main air base: the trucks go to spots of their own, vehicles that run low drive to them and back, aircraft and a vehicle without fuel get ... |
| t_apron | 3.0 | supply trucks at an aircraft (setting "carefulTrucks": AIC_fnc_apronStop, AIC_fnc_apronWatch, AIC_fnc_supplyCycle): two trucks sent to one plane at the same moment, a second plane 23 m beside it, then a helicopter whose rotor ... |
| t_tow | 7.1 | disabled vehicles are towed to the base, repaired and used again (AIC_fnc_towCycle): a car with its crew by a truck, a tank without a crew by the recovery vehicle; a squad at the base gives the tank a new crew |
| t_hitch | 2.0 | a tower takes a vehicle on its ropes (AIC_fnc_towCycle) while many other scripts run, as in a large battle: the two are put in line in one go, never inside each other or in something that stands there (both blew up with their ... |
| t_stragglers | 0.1 | men left behind by a ride (AIC_fnc_transportCycle): boarding has stalled for three minutes |
| t_tow_ends | 3.0 | a tow that ends early (AIC_fnc_towCycle): the crew is under command again, whether it sat in the vehicle or stood beside it, also when the tower's crew is dead; the tower is as fast as before after another order and with a ... |
| t_ambush | 9.4 | ambushes and mines (AIC_fnc_ambushCycle, AIC_fnc_ambushWatch, AIC_fnc_layMines, AIC_fnc_mineWatch): three squads hold a village with the enemy 3 km away |
| t_ambush_lorries | 3.0 | what an ambush is there for (AIC_fnc_ambushCycle, AIC_fnc_ambushWatch, AIC_fnc_layMines, AIC_fnc_stopsCars): the enemy's lorry with men aboard does not get through, and the team comes away |
| t_ready | 5.0 | what a side holds when its commander starts (setting "readyFromStart", AIC_fnc_readyStart): a base and a town are dug in, mined and watched within two minutes, with the commander's own loop; a village with an enemy 900 m away ... |
| t_stored_town | 4.2 | a quiet village whose squads are all stored (AIC_fnc_cacheGroup: only their leaders stand there) still lays ambushes and sends out lookouts, with the engineer of a stored squad, and the men who come back find their squad ... |
| t_pickup | 2.3 | two transport helicopters on a base with a helipad between them and a truck fetch squads some hundred metres away: each has to come to its pickup (the helicopters not down on the pad or beside each other) and take its squad ... |
| t_nothing_blows_up | 1.6 | Two commanders as at the start of a battle, one with a base at the main air field, one with a base in Kavala, with vehicles standing about |

## aic_play.Stratis

2 tests, 7 min.

| Test | Min | What it is about |
|---|---|---|
| t_play | 5.0 | play: the small battle as a player starts it, set up with the modules of the editor only |
| t_nothing_blows_up | 1.6 | The small battle as a player starts it: in the first 90 s nobody dies and nothing is wrecked by what the mod puts up itself (a gun set up inside a house blew up 5 s after the start and killed its gunner), every gun stands ... |

## aic_regression.VR

170 tests, 202 min.

| Test | Min | What it is about |
|---|---|---|
| t_f08_power | 0.2 | F08: contact type / power from the known objects only |
| t_f01_danger_close | 0.1 | F01: no CAS on top of friendly troops: a squad member away from his leader, men outside the commander's groups (as a player's are), allies, vehicle crews, a low helicopter |
| t_f07_antiair | 0.0 | F07: a garrison gunner on a static AA gun does not make his squad an AA crew |
| t_f02_park | 0.1 | F02: helicopters (no home) keep different pads; a ground group that moves home frees its place |
| t_f03_f04_surplus | 0.1 | F03 & F04: shared garrison surplus reservation in transport selection and attack feasibility / rollback |
| t_f05_direct_go | 0.1 | F05: direct-GO assaults initialize goTime and advance their overwatch push timer |
| t_f06_hq_capture | 0.1 | F06: captured BASE_HQ is excluded from nearestBase, heldAirfield and garrisonStatus, relocates commander HQ to an owned base, and restores on recapture |
| t_f09_cas_rearm | 1.8 | F09: CAS maintenance reservation vs preemption |
| t_f19_air_reveal | 0.2 | F19: an aircraft sent from beyond the view distance is shown its target again on the way in (the engine forgets it out there): only what somebody saw, only while the sighting is fresh, only during the sortie |
| t_cas_vehicle | 1.8 | R03: planes sent on close air support (AIC_fnc_tasksAir) against a parked enemy APC, engine off |
| t_f10_march | 0.0 | F10: a group released while marching gets automatic combat and free driving back; the march leaves the pace of a column alone |
| t_steady | 5.2 | a squad on a long way keeps marching when somebody shoots at it from far away (AIC_fnc_marchContact, setting "steadyMarch") |
| t_walk_round | 4.1 | squads on foot go round the places the enemy is known to hold (AIC_fnc_footWay, AIC_fnc_walkRound, setting "walkRound") |
| t_f11_split | 0.1 | F11: groups split off by AIC_fnc_splitPassengers keep AIC_noDynSim / AIC_keep / AIC_hold |
| t_f12_supply_abort | 0.1 | F12: active supply job aborts on helicopter takeoff or player takeover, while grounded eligible helicopters still receive service |
| t_mortar_ammo | 1.9 | mortars get new shells (setting "supplyMortars"): in the battles none ever fired more than its first load, 32 of high explosive and 8 of smoke |
| t_f13_markers | 0.0 | F13: late markers found by name and place, not by coverage; updates idempotent |
| t_jev | 0.0 | Jev SQF suite: jevToJSON, jevCallback, jevAnswers, jevState and jevAdvisor hooks |
| t_jev_ext | 0.0 | the aic_jev extension itself (extension/aic_jev/dist, put next to mod.cpp by the runner): it loads, answers and refuses bad requests at once |
| t_jev_size | 0.1 | what the staff (AIC_fnc_jevAdvisor) is told in a very large battle: 90 groups a side, 40 objectives with long names |
| t_paradrop | 2.3 | AIC_fnc_paradrop: a stick jumps from a plane in flight, everybody gets a parachute (also without one equipped), own backpacks are untouched, all land alive |
| t_replan | 0.5 | replan on contact: a live commander loop (sleep inside the waitUntil condition), early cycles, the minimum interval, groupEngaged's fresh-contact request, stop |
| t_under_fire | 0.3 | A squad that is shot at from far away notices it before anybody is hit: bullets that pass close by (unit handler "Suppressed", AIC_fnc_attachGroupEHs) stamp "lastPassed" |
| t_opening | 0.1 | the opening: the first cycle of a live commander gives its plan at once (no "orderDelay"), and between two cycles an order goes out when it is due, not when the next cycle starts (AIC_fnc_commanderLoop) |
| t_army | 0.1 | a large army (AIC_fnc_allocateForces): most of it goes to the attacks, the main effort takes the most, a place nobody holds gets one squad, and groups placed far from a base are used unless they are told to hold ("AIC_hold") |
| t_hold_post | 0.1 | squads told to hold ("AIC_hold") stay where the mission maker put them (AIC_fnc_garrisonCycle): near a town of ours but outside it, also one that comes after the first cycle, and a truck |
| t_hold_block | 5.1 | a roadblock on the edge of a town of ours: a squad, a tank, a truck and a manned gun, all told to stay ("AIC_hold"), left alone for five minutes with the commander at work and an attack going on beside it: nothing moves away ... |
| t_operation | 0.1 | operations (AIC_fnc_operationCycle): one plan that lasts, a main attack, supports close to it, a reserve held back and sent where it goes well, called off when losses are too high |
| t_op_reserve | 0.1 | the operation's reserve when things do not go to plan (AIC_fnc_operationCycle, AIC_fnc_allocateForces): sent in while the stance is BALANCED, needed at home while it is DEFENSIVE, its waiting place attacked, lost or given up ... |
| t_after_attack | 0.0 | what an attack leaves behind: nobody attacks a town that is ours by now, and beaten attackers regroup at the next place we hold, not at a home far behind |
| t_tempo | 0.2 | attacks that keep moving and do not run into the unknown: a squad walking into a place thought empty gets off short of it and stops when it is held ("carefulWalkIns"), an assault goes in only with enough for what is known ... |
| t_walkin_way | 0.3 | a place thought empty behind places the enemy holds ("carefulWalkIns"): no squad goes there alone when no way on foot leads round them (AIC_fnc_footWay), one already on its way comes back, and nobody follows a squad that ... |
| t_safe_assembly | 0.1 | an attack assembles on a side of its target that is reached without coming past other places the enemy holds (setting "safeAssembly", AIC_fnc_assaultFor) |
| t_next_attack | 0.0 | from one town to the next: those who took it hold it from the capture on, not from when the last one walks in; one still far out then gets another job, one at the base does not go there at all, one more than 1000 m out goes ... |
| t_front_towns | 0.0 | which town an operation goes for (AIC_fnc_operationCycle, setting "frontTownsFirst"): the towns in front come before one behind them, also when a squad is on its way to that one already or it scores better; not when its ... |
| t_next_ready | 0.1 | the next attack is ready when the first town falls (setting "keepPressure"): while it goes well there the next aim is known and the reserve is kept for it, unless the attack gets stuck or becomes expensive, also when the ... |
| t_whole_squads | 0.4 | squads that split for an attack are whole again for the next one (setting "wholeSquads") |
| t_first_plan | 0.1 | the plan a battle starts with, and an assault that does not wait for the last lorry: an empty village is no main attack in the first cycle either (AIC_fnc_operationCycle), the opening plan sends everybody at once ... |
| t_goes_on | 0.1 | an assault whose time is up goes on while it is getting somewhere (AIC_fnc_assaultCycle, assault "look"): one more block clear than ever before, or fewer of the enemy seen there by somebody inside while it kept its own strength |
| t_keep_sending | 0.1 | the squads of the first plan all ride: the next plan sends more all the same (AIC_fnc_allocateForces, 7b) |
| t_wait_rest | 3.2 | an assault waits at its assembly area for those who are nearly there, on foot and in vehicles, and not only for squads that ride (setting "waitForRest", AIC_fnc_assaultCycle) |
| t_meet_truck | 0.1 | a truck drives after a squad on the march (setting "walkFirst", AIC_fnc_sendAfter, AIC_fnc_meetCycle), the rules without the driving (that is t_walk_first): no truck comes when they would meet just before the end of the way ... |
| t_arrive_together | 3.8 | all who attack a place get to its assembly area at about the same time (setting "arriveTogether", AIC_fnc_setOutLater): in the battle final-long the attackers' own vehicles stood there 14 minutes before the first assault ... |
| t_reports | 0.6 | late and rough reports (AIC_fnc_gatherIntel, setting "lateReports"): the commander hears of an enemy some time after a squad has seen him, roughly; never when the squad died first; at once from the squad at the HQ; old ... |
| t_notes | 0.0 | what a mission maker is told when something in his mission is wrong (AIC_fnc_checkSettings, AIC_fnc_checkMission, AIC_fnc_setSetting): the right name is in the note, the right value counts |
| t_after_load | 0.1 | after a saved game was loaded (AIC_fnc_afterLoad) |
| t_scan | 0.2 | field glasses (AIC_fnc_scanGround): lookouts and scouts make out a squad on the move long before the engine's men would notice it; not behind them, less often when it lies still, and by night only near without night vision |
| t_own_time | 0.7 | a cycle with time of its own in each frame (setting "cycleSlice", AIC_fnc_runSteps): the steps that can stop half-way come to the same result in pieces, and with 60 busy scripts beside it the cycle is over within 3 s |
| t_convoy | 2.0 | limited supplies (AIC_fnc_baseStock, AIC_fnc_convoyCycle): a base that runs low gets a convoy from the main base, not along a road with enemies near it; trucks and replacements draw on the store; what a lost truck carried is lost |
| t_depots | 2.1 | depots (AIC_fnc_depotCycle): stacks beside the supply spots show what a base has in store; they come and go with it, out of sight; one that was only pushed still counts, its neighbours stand and it is put back when no vehicle ... |
| t_column_turn | 1.1 | who waits for whom in a column (AIC_fnc_columnWatch): an assault that has its hour does not wait for a truck that still loads, and no further columns are made for it; a vehicle that waited behind another one drives on when ... |
| t_wounded | 4.3 | badly wounded men (AIC_fnc_manHit, AIC_fnc_woundedCycle): one who is down leaves the squad, a medic gets him up again, without a medic he is bandaged, carried away from the enemy and fetched by a truck, but not out of a town ... |
| t_wounded_edges | 0.2 | wounded men and prisoners whom something came between: their squad leaves command, the driver of their truck is killed, their squad gets a new order, they were on the march; the nearest man is busy with mines |
| t_player_treats | 0.4 | a badly wounded man (AIC_fnc_manDown) healed by somebody the commander does not know, a player or Zeus: he gets up and goes back to his squad, or is a group of his own when none is near (AIC_fnc_woundedCycle) |
| t_wounded_point | 5.5 | the collecting point for the wounded (setting "woundedPoint", AIC_fnc_woundedPoint, AIC_fnc_woundedCycle, AIC_fnc_treatMan): three wounded men of two squads in an attack are carried to one place behind the assembly area and ... |
| t_wounded_search | 4.0 | a badly wounded man with nobody near him (AIC_fnc_woundedSearch): a medic comes from a squad 260 m away, one man at a time; not with the setting off, an enemy near him, a place of the enemy on the way or that squad under fire |
| t_medic_way | 3.2 | the way to a wounded man far off (AIC_fnc_treatMan) |
| t_out_cold | 0.0 | men who lie unconscious without our own wounded care having put them there (ACE medical, revive scripts): they lead nobody, count for nothing and are given no job until they wake up |
| t_ammo | 1.6 | ammunition of squads (AIC_fnc_squadAmmo, AIC_fnc_squadAmmoCycle): a squad that has fired most of it counts for less, is not sent to attack without any, and gets it from the base or by truck |
| t_ammo_attack | 2.2 | a squad with little ammunition before an attack (setting "ammoBeforeAttack"): a truck comes to the assembly area and the assault waits for it, but never longer than for its last squads, not in a joint start, not once the guns ... |
| t_repair_first | 0.1 | a damaged vehicle before the next attack (setting "repairBeforeAttack", AIC_fnc_repairFirst): an APC in a place we hold, half broken, with a service point at the base: the plan leaves it out and the squads go without it, and ... |
| t_truck_cargo | 0.0 | what supply trucks have left when ACE3 has taken the game's cargo out of them (AIC_fnc_truckCargo) |
| t_airdefence | 0.1 | air defences first (AIC_fnc_airDefenceCycle, AIC_fnc_airDefences): the commander remembers an anti-air vehicle and men with launchers; the gunship is kept away and the mortar fires on them, the vehicle first; past the men it ... |
| t_hit_goes_home | 0.1 | a gunship that is badly hit, out of ammunition or low on fuel breaks its strike off and flies to its base (setting "gunshipsGoHome", AIC_fnc_monitorOrders), where it is seen to; before, it went on and then circled until ten ... |
| t_guns | 3.9 | guns that move (AIC_fnc_moveGuns, AIC_fnc_counterBattery): a mortar and a self-propelled gun change position once their rounds are away and can fire again from there; the enemy's guns locate the place they fired from and shell it |
| t_support_first | 0.8 | what the guns do first (AIC_fnc_supportCycle, AIC_fnc_counterBattery, AIC_fnc_fireMission): an assault's preparation is more than two rounds and comes before a duel with the enemy's guns, each assault has its own smoke ... |
| t_firesupport | 5.3 | what the guns and aircraft spend their time on (AIC_fnc_fireMission, counterBattery, supportCycle, heliService, quietAirfields) |
| t_fire_plan | 2.1 | the fire plan (setting "firePlan": AIC_fnc_supportCycle, AIC_fnc_firePlan, AIC_fnc_fireLifted): all batteries before an assault, no fire on the place once it goes in, a turn per battery, planned targets in front of our ... |
| t_gun_reserve | 0.1 | the last shells are kept for the assault that is forming up (setting "gunsKeepReserve", AIC_fnc_gunReserve): in a long battle the only gun had fired them at chance targets, and the assault went in without any |
| t_h_hour | 4.7 | attacks that start together (setting "hHour": AIC_fnc_hHour, AIC_fnc_airHold): the supporting attack waits for the main one and goes in shortly before it, a helicopter squad waits aboard and is set down when its assault ... |
| t_air_back | 5.2 | the hour of an assault is taken back while its helicopter is on the way (AIC_fnc_airBack, setting "hHour"): it turns round with everybody aboard and waits at the pickup, flies again at the next hour, and flies on when it is ... |
| t_air_off | 3.4 | an assault is called off altogether while a helicopter is on its way to it (AIC_fnc_assaultCycle, AIC_fnc_airBack): it sets its squad down where it took off, or at the place of ours the squad is to go to, not alone at the ... |
| t_help | 4.6 | help comes together (setting "helpTogether", AIC_fnc_helpCycle): two trucks, a helicopter and a squad on foot are on their way to a place of ours when it falls: nobody gets off near it, all of them gather and go in as one assault |
| t_help_moves | 0.1 | help that gathers to retake a place (AIC_fnc_helpCycle) and finds the enemy at its assembly area gathers elsewhere (AIC_fnc_assaultCycle, setting "marchWhileScouting") |
| t_second_line | 0.1 | the next place after a loss (setting "secondLine", AIC_fnc_garrisonStatus, AIC_fnc_garrisonCycle), with the distances of a battle on Altis in which five squads stood in the main base, 3 km from Lakka, while it was attacked ... |
| t_careful_counter | 0.1 | the counter-attack after a loss (setting "carefulCounters", AIC_fnc_lostTo, AIC_fnc_allocateForces): the lost place is thought to be held by what its garrison had, less with time, until a scout has reported from there |
| t_need_note | 0.0 | what the strength an attack needs is made of, for the log (AIC_fnc_needNote, objective "needFrom"): enemies seen in the place, near it, older sightings, men farther out who belong to the same group, what is remembered and ... |
| t_spare_troops | 0.1 | what no place needs joins the attacks (setting "spareTroopsAttack", AIC_fnc_allocateForces): 24 squads in a base that wants two |
| t_small_army | 0.0 | an army too small to guard every place it holds (setting "garrisonsFitArmy", AIC_fnc_garrisonStatus): three squads with a base and two places, one of them inside the base |
| t_main_squads | 0.1 | the squads of the main attack are not sent off to a supporting attack while a scout looks at its place (AIC_fnc_allocateForces, AIC_MAIN_SCOUT_WAIT): two squads and a car, the car scouts the main place |
| t_hunt | 1.5 | somebody goes after an intruder (setting "huntIntruders", AIC_fnc_huntCycle / huntWatch): one enemy gun car drives into a base of ours |
| t_early_alarm | 3.1 | the alarm comes early (setting "earlyAlarm") |
| t_sentry_news | 9.0 | a sentry reports what he sees, not what he remembers (AIC_fnc_sentryWatch): an enemy in view of a town rings the alarm, and again a minute later while he stays |
| t_hidden_shooter | 0.4 | AIC_fnc_sentryWatch: an enemy the sentries have seen, and who is out of their sight since the last alarm, is no news |
| t_alarm_help | 0.1 | what an alarm is answered with (setting "earlyAlarm", AIC_fnc_buildTargets): four squads gather 980 m from a village, one man of each has been seen |
| t_keep_guns | 4.6 | the guns of a place under attack stay manned (setting "keepGunsManned", AIC_fnc_manGuns / AIC_fnc_manGun): two squads hold a town with two machine guns, the first one mans both |
| t_mortar_crew | 0.7 | a mortar whose crew is dead gets another one (AIC_fnc_manMortars): two men of the squad near by, then the one of them who is left |
| t_keep_posts | 2.1 | a place that gives squads away keeps its posts (setting "keepPosts"): a village in alarm asks for help, six squads stand in the base, the three with posts nearer to the village than the three patrols |
| t_take_over | 2.2 | a town just taken (setting "takeOver"): the garrison mans the two machine guns the enemy left behind, not the one in which an enemy still sits, and digs in once nobody has seen an enemy near it for two minutes |
| t_settle_in | 0.7 | a town just taken (setting "settleIn"): its garrison is named at once, three whole squads of the eight in it, the worn one first |
| t_patrol_share | 0.1 | how many squads of a place patrol (setting "garrisonPatrols"): towns of two, three, four and eight squads |
| t_settle_armour | 0.1 | a town just taken keeps armour of its own (setting "settleArmour"): of three IFVs and a tank in it two IFVs stay with the garrison, the others are free for the next attack |
| t_postures | 0.1 | the postures of the front (AIC_fnc_frontPostures): a village that cannot be held is given up under smoke, a base never is, a pressed garrison holds, a weak enemy place is attacked although the army defends |
| t_contested | 0.0 | a town of ours that is being fought over (contested: no owner, so no entry in the garrisons) keeps its garrison and its vehicles: another place that is short of men gets them from a quiet one |
| t_command_post | 1.2 | the headquarters as a place (setting "commandPost", AIC_fnc_commandPost): it stands from the start with two men of the garrison, without it orders and reports are slow, and a new one is set up after a while, elsewhere when ... |
| t_arrive | 5.4 | men sent to garrison positions stay there from the moment they arrive, also when no commander cycle looks for a minute (AIC_fnc_postWatch), and go back to them after a fight |
| t_withdrawal | 1.4 | a planned withdrawal (AIC_fnc_frontPostures, setting "plannedWithdrawal"): an army on the defensive leaves an outlying village before a much stronger enemy is there, a rear guard stays and follows; not while it attacks, never ... |
| t_feint | 2.7 | a feint (AIC_fnc_feintCycle): while the main attack is on its way two squads show themselves at another enemy place, fire at it and do not go in; the enemy's planner sends men there; it ends with the operation, with losses ... |
| t_feint_stays | 2.8 | a feint shows itself and stays where it is (AIC_fnc_feintCycle): a car with a machine gun and a squad fire at the place from their distance, at an enemy who fires back, and neither goes for him |
| t_surrender | 3.5 | surrender (AIC_fnc_surrenderCycle): a broken squad gives up only when it is surrounded by a much stronger enemy and its rifles are empty; nobody shoots the prisoners; the captor's truck brings them to his base, or their own ... |
| t_prisoners_left | 0.5 | prisoners whose captor's commander is removed (AIC_fnc_removeCommander): another commander has them, with none left they are free |
| t_tied | 0.2 | prisoners a player has tied up with ACE's cable ties are his: the general neither takes them off the map nor lets their own side free them (AIC_fnc_surrenderCycle, AIC_fnc_removeCommander) |
| t_hc | 1.8 | headless clients (runner HC=N): a commanded squad is handed to a headless client, the commander's commands reach it (AIC_fnc_do), its events come back (AIC_fnc_hcAttach -> AIC_fnc_groupEvent) and so does what it sees ... |
| t_hc_march | 0.6 | F16 (runner HC=N): a group handed to a headless client in the middle of a long move is back on the march there; a new order in between is respected |
| t_hc_fire | 1.3 | steadyMarch with a squad on a headless client (runner HC=1): the client's event handlers are the only ones that hear the shots, its squad the only one that knows the enemy 1. fire from 350 m: the squad marches on 2. a shot ... |
| t_hc_two | 3.0 | two headless clients (runner HC=2): how the squads are shared out, nobody goes to and fro, what a client gets that comes late, and what becomes of squads, orders and posted men when one client drops out (it is really kicked) |
| t_hc_steps | 7.9 | steps 11 to 27 with a headless client (runner HC=1): 0 |
| t_hc_third | 3.0 | squads that change to a headless client while something else happens to them (runner HC=1): 1. a squad with a truck behind it (setting "walkFirst") and a car whose way round the enemy is still looked for stay on the server ... |
| t_player | 0.2 | real players (runner HC=N): the headless client takes over a soldier (selectPlayer), the server then sees a player in him |
| t_messages | 0.1 | what the players of his side are told (AIC_fnc_report; runner HC=1): the headless client takes over a soldier, as in t_player |
| t_path | 0.6 | garrison pathfinding (AIC_fnc_garrisonPath): men at their spot hold it without pathfinding, the leader keeps his; an engagement gives it back to all of them, calm holds them again, a real enemy in sight gives it back through ... |
| t_cache | 0.1 | unit caching (AIC_fnc_cacheCycle / cacheGroup / uncacheGroup): a parked squad far from everybody is stored (the leader stays, damage off), keeps its power, comes back whole where it stood when an enemy comes near, and an ... |
| t_hold_vehicles | 0.1 | a group told to stay ("AIC_hold") with a vehicle: a truck gives no rides and runs no errands, a tank does not drive to a supply point but is served where it stands |
| t_stored | 0.3 | squads stored while nobody is near (AIC_fnc_cacheGroup: only the leader stands there) are still whole squads: their men hold the place, are not replaced as dead, get ammunition, keep their vehicle, their trade and their ... |
| t_fort_late | 0.1 | a place that got nothing when the objects were shared out at the start (AIC_fnc_fortShares) is dug in once it matters (AIC_fnc_fortifyCycle): the town in front of it falls, or somebody is ordered to defend it |
| t_bodies | 0.3 | F34: two hulls that are put into each other are thrown apart by the engine and the crews die at once, at no damage to the vehicle |
| t_fort_unseen | 0.1 | a place digs in while a player looks on (AIC_fnc_fortifyCycle, AIC_fnc_unseen): nothing appears before his eyes |
| t_assault | 6.9 | an assault from plan to capture with the real commander loop: a west commander with five squads takes an east-held place (one squad dug in) |
| t_armour_pairs | 5.2 | armour in twos (setting "armourPairs", AIC_fnc_armourPair, AIC_fnc_followWatch): two tanks of an assault stay together and near the place only one of them moves at a time, on the way to overwatch and behind a squad; and a ... |
| t_posts | 1.0 | layered garrisons (AIC_fnc_garrisonLayout / garrisonPost / garrisonVehicles / monitorVehiclePosts): a small place is one area; a large one is held in a belt and a core, every infantry group at a post of its own; every vehicle ... |
| t_placed_houses | 0.0 | a town the mission maker has built on open ground is a town (AIC_fnc_placedHouses): built-up area, blocks, and an attack that reckons with houses |
| t_post_run | 1.1 | men on their way to their positions run there also in a fight (AIC_fnc_postRun, setting "runToPosts"): two squads in COMBAT, four men of each sent to a position 120 m away, with the setting on (west) and off (east) |
| t_launcher_posts | 3.5 | an anti-tank man of a garrison goes where he can see the enemy's vehicle (setting "launcherPosts", AIC_fnc_launcherPosts): a real squad in a house on open ground, a wall of containers in front of it, an armed APC 120 m behind ... |
| t_trade | 0.1 | squads sent into a large town do not walk past each other: 14 squads that stand all over a town get the order to hold it (the town is made up: 25 blocks of 130 m, there is no house on this map) |
| t_recover | 0.1 | recovery of broken groups (AIC_fnc_rallySpot / recoverCycle / refillGroup): a squad that breaks falls back to a spot a kilometre from the threat, gathers there, is picked up by a truck from the base and taken home, and its ... |
| t_lz | 0.1 | landing zones of two helicopter rides stay apart (AIC_fnc_orderTransport): two squads 40 m apart ordered to the same town get two helicopters (the second does not fit on the first), and the second ride's pickup and drop LZs ... |
| t_air_ways | 0.1 | where helicopters fly and where they pick up (setting "safeFlights"): the way leads round the town under attack too (AIC_fnc_flightPath), no helicopter comes to a squad in the enemy's sight (AIC_fnc_airPickup), and one that ... |
| t_gunship_ways | 0.1 | where a gunship fights from (AIC_fnc_gunshipPosition, setting "gunshipsKeepAway"): three enemy places as near to each other as those over which gunships were shot down in battles on Altis, the target in one of them |
| t_gunship_assault | 0.2 | attack helicopters work for the assault that goes in (setting "gunshipsWithAssault", AIC_fnc_assaultsToSupport): in six battles they flew to a stronger enemy some km away while the squads went in, or stayed at the base |
| t_waves | 0.1 | attack waves by the transport there is (AIC_fnc_waitForRide): the only truck is out, two squads 3.4 km from their objective are ordered to attack |
| t_map_edge | 0.0 | a place at the edge of the map: nothing is looked for outside of it (AIC_fnc_offMap) |
| t_rides_first | 0.2 | the trucks are for the attack (setting "ridesForAttack"): a truck on its way home takes the next squad (AIC_fnc_findTransport), the squad with the longest way rides first and one with a short way sets out later ... |
| t_rides_help | 0.1 | help for a place of ours under attack comes before everything else (AIC_fnc_helpWanted, setting "ridesForAttack"): from the alarm on no truck goes on an errand and one comes forward to the squad next to that place, a squad ... |
| t_f20_lz_home | 0.1 | F20: a helicopter that cannot land at its drop LZ. The first two times the LZ moves, each time away from every LZ that did not work; the third time it brings everybody aboard home instead of hanging there for good |
| t_emptied | 0.1 | a squad whose men all join another one leaves an empty group behind (AIC_fnc_groupEvent "Empty"): it is deleted without taking the server with it |
| t_jam | 3.2 | stuck vehicles (AIC_fnc_freeVehicles): who waits for whom, a truck whose driver gave up its way, a vehicle settled near its post |
| t_support | 7.4 | fire support with the assault (real commander loop, at night): a west commander with two squads without night vision, an armed APC and a mortar section attacks an east-held place |
| t_fires | 0.1 | F14: one HE mission a cycle is fired by one battery, not by every battery in range |
| t_i05_loadout | 0.1 | I05: per-vehicle loadout cache invalidation and refresh across same-class vehicles |
| t_other_mods | 0.1 | Vehicles, guns and ammunition are told apart by their config, not by the names the game's own classes have: the answers for the game's own ones first, then for other mods if they are loaded |
| t_setidle | 0.0 | AIC_fnc_setIdle clears task-scoped recovery and recon fields alongside standard task state |
| t_letgo | 0.7 | a group that leaves command while a script of its own leads it is let go (AIC_fnc_letGo), and an order is given in one frame (AIC_fnc_issueOrder) |
| t_mines_end | 1.8 | the engineer of an ambush lays its mines one after the other (AIC_fnc_layMines), a minute or more |
| t_module | 0.0 | the Eden modules, the way a mission maker starts the mod (AIC_fnc_moduleCommander, AIC_fnc_moduleObjective, AIC_fnc_moduleAttr): every attribute reaches its setting, the defaults in Eden are those of the mod, a synchronised ... |
| t_module_sides | 0.1 | the Eden modules where a player sees it (runner HC=1: the headless client takes over a soldier, as in t_player): each value of the Side field, a module that runs twice, one side switched off, and after the real module ... |
| t_debug_markers | 0.1 | the commander's view on the map (setting "debugMarkers", AIC_fnc_updateDebugMarkers): what stands there is what he has in his records, what is over goes, and nothing stays behind |
| t_qrf | 0.0 | who is the quick-reaction force of a base, and how long (AIC_fnc_garrisonQrf, settings "useQRF", "qrfMinVehicleGroups", "qrfKeepTime") |
| t_spread | 0.3 | squads that bunch up spread out (AIC_fnc_spreadCycle, setting "spreadGroups") |
| t_cleanup | 0.1 | what AIC_fnc_cleanupCycle takes away and what not: "cleanupDelay", "cleanupMaxPerCycle", "manageCleanup", the variable "AIC_keep" |
| t_planes_wait | 0.2 | a plane on the ground without a job (AIC_fnc_rearmCycle, setting "planesWait"): held there with its engine off, let go by its next order; with the setting off, or with a way to go of its own, it is left alone |
| t_enemy_power | 0.1 | enemy power estimate and the retreat at a lost HQ: one enemy group near several hostile villages counts once (AIC_fnc_effectiveEnemyPower), the trend told to Jev does not follow own losses (AIC_fnc_jevState), and with the HQ ... |
| t_air_requests | 0.0 | requests for air and smoke that compete (AIC_fnc_supportCycle / tasksAir): one enemy aircraft on the move is intercepted by one jet, not by a further one every cycle; the only jet goes for a gunship near our own before it ... |
| t_ride_phase | 0.2 | the phases of a helicopter ride, checked cycle by cycle (PR #18 follow-up): - a first squad giving up in the air hands the ride to the rider squad aboard, whose own checks then order the landing (AIC_fnc_transportCycle) - ... |
| t_broken_ride | 0.1 | a vehicle that got stuck on a ride is not given to the next squad right away |
| t_recover_base | 0.3 | a base that falls while broken squads are on their way to it (AIC_fnc_recoverCycle): a ride on the ground ends at once and the squad goes to the other base, one in the air is flown on but not into the lost base |
| t_flee_on | 0.8 | a broken squad that has run its own way (allowFleeing: who flees does not keep to his waypoints) goes on to its rally spot from where it is |
| t_crew_lost | 0.5 | crews that have lost their vehicle (AIC_fnc_updateGroups, record "crewLost"): the pilots of a gunship and the driver of a truck fall back instead of attacking on foot, and stay out of the plans; a crew at the base stays there ... |
| t_crew_seats | 1.2 | whose seat is it (AIC_fnc_crewSeat, AIC_fnc_crewTurrets)? "fullCrew" calls the seats of some commanders, and of the gunner of the BTR-K, seats to fire from, like those of passengers. 1. for every vehicle of the three armies ... |
| t_air_seats | 0.1 | AIC_fnc_transportCycle: a helicopter lifts off with the last man in, a few seconds before the cycle sees it |
| t_crew_vehicle | 1.6 | a vehicle without a crew at a base (AIC_fnc_towCycle, workshop) goes to a crew that has lost its own (record "crewLost") and waits there: the tank to tank men, the gunship to pilots, the truck to the driver, and no squad ... |
| t_crew_shot | 0.7 | a crew that worked on its vehicle is called back in and the driver goes down on the way (AIC_fnc_crewWatch / crewBack): the vehicle is held for him, and must drive again with the next one |
| t_held_driver | 0.7 | a vehicle on its post or in its parking place is held (AIC_fnc_holdVehicle: the driver's movement off, speed 0) |
| t_fall_back | 1.1 | squads that are beaten in the same fight fall back together: two of three squads side by side break |
| t_back_in_fight | 0.1 | broken squads that need not go home (setting "backInTheFight", AIC_fnc_backToFight, AIC_fnc_recoverCycle) |
| t_teams_home | 0.3 | men sent out from their squad (ambush, lookouts) who have had enough go back to it (setting "teamsGoHome", AIC_fnc_teamGoesHome): a team of four 500 m outside a place of ours loses two men |
| t_asks_again | 0.5 | a new order that comes in while one of the scripts that lead single men sleeps: AIC_fnc_lifeWatch (men off duty sit down) and AIC_fnc_searchHouses (a team goes from room to room) ask again before they give the next command |
| t_rally_intel | 0.4 | where a broken group falls back to (AIC_fnc_rallyPoint / rallySpot): to its own HQ, also when that is threatened or it stands in it, not through the enemy to a held place beyond him; a recon's crew is not marked as passengers ... |
| t_zeus_men | 0.0 | a man a Zeus controls himself (setting "leaveZeusMen", AIC_fnc_zeusMen): his squad gets no orders until he lets go, and nothing appears before his eyes |
| t_watch | 1.8 | the battle watcher (common/watch.sqf): for every kind a small case in which it must speak and one close to it in which it must not |
| t_soak | 4.1 | soak: two live commanders with bases, objectives and mixed forces fight for AIC_T_SOAK s (default 240); the runner greps the RPT for script errors |

## aic_scenarios.Stratis

11 tests, 51 min.

| Test | Min | What it is about |
|---|---|---|
| t_fortify | 1.0 | AIC_fnc_fortifyCycle / fortifyPlan: the held airfield base and a town dig in; placement rules, manning, service point, reuse by the next owner |
| t_vtol_flow | 3.0 | a V-44 stays where it has landed (F27): three paradrop rides of one plane, one after the other, each with its squad aboard at the start |
| t_para_flow | 5.5 | a whole paradrop ride: findTransport picks the transport plane at the held airfield, the squad walks to it and boards, the plane flies to the drop zone, the stick jumps, the squad lands and takes its order, the plane lands ... |
| t_heli_ride | 7.5 | a whole helicopter ride: a squad near the airbase ordered to defend a town 4 km away gets the base's transport helicopter (issueOrder -> findTransport -> orderTransport), boards, flies, is set down short of the town, takes ... |
| t_heli_twice | 8.7 | a transport helicopter flies two rides in a row: it carries a squad to a town, flies home, lands at the base; a second squad at the base gets it next and it takes off again with them aboard (owner's report: after its first ... |
| t_heli_riders | 4.7 | several squads per helicopter (AIC_fnc_joinRide): a Huron at the base gets one squad for a town 3 km out; a second squad near by, ordered the same way a moment later, joins that ride as a rider instead of waiting for a ... |
| t_landings | 8.6 | R04: transport helicopters land with two squads aboard at eight places of the island at once |
| t_ropes | 0.1 | fast-rope building blocks: rope points on the vanilla helicopters (each with a clear drop, none on one without cargo seats), the rope pose, and the hover spot search (a town street, open ground, never water) |
| t_fastrope | 4.7 | a whole fast-rope insertion: a squad at the airbase is flown into Agia Marina by a Ghost Hawk and fast-ropes down into a street (orderTransport with "ROPE"); the helicopter hovers (never lands there), the men come down the ... |
| t_hot_lz | 4.4 | a fast landing under fire: a squad ordered to ATTACK a place held by a real enemy squad (known to the commander) is flown in by a Ghost Hawk; the ride is HOT on its own (orderTransport picks it), the helicopter comes in low ... |
| t_boats | 3.0 | boats (type "NAVAL"): whatever the order, at a place on land they get water near it and nothing else (AIC_fnc_waterPos), and they do go there |

## aic_situations.Stratis

3 tests, 0 min.

| Test | Min | What it is about |
|---|---|---|
| t_sit_small_start | 0.1 | situation "play_start" (tests/situations): the small battle of aic_play.Stratis before the first cycle, three squads a side (F35) |
| t_sit_main_scout | 0.1 | the small battle when the scout of the main attack goes out (F36): the squads stay for the main attack, none is sent to another place of the operation meanwhile |
| t_sit_main_short | 0.1 | the small battle after the first fight ("play_won"), the main attack of the stronger side short of men (F38): its scout has reported, two small squads are free, the strongest one guards the base |

## aic_stress.Altis

1 test, 11 min, not in the default run.

| Test | Min | What it is about |
|---|---|---|
| t_stress | 11.0 | stress: two large armies (AIC_T_GROUPS groups per side), server FPS without and with the commanders, cycle wall time, per-step cost (AIC_ns "profile"), one unscheduled cycle per side for the pure CPU cost of every step |
