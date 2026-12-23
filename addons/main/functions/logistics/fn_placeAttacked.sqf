/*
 * Name: AIC_fnc_placeAttacked
 * Description:
 *   Is a place of ours under attack, so that help for it is urgent? It is
 *   fought over (no owner, ours before), or it is ours and its alarm was raised
 *   less than AIC_ALARM_TIME s ago (AIC_fnc_raiseAlarm), or enemies are known
 *   within AIC_OBJ_THREAT_RANGE m of its edge. In one taken less than
 *   AIC_SECURE_TIME s ago the last men of the enemy may still sit in the houses: there
 *   only enemies outside its radius count, and no aircraft. Not one that is given up on
 *   purpose (objective "givenUntil"). The same as AIC_fnc_queueOrder takes for
 *   an order by radio.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id
 *   2: BOOL    - (optional) only by its owner and its alarm, without looking for
 *                enemies (cheap, for all places), default false
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _objective] call AIC_fnc_placeAttacked) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_id", "", [""]], ["_alarmOnly", false, [false]]];

if (count _cmd == 0 || {_id isEqualTo ""}) exitWith {false};
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj == 0 || {(_obj getOrDefault ["givenUntil", -1]) > time}) exitWith {false};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _owner = _obj getOrDefault ["owner", sideUnknown];
if (_owner isEqualTo sideUnknown) exitWith {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side};
if (_owner isNotEqualTo _side) exitWith {false};
private _pos = _obj getOrDefault ["pos", []];
if (count _pos < 2) exitWith {false};
private _radius = _obj getOrDefault ["radius", 300];
// (the men it was taken from are no attack on it)
private _inner = [-1, _radius] select ((time - (_obj getOrDefault ["takenTime", -1e6])) < AIC_SECURE_TIME);
private _alarm = [_cmd, _id] call AIC_fnc_alarmPos;
if (_alarm isNotEqualTo [] && {(_alarm distance2D _pos) > _inner}) exitWith {true};
if (_alarmOnly) exitWith {false};
if (_inner < 0) exitWith {([_cmd, _pos, _radius + AIC_OBJ_THREAT_RANGE] call AIC_fnc_nearestThreat) isNotEqualTo []};
(((_cmd getOrDefault ["threats", []]) + (_cmd getOrDefault ["knownEnemies", []])) findIf {
    private _p = if (_x isEqualType createHashMap) then {_x getOrDefault ["pos", []]} else {[]};
    count _p >= 2 && {(_p distance2D _pos) > _inner} && {(_p distance2D _pos) < _radius + AIC_OBJ_THREAT_RANGE}
        && {!((_x getOrDefault ["airborne", false]) isEqualTo true)} && {(_x getOrDefault ["groundPower", 1]) > 0}
}) >= 0
