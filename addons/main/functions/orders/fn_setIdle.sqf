/*
    Function: AIC_fnc_setIdle

    Description:
        Resets a group record back to task "IDLE" and clears all transient
        task, assault, garrison, supply, and airfield turnaround fields
        (server only). Takes the group off the march (AIC_fnc_setMarch) and
        optionally clears its waypoints (AIC_fnc_clearWaypoints).

    Parameters:
        0: HASHMAP - group record
        1: BOOL    - (optional) clear waypoints of the group first, default false

    Returns:
        BOOL - true if the record was reset

    Example:
        [_rec] call AIC_fnc_setIdle;
        [_rec, true] call AIC_fnc_setIdle;
*/

params [
    ["_rec", createHashMap, [createHashMap]],
    ["_clearWp", false, [false]]
];

if (!isServer || { count _rec == 0 }) exitWith { false };

private _grp = _rec getOrDefault ["group", grpNull];
if (_grp isEqualType grpNull && { !isNull _grp }) then {
    if (_clearWp) then { [_grp] call AIC_fnc_clearWaypoints; };
    [_grp, false] call AIC_fnc_setMarch;
};

_rec set ["task", "IDLE"];
_rec set ["taskPos", []];
_rec set ["taskTime", time];
_rec set ["objective", ""];
_rec set ["stuckCount", 0];
_rec set ["staged", false];
_rec set ["stagePos", []];
_rec set ["overwatch", false];
_rec set ["assaultRole", ""];
_rec set ["garrisonToken", -1];
_rec set ["garrisonDone", false];
_rec set ["defendPost", []];
_rec set ["defendPostR", 0];
_rec set ["vehPosts", false];
_rec set ["supplyTarget", objNull];
_rec set ["supplyWp", -1];
_rec set ["supplyArrive", -1];
_rec set ["airfield", -1];
_rec set ["turnaround", -1];
_rec set ["rallyObj", ""];
_rec set ["rallyHq", false];
_rec set ["reconArrive", -1];

true
