/*
 * Name: AIC_fnc_placeAttacked
 * Description:
 *   Is a place of ours under attack, so that help for it is urgent? It is
 *   fought over (no owner, ours before), or it is ours and its alarm was raised
 *   less than AIC_ALARM_TIME s ago (AIC_fnc_raiseAlarm), or enemies are known
 *   within AIC_OBJ_THREAT_RANGE m of its edge. Not one that is given up on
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
if (([_cmd, _id] call AIC_fnc_alarmPos) isNotEqualTo []) exitWith {true};
if (_alarmOnly) exitWith {false};
private _pos = _obj getOrDefault ["pos", []];
count _pos >= 2 && {([_cmd, _pos, (_obj getOrDefault ["radius", 300]) + AIC_OBJ_THREAT_RANGE] call AIC_fnc_nearestThreat) isNotEqualTo []}
