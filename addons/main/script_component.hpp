/*
    AI Commander - shared constants

    Hard-coded values that more than one function relies on. Each one is a
    plain constant (UPPERCASE, no semicolon); there are no function-like
    macros here (see docs/CODE_BEST_PRACTICES.md, sections 1 and 5).
    User-tunable values are settings in AIC_fnc_defaultSettings, not here.

    Include it after the function header comment with the PBO-prefix path,
    which works for CfgFunctions-compiled files and for HEMTT builds:

        #include "\z\aic\addons\main\script_component.hpp"
*/

// ---------------------------------------------------------------- sides
// getFriend value below which another side counts as hostile
// (at or above it: friendly, e.g. for danger-close checks)
#define AIC_HOSTILE_FRIEND 0.6

// ---------------------------------------------------------------- objectives
// id of the implicit base objective every commander has at its "hq"
#define AIC_BASE_ID "BASE_HQ"
// map marker name prefixes (lower case): objectives for every commander,
// and bases of one side (followed by west / east / guer / civ)
#define AIC_MARKER_OBJ_PREFIX "aic_obj"
#define AIC_MARKER_BASE_PREFIX "aic_base_"

// ---------------------------------------------------------------- orders
// a group that has not moved AIC_MOVE_THRESHOLD m for AIC_STUCK_TIMEOUT s
// away from its target is stuck (orders re-issued, transport rides aborted)
#define AIC_STUCK_TIMEOUT 180
// a vehicle under way (more than FAR m to go) that has not got MOVE m further
// for TIME s is stuck: it backs off, then (no player within PLAYER m) it is
// set on clear ground up to SHIFT m away, at last on a road within ROAD m.
// It waits WAIT s for one in front of it; one settled within POSTED m of its
// post stays (AIC_fnc_freeVehicles)
#define AIC_JAM_TIME 25
#define AIC_JAM_MOVE 10
#define AIC_JAM_WAIT 50
#define AIC_JAM_POSTED 100
#define AIC_JAM_FAR 15
#define AIC_JAM_PLAYER 200
// s at most a squad waits for its dead player when the mission's respawnDelay is
// long (setting "playerSquadWait", AIC_fnc_registerGroups)
#define AIC_PLAYER_WAIT_MAX 600
#define AIC_JAM_SHIFT 25
#define AIC_JAM_ROAD 200
#define AIC_JAM_CLEAR 40
#define AIC_MOVE_THRESHOLD 20
// the same order re-issued this often without the group moving: the group is
// released (IDLE) instead; and the least seconds between two resets of a
// group the engine left in COMBAT behaviour after its fight (monitorOrders)
#define AIC_STUCK_REISSUES 3
#define AIC_CALM_REPEAT 120
// pace of an attacking squad (AIC_fnc_attackPace, looked at every PERIOD s): in COMBAT with an enemy seen
// in the last FRESH s within NEAR m of it or of its goal, and for the first GUESS s closer than EDGE m to
// the edge of a place the enemy owns (once in AGAIN s); AWARE again after CALM s without shot or sight
#define AIC_PACE_PERIOD 5
#define AIC_PACE_NEAR 350
#define AIC_PACE_FRESH 120
#define AIC_PACE_CALM 60
#define AIC_PACE_EDGE 100
#define AIC_PACE_GUESS 180
#define AIC_PACE_AGAIN 900

// re-issue tolerances: an objective-less order counts as the same job when
// the current taskPos is within this distance of the new position.
// Moving targets (ATTACK / REINFORCE on drifting threat-cluster centres):
#define AIC_REISSUE_TOL_MOVING 400
// fixed points (HQ DEFEND / PATROL / RETREAT, SUPPORT):
#define AIC_REISSUE_TOL_FIXED 50

// "at HQ" radius per group type (covers road snapping, defend offsets and
// air loiter circles, so groups don't oscillate RETREAT <-> DEFEND)
#define AIC_NEAR_HQ_GROUND 250
#define AIC_NEAR_HQ_HELI 400
#define AIC_NEAR_HQ_PLANE 1500

// ---------------------------------------------------------------- threats
// a threat cluster within this distance threatens an objective or the HQ
#define AIC_THREAT_RADIUS 1500

// a threat cluster this close to an objective's edge makes its garrison stand to
#define AIC_STANDTO_RANGE 800
// garrisons: units per building (an ordinary house; a big building takes
// one more per 4 positions, up to the maximum), how far a sentry looks (m),
// how long an alarm keeps a garrison stood to (s) and the least time
// between alarms (s)
#define AIC_GARRISON_PER_BUILDING 2
#define AIC_GARRISON_PER_BUILDING_MAX 4
// garrisonBuildings ranks buildings by distance less height: one metre of
// height is worth this many metres of distance (towers and roofs first)
#define AIC_BUILDING_HEIGHT_W 6

// ---------------------------------------------------------------- layered garrisons (garrisonLayout / garrisonPost / garrisonVehicles)
// a place with fewer houses than this is built up to its whole radius
#define AIC_LAYOUT_MIN_HOUSES 6
// a building put there by the mission is a house with this many places for men in it (AIC_fnc_placedHouses)
#define AIC_PLACED_ROOMS 2
// m: a built-up area wider than this is held in posts spread over it
#define AIC_POST_LARGE 200
// posts of the main belt and of the core, as a share of the built-up radius
#define AIC_POST_BELT 0.55
#define AIC_POST_CORE 0.12
// m: the ground one infantry post covers (0.3 x built-up radius within these)
#define AIC_POST_LOCAL_MIN 80
#define AIC_POST_LOCAL_MAX 150
// m: a large place is divided into blocks this wide, each with squads and
// street posts of its own (garrisonLayout "blocks", garrisonBlock); fewer
// blocks with houses than AIC_BLOCKS_MIN: held in belt and core instead
#define AIC_BLOCK_SIZE 130
#define AIC_BLOCKS_MIN 4
// the fight for a town (AIC_fnc_townDefence): a squad gives its block up
// against this many times the strength of the defenders around it, or when
// outmatched and down to this share of its men; at most every PAUSE s, to a
// block at most MAX m away
#define AIC_FALLBACK_RATIO 2
#define AIC_FALLBACK_STRENGTH 0.5
#define AIC_FALLBACK_PAUSE 120
#define AIC_FALLBACK_MAX 400
// men in the houses of their own place (AIC_fnc_inHouses, AIC_fnc_holdOut): share of
// the squad that is at its posts, m from the post, s it still counts on the way
// from one block to the next; what it adds to the morale (losses count half there)
#define AIC_HOLDOUT_POSTS 0.5
#define AIC_HOLDOUT_AT_POST 5
#define AIC_HOLDOUT_MOVE 120
#define AIC_HOLDOUT_MORALE 0.1
// a squad that broke there stays while an enemy is within RANGE m; it leaves with no
// enemy within CLEAR m of it, WAY m of its way out and no aircraft within AIR m
// (half of these in the dark, aircraft do not count then); in a lost place it ends
// after QUIET s without a shot. s it counts as broken after each look
#define AIC_HOLDOUT_RANGE 500
#define AIC_HOLDOUT_CLEAR 200
#define AIC_HOLDOUT_WAY 300
#define AIC_HOLDOUT_AIR 2500
#ifndef AIC_HOLDOUT_QUIET
#define AIC_HOLDOUT_QUIET 600
#endif
#define AIC_HOLDOUT_BROKEN 90
// a lost block is attacked DELAY s later with ODDS times the strength of the
// enemies in it, by at most MAX groups, for at most TIME s; nobody else is
// sent to hold it for LOST_TIME s
#define AIC_COUNTER_DELAY 20
#define AIC_COUNTER_ODDS 1.5
#define AIC_COUNTER_MAX 6
#define AIC_COUNTER_TIME 420
#define AIC_BLOCK_LOST_TIME 600
// squads trade their blocks when their ways together get this much shorter (m),
// so many times round at most, from this far (m) outside the place
// (AIC_fnc_tradeBlocks)
#define AIC_TRADE_GAIN 40
#define AIC_TRADE_ROUNDS 6
#define AIC_TRADE_NEAR 400
// one in so many vehicle groups of a town waits near the middle as the reserve
#define AIC_RESERVE_EVERY 4
// houses per square km of built-up area that make a place a town: vehicles of
// a base in a town stand in its streets, not in a motor pool
#define AIC_TOWN_DENSITY 500
// m: a squad this close to its post goes straight to its positions
// (monitorGarrison)
#define AIC_GARRISON_EARLY 350
// a man on his way to his position who has not moved for STILL s, from
// STUCK_AFTER s after the squad was sent on, is stuck (AIC_fnc_monitorGarrison)
#define AIC_GARRISON_STILL 30
#define AIC_GARRISON_STUCK_AFTER 90
// men on their way to their positions are looked at this often (s), and for
// this long at most (AIC_fnc_postWatch)
#define AIC_POST_LOOK 0.5
#define AIC_POST_WATCH_MAX 600
// in a fight a man runs to his position unless an enemy seen in the last OLD s is within FAR m;
// NEAR m when he runs already (AIC_fnc_postRun)
#define AIC_POST_RUN_NEAR 60
#define AIC_POST_RUN_FAR 90
#define AIC_POST_RUN_OLD 60
// who stands below his position for this long (s), or has stopped near it for
// this long, cannot get to it; he gets another one this many times at most, in a building this near (m). Failures
// below this height (m) say nothing about the building (AIC_fnc_nextPost)
#define AIC_POST_BELOW 12
#define AIC_POST_STILL 20
#define AIC_POST_MOVES 2
#define AIC_POST_NEXT 60
#define AIC_POST_REACH_MIN 2
// what a man sees from a position in a building (AIC_fnc_postViews): in so many directions, up to FAR m,
// from EYE m above it; less than MIN m is a wall in front of him. In the choice (AIC_fnc_postView,
// AIC_fnc_bestPost) TURN degrees off the side he is there for cost as much as a metre of height, and TRY
// positions with a view are compared in a building. Within SIDE degrees of the
// threat he turns to it (AIC_fnc_lookOut)
#define AIC_VIEW_DIRS 24
#define AIC_VIEW_FAR 60
#define AIC_VIEW_EYE 1.55
#define AIC_VIEW_MIN 12
#define AIC_VIEW_TURN 30
#define AIC_VIEW_TRY 10
#define AIC_VIEW_SIDE 60
// anti-tank men of a garrison go where they see the vehicle (AIC_fnc_launcherPosts, AIC_fnc_launcherWatch): s since it was seen;
// m to it at most and at least; m to the new place, m from it to the leader, places looked at for one man, lines asked for in one cycle; s between two orders to aim,
// how well he must see it (0..1), s he aims without a shot, s without a view of it, s in all (and until
// he looks again when no place has a view of it)
#define AIC_TUBE_FRESH 60
#define AIC_TUBE_FAR 500
#define AIC_TUBE_NEAR 30
#define AIC_TUBE_WALK 60
#define AIC_TUBE_LEAD 80
#define AIC_TUBE_TRY 40
#define AIC_TUBE_LINES 200
#define AIC_TUBE_AGAIN 8
#define AIC_TUBE_VIEW 0.3
#define AIC_TUBE_AIM 25
#define AIC_TUBE_LOST 40
#define AIC_TUBE_TIME 180
// every n-th infantry group of a large place holds the core (issueOrder)
#define AIC_CORE_EVERY 4
// in a large place one in so many car groups patrols, the others hold posts (garrisonCycle)
#define AIC_CAR_PATROLS 4
// approaches of a place: degrees between two, and how many at most
#define AIC_APPROACH_GAP 40
#define AIC_APPROACH_MAX 8
// vehicle posts: a vehicle is at its post within this (m); one that never
// gets there holds where it stands after this (s); the men riding in a
// posted vehicle take positions within this (m) of the leader's post
#define AIC_VEHPOST_NEAR 15
// free ground (m) kept between two hulls when a vehicle or a crate is put down (AIC_fnc_hullRoom)
#define AIC_HULL_ROOM 0.3
#define AIC_VEHPOST_TIMEOUT 240
#define AIC_VEHPOST_INF_RADIUS 70
// s: a man told to get out at a vehicle post who is still aboard after this rides along as crew
#define AIC_VEHPOST_OUT_MAX 60
// vehiclePostWatch: a vehicle is slowed to this (km/h) within this (m) of its
// post and halted within this (m) of it
#define AIC_VEHPOST_SLOW 120
#define AIC_VEHPOST_SLOW_KMH 20
#define AIC_VEHPOST_HOLD 20
// posts for vehicles (garrisonLayout "slots", garrisonVehicles): m between two, m from an
// outpost of a large place to a road that leads on, and how many in the middle at most
#define AIC_VEHPOST_APART 40
#define AIC_VEHPOST_ROAD 60
#define AIC_CORE_POSTS_MAX 8
// field of fire of a vehicle's post (fieldOfFire): m a direction has to be free, directions looked at, how many more
// make another spot worth it, m along the road that is looked for, the least directions a post should have, and
// how many are enough to look no further
#define AIC_FIRE_OPEN 80
#define AIC_FIRE_LINES 13
#define AIC_FIRE_WORTH 2
#define AIC_FIRE_REACH 60
#define AIC_FIRE_MIN 4
#define AIC_FIRE_GOOD 11
// a vehicle changes to its other post (garrisonStandTo) once the threat has been on that
// side for SETTLE s, once in PAUSE s at most; a post covers this many degrees either way
#define AIC_VEHPOST_SETTLE 90
#define AIC_VEHPOST_PAUSE 600
#define AIC_VEHPOST_SIDE 75

// m between the landing zones of two helicopter rides (orderTransport), and the
// height (m) below which a helicopter on another ride's LZ holds this one's landing
#define AIC_LZ_SEPARATION 80
// m round the middle of a helicopter or its place where nothing is dug in and no
// stuck vehicle is set down (its rotor)
#define AIC_HELI_ROOM 18
#define AIC_LZ_HOLD_ALT 25
// m of room a landing spot needs outside the helicopter's own radius: it comes
// down several metres beside its pad (AIC_fnc_clearLz)
#define AIC_LZ_CLEARANCE 10
// parking places (AIC_fnc_parkPlaces): at most MAX per place within REACH m, at
// most ROWS rows; TRY buildings / street pieces and open ground every GRID m
// are looked at; a building's place needs a road within ROAD m; sites lie
// SITE_GAP m or more apart
#define AIC_PARK_MAX 24
#define AIC_PARK_REACH 450
#define AIC_PARK_ROWS 4
#define AIC_PARK_TRY 90
#define AIC_PARK_GRID 45
#define AIC_PARK_ROAD 30
#define AIC_PARK_SITE_GAP 35
// m: no parked vehicle this near to a door, nor in front of a hangar's gate this near to it (blocksDoor)
#define AIC_PARK_DOOR 2
#define AIC_PARK_GATE 20
// a helicopter that cannot land at its drop LZ gets this many others, each at
// least AIC_LZ_BAD_RADIUS m from the ones before; still in the air AIC_LZ_HOME s
// after reaching the last one it brings its squads home (AIC_fnc_transportCycle)
#define AIC_LZ_MOVES 2
#define AIC_LZ_BAD_RADIUS 60
#define AIC_LZ_HOME 150
// m: a pickup LZ kept apart from another ride's stays within this of the squad
#define AIC_LZ_PICKUP_MAX 300
// a vehicle stops where it is as soon as men are ordered into it (a helicopter
// lands, on the nearest pad): the squads of a ride wait WAIT m beside the pickup
// (WAIT_ROAD: a truck) and get in once it is within AT m of it (AT_ROAD), down
// or nearly standing; a helicopter is told to land there from LAND m out
#define AIC_PICKUP_WAIT 45
#define AIC_PICKUP_WAIT_ROAD 15
#define AIC_PICKUP_AT 100
#define AIC_PICKUP_AT_ROAD 80
#define AIC_PICKUP_LAND 400
// a pickup has stalled when the vehicle has not moved for that many s
#define AIC_PICKUP_STILL 45
// after a stalled pickup the last quarter of a squad is waited for that many s
#define AIC_PICKUP_LAST_MEN 60
// riders (joinRide): a squad joins a helicopter ride still loading within this
// (m) of it, for a destination within this (m) of the ride's; the ride waits
// this long (s) for its riders once the first squad is aboard
#define AIC_RIDE_JOIN_RANGE 300
#define AIC_RIDE_JOIN_DEST 800
#define AIC_RIDE_JOIN_WAIT 120
// s into a ride after which a helicopter still on the ground far from the drop
// is started and sent on again (transportCycle)
#define AIC_HELI_KICK_AFTER 30
// kicks before the ride is given up (the helicopter will not take off)
#define AIC_HELI_KICK_MAX 3

// ---------------------------------------------------------------- recovery of broken groups (rallySpot / recoverCycle)
// m: a broken group's rally spot lies this far from the threat; a held place
// behind within this is the spot instead; no known threat within this of a spot
#define AIC_RALLY_SPOT_DIST 1000
#define AIC_RALLY_SPOT_NEAR 1500
#define AIC_RALLY_SPOT_CLEAR 600
// m: at the spot within this; s it gathers there before a ride is asked
// for, between two asks, and before it walks home instead
#define AIC_RECOVER_ARRIVE 150
#define AIC_RECOVER_WAIT 120
#define AIC_RECOVER_RETRY 120
#define AIC_RECOVER_TIMEOUT 1800
// s it waits for a ride per m of the way home, at most (the walk takes about as long)
#define AIC_RECOVER_WALK 0.6
// "backInTheFight" (backToFight): a squad at the rally spot with this share of its men, and MEN at least, is
// fit again and need not go home; s it waits there for an order or for its place to be quiet
#define AIC_FIT_SHARE 0.75
#define AIC_FIT_MEN 4
#define AIC_FIT_WAIT 600
// falling back together (rallySpot, recoverCycle, coverRetreat): a squad that breaks within SHARE m of
// where another one broke goes to the same spot, up to SHARE_TIME s later; who is there waits for the
// others MEET s at most. (joinRemnants) JOIN_SETTLE: s until the men of a squad that took others in
// are counted right, also on a headless client. The neighbours: SQUADS of them within NEAR m fire for TIME s, MEN of a squad,
// at enemies within RANGE m of the broken squad seen in the last FRESH s
#define AIC_RALLY_SHARE 700
#define AIC_RALLY_SHARE_TIME 600
#define AIC_RALLY_MEET 300
#define AIC_JOIN_SETTLE 10
#define AIC_COVER_SQUADS 2
#define AIC_COVER_NEAR 300
#define AIC_COVER_TIME 40
#define AIC_COVER_MEN 4
#define AIC_COVER_RANGE 450
#define AIC_COVER_FRESH 60
#define AIC_SENTRY_RANGE 700
#define AIC_ALARM_TIME 300
#define AIC_ALARM_REPEAT 60
// an enemy a sentry saw longer ago (s) is a memory, not an alarm (more than AIC_ALARM_REPEAT and a cycle)
#define AIC_SENTRY_FRESH 90
// what an alarm is answered with (AIC_fnc_buildTargets): a squad of which one man has been seen counts as
// SQUAD power, also one that far (m) from where the alarm says the enemy is, and that many times
// all of it is wanted at the place
#define AIC_ALARM_SQUAD 6
#define AIC_ALARM_NEAR 400
#define AIC_ALARM_WANT 1.2

// ---------------------------------------------------------------- attacks
// attacks on objectives at once, by stance (concentration of force)
#define AIC_ATTACKS_OFFENSIVE 3
#define AIC_ATTACKS_BALANCED 2
// share of the manoeuvre power kept back from attacks (garrisons on), at
// aggression 0 and at aggression 1; the rest is the attack force
#define AIC_KEEP_SHARE_LOW 0.67
#define AIC_KEEP_SHARE_HIGH 0.33
// setting "spareTroopsAttack": not more than this, less the aggression, x the garrisons
// the places want is kept back, but at least this part of the share above (at aggression 0
// and at 1). A place wants the most it has wanted in the last AIC_SPARE_MEMORY s
#define AIC_SPARE_CAUTION 2
#define AIC_SPARE_LEAST_LOW 0.8
#define AIC_SPARE_LEAST_HIGH 0.5
#define AIC_SPARE_MEMORY 180
// a large army attacks more places at once: one per this much attack force
// (when that is more than the numbers above), at most AIC_ATTACKS_MAX
#define AIC_ATTACK_FORCE_PER 100
#define AIC_ATTACKS_MAX 6
// an attack that is not the main effort gets at most this many times its
// required power; new groups added to attacks beyond that power per cycle
#define AIC_ATTACK_MASS 2
// postures of the front (AIC_fnc_frontPostures): a place is given up when the
// enemies there are this many times as strong as its defenders (aggression 0
// and 1) for GIVE_TIME s; nobody is sent there as defender for GIVEN_TIME s.
// Attacked on local strength: this many times what is known there, within RANGE
#define AIC_FRONT_GIVE_LOW 3
#define AIC_FRONT_GIVE_HIGH 5
#define AIC_FRONT_GIVE_TIME 90
#define AIC_FRONT_GIVEN_TIME 900
// planned withdrawal: enemies within that many m count as coming, s the rear
// guard stays
#define AIC_FRONT_COMING 2500
#define AIC_FRONT_COVER 180
#define AIC_FRONT_ATTACK 2.5
#define AIC_FRONT_RANGE 3000
// operations (AIC_fnc_operationCycle): supporting attacks within this of the
// main one, the share of the attack force held back as reserve and when it
// goes in at the latest (s after contact)
#define AIC_OP_SUPPORT_RANGE 5000
// while a scout looks at the main attack's place, its squads are not sent off to a supporting
// attack, for so long after the operation began (s, AIC_fnc_allocateForces)
#define AIC_MAIN_SCOUT_WAIT 300
// an army of no more than this power (about five squads) keeps its squads together for the main attack as long as that
// has too few; after SHORT_WAIT s of that its bases give their guard as well, unless the enemy known within GIVES_NEAR m
// of one has this share of its guard's power or more (operation "shortSince", "baseGives", AIC_fnc_allocateForces)
#define AIC_SMALL_ARMY 60
#define AIC_OP_SHORT_WAIT 120
#define AIC_BASE_GIVES_THREAT 0.25
#define AIC_BASE_GIVES_NEAR 800
// a place is behind another one the enemy holds when that lies within this (m) of
// the straight line to it (setting "frontTownsFirst")
#define AIC_OP_BEHIND 600
// (a supporting attack gets this times what it needs, the main one the rest)
#define AIC_OP_SUPPORT_MASS 1.3
#define AIC_OP_RESERVE_SHARE 0.2
#define AIC_OP_RESERVE_WAIT 900
// called off with this share of its men lost, at aggression 0 and at 1, once
// this many men were sent
#define AIC_OP_LOSS_LOW 0.3
#define AIC_OP_LOSS_HIGH 0.5
#define AIC_OP_LOSS_MEN 24
// dropped when nobody set out for that long; pause after a success, a failure
#define AIC_OP_STALE 450
// (but not before this long after those who took the last place have held it)
#define AIC_OP_STALE_REST 120
#define AIC_OP_PAUSE_WON 300
// the same with "keepPressure", unless the operation has cost this share of
// what it may cost: two cycles, so the garrisons settle in the place first
#define AIC_OP_PAUSE_PRESS 60
#define AIC_OP_PRESS_LOSS 0.75
#define AIC_OP_PAUSE_LOST 900
// the next aim, chosen while the main attack goes well ("keepPressure"): s
// without headway there until the reserve that is kept for it goes in after all,
// largest share of the attack force that is kept for it, s the next attack waits
// at most to set out as one force, those who follow come in waves of this share
// of it (or every GATHER s), s after it has left in which the remnants of worn
// squads still get no vehicle
#define AIC_NEXT_HOLD 240
#define AIC_NEXT_SHARE 0.4
#define AIC_NEXT_GATHER 240
#define AIC_NEXT_WAVE 0.25
#define AIC_NEXT_RIDES 300
// feints (AIC_fnc_feintCycle): m between the place and the main attack, groups,
// m from the edge of the place (at 200 m one machine gun in it killed eight men
// in 90 s; told to fire at something 500 m away four men of eight still do, at
// 600 m two, and riflemen without a scope none; from more than
// AIC_OBJ_THREAT_RANGE - 60 the enemy's planner takes no notice), m on foot /
// on wheels they may have to go, s for the way, s they show themselves, share
// of the men lost that ends it, one in RESERVE groups of the operation's
// reserve may go
#define AIC_FEINT_APART_MIN 1500
#define AIC_FEINT_APART_MAX 8000
#define AIC_FEINT_GROUPS 2
#define AIC_FEINT_STANDOFF 400
#define AIC_FEINT_MARCH 2500
#define AIC_FEINT_DRIVE 7000
#define AIC_FEINT_WALK 1200
#define AIC_FEINT_TIME 420
#define AIC_FEINT_LOSSES 0.25
#define AIC_FEINT_CLOSER 100
#define AIC_FEINT_RESERVE 3
#define AIC_MASS_PER_CYCLE 12
// the same in the opening plan: everybody knows his task when the battle starts
#define AIC_MASS_OPENING 48
// places nobody holds are walked into by one squad: power sent, and walks at
// once (one, plus one per this much attack force, at most the maximum)
#define AIC_WALKIN_FORCE 4
#define AIC_WALKIN_PER 60
#define AIC_WALKINS_MAX 8
// a place thought empty that is held after all: the attack on it is sized for at
// least this much power (a squad and a half) for AIC_EST_HALF_LIFE s, however
// little of the enemy has been seen
#define AIC_WALKIN_GARRISON 12
// squads within one square of this many m share the answer whether a way on foot
// leads round the enemy to such a place (AIC_fnc_allocateForces)
#define AIC_WALKIN_CELL 250
// m from the edge of a place where a ride for a walk-in ends: out of reach of
// most rifles, and within AIC_OBSERVE_RANGE, so the squad sees who holds it
#define AIC_UNSEEN_STANDOFF 450
// an attack brings this many times the known threat, and at least a squad's
// worth of power (plus 2 per priority point on a hostile objective)
#define AIC_ATTACK_RATIO 2
#define AIC_ATTACK_MIN_FORCE 8
// an assault whose infantry has swept without a capture sends its overwatch
// vehicles in after this many seconds, in any case after twice as long
#define AIC_ASSAULT_PUSH 300
// preparatory fire on the objective is asked for this long after GO (s)
#define AIC_PREP_FIRE_TIME 120

// ---------------------------------------------------------------- assaults
// assembly area: this far from the objective plus half its radius (m)
#define AIC_ASSAULT_STAGE 600
// m between groups across the front, and groups per approach before the next
// one opens (up to three: straight in and 70 degrees to either side)
#define AIC_ASSAULT_FRONT 140
#define AIC_ASSAULT_AXIS_LANES 3
// no approach further round the objective than this (degrees), seen from where the
// attackers come from
#define AIC_ASSAULT_SIDE_MAX 120
// the assault starts with this share of its power in place, this many s after
// the first group arrived, or after the maximum wait in any case
#define AIC_ASSAULT_READY 0.7
#define AIC_ASSAULT_WAIT 180
#define AIC_ASSAULT_MAX_WAIT 480
// a member on foot or driving to the assembly area is waited for when it will be
// there within COMING s (setting "waitForRest"), by how much nearer it has come in
// the last one to two SAMPLEs (s); before that AIC_fnc_travelTime says how long it
// takes. With less than FEW of the force in place: when it can be there
// before the longest wait is over. A squad whose lorry is still coming, or left
// less than COMING s ago, is waited for anyway
#define AIC_ASSAULT_COMING 300
#define AIC_ASSAULT_COMING_SAMPLE 60
#define AIC_ASSAULT_FEW 0.34
// the force at the assembly area is under fire when groups with this share of the
// power in place were shot at in the last 30 s, not when one squad of many was;
// it stays so while half this share is
#define AIC_ASSAULT_FIRE_SHARE 0.25
// strong enough to go in: this share of the strength the commander wants
// against what is known there by now (objective "attackNeed") is in place; shot
// at in the assembly area this share, if the rest is on its way. Too weak for
// WEAK_WAIT s with everybody counted who is on his way: called off
#define AIC_ASSAULT_ENOUGH 0.85
#define AIC_ASSAULT_LEAST 0.5
#define AIC_ASSAULT_WEAK_WAIT 600
// so much more than the planner asks for against what is known there (objective
// "attackFull") in place, AIC_ASSAULT_WAIT s after the first arrival: the
// assault goes in, whoever is still on the road follows
#define AIC_ASSAULT_SURE 1.25
// on the way while the scouts still look (setting "marchWhileScouting"): from
// this many m on (nearer than that the scout is not slower than the march);
// the assault waits for the scout until this many s after its first group is
// in place (longer than AIC_RECON_DWELL)
#define AIC_MARCH_EARLY_MIN 1500
#define AIC_ASSAULT_SCOUT_WAIT 300
// an enemy this near (m) to an assembly area nobody has reached yet: another
// one is chosen, this many times at most
#define AIC_STAGE_CLEAR 300
#define AIC_STAGE_MOVES 2
// m outside a built-up objective that vehicles watch over it from
#define AIC_ASSAULT_OVERWATCH 250
// a town is taken block by block (AIC_fnc_sweepBlocks): a group within NEAR m
// of its block's post for TIME s, no enemy seen in the last FRESH s within
// CLEAR m of it: cleared. Another group on a block counts as SHARE m of way;
// the reserve follows once BLOCKS_IN blocks are cleared
#define AIC_SWEEP_NEAR 60
#define AIC_SWEEP_TIME 30
#define AIC_SWEEP_FRESH 60
#define AIC_SWEEP_CLEAR 80
#define AIC_SWEEP_SHARE 120
#define AIC_SWEEP_BLOCKS_IN 2
// armour behind a squad in a town (AIC_fnc_followWatch, checked every PERIOD s):
// BEHIND m behind it, on a road within ROAD m of that spot, at SPEED km/h
// within SLOW m; a squad needs MEN men on foot. Armour without infantry stays
// outside until nobody has been seen in the place for CLEAR s, WAIT s at most.
// A vehicle that carried a squad goes in behind it when it is within RIDE m
#define AIC_FOLLOW_PERIOD 6
#define AIC_FOLLOW_BEHIND 40
#define AIC_FOLLOW_ROAD 45
#define AIC_FOLLOW_SLOW 130
#define AIC_FOLLOW_SPEED 10
#define AIC_FOLLOW_MEN 3
#define AIC_FOLLOW_RIDE 400
#define AIC_ARMOUR_CLEAR 180
#define AIC_ARMOUR_WAIT 900
// armour in twos (AIC_fnc_armourPair, AIC_fnc_followWatch): the second one GAP m beside or
// behind the first; within RANGE m of the objective's edge one of them moves at a time while
// they are APART m from each other at most, BOUND m or TURN s when the other one waits, and not
// more than AHEAD m past it on the way to overwatch
#define AIC_PAIR_GAP 60
#define AIC_PAIR_RANGE 500
#define AIC_PAIR_APART 250
#define AIC_PAIR_BOUND 100
#define AIC_PAIR_AHEAD 80
#define AIC_PAIR_TURN 45
// pursuit (AIC_fnc_pursuitCycle, AIC_fnc_pursueWatch): in the WINDOW s after a capture GROUPS vehicle
// groups at most, NEAR m around the place, each of STRENGTH or more and ODDS times as strong
// together as the enemy seen leaving in the last FRESH s (infantry counts as LEAST at least), not nearer than KEEP m to a place of his;
// DIST m from the place at most, TIME s, a new target every PERIOD s
#define AIC_PURSUE_WINDOW 240
#define AIC_PURSUE_GROUPS 3
#define AIC_PURSUE_NEAR 700
#define AIC_PURSUE_STRENGTH 0.6
#define AIC_PURSUE_ODDS 1.3
#define AIC_PURSUE_LEAST 4
#define AIC_PURSUE_FRESH 90
#define AIC_PURSUE_KEEP 600
#define AIC_PURSUE_DIST 1500
#define AIC_PURSUE_TIME 420
#define AIC_PURSUE_PERIOD 8
// an intruder at a place of ours (AIC_fnc_huntCycle, AIC_fnc_huntWatch): seen in the last FRESH s
// within the place's radius + NEAR m, PREY groups at most, power WEAK at most with everybody within
// radius + AROUND m. An armed vehicle and a team of MEN go (a squad of SMALL men or fewer goes as it is;
// it and the quick-reaction force count as FIRST m nearer; a team may join LATE s after the start).
// Every PERIOD s; the team stops SHOOT m from him, CLOSE m if it cannot see him from there; over when he is OUT m outside, not seen for LOST s,
// after TIME s, for a group below WORN of its strength; the next hunt there AGAIN s after one without success
#define AIC_HUNT_FRESH 90
#define AIC_HUNT_NEAR 200
#define AIC_HUNT_PREY 2
#define AIC_HUNT_WEAK 8.5
#define AIC_HUNT_AROUND 800
#define AIC_HUNT_MEN 4
#define AIC_HUNT_SMALL 5
#define AIC_HUNT_FIRST 1000
#define AIC_HUNT_LATE 90
#define AIC_HUNT_PERIOD 5
#define AIC_HUNT_SHOOT 150
#define AIC_HUNT_CLOSE 60
#define AIC_HUNT_OUT 400
#define AIC_HUNT_LOST 90
#define AIC_HUNT_TIME 480
#define AIC_HUNT_WORN 0.5
#define AIC_HUNT_AGAIN 60
// enemy mines (AIC_fnc_mineCycle, mineHold, clearMines): a hit vehicle's men look LOOK m around, SPOTS
// mined places at most; vehicles stop HOLD m short, WAIT s at most; CLEAR_MEN men from a squad
// not farther than RANGE m, not with an enemy known within THREAT m, TEAMS at once, the next try
// after AGAIN s; the others stay STAND m short, TIME s for one mine (SLOW times
// that without an engineer), SEE m around the engineer
#define AIC_MINE_LOOK 45
#define AIC_MINE_SPOTS 12
#define AIC_MINE_HOLD 110
#define AIC_MINE_WAIT 300
#define AIC_CLEAR_MEN 3
#define AIC_CLEAR_RANGE 1000
#define AIC_CLEAR_THREAT 400
#define AIC_CLEAR_TEAMS 2
#define AIC_CLEAR_AGAIN 180
#define AIC_CLEAR_STAND 40
#define AIC_CLEAR_TIME 10
#define AIC_CLEAR_SLOW 3
#define AIC_CLEAR_SEE 25
// lookouts (AIC_fnc_lookoutCycle, AIC_fnc_lookoutWatch): MEN men on high ground OUT m outside a
// place with the enemy within RANGE m, MAX teams, relieved after TIME s, the next AGAIN s later;
// they watch SEES m and go home when one is CLOSE m near
#define AIC_LOOKOUT_RANGE 5000
#define AIC_LOOKOUT_MEN 3
#define AIC_LOOKOUT_OUT 450
#define AIC_LOOKOUT_MAX 5
#define AIC_LOOKOUT_AGAIN 600
#define AIC_LOOKOUT_TIME 2400
#define AIC_LOOKOUT_SEES 1300
#define AIC_LOOKOUT_CLOSE 170
// whoever watches for a place reports the enemy (AIC_fnc_watchReport): a force that stands within NEAR m of its
// edge or comes towards it, a vehicle or FORCE men; the next alarm of that place AGAIN s later (sooner
// for an enemy more than SIDE m from the one it was about), the same group again
// after SAME s or once it is CLOSER m nearer; squads in the place look round every LOOK s
#define AIC_WATCH_NEAR 1000
#define AIC_WATCH_FORCE 4
#define AIC_WATCH_AGAIN 240
#define AIC_WATCH_SIDE 400
#define AIC_WATCH_SAME 900
#define AIC_WATCH_CLOSER 300
#define AIC_WATCH_LOOK 40
// a look through field glasses (AIC_fnc_scanGround): how far (m) with GLASSES or the sights of a vehicle,
// with the bare EYES, by night without (DARK) and with night vision (NVG); squads looked at at a time
#define AIC_SCAN_GLASSES 1300
#define AIC_SCAN_EYES 600
#define AIC_SCAN_DARK 120
#define AIC_SCAN_NVG 500
#define AIC_SCAN_LOOKS 12
// who of a squad at its posts looks out (AIC_fnc_bestEyes): MEN at most, those who see most of the points NEAR and
// FAR m away in DIRS directions; chosen again after AGAIN s
#define AIC_EYES_MEN 3
#define AIC_EYES_DIRS 24
#define AIC_EYES_NEAR 600
#define AIC_EYES_FAR 900
#define AIC_EYES_AGAIN 600
// scout drones (AIC_fnc_droneCycle, AIC_fnc_droneWatch, AIC_fnc_droneEnd): MAX of a side in the air, sent up at most
// RANGE m from the place by a man with no enemy known within CLEAR m, his squad not hit for CALM s; for a place
// of ours enemies seen in the last FRESH s within FRONT m count, it looks AHEAD m outside at most; HEIGHT m up
// (helicopters fly at 75 to 175 m) in a circle of CIRCLE m; called back after TIME s or with less than FUEL left;
// it has START s to get off the ground and LAND s to come down; it is put back into its bag by a man within
// PICK m; the place and the squad rest AGAIN s
#define AIC_DRONE_MAX 2
#define AIC_DRONE_RANGE 3000
#define AIC_DRONE_CLEAR 400
#define AIC_DRONE_CALM 120
#define AIC_DRONE_FRESH 240
#define AIC_DRONE_FRONT 2500
#define AIC_DRONE_AHEAD 900
#define AIC_DRONE_HEIGHT 200
#define AIC_DRONE_CIRCLE 300
#define AIC_DRONE_TIME 600
#define AIC_DRONE_FUEL 0.25
#define AIC_DRONE_START 60
#define AIC_DRONE_LAND 60
#define AIC_DRONE_PICK 100
#define AIC_DRONE_AGAIN 900
// the command post (AIC_fnc_commandPost): men of its staff, m within which an
// enemy alone in it takes it, m without a known enemy and s for a new one, s
// between two tries to find a staff, how much slower orders and reports are
// without it, and its furniture (the first class that exists)
#define AIC_POST_STAFF 2
#define AIC_POST_NEAR 25
#define AIC_POST_CALM 500
#define AIC_POST_SETUP 300
// s without a post on a side that holds no place for one: it is led from the field then
#define AIC_POST_FIELD 900
#define AIC_POST_ASK 120
#define AIC_POST_SLOW_ORDERS 2.5
#define AIC_POST_SLOW_REPORTS 2
#define AIC_POST_TABLE ["Land_CampingTable_F"]
#define AIC_POST_RADIO ["Land_PortableLongRangeRadio_F"]
#define AIC_POST_ANTENNA ["Land_TTowerSmall_1_F", "Land_TTowerSmall_2_F"]
#define AIC_POST_GENERATOR ["Land_PowerGenerator_F"]
// off duty in a garrison (AIC_fnc_garrisonLife): CALM s without contact or alarm and no enemy
// known within THREAT m; a shift lasts SHIFT s, the next one PAUSE s after the men are back
#define AIC_LIFE_CALM 300
#define AIC_LIFE_THREAT 1200
#define AIC_LIFE_SHIFT 600
#define AIC_LIFE_PAUSE 90
// crews beside their vehicles (AIC_fnc_crewWatch): s until one who has not got in is put into his
// seat; repairs by men (AIC_fnc_repairStart): AIC_SUPPLY_WORK_TIME x (1 + SLOW x damage), a vehicle
// that cannot move counts as damaged by at least LAME; s they stay longer for a late cycle
#define AIC_CREW_IN 20
#define AIC_CREW_WAIT 45
#define AIC_REPAIR_SLOW 5
#define AIC_REPAIR_LAME 0.5
// a place just taken (AIC_fnc_secureCycle), for TIME s: enemies known within FLED m
// in the last FRESH s show the way they went, else their next place within NEXT m
#define AIC_SECURE_TIME 1800
#define AIC_SECURE_FLED 2500
#define AIC_SECURE_FRESH 300
#define AIC_SECURE_NEXT 8000
// its buildings (AIC_fnc_searchHouses): SQUADS squads of MEN men or more, CALM s
// without contact, HOUSES buildings with ROOMS positions each, TEAM men go in; a man
// has WALK s for the way to a position
#define AIC_SEARCH_SQUADS 2
#define AIC_SEARCH_MEN 4
#define AIC_SEARCH_CALM 60
#define AIC_SEARCH_HOUSES 5
#define AIC_SEARCH_ROOMS 3
#define AIC_SEARCH_TEAM 3
#define AIC_SEARCH_WALK 25
// relief AFTER s after the capture: a squad below STRENGTH goes home once the others
// have ENOUGH of the power wanted there, or a squad of FRESH strength or more from a
// base within RANGE m is there; another one is sent after WAIT s
#define AIC_RELIEF_AFTER 240
#define AIC_RELIEF_STRENGTH 0.6
#define AIC_RELIEF_ENOUGH 0.7
#define AIC_RELIEF_FRESH 0.9
#define AIC_RELIEF_RANGE 8000
#define AIC_RELIEF_WAIT 1200
// waves (AIC_fnc_waitForRide): with more than DISTANCE m to go, a squad without
// a ride waits up to WAIT_PER_KM s per km for a vehicle that is out, asking
// again every RETRY s. An assault with less than half its power in place and
// more on the way waits STAGE_WAIT s for them instead of AIC_ASSAULT_MAX_WAIT
#define AIC_WAVE_DISTANCE 3000
#define AIC_WAVE_WAIT_PER_KM 100
#define AIC_WAVE_RETRY 20
#define AIC_WAVE_STAGE_WAIT 1200
// the trucks are for the attack (setting "ridesForAttack"): no errands for this
// long (s) per operation at most (AIC_fnc_spareTruck) but for a wounded man with
// less than DYING s left; one with LONGER times the way of another squad rides
// before it, and that one sets out later, LATER s at most, so that both are there at
// about the same time (AIC_fnc_travelTime)
#define AIC_RIDES_HOLD 600
#define AIC_RIDES_DYING 600
#define AIC_RIDES_LONGER 2
#define AIC_RIDES_LATER 240
// all who attack a place arrive together (setting "arriveTogether",
// AIC_fnc_setOutLater): a group that would be there early sets out so that it
// has SPARE s in hand, SLIP s after the time reckoned first and MAX s after it was
// asked at the latest. Vehicles wait up to BACK m behind their place at the
// assembly area where the ground hides them from the place they attack
#define AIC_TOGETHER_SPARE 60
#define AIC_TOGETHER_SLIP 300
#define AIC_TOGETHER_MAX 900
#define AIC_TOGETHER_BACK 300
// a squad sets off on foot and the truck comes after it (setting "walkFirst",
// AIC_fnc_sendAfter, AIC_fnc_meetCycle): the squad halts when the truck is HALT m away; the
// truck is where they meet within REACH m, is sent on after STEER s at the earliest when it
// is OFF m wrong, stops for enemies when the squad is within NEAR m, HOLD s at most;
// two squads SHARE m apart may share one
#define AIC_MEET_HALT 300
#define AIC_MEET_REACH 150
#define AIC_MEET_STEER 45
#define AIC_MEET_OFF 400
#define AIC_MEET_NEAR 1000
#define AIC_MEET_HOLD 180
#define AIC_MEET_SHARE 200
// how long it takes to get somewhere (AIC_fnc_travelTime), counted in a test battle
// of 45 minutes: m/s on foot as the crow flies, m/s on the road and how many times
// longer than the straight line that is, s for a squad to get aboard
#define AIC_TRAVEL_WALK 3
#define AIC_TRAVEL_DRIVE 10
#define AIC_TRAVEL_ROAD 1.3
#define AIC_TRAVEL_BOARD 60
// trucks think ahead (AIC_fnc_ridesAhead): m a squad must have left to be picked up on the march or to
// get a truck beforehand; a truck this near (m) to a squad is there for it already; one from
// farther than FAR m, or with fewer SEATS, is not sent; it stops within REACH m and waits WAIT s
#define AIC_AHEAD_LEFT 2000
#define AIC_AHEAD_NEAR 400
#define AIC_AHEAD_FAR 6000
#define AIC_AHEAD_SEATS 4
#define AIC_AHEAD_REACH 120
#define AIC_AHEAD_WAIT 300
// a place of ours is attacked: so many trucks come forward to the squads next to it, no farther than
// HELP m from it, the same truck again after AGAIN s
#define AIC_AHEAD_TRUCKS 2
#define AIC_AHEAD_HELP 5000
#define AIC_AHEAD_AGAIN 900
// trucks that stand near the front in calm times, with four or more (AIC_fnc_frontTrucks); for an
// errand one of them counts as FAR m farther away
#define AIC_FRONT_TRUCKS 2
#define AIC_FRONT_FAR 3000

// ---------------------------------------------------------------- crowds
// this many infantry groups with their leaders this close (m) are a crowd:
// they spread out this far (m), at most once per cooldown (s)
#define AIC_CROWD_GROUPS 3
#define AIC_CROWD_RADIUS 70
#define AIC_CROWD_SPREAD 150
#define AIC_CROWD_COOLDOWN 120

// ---------------------------------------------------------------- marches
// a move longer than this (m) is a march (no automatic combat mode, vehicles
// on roads in column); it ends this close to the target (m)
#define AIC_MARCH_RANGE 600
#define AIC_MARCH_END 400
// a squad on foot ends it for an enemy this near (m; an armed vehicle), or for a man lost in the last
// LOSS s, not for fire from further away; HALT s without such contact and it marches on (AIC_fnc_marchContact)
#define AIC_MARCH_CONTACT 250
#define AIC_MARCH_CONTACT_VEH 500
#define AIC_MARCH_LOSS 30
#define AIC_MARCH_HALT 40
// column spacing (m) and the lead vehicle's speed limit (km/h) of a convoy
#define AIC_CONVOY_SEPARATION 35
#define AIC_CONVOY_SPEED 70
// order of march (AIC_fnc_joinColumn, AIC_fnc_columnWatch): up to MAX vehicles with more
// than LEAST m to go that start within AREA m of each other; it leaves JOIN s after the last
// one joined, WAIT s after the first squad was aboard, WAIT_MAX s after it began
#define AIC_COLUMN_MAX 8
#define AIC_COLUMN_LEAST 1000
#define AIC_COLUMN_AREA 700
#define AIC_COLUMN_JOIN 20
#define AIC_COLUMN_WAIT 120
#define AIC_COLUMN_WAIT_MAX 240
// home: started within that many m and s of each other
#define AIC_COLUMN_AREA_HOME 500
#define AIC_COLUMN_HOME_TIME 90
// looked at every PERIOD s: GAP m between two, stop when NEARer to a standing one, stretched
// from FAR m on, out of touch beyond LOST m; SPEED km/h, SLOW for SLOW_TIME s at most to let
// the others catch up; TURN s at most until the next one sets out, left behind after STAND s
// of standing, on their own END m before the goal
#define AIC_COLUMN_PERIOD 2
#define AIC_COLUMN_GAP 60
#define AIC_COLUMN_NEAR 20
#define AIC_COLUMN_FAR 150
#define AIC_COLUMN_LOST 400
#define AIC_COLUMN_SPEED 50
#define AIC_COLUMN_SLOW 20
#define AIC_COLUMN_SLOW_TIME 60
#define AIC_COLUMN_TURN 25
#define AIC_COLUMN_STAND 45
#define AIC_COLUMN_END 400
// loading place (AIC_fnc_loadingPlace): spots GAP m apart beside the roads within SEARCH m,
// for LEAST vehicles or more; WALK m at most for a squad, no enemy within DANGER m
#define AIC_LOAD_GAP 20
#define AIC_LOAD_SEARCH 250
#define AIC_LOAD_LEAST 3
#define AIC_LOAD_WALK 350
#define AIC_LOAD_DANGER 800

// ---------------------------------------------------------------- patrols
// armed cars also patrol to an owned objective this close (m)
#define AIC_PATROL_LINK_RANGE 2500

// ---------------------------------------------------------------- dynamic squads
// the smallest team a squad is split into, and the most teams per squad
#define AIC_TEAM_MIN_SIZE 3
#define AIC_TEAM_MAX 3
// no splitting past this many groups on a side (the engine limit is 288)
#define AIC_MAX_SIDE_GROUPS 240
// a squad this big splits this far from its attack target, at most once in
// the cooldown (s)
#define AIC_ATTACK_SPLIT_SIZE 8
#define AIC_ATTACK_SPLIT_RANGE 600
#define AIC_ATTACK_SPLIT_COOLDOWN 900
// s teams stay apart before they may merge, so a flank can develop
#define AIC_TEAM_MIN_APART 240
// setting "wholeSquads": s after the capture of a place until the teams in it may merge; a squad
// of this many men or fewer, once bigger, is a weak one for a new attack and costs this much more; m between
// teams that count as one squad
#define AIC_TEAM_TAKEN_APART 30
#define AIC_HALF_SQUAD 5
#define AIC_HALF_SQUAD_COST 2
#define AIC_TEAM_TOGETHER 500
// s a team waits at the drop for the teams still riding
#define AIC_TEAM_RALLY_WAIT 120
// teams merge when their leaders are this close; after this many seconds
// without meeting they go on as ordinary groups
#define AIC_TEAM_MERGE_RADIUS 150
#define AIC_TEAM_LIFETIME 900
// a group shot down to this size joins a group with room within the radius
#define AIC_REMNANT_SIZE 2
#define AIC_REMNANT_JOIN_RADIUS 250
#define AIC_SQUAD_MAX_SIZE 12

// ---------------------------------------------------------------- supply trucks
// reach (m) and work time (s) of a truck at a vehicle, search radius (m), give
// up after (s), jobs started per cycle; no job with an enemy this close (m)
#define AIC_SUPPLY_REACH 30
#define AIC_SUPPLY_WORK_TIME 20
#define AIC_SUPPLY_RADIUS 3000
// transportRepair, transportFuel or transportAmmo of a supply truck, at least (AIC_fnc_supplyRoles;
// the least a truck of the game, RHS, CUP or 3CB has is 3000, left-overs in other vehicles are 100)
#define AIC_SUPPLY_LEAST 1000
#define AIC_SUPPLY_TIMEOUT 600
#define AIC_SUPPLY_JOBS_PER_CYCLE 4
// trucks at an aircraft (AIC_fnc_apronStop, AIC_fnc_apronWatch): FAR km/h at most from COME m before
// their place, KMH from SLOW m on, and as slow until they are OUT m from the aircraft again (END s at
// most after the job); they come and go along it from LANE m ahead or behind, wait their turn WAIT m
// away, have LEAVE s to drive clear, and a new place when it has moved MOVED m; RUNWAY m from the
// middle of a runway or taxiway they stand in nobody's way
#define AIC_APRON_COME 150
#define AIC_APRON_FAR 30
#define AIC_APRON_SLOW 75
#define AIC_APRON_KMH 15
#define AIC_APRON_OUT 26
#define AIC_APRON_END 90
#define AIC_APRON_LANE 28
#define AIC_APRON_WAIT 60
#define AIC_APRON_LEAVE 45
#define AIC_APRON_MOVED 8
#define AIC_APRON_RUNWAY 12
// vehicles that drive to a supply point (AIC_fnc_resupplyCycle): points within
// RADIUS m, served within REACH m of the stop, QUEUE groups per point, a group
// asks again after PAUSE s; a vehicle is not topped up again for TOPUP_PAUSE s
#define AIC_RESUPPLY_RADIUS 4000
#define AIC_RESUPPLY_REACH 45
#define AIC_RESUPPLY_TIMEOUT 900
#define AIC_RESUPPLY_QUEUE 2
#define AIC_RESUPPLY_PER_CYCLE 3
#define AIC_RESUPPLY_PAUSE 300
#define AIC_TOPUP_PAUSE 900
// damage above which a vehicle needs a repair (AIC_fnc_vehicleNeeds); with setting "repairBeforeAttack"
// it is kept out of new attacks for HOLD s when it can have one, and not again before AGAIN s are over;
// asked anew after LOOK s (AIC_fnc_repairFirst)
#define AIC_REPAIR_NEED 0.3
#define AIC_REPAIR_HOLD 600
#define AIC_REPAIR_AGAIN 1800
#define AIC_REPAIR_LOOK 5
// disabled vehicles towed home (AIC_fnc_towCycle): towers within RADIUS m, JOBS
// at once, TIMEOUT s plus a second per metre; above HEAVY kg only a tower above
// TRACTOR kg (measured: a truck pulls a 30 t APC, no truck moves a tank); none
// within FIGHT m of a place we are assaulting
#define AIC_TOW_RADIUS 4000
#define AIC_TOW_JOBS 3
#define AIC_TOW_NEAR 35
#define AIC_TOW_CALM 120
#define AIC_TOW_HITCH_TIME 20
// s its crew has to get aboard (measured once: 35 m in 17 to 19 s)
#define AIC_TOW_BOARD 60
#define AIC_TOW_SPEED 25
#define AIC_TOW_LOAD 0.5
#define AIC_TOW_HEAVY 35000
#define AIC_TOW_TRACTOR 40000
#define AIC_TOW_TIMEOUT 1200
#define AIC_TOW_WORKSHOP 120
#define AIC_TOW_RETRY 900
#define AIC_TOW_FIGHT 1200
#define AIC_TOW_SQUAD_KEEP 5
// s a repaired vehicle waits for a crew without one that is on its way to the base (towCycle)
#define AIC_TOW_CREW_WAIT 600
#define AIC_SUPPLY_DANGER_RADIUS 400

// ---------------------------------------------------------------- close air support
// initial point / standoff battle position short of the target (m), per aircraft type
#define AIC_CAS_IP_PLANE 2500
#define AIC_CAS_IP_HELI 850
// (AIC_fnc_gunshipPosition) m gunships keep from vehicles and static weapons seen in the last so many
// s; m past the target a pilot comes who does not stop; m he turns away outwards; what the side of
// the last attack costs (1 = two degrees of a way round); degrees it goes round at most; m behind
// the target and m to either side of the line (a fifth of the way more) nobody of ours is to stand
#define AIC_CAS_KEEP_OFF 900
#define AIC_CAS_KEEP_AGE 300
#define AIC_CAS_PAST 600
#define AIC_CAS_AWAY 900
#define AIC_CAS_SAME_SIDE 40
#define AIC_CAS_ROUND 120
#define AIC_CAS_BEHIND 600
#define AIC_CAS_BEHIND_WIDE 100
// (AIC_fnc_assaultsToSupport) s after it went in an assault is supported from the air first; s after
// that helicopters are kept for it; m beyond the place that belong to it; m round the enemy
// picked there that the crew is shown; m from those a helicopter's strike is broken off when our own
// men come near them meanwhile, the same once it has fired unguided rockets; s without a shot after
// which the next one is a new burst in the log (AIC_fnc_airReveal)
#define AIC_CAS_ASSAULT_TIME 900
#define AIC_CAS_ASSAULT_WAIT 180
#define AIC_CAS_ASSAULT_AREA 500
#define AIC_CAS_ASSAULT_SHOW 150
#define AIC_CAS_BREAK_OFF 160
#define AIC_CAS_BREAK_OFF_ROCKETS 200
#define AIC_CAS_BURST 3
// a plane this near (m) to its target gets the object view distance raised on a
// dedicated server, until s after the last such plane (AIC_fnc_airReveal)
#define AIC_CAS_VIEW_RANGE 4000
#define AIC_CAS_VIEW_KEEP 15
// no strike with own troops this close to the target (m)
#define AIC_CAS_DANGER_CLOSE 200
// an armed enemy aircraft this close (m) to our troops, a base or our own aircraft is
// intercepted before any ground target is struck (AIC_fnc_supportCycle)
#define AIC_CAP_FIRST_RANGE 3000
// planes: an airfield counts as held within an owned objective's radius plus
// this (m); a free plane below this fuel goes to rearm; seconds on the ground
// for a turnaround; seconds before a plane that never lands is given up on
#define AIC_AIRFIELD_HOLD_RANGE 500
#define AIC_PLANE_RTB_FUEL 0.3
#define AIC_TURNAROUND_TIME 120
#define AIC_TURNAROUND_TRUCK 600
// m round an airfield without a known enemy for a plane to land there (AIC_fnc_quietAirfields)
#define AIC_AIRFIELD_QUIET 1000
#define AIC_REARM_TIMEOUT 900
// a plane on the ground without a job is held there when it rolls no faster (km/h)
#define AIC_PLANE_TAXI_SPEED 30

// ---------------------------------------------------------------- transport
// s a transport-only crew stays put before leaving for its base, so squads
// next to it can ask for a ride first
#define AIC_DEPOT_DELAY 180
// transport-only vehicles answer from this many times "transportSearchRadius"
#define AIC_TRANSPORT_RANGE_MULT 2
// no ride with an enemy known this close to the waiting squad (m)
#define AIC_PICKUP_DANGER_RADIUS 400
// (setting "hiddenPickup") m from the edge of a place the enemy holds within which nobody is picked
// up in its view: nine of ten vehicles shot in the test battles were hit from less than 576 m,
// all from less than 820; m a meeting place is moved on along the squad's way at most
#define AIC_PICKUP_SEEN 700
#define AIC_PICKUP_ON 1000
// a vehicle needs this much fuel for a ride
#define AIC_RIDE_MIN_FUEL 0.2
// least fuel of a helicopter or plane given a ride (the trip and the way home)
#define AIC_RIDE_MIN_FUEL_AIR 0.35
// a ride is aborted after at least this many seconds
#define AIC_RIDE_TIMEOUT 900
// no new ride for a group within this many seconds of an aborted one
#define AIC_RIDE_ABORT_COOLDOWN 600
// drop point stand-offs short of the destination
#define AIC_LZ_THREAT_RADIUS 800
#define AIC_LZ_OFFSET_HELI 450
// a helicopter still on its way moves an LZ with a threat this close to it
#define AIC_HOT_LZ_RADIUS 300
// transport helicopters keep this far from known hostile spots on the way
#define AIC_AIR_AVOID_RADIUS 700
// with "safeFlights" this far from the edge of a place the enemy holds, the one under attack too;
// places this near the way are looked round as well; a way that is not clear must gain this much
#define AIC_AIR_PLACE_KEEP 300
#define AIC_AIR_PLACE_NEAR 2500
#define AIC_AIR_PLACE_GAIN 100
// no helicopter to a squad with a known enemy this near (m), nor into a place of ours he stands this near to
#define AIC_AIR_PICKUP_KEEP 700
// a helicopter still on its pad after this long (s) is started again; after as long as the second
// number more the ride is called off if the squad is farther away than the third (m)
#define AIC_HELI_START 90
#define AIC_HELI_NO_START 90
#define AIC_HELI_WALK 400
#define AIC_DROP_OFFSET_GROUND 250
#define AIC_DROP_OFFSET_GROUND_THREAT 400
// degrees off straight behind an assembly area at which a vehicle still sets a squad down (setting "dropBehind")
#define AIC_DROP_SIDE 60
// setting "dropsApart": m between two drops of ground vehicles, m round the usual one in which another is looked
// for, s for which a drop counts after it was ordered; m from a place where shells killed men of ours, s it counts
#define AIC_DROP_APART 60
#define AIC_DROP_SEARCH 300
#define AIC_DROP_MEMORY 300
#define AIC_SHELL_OFF 150
#define AIC_SHELLED_TIME 180
// squads are set down and assemble this far (m) from the edge of any other place the enemy holds, if they can
#define AIC_PLACE_KEEP_OFF 500
// setting "safeAssembly" (AIC_fnc_assaultFor): m of a way round the enemy's places that count one point against a side
#define AIC_STAGE_DETOUR 20

// ---------------------------------------------------------------- helicopter insertions
// fast landing under fire (AIC_fnc_heliInsert): a known threat this close to
// the LZ makes it hot; m out it goes low, at this height; m out it is told to
// land; s after touchdown the last men are moved out; m it flies off after
#define AIC_HOT_INSERT_RADIUS 900
#define AIC_HOT_LOW_DIST 3000
#define AIC_HOT_LOW_HEIGHT 40
#define AIC_HOT_LAND_DIST 900
#define AIC_HOT_UNLOAD_MAX 8
#define AIC_EGRESS_DIST 1500
// fast rope (AIC_fnc_fastRope, AIC_fnc_ropePoint, AIC_fnc_heliInsert):
// longest rope (m); highest door for ACE3's 34.5 m rope; lower than this they
// just get out; forced hover height on the way in; m/s down the rope; s
// between two men on one rope; m from the rope point the hover is held; s
// near it before the rope is given up; s one rope run may take; m around a
// rope point the rotor turns, nothing there higher than AIC_ROPE_CLEAR m; no
// known threat this close to a rope point; an LZ farther than this from
// where the squad should be put down makes it a rope insertion
#define AIC_ROPE_MAX 40
#define AIC_ROPE_ACE_MAX 32
#define AIC_ROPE_MIN 4
#define AIC_ROPE_ALT 18
#define AIC_ROPE_SPEED 6
#define AIC_ROPE_GAP 1.2
// the last stretch is flown by the watcher (an AI helicopter takes a
// waypoint as reached far from it): from this far out, at most this fast
// (m/s), down to this height (m above the ground) over the spot, there
// within this many m
#define AIC_ROPE_GUIDE_RANGE 200
#define AIC_ROPE_GUIDE_SPEED 8
#define AIC_ROPE_HOVER 20
#define AIC_ROPE_HOLD_RANGE 3
#define AIC_ROPE_TIMEOUT 240
#define AIC_ROPE_RUN_MAX 120
#define AIC_ROPE_ROTOR 8
#define AIC_ROPE_CLEAR 14
#define AIC_ROPE_SAFE_RADIUS 350
#define AIC_ROPE_LZ_FAR 200

// ---------------------------------------------------------------- event handlers / ui
// min seconds between two groupEngaged calls of an awake group from unit / vehicle EHs
#define AIC_EH_THROTTLE 10

// ---------------------------------------------------------------- replan on contact
// a contact is fresh (and asks for an early cycle) when the group had not met
// the enemy for this many seconds before it
#define AIC_REPLAN_FRESH_CONTACT 60
// s a commander waits at most while another one's cycle runs (commanderLoop: they take turns)
#define AIC_TURN_WAIT 3
// setting "cycleSlice": s a frame at most, whatever is set, and after so many s without a call of the
// handler for each frame the rest of the cycle runs without it (AIC_fnc_runSteps)
#define AIC_CYCLE_SLICE_MAX 0.05
#define AIC_STEPS_LOST 5
// s of real time at most for the layouts of the places before the first cycle
#define AIC_OPENING_GROUND 1.5
// what a mission maker is told (AIC_fnc_checkMission): the troops are looked at this long (s) after the
// start, a headquarters with no group within AIC_CHECK_HQ m stands in nowhere, fewer ground groups than
// AIC_CHECK_FEW are too few for garrisons and attacks
#define AIC_CHECK_GROUPS 60
#define AIC_CHECK_HQ 300
#define AIC_CHECK_FEW 5
// s between two checks of the commander loop while it waits for the next cycle
#define AIC_REPLAN_POLL 0.5
// min seconds between two side-chat reports of one commander
#define AIC_REPORT_THROTTLE 20

// ---------------------------------------------------------------- jev decision model
// name of the native extension (aic_jev_x64.dll / .so next to mod.cpp)
#define AIC_JEV_EXT "aic_jev"
// s between presence re-probes while the extension is unavailable, between
// two failure log lines, and before an unanswered request counts as failed
#define AIC_JEV_REPROBE 60
// longest pause (s) between two tries while every request fails (jevFailed), and
// while there is no extension (jevInit)
#define AIC_JEV_RETRY_MAX 900
#define AIC_JEV_LOG_THROTTLE 60
#define AIC_JEV_PENDING_TIMEOUT 60
// default age (s) past which stored answers are stale for AIC_fnc_jevAnswers
#define AIC_JEV_ANSWER_MAX_AGE 120

// ---------------------------------------------------------------- Jev advice (AIC_fnc_jevAdvisor and its hooks)
// a noul answer counts as "yes" above / "no" below these probabilities
// (allocateForces, assaultCycle, supportCycle)
#define AIC_ADVICE_YES 0.6
#define AIC_ADVICE_NO 0.4
// confidence needed before advice stops or aborts an attack (allocateForces, assaultCycle)
#define AIC_ADVICE_SURE 0.4
// risk score (0 safe .. 3 reckless) from which no new attack starts
#define AIC_ADVICE_RISKY 2.5
// s after an assault was called off on advice before advice may abort again,
// and before the planner may attack that objective again (assaultCycle, allocateForces)
#define AIC_ADVICE_ABORT_COOLDOWN 300
// share of an assault's power that must be at the assembly area before "attack
// now" lets it go without the rest (assaultCycle)
#define AIC_ADVICE_READY 0.5
// s the planner decides without the staff after a hold of "jevHoldMax" s (allocateForces)
#define AIC_ADVICE_HOLD_FREE 600
// share of its force an assault must have lost (or be AIC_ASSAULT_STALL s in its
// stage) before the staff is asked whether to call it off (jevAdvisor)
#define AIC_ADVICE_BREAK_LOSS 0.15
// casualty log kept for the Jev state: window (s) reported, and the most
// entries the handlers keep (attachGroupEHs, jevState)
#define AIC_LOSS_WINDOW 600
#define AIC_LOSS_LOG_MAX 400

// ---------------------------------------------------------------- enemy estimate per objective
// objective keys "estPower" / "estTime" (updateObjectives): the estimate of
// enemy power at an objective halves every AIC_EST_HALF_LIFE s without a
// sighting; a contact seen within AIC_EST_FRESH s is a current observation.
// Contacts and threat clusters within the objective radius plus
// AIC_OBJ_THREAT_RANGE m belong to the objective (updateObjectives,
// scoreObjectives, allocateForces)
#define AIC_EST_HALF_LIFE 900
#define AIC_EST_FRESH 120
// stores of the bases (AIC_fnc_baseStock): truck fillings of fuel, ammunition and
// spare parts and men a base can hold, what it starts with, how many times as
// much the main base has, what arrives there from outside per hour (share)
#define AIC_STOCK_LOADS 10
#define AIC_STOCK_MEN 24
#define AIC_STOCK_START 0.7
#define AIC_STOCK_MAIN 4
#define AIC_STOCK_ARRIVE 0.5
// what is in store can be seen (AIC_fnc_depotCycle): stacks of each thing at a base, changes a
// cycle, m behind a parked vehicle that stay free (AIC_fnc_depotSpots); two bases within SAME m, or
// one inside the other, are one place (AIC_fnc_depotAt); a change waits WAIT s for nobody to see it, then only for players
// within SIGHT m; one that is whole and within AWAY m of its place was only pushed: it counts,
// and is put back when no vehicle is within CLEAR m of it;
// what the stacks are made of (first one nearest to the truck)
#define AIC_DEPOT_STACKS 5
#define AIC_DEPOT_PER_CYCLE 6
#define AIC_DEPOT_BEHIND 7
#define AIC_DEPOT_SAME 150
#define AIC_DEPOT_AWAY 10
#define AIC_DEPOT_CLEAR 8
#define AIC_DEPOT_WAIT 300
#define AIC_DEPOT_SIGHT 40
#define AIC_DEPOT_AMMO ["Box_NATO_AmmoVeh_F"]
#define AIC_DEPOT_FUEL ["FlexibleTank_01_sand_F"]
#define AIC_DEPOT_REPAIR ["Land_CratesWooden_F"]
// who is short of what (AIC_fnc_needCycle): s between two looks at the vehicles of a group, entries kept of
// what is over ("needLog", "woundedLog"), s without a crew until a vehicle counts as lost
#define AIC_NEED_CHECK 60
#define AIC_NEED_LOG_MAX 300
#define AIC_NEED_LEFT 300
// convoys (AIC_fnc_convoyCycle): sent when a base has less than LOW of something,
// with LOAD of what it can hold; enemies within DANGER m of the way stop them
#define AIC_CONVOY_LOW 0.5
#define AIC_CONVOY_LOAD 0.4
#define AIC_CONVOY_DANGER 500
#define AIC_CONVOY_UNLOAD 45
#define AIC_CONVOY_TIMEOUT 1500
// supply routes round dangers (AIC_fnc_safeRoute): points OUT m beside one, not more than
// LONGER times the direct way, WAIT s for an answer of the engine, KEEP s it holds; no answer to the
// question for the direct way: asked TRIES times, and again after AGAIN s
#define AIC_ROUTE_OUT [1000, 1800, 2800]
#define AIC_ROUTE_LONGER 2.5
#define AIC_ROUTE_WAIT 20
#define AIC_ROUTE_KEEP 900
#define AIC_ROUTE_TRIES 3
#define AIC_ROUTE_AGAIN 60
// roads round the places the enemy holds (AIC_fnc_safeRoads, AIC_fnc_roadDangers), for drives of
// LEAST m or more: OFF m from the edge of a place, places within a way BENT times the straight
// line; drives that start and end within SAME m share an answer, for which WAIT s are given; one
// LATE m on its way asks again; it passes within POINT m of the point; a squad that gets off
// before the place has WALK m to go at most and gets no new ride there for FOOT s; armed vehicles
// (setting "shutRoads") assemble there when it is no more than NEAR m farther out than the
// assembly area, else they keep out of that attack for SHUT s (AIC_fnc_roadShut)
#define AIC_ROAD_LEAST 1000
#define AIC_ROAD_OFF 300
#define AIC_ROAD_BENT 1.5
#define AIC_ROAD_SAME 500
#define AIC_ROAD_WAIT 150
#define AIC_ROAD_LATE 1000
#define AIC_ROAD_POINT 80
#define AIC_ROAD_WALK 2000
#define AIC_ROAD_FOOT 1500
#define AIC_ROAD_NEAR 250
#define AIC_ROAD_SHUT 900
// squads on foot round the places the enemy holds (AIC_fnc_footWay): OFF m from the edge of a place;
// the point beside it is SIDE times that distance from its middle, the first that is clear; the way
// is LONGER times and MORE m longer than the straight one at most
#define AIC_FOOT_OFF 300
#define AIC_FOOT_SIDE [1.15, 1.4, 1.7, 2.1, 2.6]
#define AIC_FOOT_LONGER 2
#define AIC_FOOT_MORE 1500
// (setting "safeWaiting") m within which a place of the enemy may see a vehicle that waits; m
// farther than AIC_ROAD_OFF from the edge of his main bases; m from the edge within which he hits
// a truck he sees, and m back on the road where a squad may get off before that (AIC_fnc_getOffSpot);
// from there it is AFOOT m to the edge of its town at most, or MORE m more than from the last safe point;
// the way on foot is asked for every ASK m
#define AIC_ROAD_SEEN 2000
#define AIC_ROAD_BASE 300
#define AIC_ROAD_SHOT 700
#define AIC_ROAD_BACK 1200
#define AIC_ROAD_AFOOT 1400
#define AIC_ROAD_MORE 600
#define AIC_ROAD_ASK 150
// the armed vehicle that goes with it (AIC_fnc_escortFor, AIC_fnc_escortWatch): a group of
// STRENGTH or more; speeds set every PERIOD s, GAP m ahead of the truck at SPEED km/h; in a
// fight it stays until QUIET s after the last shot, FIGHT s at most
#define AIC_ESCORT_STRENGTH 0.7
#define AIC_ESCORT_PERIOD 4
#define AIC_ESCORT_GAP 50
#define AIC_ESCORT_SPEED 50
#define AIC_ESCORT_QUIET 45
#define AIC_ESCORT_PASS 90
#define AIC_ESCORT_FIGHT 240
// a place where a convoy was attacked is remembered for TIME s, NEAR m around count as the same
#define AIC_DANGER_TIME 2700
#define AIC_DANGER_NEAR 400
// badly wounded men (AIC_fnc_manHit, AIC_fnc_woundedCycle): share of the hits that
// would kill, damage that always kills, s in which the rest of the burst does
// nothing, s until they die (untreated; bandaged), m for a helper, s his squad was
// not hit, m and s they are carried, s after which a helper who is late
// gives up when he has come no nearer and is no such m (step) from where he was
#define AIC_WOUND_SHARE 0.6
#define AIC_WOUND_FATAL 3
#define AIC_WOUND_GRACE 3
#define AIC_WOUND_BLEED 600
#define AIC_WOUND_WAIT 1800
#define AIC_WOUND_HELP 100
#define AIC_WOUND_CALM 20
#define AIC_WOUND_CARRY 60
#define AIC_WOUND_CARRY_TIME 40
#define AIC_WOUND_STALL 20
#define AIC_WOUND_STEP 15
// a helper from farther away (AIC_fnc_woundedSearch): m from another squad, m from his own whatever it does, s he has lain
// there, s that squad was not hit, m round him and round the middle of the way without a known enemy, men it needs, m a medic
// is worth, tries for one man
#define AIC_WOUND_FAR 400
#define AIC_WOUND_FAR_OWN 250
#define AIC_WOUND_FAR_AFTER 45
#define AIC_WOUND_FAR_CALM 45
#define AIC_WOUND_FAR_DANGER 150
#define AIC_WOUND_FAR_MEN 4
#define AIC_WOUND_FAR_MEDIC 200
#define AIC_WOUND_FAR_TRIES 3
// trucks for them: m away, m round the truck, s to load
#define AIC_EVAC_RANGE 5000
#define AIC_EVAC_REACH 100
#define AIC_EVAC_LOAD 20
// the collecting point for them (AIC_fnc_woundedPoint): m a man is carried there at most and s
// that may take, m behind the assembly area, men a squad needs to spare a bearer; a truck comes
// for MEN men there, or WAIT s after the first one; it waits LOAD s for a man still being
// carried, goes on to one NEXT m away at most; s without anybody until it is given up
#define AIC_POINT_RANGE 600
#define AIC_POINT_TIME 420
#define AIC_POINT_BACK 120
#define AIC_POINT_SQUAD 4
#define AIC_POINT_MEN 3
#define AIC_POINT_WAIT 180
#define AIC_POINT_LOAD 120
#define AIC_POINT_NEXT 800
#define AIC_POINT_KEEP 900
// ammunition of squads (AIC_fnc_squadAmmoCycle): shares below which one is filled up,
// gets a truck and counts for less, is sent into no attack; m round a supply point;
// truck filling a whole squad takes
#define AIC_AMMO_TOPUP 0.7
#define AIC_AMMO_LOW 0.4
#define AIC_AMMO_OUT 0.15
#define AIC_AMMO_REACH 250
#define AIC_AMMO_SQUAD 0.25
// s between two counts while a squad is in contact
#define AIC_AMMO_CHECK 45
// m/s as the crow flies: when a truck will be with squads that go on or attack soon
#define AIC_AMMO_DRIVE 8
// a truck on an errand was lost or turned back (AIC_fnc_errandPause): for so long (s) no other of that kind goes to
// a place within so many m of where it was going
#define AIC_ERRAND_PAUSE 600
#define AIC_ERRAND_PAUSE_NEAR 250
// surrender (AIC_fnc_surrenderCycle): share of its men left that counts as broken, m
// and s for the enemies round it, how many times as strong, widest way out (degrees),
// s it lasts; prisoners: s until they are led away, m for their own side to free them
#define AIC_SURRENDER_LEFT 0.4
#define AIC_SURRENDER_RANGE 300
#define AIC_SURRENDER_FRESH 120
#define AIC_SURRENDER_ODDS 3
#define AIC_SURRENDER_GAP 200
#define AIC_SURRENDER_TIME 45
#define AIC_PRISONER_WAIT 1200
#define AIC_PRISONER_FREE 60

// ---------------------------------------------------------------- air defences first
// (AIC_fnc_airDefenceCycle) s a known anti-air vehicle / shoulder launcher is
// remembered after it was last seen; s a site stays wanted after it kept an
// aircraft away, m from what we attack within which it is wanted anyway;
// position error (m) up to which the guns fire; missions before the ground
// forces take over, s between two; rounds a gun at a vehicle / at men; s after
// the last shell men with launchers keep their heads down; m from the ground
// forces within which they attack a site
#define AIC_AA_MEMORY 900
#define AIC_AA_MEMORY_MEN 300
#define AIC_AA_WANTED 300
#define AIC_AA_FRONT 2500
#define AIC_AA_AIM 75
#define AIC_AA_STRIKES 3
#define AIC_AA_AGAIN 90
#define AIC_AA_ROUNDS 6
#define AIC_AA_ROUNDS_MEN 4
#define AIC_AA_QUIET 120
#define AIC_AA_HUNT 3000

// ---------------------------------------------------------------- moving guns
// (AIC_fnc_moveGuns) m vehicles drive / a crew carries its mortar to the next
// position, m from the first one at most, s they stay to finish a smoke
// screen; (AIC_fnc_counterBattery) s until
// guns that fired are located, m that position is off at most, s between two
// answers, rounds a gun, s after which a report is worth nothing
#define AIC_GUN_DRIVE 400
// a mortar whose crew is dead (AIC_fnc_manMortars): s it stands empty first (its crew was hit where it stands),
// m to the squad that gives another one, m round it in which no enemy is known
#define AIC_MORTAR_EMPTY 180
#define AIC_MORTAR_NEAR 400
#define AIC_MORTAR_CALM 500
#define AIC_GUN_WALK 120
#define AIC_GUN_AREA 300
#define AIC_GUN_STAY 75
// s the battery that fired before an assault stays after its last round has
// landed, for the smoke when the assault goes in (setting "gunsLeaveAtOnce" off)
#define AIC_GUN_SMOKE_WAIT 40
#define AIC_GUN_SILENT 12
#define AIC_GUN_LOCATE 60
#define AIC_GUN_LOCATE_OFF 50
#define AIC_GUN_ANSWER 300
#define AIC_GUN_ANSWER_ROUNDS 4
#define AIC_GUN_REPORT_MAX 120

// ---------------------------------------------------------------- ambushes and mines
// (AIC_fnc_ambushCycle) an enemy place within that many m; squads at home so
// that one can send a team, men in a team at least; teams at a time; s a place
// rests after one. (AIC_fnc_wayIn) m outside the place where the road is
// looked at. (AIC_fnc_orderAmbush, AIC_fnc_ambushWatch) m from the road,
// m between the men, s for the way, s they wait, m round the point on the road
// (FOOT: m from the leader, men on foot),
// s they fight, times their number they let through. (AIC_fnc_layMines,
// AIC_fnc_mineWatch) mines a road, m from which our vehicles are let
// through, fields at a time
// (SEEN: s, a sighting counts like an enemy place)
#define AIC_AMBUSH_RANGE 6000
#define AIC_AMBUSH_SEEN 600
#define AIC_AMBUSH_SQUADS 3
#define AIC_AMBUSH_MIN 4
#define AIC_AMBUSH_MAX 4
#define AIC_AMBUSH_AGAIN 900
#define AIC_AMBUSH_OUT [300, 450, 600]
#define AIC_AMBUSH_NEAR 35
#define AIC_AMBUSH_FAR 75
#define AIC_AMBUSH_GAP 6
#define AIC_AMBUSH_WALK 900
#define AIC_AMBUSH_TIME 1800
#define AIC_AMBUSH_ZONE 60
#define AIC_AMBUSH_FOOT 90
#define AIC_AMBUSH_FIGHT 90
#define AIC_AMBUSH_ODDS 3
#define AIC_MINES 4
#define AIC_MINE_OPEN 100
#define AIC_MINE_FIELDS 8
// late and rough reports (AIC_fnc_gatherIntel): s until a sighting reaches the
// commander (at once within HQ m of him), how far off its position is at most,
// how rough the first estimate of its strength, what an old report still weighs
#define AIC_REPORT_MIN 15
#define AIC_REPORT_MAX 75
#define AIC_REPORT_HQ 300
#define AIC_REPORT_OFF 120
#define AIC_REPORT_ROUGH 0.35
#define AIC_REPORT_FADE 0.4
#define AIC_OBJ_THREAT_RANGE 700
// ownership of an objective is only observed with an own group leader within
// its radius plus this (m) (updateObjectives)
#define AIC_OBSERVE_RANGE 500
// score bonus of an own base the enemy has taken (scoreObjectives)
#define AIC_LOST_BASE_BONUS 25

// ---------------------------------------------------------------- assault outcome
// an assault never waits longer than this (s) from its creation, whatever the
// rides still under way
#define AIC_ASSAULT_MAX_TOTAL 1800
// GO for this long without a capture: the attack is escalated (more force
// asked for, preparatory fire again); for this long: called off, and the
// objective is left alone for the cooldown (objective key "failedUntil")
#define AIC_ASSAULT_STALL 900
#define AIC_ASSAULT_ABORT 1800
// (not while it is getting somewhere: a block more clear than before in the last
// AIC_ASSAULT_STALL s, or at most this share of the enemy seen there as in the
// stretch before. At the latest after this long, and so much longer for each
// block of a town)
#define AIC_ASSAULT_FEWER 0.7
#define AIC_ASSAULT_LAST 2700
#define AIC_ASSAULT_BLOCK 40
#define AIC_ASSAULT_FAIL_COOLDOWN 900
// the attackers of an assault that was called off regroup at the nearest place
// their side holds if their home is farther away than this (m) and that place
// less than half as far
#define AIC_REGROUP_FAR 1500

// ---------------------------------------------------------------- garrisons / dynamic simulation
// a garrison stays stood to this long (s) after the last alert (objective key "alertTime")
#define AIC_STANDTO_HOLD 300
// guns of a place under attack get a new man (AIC_fnc_manGuns): so many a cycle, empty for WAIT s, he comes
// from at most NEAR m away
#define AIC_GUNS_AT_ONCE 2
#define AIC_GUN_WAIT 20
#define AIC_GUN_NEAR 100
// (setting "keepPosts": also where it is quiet, one a cycle, empty for QUIET s, by whoever is there)
#define AIC_GUN_QUIET 30
// (after so many men who did not get there nobody is sent for REST s: it cannot be reached)
#define AIC_GUN_TRIES 2
#define AIC_GUN_REST 600
// (setting "gunLossPause", AIC_fnc_deadlyGun: two men hit within LOSS_TIME s, not farther than AT m from the
// gun; whoever shot them is gone when he is seen GONE m from it and MOVED m farther than he shot from; a squad
// within FIGHT m under fire: not over)
#define AIC_GUN_LOSS_TIME 300
#define AIC_GUN_AT 25
#define AIC_GUN_GONE 1000
#define AIC_GUN_MOVED 250
#define AIC_GUN_FIGHT 250
// (a squad with "AIC_hold" gives only a man who is so near to the gun)
#define AIC_GUN_POST 40
// a rifleman mans a gun when he is not this much farther (m) from it than a man with a launcher, a machine
// gun or the medic's bag (AIC_fnc_manGun, setting "rolePosts")
#define AIC_GUN_ROLE 40
// the wake radius covers an enemy moving this fast (m/s) for one loop interval (dynSimCycle)
#define AIC_WAKE_SPEED 25
// s one look at all units serves the steps of a cycle (AIC_fnc_unitPicture; an enemy drives on meanwhile)
#define AIC_PICTURE_AGE 3
// a group below "retreatThreshold" that has held a base this long (s) without
// contact for AIC_REORG_CALM s is reorganised: its initialSize becomes its size (updateGroups)
#define AIC_REORG_TIME 600
#define AIC_REORG_CALM 300

// ---------------------------------------------------------------- aircraft
// a plane counts as down at its airfield within this (m) of its reference
// point, the "ilsPosition" at one end of the runway: a plane rolls out and
// taxis up to a runway length away (rearmCycle)
#define AIC_AIRFIELD_TURNAROUND_RANGE 3000
// an idle helicopter that failed to land at its pad this often lands where it is (monitorOrders)
#define AIC_HELI_LAND_ATTEMPTS 2

// ---------------------------------------------------------------- jev robustness (review fixes)
// consecutive failed requests (callback errors, unanswered or unsent
// requests) after which Jev is marked unavailable for a while, longer after
// every further one (jevFailed); reset by a success
#define AIC_JEV_FAIL_STREAK 5
// longest answer (characters) that is parsed on the game thread (jevCallback);
// a batch of the advisor's eight questions comes back in about 1500
#define AIC_JEV_DATA_MAX 65536
// s before the same "attack postponed" hold text is announced again (report)
#define AIC_REPORT_HOLD_REPEAT 300

// ---------------------------------------------------------------- gameplay review fixes (planner / garrisons)
// share of priority x "garrisonPerPriority" assumed to hold an enemy objective
// nobody has looked at for AIC_EST_HALF_LIFE s (allocateForces attack sizing)
#define AIC_EST_PRIOR_SHARE 0.5
// a stalled assault (AIC_ASSAULT_STALL) asks for this much more force
// (objective key "attackBoost", assaultCycle -> allocateForces)
#define AIC_ASSAULT_BOOST 1.5
// a crew of unarmed vehicles with at most this many extra men aboard is still
// a transport-only crew (updateGroups)
#define AIC_TRANSPORT_MAX_RIDERS 3
// a crew: a group that came under command as the crew of a vehicle, with no more men
// than this (newGroupRecord). Without a vehicle for AIC_CREW_LOST s it goes home and
// fights no more (updateGroups)
#define AIC_CREW_MEN 4
#define AIC_CREW_LOST 20
// degrees: an infantry defend sector this close to another defender's is
// chosen again (issueOrder)
#define AIC_SECTOR_MIN_GAP 30
// m: a group left where the mission maker placed it (record "outpost") is at
// its post within this distance (garrisonCycle, allocateForces)
#define AIC_OUTPOST_RANGE 150
// a group told to stay ("AIC_hold", holdPost). m: its men take their places this close to
// the post; no enemy known this close before it goes back there; s it waits at a base for new men
#define AIC_HOLD_RADIUS 40
#define AIC_HOLD_CLEAR 500
#define AIC_HOLD_REFIT 600
// cycles a garrison deficit must last before a transfer is ordered
// (objective key "deficitCycles", garrisonCycle)
#define AIC_DEFICIT_CYCLES 2
// the next place after a loss (setting "secondLine", AIC_fnc_garrisonStatus): for LOST_LATELY s it wants what
// the lost garrison had; it is one of those within RANGE m of the lost place, whose own squads stay where they
// are: the nearest, or the nearest where enemies with SEEN of that power are known already. A garrison
// that was in a fight counts with its dead until nobody has been near it for GUARD_REST s
#define AIC_LOST_LATELY 1200
#define AIC_SECOND_LINE_RANGE 5000
#define AIC_SECOND_LINE_SEEN 0.5
#define AIC_GUARD_REST 900
// the reserve behind the front (setting "nearReserve", AIC_fnc_nearReserve): one squad for every GROUPS groups of
// the side, MOST at most, none below LEAST groups; about DIST m behind the place in front, a road within ROAD m;
// taken from places within DRAW m, one every EVERY s and none for AGAIN s after it went in; another place has to
// be in front for FRONT s before it moves; an order to within SAME m of the waiting place is one to wait there
#define AIC_NEAR_GROUPS 10
#define AIC_NEAR_MOST 4
#define AIC_NEAR_LEAST 20
#define AIC_NEAR_DIST 1200
#define AIC_NEAR_ROAD 200
#define AIC_NEAR_DRAW 6000
#define AIC_NEAR_EVERY 60
#define AIC_NEAR_AGAIN 600
#define AIC_NEAR_FRONT 300
#define AIC_NEAR_SAME 100
// s after a loss for which the place is thought to be held by whoever took it (AIC_fnc_lostTo)
#define AIC_LOST_TO_TIME 2700
// share of that which still counts when a scout went back with the first enemies he saw: there are at
// least these, he did not watch the place (objective "reconWatched")
#define AIC_LOST_TO_SEEN 0.5
// a base just lost: its counter-attack needs no scout when an enemy was seen in it within SEEN s, and waits
// for one at most WAIT s from the first time it could have been made (objective "scoutWait")
#define AIC_LOST_BASE_SEEN 300
#define AIC_LOST_BASE_WAIT 240
// below this share of loaded magazines on a real weapon's turret a vehicle
// asks for the ammo truck (supplyCycle)
#define AIC_SUPPLY_AMMO_LOW 0.4

// ---------------------------------------------------------------- realism: morale, rally points, tempo (B, C, D)
// (each guarded: another subsystem may define the same value)
// morale below this: the group is broken - forced RETREAT to its rally point,
// out of every new task until "brokenUntil" (updateGroups, availableGroups,
// canLeaveGarrison)
#ifndef AIC_MORALE_BREAK
#define AIC_MORALE_BREAK 0.35
#endif
// morale below this: shaky - allowFleeing 0.3, no new attack assignments
// (updateGroups, allocateForces, assaultCycle)
#ifndef AIC_MORALE_SHAKY
#define AIC_MORALE_SHAKY 0.6
#endif
// s a broken group stays out of the fight (record "brokenUntil")
#ifndef AIC_MORALE_BROKEN_TIME
#define AIC_MORALE_BROKEN_TIME 600
#endif
// s after which the loss of the leader no longer weighs on morale
#ifndef AIC_MORALE_LEADER_RECOVER
#define AIC_MORALE_LEADER_RECOVER 600
#endif
// order delays (s, times setting "orderDelay"): a move elsewhere (DEFEND /
// REINFORCE / PATROL), an ATTACK or RECON, a SUPPORT, plus s per km from the HQ
// (queueOrder)
#ifndef AIC_DELAY_MOVE
#define AIC_DELAY_MOVE 30
#endif
#ifndef AIC_DELAY_ATTACK
#define AIC_DELAY_ATTACK 90
#endif
#ifndef AIC_DELAY_SUPPORT
#define AIC_DELAY_SUPPORT 20
#endif
#ifndef AIC_DELAY_PER_KM
#define AIC_DELAY_PER_KM 10
#endif
// degrees: a rally point within this of the bearing to the threat is "in
// front", not behind (rallyPoint)
#ifndef AIC_RALLY_THREAT_CONE
#define AIC_RALLY_THREAT_CONE 60
#endif
// m: first leg of a retreat, straight away from the threat (orderRetreat)
#ifndef AIC_RETREAT_FIRST_LEG
#define AIC_RETREAT_FIRST_LEG 300
#endif

// ---------------------------------------------------------------- realism: reconnaissance, weather and night (A, E)
// objectives of at least this priority are scouted before a new attack
// (allocateForces)
#define AIC_RECON_MIN_PRIORITY 2
// s: an objective nobody has looked at ("ownerTime") or scouted ("reconTime")
// for this long is scouted before a new attack (allocateForces)
#define AIC_RECON_MAX_AGE 900
// new RECON jobs handed out per planning cycle (allocateForces)
#define AIC_RECON_MAX_JOBS 2
// m from the objective centre: the overwatch point of a recon (orderRecon;
// at least radius + 250 / radius + 550 for big objectives)
#define AIC_RECON_STANDOFF_MIN 600
#define AIC_RECON_STANDOFF_MAX 900
// s a recon watches from its point before the job is done (monitorOrders)
#define AIC_RECON_DWELL 240
// s after which a recon job ends whatever happened (monitorOrders)
#define AIC_RECON_TIMEOUT 900
// m: a recon group is at its overwatch point within this (monitorOrders)
#define AIC_RECON_ARRIVE 75
// m beyond the objective radius: contacts a RECON group sees this close to
// its objective confirm the estimate (gatherIntel)
#define AIC_RECON_CONFIRM_RANGE 500
// no CAS tasking above this fog / rain (supportCycle)
#define AIC_CAS_MAX_FOG 0.4
#define AIC_CAS_MAX_RAIN 0.6
// m/s: helicopters are not tasked in a wind stronger than this (supportCycle)
#define AIC_HELI_MAX_WIND 12
// sunOrMoon below this counts as night (timeToNight, assaultCycle,
// garrisonBuildings)
#define AIC_NIGHT_SUN 0.5
// s: a staged urban assault waits for the night when it is at most this far
// away (assaultCycle, setting "nightAssaults")
#define AIC_NIGHT_WAIT_MAX 1800
// AIC_fnc_nightCycle: no lights within ENEMY m of a known enemy or PLACE m of a place he
// holds; hand flares, m, s between two of a squad and how many it has for a night
#define AIC_BLACKOUT_ENEMY 1800
#define AIC_BLACKOUT_PLACE 2500
#define AIC_FLARE_RANGE 300
#define AIC_FLARE_PAUSE 45
#define AIC_FLARES 6

// ---------------------------------------------------------------- realism: phased assaults, reserve and QRF (F)
// s an assault may be in GO (counted from its first ASSAULT group near the
// objective, see AIC_ASSAULT_APPROACH) without a capture before its reserve
// is committed (assaultCycle); the reserve also goes in on events (losses,
// the assault at the objective's edge, Jev advice)
#ifndef AIC_RESERVE_COMMIT_TIME
#define AIC_RESERVE_COMMIT_TIME 600
#endif
// the reserve is committed when the ASSAULT groups' power falls below this
// share of their power at GO (assaultCycle, assault "goPower")
#ifndef AIC_RESERVE_POWER_FRACTION
#define AIC_RESERVE_POWER_FRACTION 0.6
#endif
// share of the infantry (after the support-by-fire team) that goes in as
// the ASSAULT element, rounded up; the rest is the RESERVE (assaultCycle)
#ifndef AIC_ASSAULT_SHARE
#define AIC_ASSAULT_SHARE 0.67
#endif
// m: a base's quick-reaction force answers DEFEND targets this close to the
// base (allocateForces)
#ifndef AIC_QRF_RANGE
#define AIC_QRF_RANGE 5000
#endif
// s without a threat cluster near its target after which a deployed QRF
// goes back to its base (monitorOrders, record "qrfThreatTime")
#ifndef AIC_QRF_RELEASE
#define AIC_QRF_RELEASE 300
#endif

// ---------------------------------------------------------------- review fixes: planner, order queue, assaults, recon
// s after GO before the GO clocks (reserve, stall, abort, push) run although
// no ASSAULT group has come within the objective radius + AIC_ASSAULT_CONTACT
// yet (assaultCycle, assault "contactTime")
#ifndef AIC_ASSAULT_APPROACH
#define AIC_ASSAULT_APPROACH 900
#endif
// m beyond the objective radius at which the first ASSAULT group starts the
// GO clocks (assaultCycle, assault "contactTime")
#ifndef AIC_ASSAULT_CONTACT
#define AIC_ASSAULT_CONTACT 300
#endif
// s the preparatory fire gets before a staged assault goes GO, when the
// side has artillery (assaultCycle, assault "prepTime"); the fire is called
// once AIC_PREP_FIRE_READY of the force is at the assembly area
#ifndef AIC_PREP_FIRE_DELAY
#define AIC_PREP_FIRE_DELAY 90
#endif
// rounds of a battery before an assault (AIC_fnc_supportCycle)
#ifndef AIC_PREP_FIRE_ROUNDS
#define AIC_PREP_FIRE_ROUNDS 6
#endif
#ifndef AIC_PREP_FIRE_READY
#define AIC_PREP_FIRE_READY 0.5
#endif
// the attacks of an operation start together (setting "hHour", AIC_fnc_hHour):
// s a ready attack waits for the main attack / for supporting ones, s the
// supporting attacks start before the main one, s after which an attack that
// could go in no longer counts as ready, s for the men of a column that is there
// to get out and to the assembly area
#define AIC_HHOUR_WAIT 480
#define AIC_HHOUR_WAIT_MAIN 240
#define AIC_HHOUR_SUPPORT 45
#define AIC_HHOUR_FRESH 75
#define AIC_HHOUR_DISMOUNT 120
// a helicopter waits at the pickup for that hour (AIC_fnc_airHold): s at most
// without one, s before it the squad is on the ground, m/s on the way, s for
// take-off and landing, s the assault waits for one that is late, m its landing
// zone is from the assembly area at most
#define AIC_AIR_HOLD_MAX 1200
#define AIC_AIR_EARLY 30
#define AIC_AIR_SPEED 50
#define AIC_AIR_LAND 45
#define AIC_AIR_LATE 40
#define AIC_AIR_STAGE 600
// that hour is taken back on the way (AIC_fnc_airBack): it turns round when there has been none for
// so many s, but flies on when it is so many m from its landing zone or less
#define AIC_AIR_BACK_WAIT 3
#define AIC_AIR_BACK 1000
// help comes together (setting "helpTogether", AIC_fnc_helpCycle): share of what an
// assault on the fallen place needs that the help must have to retake it, s
// over which the number of men in a place fought over is compared, s before a
// trend counts; m from its drop a
// vehicle is setting down already
#define AIC_HELP_LEAST 0.5
#define AIC_HELP_TREND 180
#define AIC_HELP_LOOK 45
#define AIC_HELP_LATE 150
// the fire plan (setting "firePlan", AIC_fnc_supportCycle): high-explosive
// rounds a side fires in half an "artyCooldown" (120 s: a minute) at most, all batteries together; power from
// which a target fired at within "artyCooldown" is worth another battery, m
// two targets are the same; m batteries spread over a place where nobody is seen
#define AIC_FIRE_ROUNDS_MIN 40
#define AIC_FIRE_MASS 10
#define AIC_FIRE_SAME 150
#define AIC_FIRE_SPREAD 80
// (AIC_fnc_firePlan) defensive fire: rounds a gun, s an alarm counts, s until
// the same place gets it again, m outside a place without a road the planned
// target lies, m from a report within which a known enemy is the one reported,
// power it counts for when targets are ranked; lifted fire: rounds a gun, s of
// GO within which it is fired
#define AIC_DEF_FIRE_ROUNDS 3
#define AIC_DEF_FIRE_FRESH 90
#define AIC_DEF_FIRE_AGAIN 180
#define AIC_DEF_FIRE_OUT 300
#define AIC_DEF_FIRE_NEAR 400
#define AIC_DEF_FIRE_PRIO 12
#define AIC_LIFT_ROUNDS 3
#define AIC_LIFT_TIME 300
// s per m of the way to the objective added to AIC_RECON_TIMEOUT for a
// recon that has not reached its point (issueOrder, record "reconLimit")
#ifndef AIC_RECON_TIME_PER_M
#define AIC_RECON_TIME_PER_M 1.2
#endif
// m: scouts within this of the objective are preferred (allocateForces)
#ifndef AIC_RECON_SCOUT_RANGE
#define AIC_RECON_SCOUT_RANGE 2000
#endif
// m beyond the objective radius a scout's route keeps clear of the
// objective (orderRecon detour waypoints)
#ifndef AIC_RECON_DETOUR
#define AIC_RECON_DETOUR 800
#endif
// recons of one objective that timed out (objective "reconFails") after
// which it counts as looked at for AIC_RECON_MAX_AGE / 2 s from the last
// timeout ("reconFailTime"), so the attack goes ahead unscouted and a place
// no scout reaches is tried at most once per such window (monitorOrders,
// allocateForces)
#ifndef AIC_RECON_MAX_FAILS
#define AIC_RECON_MAX_FAILS 2
#endif
// most report items kept for later messages when more were due than one
// message carries (report, "lastReport" "pending")
#ifndef AIC_REPORT_PARTS
#define AIC_REPORT_PARTS 3
#endif
#ifndef AIC_REPORT_PENDING_MAX
#define AIC_REPORT_PENDING_MAX 9
#endif

// ---- review pass 2 (groups / intel / logistics / jev / ui) ----
// men a garrison group needs before it posts a sentry (garrisonBuildings
// hands one out from this size; garrisonCycle re-posts the night sentries
// only of such groups)
#ifndef AIC_SENTRY_MIN_GROUP
#define AIC_SENTRY_MIN_GROUP 4
#endif

// ---------------------------------------------------------------- paradrop
// parachute vehicle every jumper is seated in (none equipped needed); the
// backpack is the fallback when no parachute vehicle can be made
#define AIC_PARA_CHUTE "NonSteerable_Parachute_F"
#define AIC_PARA_BACKPACK "B_Parachute"
// s between two jumpers of a stick
#define AIC_PARA_SPACING 0.6
// s after a jumper is down before his empty parachute is deleted
#define AIC_PARA_CLEANUP 10
// s after the jump after which a jumper counts as down whatever happened
#define AIC_PARA_TIMEOUT 180
// flyInHeight of a transport plane on its run (m)
#define AIC_PARA_HEIGHT 300
// least height above the ground for a jump (m)
#define AIC_PARA_MIN_HEIGHT 150
// the stick jumps within this distance of the drop zone (m, 2D)
#define AIC_PARA_DROP_RANGE 350
// the squad walks at most this far to a transport plane (m)
#define AIC_PARA_PICKUP_RANGE 1200
// drop zone short of a threatened / quiet destination (m)
#define AIC_PARA_DZ_OFFSET 600
#define AIC_PARA_DZ_OFFSET_SAFE 250
// run-in point before the drop zone (m, at most half the trip)
#define AIC_PARA_RUN_IN 3000

// ---------------------------------------------------------------- digging in (AIC_fnc_fortifyCycle)
// s between two fortify passes of a commander
#define AIC_FORT_INTERVAL 45
// s a place must be held before work starts there
#define AIC_FORT_HOLD 120
// no known enemy within the place's radius plus this (m)
#define AIC_FORT_SAFE 600
// (setting "takeOver": only one within the radius plus NEAR m, seen in the last FRESH s; and no squad
// there shot at in the last CALM s)
#define AIC_FORT_NEAR 300
#define AIC_FORT_FRESH 120
#define AIC_FORT_CALM 60
// objects made per pass, all places together
#define AIC_FORT_PER_CYCLE 6
// nothing is put down with a vehicle driving within PASS m; after TRIES passes in which something
// stands wherever something is still to be put, the plan ends without it
#define AIC_FORT_PASS 40
#define AIC_FORT_TRIES 10
// what a player could see being put there waits for UNSEEN s from the first pass at the place; then it
// is enough that no player is within SIGHT m of the spot
#define AIC_FORT_UNSEEN 300
#define AIC_FORT_SIGHT 40
// m around a service point within which standing vehicles are serviced
#define AIC_FORT_SERVICE_RADIUS 25
// no park vehicle is turned while a player is this close (m)
#define AIC_FORT_PLAYER_NEAR 300
// s between two looks at which men a Zeus controls himself (AIC_fnc_zeusMen)
#define AIC_ZEUS_READ 5
// runway line length each way from an airport's ilsPosition, and clearance (m)
#define AIC_FORT_RUNWAY_LEN 1600
#define AIC_FORT_RUNWAY_CLEAR 70
// ready from the start (AIC_fnc_readyStart): s after the start of the commander in which what his
// side holds is dug in and watched at once, not with an enemy within ENEMY m of the place; objects
// STEP at a time, PAUSE s between; nothing within NEAR m of a player, nor where he has a free line
// of sight within SEEN m (AIC_fnc_unseen), looked at again AGAIN s later; no team put where an
// enemy is within CLEAR m (AIC_fnc_putInPlace); SPEND of "fortifyMaxObjects" is for the places held
// then, PIECES the most a base or airfield / any other place gets of it (AIC_fnc_fortShares)
#define AIC_READY_TIME 120
#define AIC_READY_ENEMY 1000
#define AIC_READY_STEP 2
#define AIC_READY_PAUSE 0.1
#define AIC_READY_NEAR 50
#define AIC_READY_SEEN 2500
#define AIC_READY_AGAIN 10
#define AIC_READY_CLEAR 500
#define AIC_READY_SPEND 0.75
#define AIC_READY_PIECES [50, 28]
// props (vanilla classes); service point: the first class of each list that exists
#define AIC_FORT_TOWER "Land_Cargo_Patrol_V1_F"
#define AIC_FORT_BARRIER "Land_CncBarrier_stripes_F"
#define AIC_FORT_FUEL ["B_Slingload_01_Fuel_F", "Land_Pod_Heli_Transport_04_fuel_F", "Land_FuelStation_Feed_F"]
#define AIC_FORT_AMMO ["Box_NATO_AmmoVeh_F", "Box_East_AmmoVeh_F", "Box_IND_AmmoVeh_F"]
// half the length (m) of the fuel and repair containers
#define AIC_FORT_LONG 3.1
#define AIC_FORT_REPAIR ["B_Slingload_01_Repair_F", "Land_Pod_Heli_Transport_04_repair_F", "Land_ToolTrolley_02_F"]

// ---------------------------------------------------------------- assaults
// s the attackers of a place just taken hold it (DEFEND) before the planner
// may send them on (AIC_fnc_monitorOrders, AIC_fnc_availableGroups)
#define AIC_CONSOLIDATE 180
// the same for those who are worn (setting "keepPressure": strength or morale
// below WORN_AT); fresh troops go on meanwhile
#define AIC_CONSOLIDATE_WORN 420
#define AIC_CONSOLIDATE_WORN_AT 0.75
// setting "briefWhileHolding" (AIC_fnc_briefHolders): the holders are told of the next operation
// unless the enemy attacks the place: an alarm there less than CALM s ago, or his men seen near
// it in that time, SHARE of the garrison's power, ENEMY at least. As long as he does they hold on,
// ON s at a time
#define AIC_BRIEF_CALM 120
#define AIC_BRIEF_ENEMY 4
#define AIC_BRIEF_SHARE 0.5
#define AIC_BRIEF_ON 60
// m: an attacker farther from it than this when it falls does not go there any
// more, he is free (the distance at which AIC_fnc_garrisonCycle gives an idle
// group a place of ours as its home; the assembly areas lie inside it)
#define AIC_CONSOLIDATE_RANGE 1000
// the garrison of a place just taken is named at once (setting "settleIn", AIC_fnc_settleIn): it stays until
// the place is dug in, TIME s after the capture at most; with a place of the enemy within NEXT m it is MORE
// (share) stronger than the size of the place asks for; LEAST and MOST squads, none under MEN men if there are
// others; more are named in the first JOIN s until it is complete, and when less than KEEP (share) of its power
// is left. The others take no posts for REST s after the capture
#define AIC_SETTLE_TIME 900
#define AIC_SETTLE_NEXT 2500
#define AIC_SETTLE_MORE 0.5
#define AIC_SETTLE_LEAST 2
#define AIC_SETTLE_MOST 4
#define AIC_SETTLE_MEN 4
#define AIC_SETTLE_JOIN 120
#define AIC_SETTLE_KEEP 0.7
#define AIC_SETTLE_REST 420
// AIC_fnc_settleArmour: his first armed vehicle seen this near a place just taken is logged (m); a vehicle that
// stays longer than AIC_SETTLE_TIME, because he is near, is marked for so many s at a time
#define AIC_SETTLE_ARMOUR_SEEN 1000
#define AIC_SETTLE_ARMOUR_HOLD 120
// least men of one side on a place for it to change hands (2:1 as well)
#define AIC_CAPTURE_MIN 3

// ---------------------------------------------------------------- airlift
// trips shorter than AIC_AIRLIFT_MIN_TRIP m never fly (an island hop at
// least that long does); the squad's airfield within AIC_AIRLIFT_WALK m of
// it, the landing airfield within AIC_AIRLIFT_DEST m of its destination;
// least empty cargo seats of an airlift plane; s a lift takes squads after
// it began, s it waits for them at most; m flight height; s before a landing
// order is repeated; s before the last men are moved out after landing
#define AIC_AIRLIFT_MIN_TRIP 2500
// s a plane that never got down for its turnaround waits before trying again (AIC_fnc_rearmCycle)
#define AIC_REARM_RETRY 300
// s an empty-handed helicopter may hover over its drop before its cargo jumps (AIC_fnc_transportCycle)
#define AIC_HELI_UNLOAD_MAX 300
#define AIC_AIRLIFT_WALK 2000
#define AIC_AIRLIFT_DEST 3000
#define AIC_AIRLIFT_MIN_SEATS 8
#define AIC_AIRLIFT_JOIN 90
#define AIC_AIRLIFT_LOAD_MAX 420
#define AIC_AIRLIFT_HEIGHT 250
#define AIC_AIRLIFT_FLY_MAX 600
#define AIC_AIRLIFT_UNLOAD_WAIT 60

// ---------------------------------------------------------------- unit caching
// s a parked group must be a candidate before it is cached; s since its last
// engagement; share of "cacheDistance" within which its men come back; s
// between two checks of the watcher (players, hostile aircraft)
#define AIC_CACHE_AFTER 120
#define AIC_CACHE_CALM 300
#define AIC_CACHE_BACK 0.75
#define AIC_CACHE_WATCH 5
// what a stored man can do: kept with him (AIC_fnc_cacheGroup)
#define AIC_TRAITS ["medic", "engineer", "explosiveSpecialist", "UAVHacker"]

// ---------------------------------------------------------------- garrison pathfinding
// s a garrison must be calm (no "lastEngaged") before its men at their spots
// are held without pathfinding again (AIC_fnc_garrisonPath)
#define AIC_PATH_CALM 120

// ---------------------------------------------------------------- headless clients
// m within which a leader's knowledge counts as intel (AIC_fnc_gatherIntel,
// and the reports of AIC_fnc_hcLoop)
#define AIC_INTEL_RANGE 1500
// groups AIC_fnc_hcBalance hands over per call (per side and cycle)
#define AIC_HC_MOVES 16
// s a group may take to arrive there (AIC_fnc_hcSettle)
#define AIC_HC_ARRIVE 25
// times a command may be re-sent after its target changed owner on the way
#define AIC_HC_HOPS 3
// s between two reports of a headless client; a report older than
// AIC_HC_STALE s counts as nothing; at most AIC_HC_ROWS targets per group
#define AIC_HC_REPORT 10
#define AIC_HC_STALE 60
#define AIC_HC_ROWS 80

// ---------------------------------------------------------------- support by fire, smoke, illumination
// s a contact counts as fresh for suppression; m no friendly may be from a
// suppressed point and from the line of fire; s of GO the overwatch fires
// on the near edge of a quiet objective; s between two bursts of the
// watcher; s the jobs stay valid after the last refresh (AIC_fnc_suppressFor)
#define AIC_SUPPRESS_FRESH 90
#define AIC_SUPPRESS_SAFE 60
#define AIC_SUPPRESS_LINE 25
// a friendly within AIC_SUPPRESS_NEAR m of the shooter masks its fire only
// when he is in front of it and within AIC_SUPPRESS_NEAR_LINE m of the line:
// the vehicle alongside and the dismounts behind do not
#define AIC_SUPPRESS_NEAR 30
#define AIC_SUPPRESS_NEAR_LINE 6
#define AIC_SUPPRESS_OPENING 90
#define AIC_SUPPRESS_PERIOD 8
#define AIC_SUPPRESS_HOLD 75
// smoke: rounds a gun lays per screen point, s between two screens, s a
// request waits for guns before it lapses; illumination: s between two
// rounds over the same place, m of danger close for smoke (AIC_fnc_fireMission)
#define AIC_SMOKE_ROUNDS 2
#define AIC_SMOKE_COOLDOWN 150
#define AIC_SMOKE_REQUEST_MAX 180
// s after which a screen of which nothing has been laid comes too late (AIC_fnc_supportCycle)
#define AIC_SMOKE_LATE 75
#define AIC_ILLUM_INTERVAL 75
#define AIC_SMOKE_DANGER 60
// m from its attack position within which an ATTACK group is left on its lane
// by AIC_fnc_spreadCycle
#define AIC_CROWD_ATTACK_KEEP 400
// degrees off the assault's axis for a support-by-fire position
// (AIC_fnc_orderAssault): from its own line of advance the infantry would
// mask the fire
#define AIC_ASSAULT_SBF_OFFSET 55
// degrees round the place between two waypoints on the way there
#define AIC_ASSAULT_ROUND 40
// a suppressing vehicle's turret: degrees off the point within which it
// fires, rounds a burst (current weapon / a machine gun of the turret)
#define AIC_SUPPRESS_AIM 3
#define AIC_SUPPRESS_VEH_SHOTS 3
#define AIC_SUPPRESS_VEH_SHOTS_MG 8
