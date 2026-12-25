// operations (AIC_fnc_operationCycle): one plan that lasts, a main attack, supports close to
// it, a reserve held back and sent where it goes well, called off when losses are too high
#include "\z\aic\addons\main\script_component.hpp"

private _id = "OPERATION";
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false]
]] call AIC_T_cmd;
private _base = [_c, _basePos, "OpBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
// a held village half way: the reserve waits there (the commander's own HQ is at the centre)
private _village = [_c, [800, 0] call AIC_T_at, "OpVillage", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_village set ["owner", west];
private _towns = [["OpMain", [1800, 0], 5], ["OpFlank", [1800, 1500], 3], ["OpFar", [-2500, 7000], 4]] apply {
    _x params ["_name", "_at", "_prio"];
    private _o = [_c, _at call AIC_T_at, _name, 200, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o
};
_towns params ["_main", "_flank", "_farTown"];
private _mid = _main get "id";
private _fid = _flank get "id";
private _far = _farTown get "id";
private _vid = _village get "id";
private _squads = [];
for "_i" from 0 to 23 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad); };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

// one step of the commander, as AIC_fnc_commanderCycle does it; the plan is carried out in the records
private _fnc_plan = {
    params [["_stance", "OFFENSIVE"]];
    { _x set ["ownerTime", time]; _x set ["reconTime", time]; _x set ["estPower", [20, 10, 20] select _forEachIndex]; } forEach _towns;
    _c set ["stance", _stance];
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _p = [_c] call AIC_fnc_allocateForces;
    {
        private _r = (_x get "group") call _fnc_rec;
        _r set ["task", _x get "task"];
        _r set ["objective", _x get "objective"];
        _r set ["taskPos", _x get "pos"];
        _r set ["taskTime", time];
    } forEach _p;
    _p
};
private _fnc_on = { params ["_oid"]; { private _r = _x call _fnc_rec; (_r getOrDefault ["task", ""]) == "ATTACK" && { (_r getOrDefault ["objective", ""]) == _oid } } count _squads };
private _fnc_reserve = { _squads select { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } };

// --- the plan -------------------------------------------------------------------------------
for "_i" from 1 to 6 do { call _fnc_plan; };
private _op = _c getOrDefault ["operation", createHashMap];
[_id, (_op getOrDefault ["main", ""]) == _mid && { (_op getOrDefault ["supports", []]) isEqualTo [_fid] }, format ["main attack on the important town, support on the one near it (%1, %2)", _op getOrDefault ["main", ""], _op getOrDefault ["supports", []]]] call AIC_T_check;
[_id, ([_mid] call _fnc_on) > ([_fid] call _fnc_on) && { ([_fid] call _fnc_on) > 0 } && { ([_far] call _fnc_on) == 0 }, format ["squads on the main attack %1, on the support %2, on the town far away %3", [_mid] call _fnc_on, [_fid] call _fnc_on, [_far] call _fnc_on]] call AIC_T_check;
private _res = call _fnc_reserve;
private _atVillage = { private _r = _x call _fnc_rec; (_r getOrDefault ["task", ""]) == "DEFEND" && { (_r getOrDefault ["objective", ""]) == _vid } } count _res;
[_id, count _res >= 2 && { count _res <= 6 } && { _atVillage == count _res }, format ["%1 squads are the reserve, %2 of them at the held village", count _res, _atVillage]] call AIC_T_check;

// it lasts: the other town scores higher now, the operation stays with its aim
_farTown set ["priority", 9];
call _fnc_plan;
[_id, ((_c get "operation") getOrDefault ["main", ""]) == _mid && { ([_far] call _fnc_on) == 0 }, "a better target elsewhere does not change the operation"] call AIC_T_check;
_farTown set ["priority", 4];

// --- the reserve goes where it goes well: the support is in its village ---------------------
private _in = _squads select { private _r = _x call _fnc_rec; (_r getOrDefault ["objective", ""]) == _fid };
{ { _x setPosATL ((_flank get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x); } forEach _in;
_c set ["assaults", createHashMap];
{
    private _a = [_c, _squads select 0, ([_c, _x] call AIC_fnc_getObjective) get "pos", _x] call AIC_fnc_assaultFor;
    _a set ["state", "GO"];
    _a set ["goTime", time];
    _a set ["contactTime", time];
} forEach [_mid, _fid];
call _fnc_plan;
_op = _c get "operation";
[_id, (_op getOrDefault ["reserveTo", ""]) == _fid, format ["the reserve is sent to the attack that goes well (%1)", _op getOrDefault ["reserveTo", ""]]] call AIC_T_check;
private _went = { private _r = _x call _fnc_rec; (_r getOrDefault ["task", ""]) == "ATTACK" && { (_r getOrDefault ["objective", ""]) == _fid } } count _res;
[_id, _went == count _res, format ["%1 of %2 reserve squads join it", _went, count _res]] call AIC_T_check;

// --- the main attack fails: the support that goes well takes over ----------------------------
_main set ["failedUntil", time + 600];
// (the old one lacked men and got the guard of the base, AIC_fnc_allocateForces)
{ (_c get "operation") set _x } forEach [["shortSince", time - 200], ["baseGives", true]];
call _fnc_plan;
[_id, ((_c get "operation") getOrDefault ["main", ""]) == _fid, "the main attack fails, the support becomes the main attack"] call AIC_T_check;
private _kept = ["shortSince", "baseGives"] select { _x in (_c get "operation") };
[_id, _kept isEqualTo [], format ["what the base gave was for the old one: it has its guard again (%1)", _kept]] call AIC_T_check;

// --- losses ----------------------------------------------------------------------------------
private _sent = _squads select { ((_x call _fnc_rec) getOrDefault ["task", ""]) == "ATTACK" };
// (two of eight lie badly wounded: they are missing in its attacks, the operation goes on)
private _down = [];
{ _down append ((units _x) select [0, 2]) } forEach _sent;
{ _x setVariable ["AIC_down", time] } forEach _down;
call _fnc_plan;
private _now = _c getOrDefault ["operation", createHashMap];
private _all = 0;
{ _all = _all + count _y } forEach (_now getOrDefault ["men", createHashMap]);
[_id, _down isNotEqualTo [] && { round ((_now getOrDefault ["lossShare", 0]) * _all) == count _down }, format ["%1 of %2 men lie badly wounded: they count as lost (%3)", count _down, _all, (_now getOrDefault ["lossShare", 0]) toFixed 2]] call AIC_T_check;
{ _x setVariable ["AIC_down", nil] } forEach _down;
{ { _x setDamage 1 } forEach ((units _x) select [0, 5]); } forEach _sent;
sleep 1;
[_c] call AIC_fnc_updateGroups;
call _fnc_plan;
private _end = _c getOrDefault ["operationEnd", []];
[_id, count (_c get "operation") == 0 && { (_end param [2, ""]) == "losses" }, format ["five of eight men lost: the operation is called off (%1)", _end]] call AIC_T_check;
[_c] call AIC_fnc_assaultCycle;
[_id, count (_c get "assaults") == 0 && { (_flank getOrDefault ["failReason", ""]) == "losses" }, format ["its assaults with it (%1 left, reason %2)", count (_c get "assaults"), _flank getOrDefault ["failReason", ""]]] call AIC_T_check;
private _new = (call _fnc_plan) select { (_x get "task") == "ATTACK" };
[_id, count (_c get "operation") == 0 && { _new isEqualTo [] }, format ["and no new attack while the army recovers (%1)", count _new]] call AIC_T_check;
[_id, (call _fnc_reserve) isEqualTo [], "nobody is held back as reserve any more"] call AIC_T_check;

// --- success, then the next one ----------------------------------------------------------------
_c set ["operationPause", -1];
{ _x deleteAt "failedUntil" } forEach _towns;
call _fnc_plan;
private _first = (_c get "operation") getOrDefault ["main", ""];
([_c, _first] call AIC_fnc_getObjective) set ["owner", west];
call _fnc_plan;
_end = _c getOrDefault ["operationEnd", []];
[_id, _first != "" && { (_end param [2, ""]) == "taken" } && { count (_c get "operation") == 0 }, format ["the place is taken: the operation is over (%1)", _end]] call AIC_T_check;
_c set ["operationPause", -1];
call _fnc_plan;
private _second = (_c get "operation") getOrDefault ["main", ""];
[_id, _second != "" && { _second != _first }, format ["the next one has another aim (%1)", _second]] call AIC_T_check;

// --- nobody sets out ---------------------------------------------------------------------------
private _op2 = _c get "operation";
_op2 set ["men", createHashMap];
_op2 set ["start", time - AIC_OP_STALE - 5];
private _scout = (values (_c get "groupData")) select 0;
private _keep = [_scout get "task", _scout get "objective"];
_scout set ["task", "RECON"]; _scout set ["objective", _second];
[_c] call AIC_fnc_operationCycle;
private _waits = ((_c get "operation") getOrDefault ["main", ""]) == _second;
_scout set ["task", _keep select 0]; _scout set ["objective", _keep select 1];
// (an order takes its time to reach a squad: AIC_fnc_queueOrder)
_op2 set ["waitFrom", time - AIC_OP_STALE - 5];
_op2 set ["men", createHashMap];
private _told = _squads select (_squads findIf { ({ alive _x } count units _x) > 0 });
_c set ["orderQueue", [[time + 60, _told, "ATTACK", ([_c, _second] call AIC_fnc_getObjective) get "pos", _second, false, 0, time]]];
[_c] call AIC_fnc_operationCycle;
[_id, ((_c get "operation") getOrDefault ["main", ""]) == _second, "it waits for an order that is still on its way to a squad"] call AIC_T_check;
_c set ["orderQueue", []];
_op2 set ["waitFrom", time - AIC_OP_STALE - 5];
_op2 set ["men", createHashMap];
_op2 set ["supports", []];
[_c] call AIC_fnc_operationCycle;
_end = _c getOrDefault ["operationEnd", []];
[_id, _waits && { (_end param [1, ""]) == _second } && { (_end param [2, ""]) == "stalled" }, format ["it waits for a scout who is on his way (%1), without one it is given up (%2)", _waits, _end]] call AIC_T_check;

// --- off ---------------------------------------------------------------------------------------
(_c get "settings") set ["operations", false];
call _fnc_plan;
[_id, count (_c get "operation") == 0, "setting off: no operation"] call AIC_T_check;
