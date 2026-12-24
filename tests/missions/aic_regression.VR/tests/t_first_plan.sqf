// the plan a battle starts with, and an assault that does not wait for the last lorry: an empty
// village is no main attack in the first cycle either (AIC_fnc_operationCycle), the opening plan
// sends everybody at once (AIC_fnc_allocateForces, "opening"), and enough for the place in the
// assembly area goes in while the others are still on the road (AIC_fnc_assaultCycle, "attackFull")
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FIRSTPLAN";
// (the first arrival is put into the past below: a time before the mission start means "nobody there yet",
// and then the assault waits for that reason, whatever it is that is checked)
waitUntil { sleep 1; time > AIC_ASSAULT_WAIT + 10 };
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false],
    ["blockAssaults", false], ["nightAssaults", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o set ["urban", false];
    _o
};
private _base = ["FpBase", [-2500, 0], west] call _fnc_obj;
_base set ["isBase", true];
private _village = ["FpVillage", [1200, 0], sideUnknown] call _fnc_obj;
private _town = ["FpTown", [3800, 3000], east] call _fnc_obj;
private _tid = _town get "id";
private _tPos = _town get "pos";
private _squads = [];
for "_i" from 0 to 43 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 8) * 30 - 105, floor (_i / 8) * 30 - 75, 0], 4] call AIC_T_squad); };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

// ---------------------------------------------------------------- the first operation
_c set ["stance", "OFFENSIVE"];
{ _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", 5]];
[_c] call AIC_fnc_scoreObjectives;
[_id, !("walkIn" in _village) && { (_village get "score") > (_town get "score") }, format ["setup: the planner has not judged yet, the empty village is nearer and scores higher (%1, %2)", _village get "score", _town get "score"]] call AIC_T_check;
private _op = [_c] call AIC_fnc_operationCycle;
[_id, (_op getOrDefault ["main", ""]) isEqualTo _tid, format ["the main attack goes to the town, not to the empty village (%1)", _op getOrDefault ["main", "-"]]] call AIC_T_check;

// ---------------------------------------------------------------- the opening plan
private _fnc_count = {
    { (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads;
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _plan = [_c] call AIC_fnc_allocateForces;
    [
        { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } } count _plan,
        { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } count _squads
    ]
};
private _later = call _fnc_count;
_c set ["opening", true];
private _first = call _fnc_count;
_c deleteAt "opening";
[_id, (_first select 0) > (_later select 0) && { (_first select 1) > 0 }, format ["the opening plan sends %1 squads to the town at once and keeps %2 in reserve, a later one %3", _first select 0, _first select 1, _later select 0]] call AIC_T_check;

// ---------------------------------------------------------------- nobody has seen the enemy yet
// (every battle starts like that: no holder is known, all places look empty. The planner sends the main
// force to the best one, AIC_fnc_buildTargets, so the operation has to go for it as well: without one the
// opening plan sends a dozen squads, and the next dozens wait for the staff to write their orders)
private _fnc_blank = {
    {
        private _o = _x;
        // (nor that it was thought empty: held after all, it would be asked for a whole garrison, AIC_fnc_buildTargets)
        { _o deleteAt _x } forEach ["walkIn", "thoughtEmpty", "walkInContact"];
        { _x params ["_o", "_k", "_v"]; _o set [_k, _v] } forEach [[_x, "owner", sideUnknown], [_x, "estPower", 0], [_x, "ownerTime", -1e6], [_x, "reconTime", -1e6]];
    } forEach [_village, _town];
    { (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads;
    _c set ["operation", createHashMap];
    _c set ["operationPause", -1];
    _c set ["assaults", createHashMap];
};
call _fnc_blank;
[_c] call AIC_fnc_scoreObjectives;
private _bestId = ([_town, _village] select ((_village get "score") > (_town get "score"))) get "id";
_op = [_c] call AIC_fnc_operationCycle;
[_id, (_op getOrDefault ["main", ""]) isEqualTo _bestId && { (_op getOrDefault ["supports", ["-"]]) isEqualTo [] }, format ["nobody seen anywhere: the operation goes for the best place all the same (%1, supporting attacks %2)", _op getOrDefault ["main", "none"], _op getOrDefault ["supports", "none"]]] call AIC_T_check;
_c set ["opening", true];
private _plan0 = [_c] call AIC_fnc_allocateForces;
_c deleteAt "opening";
private _go = { (_x get "task") == "ATTACK" && { (_x get "objective") == _bestId } } count _plan0;
private _kept = { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } count _squads;
[_id, _go > AIC_MASS_PER_CYCLE + 5 && { _kept > 0 }, format ["and the opening plan sends %1 of %2 squads there at once, %3 in reserve", _go, count _squads, _kept]] call AIC_T_check;
// (the planner called both empty a cycle ago, and now the town turns out to be held)
call _fnc_blank;
{ _x set ["walkIn", true] } forEach [_village, _town];
_town set ["owner", east];
[_c] call AIC_fnc_scoreObjectives;
_op = [_c] call AIC_fnc_operationCycle;
[_id, (_op getOrDefault ["main", ""]) isEqualTo _tid, format ["both were thought empty and the town turns out to be held: the operation goes for the town (%1)", _op getOrDefault ["main", "none"]]] call AIC_T_check;
// (as it was)
call _fnc_blank;
{ _town set _x } forEach [["owner", east], ["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", 5]];
_village deleteAt "walkIn";
call _fnc_count;

// ---------------------------------------------------------------- enough in place
// (as the first test of a run the mission is younger than the wait it counts back below, and a time below 0 means
// "nobody there yet". Before the orders: a squad that is ordered here from the base has a way point half-way, and
// one that is put into its place and then waits for a minute walks back to that)
waitUntil { sleep 0.5; time > AIC_ASSAULT_WAIT + 6 };
{ (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads;
_c set ["assaults", createHashMap];
private _there = _squads select [0, 6];
{
    [_c, _x, "ATTACK", _tPos, _tid, true] call AIC_fnc_issueOrder;
    private _at = (_x call _fnc_rec) getOrDefault ["stagePos", _tPos vectorAdd [-700, 0, 0]];
    { _x setPosATL (_at vectorAdd [random 10, random 10, 0]) } forEach units _x;
} forEach _there;
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "TRANSPORTED"], ["objective", _tid], ["final", createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]]];
} forEach (_squads select [6, 20]);
sleep 1;
_set set ["attackStrengthCheck", false];
[_c] call AIC_fnc_assaultCycle;
private _a = (_c get "assaults") getOrDefault [_tid, createHashMap];
// who is in place as the assault counts it, and what for the row
private _fnc_near = { _there select { private _at = (_x call _fnc_rec) getOrDefault ["stagePos", []]; count _at >= 2 && { ((leader _x) distance2D _at) < 120 } } };
private _fnc_state = {
    private _sum = { private _p = 0; { _p = _p + ((_x call _fnc_rec) getOrDefault ["power", 0]) } forEach _this; _p };
    private _sent = _squads select { private _r = _x call _fnc_rec; (_r getOrDefault ["objective", ""]) isEqualTo _tid && { (_r getOrDefault ["task", ""]) in ["ATTACK", "TRANSPORTED"] } };
    private _near = call _fnc_near;
    format ["%1, '%2', %3 of the six within 120 m of their places, %4 of %5 power there", _a getOrDefault ["state", "-"], _a getOrDefault ["stagingReason", ""], count _near, _near call _sum, _sent call _sum]
};
_a set ["firstArrive", time - AIC_ASSAULT_WAIT - 5];
[_c] call AIC_fnc_assaultCycle;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "STAGE" && { count (call _fnc_near) == 6 }, format ["setting off: six squads in place wait for the twenty on the road (%1)", call _fnc_state]] call AIC_T_check;
_set set ["attackStrengthCheck", true];
[_c] call AIC_fnc_assaultCycle;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "STAGE" && { count (call _fnc_near) == 6 }, format ["on: enough for what is known there, but six of twenty-six do not go in while the others are coming (%1)", call _fnc_state]] call AIC_T_check;
// (six of twelve)
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "DEFEND"], ["objective", ""]];
    _r deleteAt "final";
} forEach (_squads select [12, 14]);
[_c] call AIC_fnc_assaultCycle;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "GO", format ["on: six of twelve are enough for this place and go in (%1, %2 wanted)", call _fnc_state, _town getOrDefault ["attackFull", "-"]]] call AIC_T_check;
