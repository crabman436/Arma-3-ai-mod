/*
    Function: AIC_fnc_garrisonPath

    Description:
        Pathfinding of a garrison's men who hold their spot. Pathfinding is
        one of the most expensive parts of a unit's AI, and a man in his
        window has nowhere to walk: AIC_fnc_monitorGarrison switches it off
        for each man on foot who reached his spot (setting
        "garrisonHoldPath", the leader keeps it), the man still turns, aims
        and shoots. Unit variable "AIC_pathOff" marks what AIC switched off,
        group variable "AIC_pathHeld" that some man of the group is held.

        On (this function with true) for every held man of the group:
          - when the group is engaged (AIC_fnc_groupEngaged: a sighting, a
            hit, fire nearby, a man killed), so the garrison can move,
          - on every new order and when the group leaves command
            (AIC_fnc_clearWaypoints, AIC_fnc_registerGroups),
          - before the group is handed to a headless client
            (AIC_fnc_hcBalance: disabled AI features may not survive the
            change of owner).
        Off again (AIC_fnc_monitorGarrison) once the group has been calm for
        AIC_PATH_CALM s, for the men still at their spot (unit variable
        "AIC_garrisonSpot"). Nobody is held while the group is on its way to
        a headless client (group variable "AIC_resettle", AIC_fnc_hcSettle).

    Parameters:
        0: GROUP  - the group
        1: BOOL   - true: pathfinding back on for the held men; false: off
                    for the given men
        2: ARRAY  - (with false) the men to hold
        3: BOOL   - (with true, optional) true to keep posted vehicles held
                    while releasing foot units, default false

    Returns:
        NUMBER - men / vehicles switched

    Example:
        [_group, true] call AIC_fnc_garrisonPath;
        [_group, false, [_unit]] call AIC_fnc_garrisonPath;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_on", true, [true]], ["_units", [], [[]]], ["_keepVehicles", false, [false]]];

if (isNull _group) exitWith { 0 };

if (_on) exitWith {
    // drivers held on a vehicle post (AIC_fnc_vehiclePostWatch) drive again
    // too, and the watcher ends: an engaged garrison's vehicles may have to
    // move, and a disabled AI feature may not survive a handover to a
    // headless client (AIC_fnc_monitorVehiclePosts sends them back once calm)
    private _releasedVehs = 0;
    if (!_keepVehicles) then {
        _group setVariable ["AIC_vehWatch", nil];
        private _drivers = (units _group) select { _x getVariable ["AIC_driveOff", false] };
        {
            private _v = objectParent _x;
            if (isNull _v) then {
                _x setVariable ["AIC_driveOff", nil];
                // (on foot he has kept his vehicle's speed of 0 too: AIC_fnc_attachGroupEHs, should its handler have missed him)
                [_x, "batch", [["enableAI", "MOVE"], ["forceSpeed", -1]]] call AIC_fnc_do;
            } else {
                [_v, _group] call AIC_fnc_releaseVehicle;
            };
        } forEach _drivers;
        _releasedVehs = count _drivers;
        // also release any held/slowed vehicle whose driver died or was never aboard
        private _vehs = [];
        {
            if (_x isEqualType objNull && { !isNull _x }) then { _vehs pushBackUnique _x; };
        } forEach (_group getVariable ["AIC_postedVehicles", []]);
        {
            private _ov = objectParent _x;
            if (!isNull _ov) then { _vehs pushBackUnique _ov; };
            private _av = assignedVehicle _x;
            if (!isNull _av) then { _vehs pushBackUnique _av; };
            private _dm = _x getVariable ["AIC_dismounted", objNull];
            if (!isNull _dm) then { _vehs pushBackUnique _dm; };
        } forEach (units _group);
        {
            if (_x getVariable ["AIC_vehHeld", false] || { _x getVariable ["AIC_vehSlow", false] }) then {
                [_x, _group] call AIC_fnc_releaseVehicle;
                _releasedVehs = _releasedVehs + 1;
            };
        } forEach _vehs;
    };
    // (by the men, not by the group's mark: one may have joined from another garrison)
    private _held = (units _group) select { _x getVariable ["AIC_pathOff", false] };
    if (_held isEqualTo [] && { !(_group getVariable ["AIC_pathHeld", false]) }) exitWith { _releasedVehs };
    _group setVariable ["AIC_pathHeld", nil];
    { _x setVariable ["AIC_pathOff", nil]; } forEach _held;
    // (one by one: enableAI / disableAI take a single unit)
    { [_x, "enableAI", "PATH"] call AIC_fnc_do; } forEach _held;
    (count _held) + _releasedVehs
};

// on its way to a headless client: switched off here it would be on again
// there, with the men noted as held (AIC_fnc_hcSettle; the next cycle holds them)
if (_group getVariable ["AIC_resettle", false]) exitWith { 0 };
private _leader = [_group, false] call AIC_fnc_groupLeader;
private _hold = _units select {
    alive _x && { _x isNotEqualTo _leader } && { isNull objectParent _x } && { !isPlayer _x }
    && { !(_x getVariable ["AIC_pathOff", false]) }
};
if (_hold isEqualTo []) exitWith { 0 };
{ _x setVariable ["AIC_pathOff", true]; } forEach _hold;
_group setVariable ["AIC_pathHeld", true];
{ [_x, "disableAI", "PATH"] call AIC_fnc_do; } forEach _hold;
count _hold
