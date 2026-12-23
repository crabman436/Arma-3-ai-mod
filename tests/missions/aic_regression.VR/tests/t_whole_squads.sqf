// squads that split for an attack are whole again for the next one (setting "wholeSquads"). Two halves 300 m
// apart in a town just taken, one still walks in, the other holds it: one squad before the hold ends
// (AIC_fnc_teamCycle). Not with the setting off, right after the capture, in a fight, too far apart, with two
// different orders on their way, or when only one is of the reserve. The half whose next order waits takes the
// other one in. The planner (AIC_fnc_allocateForces) sends full squads before nearer halves, and never one half
// without the other near by; a half whose other half is dead or busy goes alone, it is not kept waiting.
// Not in here: the squads that join an attack later (garrisons on, OFFENSIVE)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WHOLE";
private _c = [west, [
    ["wholeSquads", true], ["dynamicSquads", true], ["cacheDistance", 0], ["manageGarrisons", false], ["manageDynSim", false], ["reserveRatio", 0],
    ["useRecon", false], ["useMorale", false], ["operations", false], ["jevEnabled", false], ["orderDelay", 1], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [-2500, 0] call AIC_T_at;
private _town = [_c, _pos, "WholeTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _tid = _town get "id";
private _next = [_c, [2000, 0] call AIC_T_at, "WholeNext", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_next set ["owner", east];
private _nid = _next get "id";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_men = { { alive _x } count (units _this) };
private _fnc_put = { params ["_g", "_at"]; { _x setPosATL (_at getPos [3 * _forEachIndex, 0]) } forEach (units _g) };

// a squad of eight in two halves: one holds the town, the other one is on its way in
private _fnc_pair = {
    private _g = [west, _pos, 8] call AIC_T_squad;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    private _t = ([_c, _g, 2, (units _g) select [4, 4], true] call AIC_fnc_splitGroup) param [0, grpNull];
    [_g, _t]
};
private _fnc_ready = { // both as they are a minute after the capture, their teams apart since a moment ago
    params ["_g", "_t"];
    _set set ["wholeSquads", true];
    { _town set _x } forEach [["owner", west], ["takenTime", time - 60]];
    { _c set _x } forEach [["orderQueue", []], ["knownEnemies", []], ["threats", []]];
    _c deleteAt "orderQueueIndex";
    [_g, _pos getPos [100, 270]] call _fnc_put;
    [_t, _pos getPos [200, 90]] call _fnc_put;
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["objective", _tid], ["taskPos", +_pos], ["taskTime", time - 100], ["lastEngaged", -1e6], ["teamTime", time - 40], ["brokenUntil", -1], ["staged", false]];
        { _r deleteAt _x } forEach ["opReserve", "briefed", "consolidateUntil", "recover", "rejoin"];
    } forEach [_g, _t];
    (_g call _fnc_rec) set ["task", "DEFEND"];
    (_g call _fnc_rec) set ["consolidateUntil", time + 120];
    (_t call _fnc_rec) set ["task", "ATTACK"];
};
private _fnc_queue = { // an order on its way to this group
    params ["_g", "_oid"];
    (_c get "orderQueue") pushBack [time + 100, _g, "ATTACK", ([_c, _oid] call AIC_fnc_getObjective) get "pos", _oid, false, (_g call _fnc_rec) get "taskTime", time];
};

(call _fnc_pair) params ["_a", "_b"];
if (isNull _b) exitWith { [_id, false, "setup: a squad in two halves"] call AIC_T_check };
[_id, _a call _fnc_men == 4 && { _b call _fnc_men == 4 } && { ((_a call _fnc_rec) getOrDefault ["teamId", 0]) > 0 }, "setup: a squad in two halves"] call AIC_T_check;
{
    _x params ["_what", "_change"];
    [_a, _b] call _fnc_ready;
    call _change;
    private _n = [_c] call AIC_fnc_teamCycle;
    sleep 0.5;
    [_id, _n == 0 && { _a call _fnc_men == 4 } && { _b call _fnc_men == 4 }, format ["%1: they stay two (%2 merges, %3 and %4 men)", _what, _n, _a call _fnc_men, _b call _fnc_men]] call AIC_T_check;
} forEach [
    ["setting off", { _set set ["wholeSquads", false] }],
    ["just taken", { _town set ["takenTime", time - AIC_TEAM_TAKEN_APART + 10] }],
    ["not taken yet", { _town set ["owner", east] }],
    ["one is in a fight", { (_b call _fnc_rec) set ["lastEngaged", time - 20] }],
    ["one is still 700 m away", { [_b, _pos getPos [600, 90]] call _fnc_put }],
    ["one is of the reserve", { (_b call _fnc_rec) set ["opReserve", true] }],
    ["two different orders on their way", { [_a, _nid] call _fnc_queue; [_b, _tid] call _fnc_queue }]
];

[_a, _b] call _fnc_ready;
private _told = [3, time - 30, _tid];
(_b call _fnc_rec) set ["briefed", _told];
private _until = (_a call _fnc_rec) get "consolidateUntil";
private _n = [_c] call AIC_fnc_teamCycle;
sleep 1;
[_id, _n == 1 && { _a call _fnc_men == 8 } && { ((_a call _fnc_rec) get "task") isEqualTo "DEFEND" },
    format ["a minute after the capture, 300 m apart, one walks in and one holds: one squad (%1 merge, %2 men, %3)", _n, _a call _fnc_men, (_a call _fnc_rec) get "task"]] call AIC_T_check;
[_id, ((_a call _fnc_rec) getOrDefault ["briefed", []]) isEqualTo _told && { ((_a call _fnc_rec) getOrDefault ["consolidateUntil", -1]) == _until },
    format ["it knows what its other half was told (%1) and holds no longer than before", (_a call _fnc_rec) getOrDefault ["briefed", []]]] call AIC_T_check;

(call _fnc_pair) params ["_d", "_e"];
[_d, _e] call _fnc_ready;
[_e, _nid] call _fnc_queue;
_n = [_c] call AIC_fnc_teamCycle;
sleep 1;
[_id, _n == 1 && { _e call _fnc_men == 8 } && { (hashValue _e) in ([_c] call AIC_fnc_queuedGroups) },
    format ["the half with an order on its way takes the other in, the order is still there (%1 merge, %2 men)", _n, _e call _fnc_men]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units _x) } forEach [_a, _b, _d, _e];
sleep 0.5;

// --- the planner ---------------------------------------------------------------------------------------
_c set ["orderQueue", []];
_c deleteAt "orderQueueIndex";
private _fnc_new = { // squads of this many men, this far from the next place
    params ["_count", "_size", "_dist"];
    private _list = [];
    for "_i" from 1 to _count do { _list pushBack ([west, (_next get "pos") getPos [_dist, 262 + 4 * _i], _size] call AIC_T_squad) };
    _list
};
private _fnc_known = {
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
};
private _fnc_sent = { // who is sent there, with so much of the enemy thought to be there
    params ["_on", "_enemy"];
    _set set ["wholeSquads", _on];
    { _next set _x } forEach [["estPower", _enemy], ["ownerTime", time], ["reconTime", time], ["failedUntil", -1]];
    _c set ["stance", "BALANCED"];
    _c set ["assaults", createHashMap];
    { _y set ["task", "IDLE"]; _y set ["objective", ""]; _y set ["taskTime", time - 1000] } forEach _gd;
    [_c] call AIC_fnc_scoreObjectives;
    (([_c] call AIC_fnc_allocateForces) select { (_x get "task") isEqualTo "ATTACK" && { (_x get "objective") isEqualTo _nid } }) apply { _x get "group" }
};
private _fnc_clear = { { { deleteVehicle _x } forEach (units _x) } forEach _this; sleep 0.5 };

private _full = [3, 8, 3000] call _fnc_new;
private _weak = [6, 4, 2000] call _fnc_new;
call _fnc_known;
private _off = [false, 2] call _fnc_sent;
private _on = [true, 2] call _fnc_sent;
[_id, _off isNotEqualTo [] && { (_off - _weak) isEqualTo [] }, format ["setting off: the nearest go, %1 squads of four", count _off]] call AIC_T_check;
[_id, _on isNotEqualTo [] && { (_on - _full) isEqualTo [] }, format ["with it %1 full squads go, from 1 km farther away", count _on]] call AIC_T_check;
_full call _fnc_clear;
_on = [true, 2] call _fnc_sent;
[_id, _on isNotEqualTo [] && { (_on - _weak) isEqualTo [] }, format ["no full squad left: %1 squads of four go", count _on]] call AIC_T_check;
_weak call _fnc_clear;

// three full squads in front, one in two halves behind them: for some strength of the enemy one half is enough
_full = [3, 8, 2000] call _fnc_new;
private _halves = [2, 4, 2600] call _fnc_new;
call _fnc_known;
{ (_x call _fnc_rec) set ["teamId", 901] } forEach _halves;
private _fnc_torn = { // [times one half goes, times both go], over all strengths
    private _r = [0, 0];
    for "_e" from 2 to 20 step 0.5 do {
        private _k = count (([_this, _e] call _fnc_sent) arrayIntersect _halves);
        if (_k > 0) then { _r set [_k - 1, (_r select (_k - 1)) + 1] };
    };
    _r
};
_off = false call _fnc_torn;
_on = true call _fnc_torn;
[_id, (_off select 0) > 0, format ["setting off: one half goes without the other for some strengths of the enemy ([one, both]: %1)", _off]] call AIC_T_check;
[_id, (_on select 0) == 0 && { (_on select 1) > 0 }, format ["with it never one without the other (%1)", _on]] call AIC_T_check;
private _other = _halves select 1;
(_other call _fnc_rec) set ["consolidateUntil", time + 1000];
_on = true call _fnc_torn;
[_id, (_on select 0) > 0, format ["the other half still holds a place: this one goes alone (%1)", _on]] call AIC_T_check;
(_other call _fnc_rec) deleteAt "consolidateUntil";
{ _x setDamage 1 } forEach (units _other);
sleep 1;
_on = true call _fnc_torn;
[_id, (_on select 0) > 0, format ["the other half is dead: this one goes alone (%1)", _on]] call AIC_T_check;
(_full + _halves) call _fnc_clear;
