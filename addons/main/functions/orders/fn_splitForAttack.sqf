/*
 * Name: AIC_fnc_splitForAttack
 * Description:
 *   Splits a big infantry squad into two fireteams as it nears its attack
 *   target (called by AIC_fnc_monitorOrders, which has checked the size, the
 *   distance and the cooldown). The original group keeps going straight in,
 *   the new team swings around one side through a flanking point and comes in
 *   from there. Only done when the squad is not in a fight right now and is
 *   clearly stronger than what is known at the target: threat clusters near
 *   it must have less than 75 % of the squad's power, so two weak teams are
 *   never fed into something the whole squad could only just handle.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - attacking squad
 *   2: HASHMAP - its group record
 *   3: ARRAY   - attack target
 *   4: STRING  - objective id ("" = none)
 *
 * Returns:
 *   BOOL - true if the squad was split
 *
 * Example:
 *   [_cmd, _group, _rec, _taskPos, _objId] call AIC_fnc_splitForAttack;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]],
    ["_target", [], [[]]],
    ["_objective", "", [""]]
];

if (!isServer || {count _rec == 0} || {count _target < 2}) exitWith {false};

// not in the middle of a fight
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};
private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
if ((_engaged isEqualType 0 && {(time - _engaged) < 60}) || {(behaviour _leader) isEqualTo "COMBAT"}) exitWith {false};

// clearly stronger than what is known there
private _threats = _cmd getOrDefault ["threats", []];
if !(_threats isEqualType []) then {_threats = []};
private _enemy = 0;
{
    if (_x isEqualType createHashMap && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _target) < 500}) then {
        private _p = _x getOrDefault ["power", 0];
        if (_p isEqualType 0) then {_enemy = _enemy + _p};
    };
} forEach _threats;
if (_enemy > 0.75 * (_rec getOrDefault ["power", 0])) exitWith {false};

// what AIC_fnc_splitGroup refuses anyway, before the cover search (a group
// on a headless client is never split)
if (!local _group || {_group getVariable ["AIC_noSplit", false]} || {(_rec getOrDefault ["teamId", 0]) > 0}) exitWith {false};
private _alive = (units _group) select {alive _x};
if (count _alive < 2 * AIC_TEAM_MIN_SIZE || {(_alive findIf {isPlayer _x || {!isNull objectParent _x}}) >= 0}) exitWith {false};

// a flanking point on dry land: evaluate both sides of the line of advance
private _dir = _target getDir _leader;
private _reach = (((_leader distance2D _target) * 0.8) min 450) max 200;
private _tEye = (AGLToASL [_target select 0, _target select 1, 0]) vectorAdd [0, 0, 2];
private _via = [];
private _bestScore = -1e9;
{
    private _p = _target getPos [_reach, _dir + _x];
    if (surfaceIsWater _p) then {continue};
    private _cand = [_p select 0, _p select 1, 0];
    private _score = random 1;
    private _covered = [_cand, 120, "forest + trees - 2*houses - 10*sea"] call AIC_fnc_bestPlace;
    if (_covered isNotEqualTo []) then {
        _cand = _covered;
        _score = _score + 30;
    };
    if (terrainIntersectASL [(AGLToASL _cand) vectorAdd [0, 0, 2], _tEye]) then {
        _score = _score + 15;
    };
    if ((_threats findIf {
        _x isEqualType createHashMap
        && {(_x getOrDefault ["pos", []]) isEqualType []}
        && {count (_x getOrDefault ["pos", []]) >= 2}
        && {((_x get "pos") distance2D _cand) < 600}
    }) >= 0) then {
        _score = _score - 100;
    };
    if (_score > _bestScore) then {
        _bestScore = _score;
        _via = _cand;
    };
} forEach [60, -60];
if (_via isEqualTo []) exitWith {false};

private _wasMarching = _group getVariable ["AIC_marching", false];
private _new = [_cmd, _group, 2] call AIC_fnc_splitGroup;
if (_new isEqualTo []) exitWith {false};

// splitting cleared the waypoints: same order again, straight in
[_cmd, _group, "ATTACK", _target, _objective, true] call AIC_fnc_issueOrder;

private _team = _new select 0;
_team setVariable ["AIC_attackVia", _via];
[_cmd, _team, "ATTACK", _target, _objective] call AIC_fnc_issueOrder;
// AIC_marching wasn't set on the new team, so setMarch(false) inside issueOrder
// exits early without re-enabling AUTOCOMBAT on its units
if (_wasMarching && {!(_team getVariable ["AIC_marching", false])}) then {
    private _teamUnits = (units _team) select {alive _x && {!isPlayer _x}};
    if (_teamUnits isNotEqualTo []) then {
        [_teamUnits, "batch", [["marchAutoCombat", false]]] call AIC_fnc_do;
    };
};

["%1: squad %2 splits for the attack, team %3 flanks via %4", [
    _cmd getOrDefault ["side", sideUnknown], groupId _group, groupId _team, _via apply {round _x}
]] call AIC_fnc_log;

true
