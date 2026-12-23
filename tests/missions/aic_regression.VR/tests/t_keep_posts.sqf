// a place that gives squads away keeps its posts (setting "keepPosts"): a village in alarm asks for help, six squads
// stand in the base, the three with posts nearer to the village than the three patrols. The patrols go first; with
// the setting off those with posts go. When only patrols are left in a town one of them comes in and holds it, the
// other goes on. A squad that turned round for an attack keeps its new posts when it is over; off: it gets a new
// order. A gun without a man gets one when it is quiet, but not at once and not with the setting off.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "KEEPPOSTS";
private _c = [west, [
    ["keepPosts", true], ["earlyAlarm", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["garrisonMovesPerCycle", 0], ["aggression", 0.5], ["useAir", false],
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
private _gunner = (units (_held select 0)) select 3;
_gunner setVariable ["AIC_gunnerOf", _gun];
private _n = [_held select 0, _held select 1, _round select 0] apply { [_x call _fnc_rec] call AIC_fnc_postsHeld };
[_id, _n isEqualTo [7 + AIC_POSTS_GUN, 8, 0], format ["men at posts, one of the first squad at a gun: %1", _n]] call AIC_T_check;
_gunner setVariable ["AIC_gunnerOf", nil];
deleteVehicle _gun;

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
    [count _go, count (_go arrayIntersect _held), count (_go arrayIntersect _round)]
};
_set set ["keepPosts", false];
private _off = call _fnc_plan;
_set set ["keepPosts", true];
private _on = call _fnc_plan;
[_id, (_off select 0) in [2, 3, 4, 5] && { (_off select 1) == ((_off select 0) min 3) }, format ["off: of %1 squads that go to the village %2 leave posts behind (they are the nearest)", _off select 0, _off select 1]] call AIC_T_check;
[_id, (_on select 0) == (_off select 0) && { (_on select 2) == ((_on select 0) min 3) }, format ["on: as many go (%1), the %2 patrols first", _on select 0, _on select 2]] call AIC_T_check;

// --- only patrols are left in a town -------------------------------------------------------------------------
{ { deleteVehicle _x } forEach units _x } forEach _enemies;
{ _village deleteAt _x } forEach ["alarmTime", "alarmPos", "helpAsked", "alertTime"];
_c set ["knownEnemies", []];
[_c] call AIC_fnc_clusterThreats;
private _fnc_in = { { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" } count _walkers };
_set set ["keepPosts", false];
[_c] call AIC_fnc_garrisonCycle;
_n = [call _fnc_in];
_set set ["keepPosts", true];
[_c] call AIC_fnc_garrisonCycle;
_n pushBack call _fnc_in;
[_c] call AIC_fnc_garrisonCycle;
_n pushBack call _fnc_in;
[_id, _n isEqualTo [0, 1, 1], format ["two patrols and nobody at the posts: one comes in, the other goes on (off, on, a cycle later: %1)", _n]] call AIC_T_check;

// --- the end of a stand-to -----------------------------------------------------------------------------------
private _i = _walkers findIf { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" };
if (_i < 0) exitWith {};
private _squad = _walkers select _i;
private _rec = _squad call _fnc_rec;
private _t0 = time;
waitUntil { sleep 4; [_c] call AIC_fnc_monitorOrders; (_rec getOrDefault ["garrisonDone", false]) || { time - _t0 > 150 } };
private _posts = [_rec] call AIC_fnc_postsHeld;
[_id, _posts >= 4, format ["it takes up its posts: %1 of 8 men after %2 s", _posts, round (time - _t0)]] call AIC_T_check;
private _fnc_over = {
    { _rec set _x } forEach [["standTo", true], ["standToFrom", "DEFEND"], ["lastEngaged", -1e6]];
    private _was = _squad getVariable ["AIC_orderToken", 0];
    [_c] call AIC_fnc_garrisonCycle;
    [(_squad getVariable ["AIC_orderToken", 0]) isNotEqualTo _was, _rec getOrDefault ["standTo", false]]
};
private _end = call _fnc_over;
[_id, _end isEqualTo [false, false] && { ([_rec] call AIC_fnc_postsHeld) == _posts }, format ["the stand-to is over and it keeps them (new order, still stands to: %1)", _end]] call AIC_T_check;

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
_s = [120] call _fnc_manned;
[_id, _s >= AIC_GUN_QUIET && { (group gunner _gun) isEqualTo _squad }, format ["on: a man of the squad that holds the town mans it after %1 s", _s]] call AIC_T_check;

// (last: this one empties the posts)
_set set ["keepPosts", false];
_end = call _fnc_over;
[_id, _end isEqualTo [true, false], format ["off: the end of a stand-to is a new order (%1)", _end]] call AIC_T_check;
deleteVehicle _gun;
