// attacks that keep moving and do not run into the unknown: a squad walking
// into a place thought empty gets off short of it and stops when it is held
// ("carefulWalkIns"), an assault goes in only with enough for what is known,
// else it turns round ("attackStrengthCheck"), the force marches while the
// scout looks ("marchWhileScouting"), and after a success the next attack
// follows with fresh troops ("keepPressure")
#include "\z\aic\addons\main\script_component.hpp"

private _id = "TEMPO";
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useAirlift", false], ["useParadrop", false], ["useQRF", false],
    ["useMorale", false], ["useRecon", true], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false],
    ["useArtillery", false], ["blockAssaults", false], ["nightAssaults", false], ["transportMinDistance", 1000]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_radius", "_prio", "_owner", "_urban"];
    private _o = [_c, _at call AIC_T_at, _name, _radius, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o set ["urban", _urban];
    _o
};
private _base = ["TpBase", [-2500, 0], 300, 1, west, false] call _fnc_obj;
_base set ["isBase", true];
private _village = ["TpVillage", [1500, 0], 200, 1, sideUnknown, true] call _fnc_obj;
// (so the empty village is not the only aim: that one gets the main force)
private _town = ["TpTown", [1500, 3500], 300, 3, east, false] call _fnc_obj;
private _vid = _village get "id";
private _vPos = _village get "pos";
private _squads = [];
for "_i" from 0 to 15 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad); };
private _truck = (["B_Truck_01_transport_F", _basePos vectorAdd [0, -200, 0]] call AIC_T_veh) select 0;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_plan = {
    _c set ["stance", "OFFENSIVE"];
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_allocateForces
};
private _fnc_count = { params ["_plan", "_task", "_oid"]; { (_x get "task") == _task && { (_x get "objective") == _oid } } count _plan };
private _fnc_home = {
    {
        private _r = _x call _fnc_rec;
        { _r deleteAt _x } forEach ["consolidateUntil", "opReserve", "walkIn"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _basePos], ["home", _base get "id"], ["taskTime", time - 1000], ["staged", false]];
    } forEach _squads;
};
private _fnc_put = { params ["_g", "_at"]; { _x setPosATL (_at vectorAdd [random 10, random 10, 0]) } forEach (units _g) };
private _fnc_assault = { params ["_oid"]; (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_oid, createHashMap] };
call _fnc_home;

// --- a place thought empty -------------------------------------------------------------------
{ _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", 5]];
private _n = [call _fnc_plan, "ATTACK", _vid] call _fnc_count;
[_id, _n == 1 && { _village getOrDefault ["walkIn", false] }, format ["an empty village gets one squad (%1)", _n]] call AIC_T_check;

// it rides: not into the middle of it
private _rider = _squads select 1;
[_c, _rider, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
private _rr = _rider call _fnc_rec;
private _drop = _rr getOrDefault ["dropPos", []];
if ((_rr get "task") isEqualTo "TRANSPORTED" && { count _drop >= 2 }) then {
    [_id, (_drop distance2D _vPos) >= ((_village get "radius") + 400), format ["the ride ends %1 m from the village, radius %2", round (_drop distance2D _vPos), _village get "radius"]] call AIC_T_check;
} else {
    [_id, format ["no ride for the walk-in (task %1)", _rr get "task"]] call AIC_T_skip;
};
_set set ["useTransport", false];
[_c, _rider, "DEFEND", _basePos, _base get "id", true] call AIC_fnc_issueOrder;

// on foot, 650 m short of it, the squad sees that it is held
private _first = _squads select 0;
[_first, _vPos vectorAdd [-650, 0, 0]] call _fnc_put;
[_c, _first, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
private _fr = _first call _fnc_rec;
[_id, (_fr get "task") isEqualTo "ATTACK" && { count ([_vid] call _fnc_assault) == 0 }, "one squad on its way in, no assembly area"] call AIC_T_check;
sleep 1;
_village set ["owner", east];
_village set ["ownerTime", time];
_n = [call _fnc_plan, "ATTACK", _vid] call _fnc_count;
[_id, _n >= 3, format ["held after all, a few men seen: the attack is planned with %1 squads", _n]] call AIC_T_check;
[_c] call AIC_fnc_monitorOrders;
private _a = [_vid] call _fnc_assault;
[_id, (_fr getOrDefault ["staged", false]) isEqualTo true && { (_a getOrDefault ["state", ""]) isEqualTo "STAGE" }, format ["the squad stops at an assembly area (staged %1, assault %2)", _fr getOrDefault ["staged", false], _a getOrDefault ["state", "-"]]] call AIC_T_check;
if (count _a == 0) exitWith {};

// --- strong enough? ----------------------------------------------------------------------------
[_first, _fr getOrDefault ["stagePos", _a get "stage"]] call _fnc_put;
sleep 1;
[_c] call AIC_fnc_assaultCycle;
[_id, (_a get "state") isEqualTo "STAGE" && { (_a getOrDefault ["stagingReason", ""]) isEqualTo "too weak" }, format ["alone it does not go in (%1, '%2', %3 needed)", _a get "state", _a getOrDefault ["stagingReason", ""], _village getOrDefault ["attackNeed", 0]]] call AIC_T_check;
[_id, "needSaid" in _a, "and the log says what the need is made of"] call AIC_T_check;
{
    [_c, _x, "ATTACK", _vPos, _vid] call AIC_fnc_issueOrder;
    [_x, (_x call _fnc_rec) getOrDefault ["stagePos", _a get "stage"]] call _fnc_put;
} forEach [_squads select 2, _squads select 3];
sleep 1;
[_c] call AIC_fnc_assaultCycle;
[_id, (_a get "state") isEqualTo "GO", format ["with two more squads it does (%1)", _a get "state"]] call AIC_T_check;

// nobody comes: it turns round
// (the two waits, of ten and of five minutes, count from a time in the mission; one before its start
// means "not yet". The same function with waits of 10 s; without it the test waits as long as they are)
private _file = "\z\aic\addons\main\functions\strategy\fn_assaultCycle.sqf";
private _fnc_weak = [_file, format ["[%1, %2] select _allEnough", AIC_ASSAULT_WEAK_WAIT, AIC_WAVE_STAGE_WAIT], format ["[10, %1] select _allEnough", AIC_WAVE_STAGE_WAIT]] call AIC_T_quickFnc;
private _fnc_scouts = [_file, format ["(time - _first) < %1", AIC_ASSAULT_SCOUT_WAIT], "(time - _first) < 10"] call AIC_T_quickFnc;
private _weakWait = 10;
private _scoutWait = 10;
if (_fnc_weak isEqualTo {} || { _fnc_scouts isEqualTo {} }) then {
    _fnc_weak = AIC_fnc_assaultCycle;
    _fnc_scouts = AIC_fnc_assaultCycle;
    _weakWait = AIC_ASSAULT_WEAK_WAIT;
    _scoutWait = AIC_ASSAULT_SCOUT_WAIT;
};
diag_log text format ["AIC_TEST|%1|INFO|waits of %2 and %3 s", _id, _weakWait, _scoutWait];
// (and an order given a minute ago, below, must lie after the start of the mission too)
waitUntil { sleep 1; time > (((_weakWait max _scoutWait) + 10) max 90) };
_c set ["assaults", createHashMap];
call _fnc_home;
[_first, _vPos vectorAdd [-900, 0, 0]] call _fnc_put;
[_c, _first, "ATTACK", _vPos, _vid, true] call AIC_fnc_issueOrder;
_a = [_vid] call _fnc_assault;
[_first, _fr getOrDefault ["stagePos", _vPos vectorAdd [-700, 0, 0]]] call _fnc_put;
sleep 1;
[_c] call _fnc_weak;
_a set ["weakSince", time - _weakWait + 3];
[_c] call _fnc_weak;
private _early = count ([_vid] call _fnc_assault);
_a set ["weakSince", time - _weakWait - 1];
[_c] call _fnc_weak;
[_c] call _fnc_weak;
[_id, _early > 0, "not before its time is up"] call AIC_T_check;
[_id, count ([_vid] call _fnc_assault) == 0 && { (_village getOrDefault ["failReason", ""]) isEqualTo "strong" } && { (_fr get "task") isEqualTo "DEFEND" },
    format ["nobody else comes: it turns round (reason '%1', task %2)", _village getOrDefault ["failReason", ""], _fr get "task"]] call AIC_T_check;

// --- on the march while the scout looks ----------------------------------------------------------
{ _x set ["failedUntil", time + 9999] } forEach [_village, _town];
private _far = ["TpFar", [1500, -3500], 200, 3, east, false] call _fnc_obj;
private _near = ["TpNear", [-2500, 1300], 200, 3, east, false] call _fnc_obj;
private _fnc_unseen = {
    { private _o = _x; { _o set _x } forEach [["ownerTime", -1e6], ["reconTime", -1e6], ["reconContacts", 0], ["reconGroup", ""], ["estPower", 0]]; } forEach [_far, _near];
    _c set ["assaults", createHashMap];
    call _fnc_home;
    [_first, _basePos] call _fnc_put;
    { [_x, _basePos vectorAdd [0, 60, 0]] call _fnc_put } forEach [_squads select 2, _squads select 3];
    sleep 1;
    [_c] call AIC_fnc_updateGroups;
};
private _farId = _far get "id";
private _nearId = _near get "id";
_set set ["marchWhileScouting", false];
call _fnc_unseen;
private _plan = call _fnc_plan;
[_id, ([_plan, "RECON", _farId] call _fnc_count) == 1 && { ([_plan, "ATTACK", _farId] call _fnc_count) == 0 }, "setting off: a scout for the town nobody has seen, the others wait at home"] call AIC_T_check;
_set set ["marchWhileScouting", true];
call _fnc_unseen;
_plan = call _fnc_plan;
_n = [_plan, "ATTACK", _farId] call _fnc_count;
[_id, ([_plan, "RECON", _farId] call _fnc_count) == 1 && { _n >= 2 }, format ["on: a scout and %1 squads set out for it in the same plan", _n]] call AIC_T_check;
[_id, ([_plan, "ATTACK", _nearId] call _fnc_count) == 0, "a town close by is looked at first"] call AIC_T_check;

private _scout = ((_plan select { (_x get "task") == "RECON" && { (_x get "objective") == _farId } }) param [0, createHashMap]) getOrDefault ["group", grpNull];
private _march = (_plan select { (_x get "task") == "ATTACK" && { (_x get "objective") == _farId } }) apply { _x get "group" };
if (isNull _scout || { _march isEqualTo [] }) exitWith {};
private _sr = _scout call _fnc_rec;
{ _sr set _x } forEach [["task", "RECON"], ["objective", _farId], ["taskTime", time]];
{
    [_c, _x, "ATTACK", _far get "pos", _farId] call AIC_fnc_issueOrder;
    [_x, (_x call _fnc_rec) getOrDefault ["stagePos", _basePos]] call _fnc_put;
} forEach _march;
sleep 1;
[_c] call AIC_fnc_assaultCycle;
_a = [_farId] call _fnc_assault;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "STAGE" && { (_a getOrDefault ["stagingReason", ""]) isEqualTo "scouts" }, format ["all in place, the scout still looks: they wait (%1, '%2')", _a getOrDefault ["state", "-"], _a getOrDefault ["stagingReason", ""]]] call AIC_T_check;
_a set ["firstArrive", time - _scoutWait - 1];
[_c] call _fnc_scouts;
[_id, (_a getOrDefault ["state", ""]) isEqualTo "GO", format ["not for ever (%1)", _a getOrDefault ["state", "-"]]] call AIC_T_check;
// (a base just lost: the wait of its counter-attack is over, AIC_fnc_allocateForces)
call _fnc_unseen;
{ _sr set _x } forEach [["task", "RECON"], ["objective", _farId], ["taskTime", time]];
{
    [_c, _x, "ATTACK", _far get "pos", _farId, true] call AIC_fnc_issueOrder;
    [_x, (_x call _fnc_rec) getOrDefault ["stagePos", _basePos]] call _fnc_put;
} forEach _march;
sleep 1;
private _source = _far getOrDefault ["source", ""];
private _lostAt = time - 60;
{ _far set _x } forEach [["source", "BASE"], ["lostTime", _lostAt], ["scoutWait", [_lostAt, time + 60]]];
[_c] call AIC_fnc_assaultCycle;
_a = [_farId] call _fnc_assault;
private _still = _a getOrDefault ["stagingReason", ""];
_far set ["scoutWait", [_lostAt, time - 1]];
[_c] call AIC_fnc_assaultCycle;
[_id, _still isEqualTo "scouts" && { (_a getOrDefault ["state", ""]) isEqualTo "GO" }, format ["a lost base: they wait for the scout ('%1') only until its time is up (%2)", _still, _a getOrDefault ["state", "-"]]] call AIC_T_check;
_far set ["source", _source];
{ _far deleteAt _x } forEach ["lostTime", "scoutWait"];

// --- after a success ------------------------------------------------------------------------------
private _fnc_op = {
    params ["_main", "_supports"];
    _c set ["operationPause", -1];
    _c set ["operation", createHashMapFromArray [
        ["n", 1], ["main", _main], ["supports", _supports], ["place", _base get "id"], ["start", time],
        ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
    ]];
    [_c] call AIC_fnc_operationCycle
};
_village set ["owner", west];
private _op = [_vid, [_farId]] call _fnc_op;
[_id, (_op getOrDefault ["main", ""]) isEqualTo _farId, format ["the village is taken, the attack under way is the main attack now ('%1')", _op getOrDefault ["main", ""]]] call AIC_T_check;
_op = [_vid, []] call _fnc_op;
private _pause = (_c getOrDefault ["operationPause", -1]) - time;
// (+ 1: "time + 60" is rounded in the game's numbers, the difference can come out a hair above 60)
[_id, count _op == 0 && { _pause < AIC_OP_PAUSE_PRESS + 1 }, format ["nothing else under way: a pause of %1 s", round _pause]] call AIC_T_check;
_set set ["keepPressure", false];
_op = [_vid, [_farId]] call _fnc_op;
_pause = (_c getOrDefault ["operationPause", -1]) - time;
[_id, count _op == 0 && { _pause > AIC_OP_PAUSE_PRESS }, format ["setting off: %1 s", round _pause]] call AIC_T_check;
_set set ["keepPressure", true];

// the worn ones rest longer than the fresh ones
private _pair = [_squads select 4, _squads select 5];
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "ATTACK"], ["objective", _vid], ["taskPos", _vPos], ["taskTime", time - 60], ["staged", true], ["strength", [1, 0.5] select _forEachIndex], ["morale", 1]];
    [_x, _vPos vectorAdd [-150, 40 * _forEachIndex, 0]] call _fnc_put;
} forEach _pair;
[_c] call AIC_fnc_monitorOrders;
private _rest = _pair apply { round (((_x call _fnc_rec) getOrDefault ["consolidateUntil", time]) - time) };
[_id, (_rest select 0) > 0 && { (_rest select 1) > (_rest select 0) }, format ["they hold the place for %1 s, the worn ones for %2 s", _rest select 0, _rest select 1]] call AIC_T_check;
