/*
 * Name: AIC_fnc_groupLost
 * Description:
 *   One log line for a group that has no man left: its last task and
 *   objective, where it was, and what became of the vehicle it rode in or
 *   drove. Called by whoever notices first: the "Empty" event
 *   (AIC_fnc_groupEvent), or AIC_fnc_registerGroups, which drops the record
 *   of a group killed at one blow before the engine has taken the dead out of
 *   it. Record key "lost": the line, so it is written once.
 *
 * Parameters:
 *   0: SIDE    - side
 *   1: HASHMAP - the group's record
 *   2: GROUP   - the group (may be null)
 *
 * Returns:
 *   STRING - the line
 *
 * Example:
 *   [west, _rec, _group] call AIC_fnc_groupLost;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_side", sideUnknown, [sideUnknown]], ["_rec", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if ("lost" in _rec) exitWith {_rec get "lost"};
private _task = _rec getOrDefault ["task", ""];
private _obj = _rec getOrDefault ["objective", ""];
private _veh = objNull;
if (_task in ["TRANSPORT", "TRANSPORTED"]) then {
    _veh = _rec getOrDefault ["transportVeh", objNull];
    if (_task isEqualTo "TRANSPORTED") then {_task = format ["%1 to %2", _task, (_rec getOrDefault ["final", createHashMap]) getOrDefault ["task", "-"]]};
};
private _dead = if (isNull _group) then {[]} else {units _group};
private _pos = if (_dead isNotEqualTo []) then {
    if (isNull _veh) then {_veh = objectParent (_dead select 0)};
    getPosATL (_dead select 0)
} else {
    if (isNull _veh) then {_rec getOrDefault ["lastPos", []]} else {getPosATL _veh}
};
private _line = format ["%1: group %2 has nobody left: %3%4, %5at %6", _side, if (isNull _group) then {"-"} else {groupId _group}, _task,
    if (_obj isEqualTo "") then {""} else {format [" '%1'", _obj]},
    if (isNull _veh) then {""} else {format ["%1 %2, ", typeOf _veh, ["destroyed", "still there"] select (alive _veh)]},
    _pos apply {round _x}];
_rec set ["lost", _line];
[[_side] call AIC_fnc_getCommander, _rec, _group] call AIC_fnc_walkInLost;
[_line] call AIC_fnc_log;
_line
