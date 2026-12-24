// a feint (AIC_fnc_feintCycle): while the main attack is on its way two squads show themselves at
// another enemy place, fire at it and do not go in; the enemy's planner sends men there; it ends
// with the operation, with losses, and there is one per operation. With nobody else to spare the
// reserve sends some, also to a place of the plan nobody attacks
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FEINT";
private _set = [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 0.5], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false],
    ["blockAssaults", false], ["feints", true]
];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
private _fnc_obj = {
    params ["_cmd", "_name", "_at", "_owner"];
    private _o = [_cmd, _at call AIC_T_at, _name, 200, 2, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _main = [_c, "FtMain", [2500, 1500], east] call _fnc_obj;
private _close = [_c, "FtClose", [2000, 700], east] call _fnc_obj; // too near to the main attack
private _other = [_c, "FtOther", [2500, -1500], east] call _fnc_obj;
private _village = [_c, "FtVillage", [1700, -1500], west] call _fnc_obj;
private _eMain = [_e, "FtMainE", [2500, 1500], east] call _fnc_obj;
private _eOther = [_e, "FtOtherE", [2500, -1500], east] call _fnc_obj;
private _squads = [];
// (squads as the game has them: riflemen without a scope do not fire that far)
for "_i" from 0 to 4 do { _squads pushBack ([west, [1700, -1560 + _i * 30] call AIC_T_at, 8] call AIC_T_realSquad) };
private _attack = [west, [1500, 1500] call AIC_T_at, 8] call AIC_T_squad;
private _theirs = [];
// (a garrison at the place the main attack goes for, a reserve half way)
for "_i" from 0 to 2 do { _theirs pushBack ([east, [2600, 1400 + _i * 40] call AIC_T_at, 8] call AIC_T_squad) };
for "_i" from 0 to 2 do { _theirs pushBack ([east, [2700, -100 + _i * 40] call AIC_T_at, 8] call AIC_T_squad) };
{ { _x disableAI "TARGET"; _x disableAI "AUTOTARGET" } forEach units _x } forEach _theirs;
sleep 0.5;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups; [_x, true] call AIC_fnc_garrisonCycle } forEach [_c, _e];
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    private _r = _x call _fnc_rec;
    _r set ["task", "DEFEND"]; _r set ["objective", _village get "id"]; _r set ["taskPos", _village get "pos"]; _r set ["home", _village get "id"]; _r set ["taskTime", time - 1000];
} forEach _squads;
{ (_attack call _fnc_rec) set _x } forEach [["task", "ATTACK"], ["objective", _main get "id"], ["taskPos", _main get "pos"], ["taskTime", time]];
[_c] call AIC_fnc_garrisonStatus;
private _fnc_op = {
    params ["_n", "_men"];
    _c set ["operation", createHashMapFromArray [
        ["n", _n], ["main", _main get "id"], ["supports", []], ["place", _village get "id"], ["start", time],
        ["men", createHashMapFromArray [[_main get "id", _men]]], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
    ]];
};

// --- nobody is on his way to the main attack yet --------------------------------------------
[1, []] call _fnc_op;
[_id, count ([_c] call AIC_fnc_feintCycle) == 0, "no feint before anybody set out for the main attack"] call AIC_T_check;

[1, units _attack] call _fnc_op;
// (they were still on the march to the village)
{ [_x, true] call AIC_fnc_setMarch } forEach _squads;
private _f = [_c] call AIC_fnc_feintCycle;
private _groups = _f getOrDefault ["groups", []];
[_id, (_f getOrDefault ["target", ""]) isEqualTo (_other get "id") && { count _groups == AIC_FEINT_GROUPS }, format ["%1 squads feint at '%2', not at the place next to the main attack", count _groups, _f getOrDefault ["target", ""]]] call AIC_T_check;
if (_groups isEqualTo []) exitWith {};
[_id, !([_c, _groups select 0, "DEFEND", _village get "pos", _village get "id"] call AIC_fnc_issueOrder) && { (([_c] call AIC_fnc_availableGroups) apply { _x param [0, grpNull] }) arrayIntersect _groups isEqualTo [] },
    "the planner leaves them alone"] call AIC_T_check;

[_id, (_groups findIf { _x getVariable ["AIC_marching", false] }) < 0 && { (_groups findIf { ((units _x) findIf { !(_x checkAIFeature "AUTOCOMBAT") }) >= 0 }) < 0 },
    "their march is over: they react to the enemy as usual"] call AIC_T_check;

// --- they show themselves -------------------------------------------------------------------
AIC_T_feintShots = 0;
{ { _x addEventHandler ["Fired", { params ["_man"]; AIC_T_feintShots = AIC_T_feintShots + 1; _man setVariable ["AIC_T_fired", true] }] } forEach units _x } forEach _groups;
private _t0 = time;
private _shown = -1;
private _closest = 1e9;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    _f = [_c] call AIC_fnc_feintCycle;
    if (_shown < 0 && { (_f getOrDefault ["state", ""]) isEqualTo "SHOW" }) then { _shown = time };
    { { _closest = _closest min (_x distance2D (_other get "pos")) } forEach units _x } forEach _groups;
    time - _t0 > 420 || { count _f == 0 } || { _shown >= 0 && { time - _shown > 60 } }
};
[_id, _shown >= 0, format ["they are there after %1 s", round (_shown - _t0)]] call AIC_T_check;
private _firing = _groups apply { { _x getVariable ["AIC_T_fired", false] } count units _x };
[_id, AIC_T_feintShots > 30 && { selectMin _firing >= 4 }, format ["they fire at the place (%1 shots in a minute, by %2 men of 8 each)", AIC_T_feintShots, _firing]] call AIC_T_check;
[_id, _closest > 500, format ["and stay well away from it (nearest %1 m from the middle, radius 200)", round _closest]] call AIC_T_check;

// --- what the enemy makes of it: his planner without and with the feint ---------------------
private _fnc_theirs = {
    params ["_seen"];
    _e set ["knownEnemies", _seen];
    _e set ["stance", "DEFENSIVE"];
    [_e] call AIC_fnc_clusterThreats;
    [_e] call AIC_fnc_scoreObjectives;
    [_e] call AIC_fnc_garrisonStatus;
    private _plan = [_e] call AIC_fnc_allocateForces;
    diag_log text format ["AIC_TEST|%1|INFO|his plan: %2, threats %3, his squads %4", _id, _plan apply { [groupId (_x get "group"), _x get "task", _x get "objective"] },
        (_e get "threats") apply { [_x get "pos", _x get "power"] }, (values (_e get "groupData")) apply { [_x get "task", _x getOrDefault ["home", ""], _x get "power"] }];
    { (_x get "objective") isEqualTo (_eOther get "id") } count _plan
};
private _without = [[]] call _fnc_theirs;
private _seen = _groups apply {
    createHashMapFromArray [["pos", getPosATL leader _x], ["power", (_x call _fnc_rec) getOrDefault ["power", 8]], ["lastSeen", time], ["type", "INF"], ["airborne", false], ["group", _x], ["count", count units _x]]
};
private _with = [_seen] call _fnc_theirs;
[_id, _with > _without, format ["the enemy sends %1 squads there, %2 without the feint", _with, _without]] call AIC_T_check;

// --- it ends with the operation, one each ---------------------------------------------------
[_c] call AIC_fnc_feintCycle;
private _op = _c get "operation";
_c set ["operation", createHashMap];
_f = [_c] call AIC_fnc_feintCycle;
private _tasks = _groups apply { private _r = _x call _fnc_rec; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] };
[_id, count _f == 0 && { (_tasks findIf { _x isNotEqualTo ["DEFEND", _village get "id"] }) < 0 }, format ["the operation is over: they go home (%1)", _tasks]] call AIC_T_check;
_c set ["operation", _op];
[_id, count ([_c] call AIC_fnc_feintCycle) == 0, "one feint an operation"] call AIC_T_check;

// --- losses, and the setting ----------------------------------------------------------------
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_garrisonStatus;
[2, units _attack] call _fnc_op;
_f = [_c] call AIC_fnc_feintCycle;
private _second = _f getOrDefault ["groups", []];
private _men = +(_f getOrDefault ["men", []]);
// (one dead man, the others badly wounded: AIC_fnc_manHit marks them so)
private _hit = _men select [0, ceil (count _men * 0.4)];
{ if (_forEachIndex == 0) then { _x setDamage 1 } else { _x setVariable ["AIC_down", time] } } forEach _hit;
sleep 1;
[_c] call AIC_fnc_updateGroups;
_f = [_c] call AIC_fnc_feintCycle;
[_id, _second isNotEqualTo [] && { count _f == 0 }, format ["%1 of %2 men lost, %3 of them dead, the others badly wounded: the feint is broken off", count _hit, count _men, { !alive _x } count _hit]] call AIC_T_check;
{ _x setDamage 1 } forEach _hit;
sleep 1;

// --- everybody is in the reserve, and the plan names both places ------------------------------
[_c] call AIC_fnc_updateGroups;
private _left = _squads select { { alive _x } count units _x >= 6 };
_left pushBack ([west, [1700, -1410] call AIC_T_at, 8] call AIC_T_squad);
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _village get "id"], ["taskPos", _village get "pos"], ["home", _village get "id"], ["taskTime", time - 1000], ["opReserve", true]];
} forEach _left;
[_c] call AIC_fnc_garrisonStatus;
[4, units _attack] call _fnc_op;
(_c get "operation") set ["supports", [_other get "id"]];
(_c get "operation") set ["reserveTo", _main get "id"];
[_id, count ([_c] call AIC_fnc_feintCycle) == 0, "the reserve is sent in: nobody of it goes on a feint"] call AIC_T_check;
(_c get "operation") set ["reserveTo", ""];
(_c get "operation") set ["men", createHashMapFromArray [[_main get "id", units _attack], [_other get "id", units _attack]]];
[_id, count ([_c] call AIC_fnc_feintCycle) == 0, "no feint at a place that is attacked"] call AIC_T_check;
(_c get "operation") set ["men", createHashMapFromArray [[_main get "id", units _attack]]];
_f = [_c] call AIC_fnc_feintCycle;
private _third = _f getOrDefault ["groups", []];
[_id, count _left >= 3 && { count _third == (floor (count _left / AIC_FEINT_RESERVE)) min AIC_FEINT_GROUPS } && { (_f getOrDefault ["target", ""]) isEqualTo (_other get "id") } && { (_third findIf { (_x call _fnc_rec) getOrDefault ["opReserve", false] }) < 0 },
    format ["%1 of %2 squads of the reserve feint at '%3', which nobody attacks", count _third, count _left, _f getOrDefault ["target", ""]]] call AIC_T_check;
_c set ["assaults", createHashMapFromArray [[_other get "id", createHashMapFromArray [["state", "STAGE"]]]]];
{ _x setCombatMode "RED" } forEach _third; // (as when they have fired)
_f = [_c] call AIC_fnc_feintCycle;
[_id, count _f == 0 && { _third isNotEqualTo [] } && { (_third findIf { !((_x call _fnc_rec) getOrDefault ["opReserve", false]) || { ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "FEINT" } }) < 0 },
    "a real attack goes there: the feint ends, they are the reserve again"] call AIC_T_check;
[_id, _third isNotEqualTo [] && { (_third findIf { combatMode _x != "YELLOW" }) < 0 }, format ["and no longer fire at will (%1)", _third apply { combatMode _x }]] call AIC_T_check;
_c set ["assaults", createHashMap];
[3, units _attack] call _fnc_op;
(_c get "settings") set ["feints", false];
[_id, count ([_c] call AIC_fnc_feintCycle) == 0, "setting off: no feint"] call AIC_T_check;
AIC_T_feintShots = nil;
