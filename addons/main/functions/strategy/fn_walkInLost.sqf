/*
 * Name: AIC_fnc_walkInLost
 * Description:
 *   Notes that a squad broke or died on its way into a place that was thought
 *   empty (objective "walkIn"; setting "carefulWalkIns"). Until a scout has
 *   looked at the place and seen nobody, at most AIC_EST_HALF_LIFE s, it is no
 *   place for one squad any more (objective "walkInLost", AIC_fnc_buildTargets):
 *   the next squad does not follow the first one alone. Called when a squad
 *   breaks (AIC_fnc_updateGroups, before it gets the order to fall back) and
 *   when nobody is left of it (AIC_fnc_groupLost).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the group's record
 *   2: GROUP   - the group (may be null)
 *
 * Returns:
 *   BOOL - noted
 *
 * Example:
 *   [_cmd, _rec, _group] call AIC_fnc_walkInLost;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "carefulWalkIns"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
private _task = _rec getOrDefault ["task", ""];
if (_task isEqualTo "TRANSPORTED") then {_task = (_rec getOrDefault ["final", createHashMap]) getOrDefault ["task", ""]};
if (_task isNotEqualTo "ATTACK") exitWith {false};
private _id = _rec getOrDefault ["objective", ""];
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj == 0 || {!((_obj getOrDefault ["walkIn", false]) isEqualTo true)}) exitWith {false};
_obj set ["walkInLost", time];
["%1: %2 did not get to '%3', thought empty: no other squad follows it alone", [
    _cmd getOrDefault ["side", sideUnknown], if (isNull _group) then {"a squad"} else {groupId _group}, _id
]] call AIC_fnc_log;
true
