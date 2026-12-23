/*
    Function: AIC_fnc_dismountCarrier

    Description:
        Gets a group out of a vehicle that belongs to another group (server
        only). The one place that does so. Nobody jumps from a flying
        helicopter that still has a pilot: it can be told to land instead,
        and the caller tries again. A group that has nobody aboard does not
        make it land; forced, it no longer belongs to it. Otherwise only a stopped vehicle or a
        landed helicopter is left, unless the caller forces it. Forced out of
        an aircraft still in the air that nobody flies (pilot dead,
        destroyed), the men bail out by parachute (AIC_fnc_paradrop) when it
        is at least AIC_PARA_MIN_HEIGHT / 2 up, else they stay aboard.
        Cargo groups of a running ride are handled by AIC_fnc_transportCycle,
        which calls this.

    Parameters:
        0: GROUP  - group to get out
        1: OBJECT - the vehicle it sits in
        2: BOOL   - (optional) tell a flying helicopter to land, default
                    false (false when its crew is busy with another ride)
        3: BOOL   - (optional) leave a moving ground vehicle, or a helicopter
                    going down without a pilot, default false

    Returns:
        BOOL - true if units were ordered out

    Example:
        [_group, _heli, true] call AIC_fnc_dismountCarrier;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_carrier", objNull, [objNull]],
    ["_land", false, [false]],
    ["_force", false, [false]]
];

if (!isServer) exitWith { false };
if (isNull _group || { isNull _carrier }) exitWith { false };

private _landed = [_carrier] call AIC_fnc_isLanded;
private _isAir = _carrier isKindOf "Air";
// (also with the engine gone while it still moves: a pilot may autorotate /
// glide it down; a wreck hanging still in a tree or on a roof is not flying)
private _flying = _isAir && { !_landed } && { alive _carrier } && { alive (driver _carrier) }
    && { canMove _carrier || { (abs (speed _carrier)) > 3 } };
if (_flying) exitWith {
    private _men = (units _group) select { alive _x };
    if ((_men findIf { (objectParent _x) isEqualTo _carrier }) < 0) exitWith {
        if (_force) then {
            private _bound = _men select { (assignedVehicle _x) isEqualTo _carrier };
            { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _bound;
            if (_bound isNotEqualTo []) then { [_bound, "orderGetIn", false] call AIC_fnc_do; };
            [_group, "leaveVehicle", _carrier] call AIC_fnc_do;
        };
        false
    };
    if (_land && { (time - (_carrier getVariable ["AIC_landOrderTime", -1e6])) > 45 }) then {
        _carrier setVariable ["AIC_landOrderTime", time];
        [_carrier, "land", "GET OUT"] call AIC_fnc_do;
    };
    false
};
if (!_landed && { !_force }) exitWith { false };
// still in the air without anyone flying it (pilot dead, airframe
// destroyed): out only with parachutes and only high enough
// (AIC_fnc_paradrop); lower, they ride it down
private _h = 0;
if (_isAir && { !_landed }) then {
    private _p = getPosASL _carrier;
    _h = if (surfaceIsWater _p) then { _p select 2 } else { (getPosATL _carrier) select 2 };
};
if (_isAir && { !_landed } && { _h > 5 }) exitWith {
    private _aboard = (units _group) select { alive _x && { (objectParent _x) isEqualTo _carrier } };
    if (_aboard isEqualTo [] || { _h < (AIC_PARA_MIN_HEIGHT * 0.5) }) exitWith { false };
    [_aboard, _carrier] call AIC_fnc_paradrop;
    ["%1: group %2 bails out of %3 by parachute", [side _group, groupId _group, typeOf _carrier]] call AIC_fnc_log;
    true
};

private _aboard = (units _group) select { alive _x && { objectParent _x isEqualTo _carrier } };
{
    // told before and still in it: a parked vehicle (dynamic simulation) lets
    // nobody get out by himself, he is put beside it
    (_x getVariable ["AIC_outOrder", [objNull, 0]]) params ["_from", "_at"];
    private _again = _from isEqualTo _carrier && { (time - _at) > 20 } && { (time - _at) < 300 } && { (abs (speed _carrier)) < 1 };
    if (_from isNotEqualTo _carrier || { (time - _at) >= 300 }) then { _x setVariable ["AIC_outOrder", [_carrier, time]]; };
    [_x, "unassignVehicle"] call AIC_fnc_do;
    [_x, ["doGetOut", "moveOut"] select _again] call AIC_fnc_do;
} forEach _aboard;
if (_aboard isNotEqualTo []) then {
    [_aboard, "orderGetIn", false] call AIC_fnc_do;
    ["%1: group %2 dismounts %3", [side _group, groupId _group, typeOf _carrier]] call AIC_fnc_log;
};
[_group, "leaveVehicle", _carrier] call AIC_fnc_do;

_aboard isNotEqualTo []
