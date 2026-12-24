// a place that gives squads away keeps its posts (setting "keepPosts"): a village in alarm asks for help, six squads
// stand in the base, the three with posts nearer to the village than the three patrols. The patrols go first; with
// the setting off those with posts go. Of six squads with posts the one at a static weapon stays, though it is the
// nearest; one that is still on its way to the base, 2 km behind it, does not go before those who are there. A place
// without a garrison gets a patrol, not the squad with posts that is nearer.
// After an alarm the patrols do not all go out again when nobody else holds the town. When only patrols are left in
// a town one of them comes in and holds it, the other goes on. A squad that turned round for an attack keeps its new
// posts when it is over; off: it gets a new order. A gun without a man gets one when it is quiet, but not at once, not
// with the setting off and not when two men have just failed to reach it. A man of a parked squad is put into the seat
// only when nobody looks on.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "KEEPPOSTS";
private _c = [west, [
    ["keepPosts", true], ["keepGunsManned", true], ["earlyAlarm", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["garrisonMovesPerCycle", 0], ["aggression", 0.5], ["useAir", false],
    ["useTransport", false], ["useQRF", false], ["useMorale", false], ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false],
    ["useArtillery", false], ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false], ["fortifyObjectives", false], ["replanOnContact", false]
]] call AIC_T_cmd;
_c set ["stance", "BALANCED"];
private _set = _c get "settings";
private _gd = _c get "groupData";
private _fnc_obj = {
    params ["_name", "_at"];
    private _o = [_c, _at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["prevOwner", west], ["urban", false], ["estPower", 0]];
    _o
};
private _base = ["KpBase", [-2500, 0] call AIC_T_at] call _fnc_obj;
_base set ["isBase", true];
private _village = ["KpVillage", [-1500, 2500] call AIC_T_at] call _fnc_obj;
private _town = ["KpTown", [1500, -2000] call AIC_T_at] call _fnc_obj;
private _vPos = _village get "pos";
private _bPos = _base get "pos";
private _to = _bPos getDir _vPos;
private _held = [-20, 0, 20] apply { [west, _bPos getPos [110, _to + _x], 8] call AIC_T_squad };
private _round = [-20, 0, 20] apply { [west, _bPos getPos [110, _to + 180 + _x], 8] call AIC_T_squad };
private _inside = [west, _vPos, 8] call AIC_T_squad;
private _walkers = [20, 60] apply { [west, (_town get "pos") getPos [_x, 90], 8] call AIC_T_squad };
private _where = _vPos getPos [980, 0];
private _enemies = [0, 90, 180, 270] apply { [east, _where getPos [60, _x], 8] call AIC_T_squad };
{ { _x disableAI "ALL"; _x allowDamage false } forEach units _x } forEach _enemies;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_give = {
    params ["_groups", "_obj", "_task"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", _task], ["objective", _obj get "id"], ["home", _obj get "id"], ["taskPos", +(_obj get "pos")], ["taskTime", time]];
    } forEach _groups;
};
[_held, _base, "DEFEND"] call _fnc_give;
[_round, _base, "PATROL"] call _fnc_give;
[[_inside], _village, "DEFEND"] call _fnc_give;
[_walkers, _town, "PATROL"] call _fnc_give;
{ { _x setVariable ["AIC_garrisonSpot", getPosATL _x] } forEach units _x } forEach _held;

// --- who counts for how much ---------------------------------------------------------------------------------
private _gun = createVehicle ["B_HMG_01_high_F", _bPos getPos [60, _to + 90], [], 0, "CAN_COLLIDE"];
private _gunner = (units (_held select 1)) select 3;
_gunner setVariable ["AIC_gunnerOf", _gun];
{ _x setVariable ["AIC_garrisonSpot", nil] } forEach ((units (_held select 2)) select [0, 5]);
private _n = [_held select 1, _held select 0, _held select 2, _round select 0] apply { [_x call _fnc_rec] call AIC_fnc_postsHeld };
[_id, _n isEqualTo [2, 1, 1, 0], format ["a squad with a man at a gun, one with 8 men at posts, one with 3, a patrol: %1", _n]] call AIC_T_check;
_gunner setVariable ["AIC_gunnerOf", nil];

// --- who goes to help ----------------------------------------------------------------------------------------
_c set ["knownEnemies", _enemies apply {
    private _p = getPosATL leader _x;
    createHashMapFromArray [["group", _x], ["side", east], ["type", "INF"], ["power", 1], ["powerSeen", 1], ["pos", [_p select 0, _p select 1, 0]], ["err", 5], ["vel", [0, 0, 0]],
        ["lastSeen", time], ["known", [leader _x]], ["gunCars", 0], ["airborne", false]]
}];
[_c] call AIC_fnc_clusterThreats;
// -> [squads that go, those of them with posts, patrols]
private _fnc_plan = {
    { _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked"];
    _village set ["alarmTime", time];
    _village set ["alarmPos", +_where];
    [_c] call AIC_fnc_scoreObjectives;
    private _go = (([_c] call AIC_fnc_allocateForces) select { (_x get "objective") isEqualTo (_village get "id") && { (_x get "group") isNotEqualTo _inside } }) apply { _x get "group" };
    [count _go, count (_go arrayIntersect _held), count (_go arrayIntersect _round), _go]
};
_set set ["keepPosts", false];
private _off = call _fnc_plan;
_set set ["keepPosts", true];
private _on = call _fnc_plan;
[_id, (_off select 0) in [2, 3, 4, 5] && { (_off select 1) == ((_off select 0) min 3) }, format ["off: of %1 squads that go to the village %2 leave posts behind (they are the nearest)", _off select 0, _off select 1]] call AIC_T_check;
[_id, (_on select 0) == (_off select 0) && { (_on select 2) == ((_on select 0) min 3) }, format ["on: as many go (%1), the %2 patrols first", _on select 0, _on select 2]] call AIC_T_check;
// (one patrol is still on its way to the base)
private _late = _round select 0;
private _lead = leader _late;
private _was = getPosATL _lead;
_lead setPosATL (_bPos getPos [2000, _to + 180]);
private _far = call _fnc_plan;
_lead setPosATL _was;
[_id, (_far select 0) in [2, 3, 4, 5] && { !(_late in (_far select 3)) } && { (_far select 2) == ((_far select 0) min 2) }, format ["a squad 2 km behind the base stays behind (goes: %1), the two patrols that are there go first (%2 of %3 squads)", _late in (_far select 3), _far select 2, _far select 0]] call AIC_T_check;
// (all six have posts now, the nearest one mans the gun)
_gunner setVariable ["AIC_gunnerOf", _gun];
[_round, _base, "DEFEND"] call _fnc_give;
{ (leader _x) setVariable ["AIC_garrisonSpot", getPosATL leader _x] } forEach _round;
private _nearest = _held select 1;
private _fnc_gunners = {
    _set set ["keepPosts", _this];
    { _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked"];
    _village set ["alarmTime", time];
    _village set ["alarmPos", +_where];
    [_c] call AIC_fnc_scoreObjectives;
    private _go = (([_c] call AIC_fnc_allocateForces) select { (_x get "objective") isEqualTo (_village get "id") }) apply { _x get "group" };
    [count (_go - [_inside]), _nearest in _go]
};
_n = [false call _fnc_gunners, true call _fnc_gunners];
[_id, (_n select 0) select 1 && { !((_n select 1) select 1) } && { ((_n select 1) select 0) in [2, 3, 4, 5] }, format ["six squads with posts: the one at the gun goes with the setting off, not with it on (squads that go, it too: %1)", _n]] call AIC_T_check;
_gunner setVariable ["AIC_gunnerOf", nil];
deleteVehicle _gun;
{ (leader _x) setVariable ["AIC_garrisonSpot", nil] } forEach _round;
[_round, _base, "PATROL"] call _fnc_give;

// --- only patrols are left in a town -------------------------------------------------------------------------
{ { deleteVehicle _x } forEach units _x } forEach _enemies;
{ _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked", "alertTime"];
_c set ["knownEnemies", []];
[_c] call AIC_fnc_clusterThreats;
private _fnc_in = { { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" } count _walkers };
// (first: both were called in by an alarm, and those who held the town have left meanwhile)
_n = [false, true] apply {
    _set set ["keepPosts", _x];
    [_walkers, _town, "DEFEND"] call _fnc_give;
    { private _r = _x call _fnc_rec; _r set ["standTo", true]; _r set ["standToFrom", "PATROL"] } forEach _walkers;
    [_c] call AIC_fnc_garrisonCycle;
    call _fnc_in
};
[_id, _n isEqualTo [0, 1], format ["the alarm is over and nobody else holds the town: of two patrols called in so many stay (off, on: %1)", _n]] call AIC_T_check;
[_walkers, _town, "PATROL"] call _fnc_give;
_set set ["keepPosts", false];
[_c] call AIC_fnc_garrisonCycle;
_n = [call _fnc_in];
_set set ["keepPosts", true];
[_c] call AIC_fnc_garrisonCycle;
_n pushBack call _fnc_in;
[_c] call AIC_fnc_garrisonCycle;
_n pushBack call _fnc_in;
[_id, _n isEqualTo [0, 1, 1], format ["two patrols and nobody at the posts: one comes in, the other goes on (off, on, a cycle later: %1)", _n]] call AIC_T_check;

// --- a transfer to a place without a garrison ------------------------------------------------------------------
private _empty = ["KpEmpty", _bPos getPos [1200, _to]] call _fnc_obj;
_set set ["garrisonMovesPerCycle", 1];
private _fnc_moved = { (_held + _round) select { ((_x call _fnc_rec) getOrDefault ["home", ""]) isEqualTo (_empty get "id") } };
for "_k" from 0 to AIC_DEFICIT_CYCLES do {
    if ((call _fnc_moved) isEqualTo []) then { [_c] call AIC_fnc_garrisonCycle };
};
_n = call _fnc_moved;
[_id, count _n == 1 && { (_n select 0) in _round }, format ["a place without a garrison gets one squad of the base (%1), a patrol (%2), not the nearer ones with posts", count _n, count (_n arrayIntersect _round)]] call AIC_T_check;
_set set ["garrisonMovesPerCycle", 0];

// --- the end of a stand-to -----------------------------------------------------------------------------------
private _i = _walkers findIf { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" };
if (_i < 0) exitWith {};
private _squad = _walkers select _i;
private _rec = _squad call _fnc_rec;
private _t0 = time;
waitUntil { sleep 4; [_c] call AIC_fnc_monitorOrders; (_rec getOrDefault ["garrisonDone", false]) || { time - _t0 > 150 } };
private _fnc_men = { { (_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] || { (_x getVariable ["AIC_garrisonPos", []]) isNotEqualTo [] } } count units _squad };
private _posts = call _fnc_men;
[_id, _posts >= 4, format ["it takes up its posts: %1 of 8 men after %2 s", _posts, round (time - _t0)]] call AIC_T_check;
private _fnc_over = {
    { _rec set _x } forEach [["standTo", true], ["standToFrom", "DEFEND"], ["lastEngaged", -1e6]];
    private _was = _squad getVariable ["AIC_orderToken", 0];
    [_c] call AIC_fnc_garrisonCycle;
    [(_squad getVariable ["AIC_orderToken", 0]) isNotEqualTo _was, _rec getOrDefault ["standTo", false]]
};
private _end = call _fnc_over;
[_id, _end isEqualTo [false, false] && { (call _fnc_men) == _posts }, format ["the stand-to is over and it keeps them (new order, still stands to: %1)", _end]] call AIC_T_check;

// --- a gun without a man, no alarm ---------------------------------------------------------------------------
_gun = createVehicle ["B_HMG_01_high_F", (_town get "pos") getPos [40, 0], [], 0, "CAN_COLLIDE"];
private _fnc_manned = {
    params ["_max"];
    private _from = time;
    waitUntil { sleep 1; if (round (time - _from) % 5 == 0) then { [_c] call AIC_fnc_manGuns; [_c] call AIC_fnc_monitorOrders }; alive gunner _gun || { time - _from > _max } };
    if (alive gunner _gun) then { round (time - _from) } else { -1 }
};
_set set ["keepPosts", false];
private _s = [AIC_GUN_QUIET + 8] call _fnc_manned;
[_id, _s < 0 && { isNull (_gun getVariable ["AIC_gunner", objNull]) }, "off: no alarm, nobody goes to the empty gun"] call AIC_T_check;
_set set ["keepPosts", true];
// (two men did not get there a moment ago)
{ _gun setVariable _x } forEach [["AIC_gunTries", [AIC_GUN_TRIES, time]], ["AIC_emptyAt", time - 2 * AIC_GUN_QUIET]];
[_c] call AIC_fnc_manGuns;
[_id, isNull (_gun getVariable ["AIC_gunner", objNull]), "a gun that two men did not reach is left alone"] call AIC_T_check;
{ _gun setVariable [_x, nil] } forEach ["AIC_gunTries", "AIC_emptyAt"];
_s = [120] call _fnc_manned;
[_id, _s >= AIC_GUN_QUIET && { (group gunner _gun) isEqualTo _squad }, format ["on: a man of the squad that holds the town mans it after %1 s", _s]] call AIC_T_check;

// --- a parked squad: into the seat only when nobody sees it --------------------------------------------------
private _second = createVehicle ["B_HMG_01_high_F", (_town get "pos") getPos [40, 180], [], 0, "CAN_COLLIDE"];
_n = [[leader _squad], []] apply {
    AIC_watchers = _x;
    _squad enableDynamicSimulation true;
    private _man = [_c, _town, _second, false, 1e6, true] call AIC_fnc_manGun;
    sleep 1;
    private _r = [!isNull _man, (gunner _second) isEqualTo _man, dynamicSimulationEnabled _squad];
    // (he is a rifleman again)
    { _man setVariable [_x, nil] } forEach ["AIC_gunnerOf", "AIC_garrisonPos"];
    _r
};
AIC_watchers = nil;
_squad enableDynamicSimulation false;
[_id, _n isEqualTo [[true, false, false], [true, true, true]], format ["a man for a gun, he sits in it at once, the squad is still parked: %1 with somebody looking on, %2 without", _n select 0, _n select 1]] call AIC_T_check;
{ moveOut _x } forEach crew _second;
deleteVehicle _second;

// (last: this one empties the posts)
_set set ["keepPosts", false];
_end = call _fnc_over;
[_id, _end isEqualTo [true, false], format ["off: the end of a stand-to is a new order (%1)", _end]] call AIC_T_check;
deleteVehicle _gun;
