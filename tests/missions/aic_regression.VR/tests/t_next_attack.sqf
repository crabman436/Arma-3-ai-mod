// from one town to the next: those who took it hold it from the capture on, not from when the last
// one walks in; one still far out then gets another job, one at the base does not go there at all,
// one more than 1000 m out goes to the nearest place held and is free;
// the next operation is not given up while they hold it; worn-out squads go back although somebody
// there sees an enemy far away; a squad that was to walk into an empty place beside the operation
// and finds it held comes back, nobody is sent after it
#include "\z\aic\addons\main\script_component.hpp"

private _id = "NEXTATTACK";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false],
    ["blockAssaults", false], ["secureCaptured", true]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 300, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _base = ["NaBase", [-2500, 0], west] call _fnc_obj;
_base set ["isBase", true];
private _town = ["NaTown", [0, 1500], west] call _fnc_obj;
private _next = ["NaNext", [2500, 1500], east] call _fnc_obj;
private _tid = _town get "id";
private _pos = _town get "pos";
{ _town set _x } forEach [["prevOwner", east], ["searched", true]];
private _squads = [[0, 1500], [60, 1450], [-60, 1450], [0, 600], [-2500, 60]] apply { [west, _x call AIC_T_at, 8] call AIC_T_squad };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _recs = _squads apply { _gd getOrDefault [hashValue _x, createHashMap] };
if ((_recs findIf { count _x == 0 }) >= 0) exitWith { [_id, false, "setup: five squads under command"] call AIC_T_check };
_recs params ["_fresh", "_worn", "_third", "", "_late"];
private _fnc_attacks = {
    {
        private _rec = _x;
        _rec deleteAt "consolidateUntil";
        { _rec set _x } forEach [["task", "ATTACK"], ["objective", _tid], ["taskPos", +_pos], ["taskTime", time - 1000], ["staged", _forEachIndex != 3]];
    } forEach _recs;
};

// --- how long they hold it ----------------------------------------------------------------------
call _fnc_attacks;
_town set ["takenTime", time - AIC_CONSOLIDATE - 60];
_worn set ["strength", 0.5];
[_c] call AIC_fnc_monitorOrders;
private _left = [_fresh, _worn] apply { round ((_x getOrDefault ["consolidateUntil", time + 1e4]) - time) };
[_id, (_fresh get "task") isEqualTo "DEFEND" && { (_left select 0) <= 0 }, format ["taken four minutes ago: a fresh squad that gets there now is free at once (%1 s)", _left select 0]] call AIC_T_check;
[_id, (_left select 1) > 0 && { (_left select 1) <= AIC_CONSOLIDATE_WORN - AIC_CONSOLIDATE - 55 }, format ["a worn one rests until %1 s after the capture (%2 s more)", AIC_CONSOLIDATE_WORN, _left select 1]] call AIC_T_check;
// (waiting at its base for its turn: that counts as "in place" for an assault, not for the town)
private _fnc_lateAt = { (_late get "task") isEqualTo "DEFEND" && { (_late get "objective") isEqualTo _this } };
[_id, (_base get "id") call _fnc_lateAt && { !("consolidateUntil" in _late) } && { (_squads select 4) in ([_c] call AIC_fnc_availableGroups) },
    format ["one still at the base 2.9 km away is not sent into the town, it is free (%1 '%2')", _late get "task", _late get "objective"]] call AIC_T_check;
// (1.2 km from the town, more than 2 km from the base and from the headquarters in the middle of the map)
private _fnc_move = { params ["_to"]; { _x setPosATL (_to vectorAdd [random 10, random 10, 0]) } forEach (units (_squads select 4)) };
[[-900, 2300] call AIC_T_at] call _fnc_move;
call _fnc_attacks;
[_c] call AIC_fnc_monitorOrders;
[_id, _tid call _fnc_lateAt && { !("consolidateUntil" in _late) } && { (_squads select 4) in ([_c] call AIC_fnc_availableGroups) },
    format ["one 1.2 km from the town goes on to it, not back to its base, and is free (%1 '%2')", _late get "task", _late get "objective"]] call AIC_T_check;
(_c get "settings") set ["keepPressure", false];
[[-2500, 60] call AIC_T_at] call _fnc_move;
call _fnc_attacks;
[_c] call AIC_fnc_monitorOrders;
[_id, _tid call _fnc_lateAt && { "consolidateUntil" in _late }, format ["setting off: all of them hold the town (%1 '%2')", _late get "task", _late get "objective"]] call AIC_T_check;
(_c get "settings") set ["keepPressure", true];

// --- one who is still far out -------------------------------------------------------------------
call _fnc_attacks;
private _far = _squads select 3;
[_id, _far in ([_c] call AIC_fnc_availableGroups), "a squad still 900 m from it gets another job"] call AIC_T_check;
_town set ["takenTime", time - 5];
[_id, !(_far in ([_c] call AIC_fnc_availableGroups)), "not in the first minutes"] call AIC_T_check;
// (one that need not hold it, AIC_fnc_briefHolders, walks in before its next order is due)
_town set ["takenTime", time - 30];
{ _x set ["taskTime", time - 1000] } forEach _recs;
_fresh set ["passes", _tid];
[_c] call AIC_fnc_monitorOrders;
private _pool = [_c] call AIC_fnc_availableGroups;
[_id, (_fresh get "task") isEqualTo "DEFEND" && { !("consolidateUntil" in _fresh) } && { (_squads select 0) in _pool } && { "consolidateUntil" in _third } && { !((_squads select 2) in _pool) },
    format ["one that need not hold the town stays free when it walks in (%1), another one holds it (%2)", _fresh get "task", _third get "task"]] call AIC_T_check;
_fresh deleteAt "passes";

// --- a place beside the operation is held after all ----------------------------------------------
private _hamlet = ["NaHamlet", [0, -2500], east] call _fnc_obj;
private _hid = _hamlet get "id";
{ _hamlet set _x } forEach [["walkInContact", time], ["ownerTime", time], ["reconTime", time - 60], ["estPower", 4], ["score", 1]];
{ private _r = _x; { _r set _x } forEach [["task", "DEFEND"], ["objective", _tid], ["taskTime", time - 1000]]; _r deleteAt "consolidateUntil" } forEach _recs;
private _lone = _squads select 4;
{ _late set _x } forEach [["task", "ATTACK"], ["objective", _hid], ["taskPos", _hamlet get "pos"], ["staged", true]];
_c set ["stance", "OFFENSIVE"];
_c set ["operation", createHashMapFromArray [
    ["n", 1], ["main", _next get "id"], ["supports", []], ["place", _tid], ["start", time - 300],
    ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
private _assault = [_c, _lone, _hamlet get "pos", _hid] call AIC_fnc_assaultFor;
_assault set ["state", "STAGE"];
private _plan = [_c] call AIC_fnc_allocateForces;
private _there = { (_x get "task") isEqualTo "ATTACK" && { (_x get "objective") isEqualTo _hid } } count _plan;
[_id, _there == 0, format ["a walk-in beside the operation meets an enemy: nobody attacks there (%1 squads)", _there]] call AIC_T_check;
[_c] call AIC_fnc_assaultCycle;
[_id, !(_hid in (_c get "assaults")) && { (_late get "task") isEqualTo "DEFEND" } && { (_hamlet getOrDefault ["failedUntil", -1]) <= time },
    format ["the squad comes back (%1), the next operation may go there at once", _late get "task"]] call AIC_T_check;
_c set ["assaults", createHashMap];
_hamlet set ["owner", west];

// --- the next operation waits for them ----------------------------------------------------------
private _nid = _next get "id";
_c set ["stance", "OFFENSIVE"];
_c set ["operation", createHashMapFromArray [
    ["n", 2], ["main", _nid], ["supports", []], ["place", _tid], ["start", time - AIC_OP_STALE - 5],
    ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
{ private _r = _x; { _r set _x } forEach [["task", "DEFEND"], ["taskTime", time]] } forEach _recs;
_worn set ["objective", _tid];
_worn set ["consolidateUntil", time + 100];
_town set ["takenTime", time - AIC_OP_STALE - 10];
[_c] call AIC_fnc_operationCycle;
private _rest = AIC_OP_STALE - (time - ((_c get "operation") getOrDefault ["waitFrom", -1e6]));
[_id, ((_c get "operation") getOrDefault ["main", ""]) isEqualTo _nid && { abs (_rest - AIC_OP_STALE_REST) < 2 },
    format ["nobody has set out yet, they still hold the town: the operation stands, for %1 s after that", round _rest]] call AIC_T_check;
_worn deleteAt "consolidateUntil";
(_c get "operation") set ["waitFrom", time - AIC_OP_STALE - 5];
[_c] call AIC_fnc_operationCycle;
[_id, ((_c getOrDefault ["operationEnd", []]) param [2, ""]) isEqualTo "stalled", format ["nobody holds it any more and nobody sets out: it is given up (%1)", _c getOrDefault ["operationEnd", []]]] call AIC_T_check;
// (a squad that walks into some village meanwhile is no reason to wait)
_c set ["operation", createHashMapFromArray [
    ["n", 3], ["main", _nid], ["supports", []], ["place", _tid], ["start", time - AIC_OP_STALE - 5],
    ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
_c set ["operationEnd", []];
_worn set ["consolidateUntil", time + 100];
_town set ["takenTime", time - 50];
[_c] call AIC_fnc_operationCycle;
[_id, ((_c getOrDefault ["operationEnd", []]) param [2, ""]) isEqualTo "stalled", format ["one that holds a place taken since then does not keep it up (%1)", _c getOrDefault ["operationEnd", []]]] call AIC_T_check;
_worn deleteAt "consolidateUntil";

// --- relief ---------------------------------------------------------------------------------------
_town set ["takenTime", time - AIC_RELIEF_AFTER - 60];
_worn set ["strength", 0.4];
private _fnc_relief = {
    params ["_hit", "_seen", "_enemies"];
    _worn deleteAt "recover";
    { _x set ["lastHit", -1e6]; _x set ["lastEngaged", -1e6] } forEach _recs;
    _third set ["lastHit", _hit];
    _third set ["lastEngaged", _seen];
    _c set ["knownEnemies", _enemies apply { createHashMapFromArray [["pos", _x], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]] }];
    [_c] call AIC_fnc_garrisonStatus;
    [_c] call AIC_fnc_secureCycle;
    // (the nearest one, here the headquarters)
    (([_c, (_worn getOrDefault ["recover", createHashMap]) getOrDefault ["base", ""]] call AIC_fnc_getObjective) getOrDefault ["isBase", false]) isEqualTo true
};
[_id, !([time, time, []] call _fnc_relief), "a squad there is under fire: nobody is relieved"] call AIC_T_check;
[_id, !([-1e6, time, [_pos vectorAdd [100, 0, 0]]] call _fnc_relief), "an enemy is seen in the town: nobody is relieved"] call AIC_T_check;
[_id, [-1e6, time, [_pos vectorAdd [0, 1000, 0]]] call _fnc_relief, "a squad there sees an enemy 1 km away: the worn-out one goes back for new men"] call AIC_T_check;
