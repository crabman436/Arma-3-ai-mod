/*
 * Name: AIC_fnc_setMarch
 * Description:
 *   Puts a group on the march, or takes it off again. On the march:
 *     - no automatic combat mode (disableAI "AUTOCOMBAT"): the engine
 *       otherwise drops a group into COMBAT the moment it sees an enemy and
 *       it crawls the rest of the way. The group still fires back and still
 *       follows its waypoints' own behaviour. Each unit's pre-march
 *       AUTOCOMBAT state (checkAIFeature) is saved before disabling and
 *       restored when the march ends;
 *     - vehicles the group drives stay on roads (forceFollowRoad), in column
 *       at AIC_CONVOY_SEPARATION, and a convoy of several vehicles has its
 *       lead vehicle held to AIC_CONVOY_SPEED so the others keep up. Since
 *       Arma 3 has no getters for forceFollowRoad / limitSpeed /
 *       setConvoySeparation, each AIC-applied override is marked on the
 *       vehicle so off-march only clears what AIC set (never clobbering
 *       pre-existing single-vehicle speed limits, and guarding maxSpeed 0).
 *   The state is kept in the group variable "AIC_marching". AIC_fnc_issueOrder
 *   starts a march for long moves, AIC_fnc_monitorOrders ends it near the
 *   target, at the assembly area, or on contact.
 *
 * Parameters:
 *   0: GROUP - group
 *   1: BOOL  - true: on the march, false: off
 *
 * Returns:
 *   BOOL - the new state
 *
 * Example:
 *   [_group, true] call AIC_fnc_setMarch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_on", false, [false]]
];

if (!isServer || {isNull _group}) exitWith {false};
if ((_group getVariable ["AIC_marching", false]) isEqualTo _on) exitWith {_on};
_group setVariable ["AIC_marching", _on];

private _vehicles = [];
{
    if (alive _x && {!isPlayer _x}) then {
        if (_on) then {
            if (isNil {_x getVariable "AIC_marchAutoCombat"}) then {
                _x setVariable ["AIC_marchAutoCombat", _x checkAIFeature "AUTOCOMBAT"];
            };
            [_x, "disableAI", "AUTOCOMBAT"] call AIC_fnc_do;
        } else {
            private _prevAuto = _x getVariable "AIC_marchAutoCombat";
            _x setVariable ["AIC_marchAutoCombat", nil];
            if (isNil "_prevAuto" || {_prevAuto isEqualTo true}) then {
                [_x, "enableAI", "AUTOCOMBAT"] call AIC_fnc_do;
            };
        };
        private _veh = objectParent _x;
        if (!isNull _veh && {(group (driver _veh)) isEqualTo _group} && {_veh isKindOf "LandVehicle"} && {!(_veh isKindOf "StaticWeapon")}) then {
            _vehicles pushBackUnique _veh;
        };
    };
} forEach (units _group);
// off the march: every vehicle this march limited, also one whose crew died
// or got out since (its road / speed limits stay on it for whoever drives it
// next); never a vehicle another group drives
if (!_on) then {
    {
        if (!isNull _x && {alive _x} && {isNull (driver _x) || {!alive (driver _x)} || {(group (driver _x)) isEqualTo _group}}) then {
            _vehicles pushBackUnique _x;
        };
    } forEach (_group getVariable ["AIC_marchVehicles", []]);
    _group setVariable ["AIC_marchVehicles", nil];
};

if (_vehicles isEqualTo []) exitWith {_on};

if (_on) then {
    {
        _x setVariable ["AIC_marchRoad", true];
        [_x, "forceFollowRoad", true] call AIC_fnc_do;
        _x setVariable ["AIC_marchConvoy", true];
        [_x, "setConvoySeparation", AIC_CONVOY_SEPARATION] call AIC_fnc_do;
    } forEach _vehicles;
    // the convoy follows its lead vehicle (one of its own land vehicles);
    // only the lead gets a speed limit, leaving other vehicles' limits untouched
    if (count _vehicles > 1) then {
        private _lead = vehicle (leader _group);
        if !(_lead in _vehicles) then {_lead = _vehicles select 0};
        if ((getNumber (configOf _lead >> "maxSpeed")) > 0) then {
            _lead setVariable ["AIC_marchSpeed", true];
            [_lead, "limitSpeed", AIC_CONVOY_SPEED] call AIC_fnc_do;
        };
    };
    _group setVariable ["AIC_marchVehicles", _vehicles];
} else {
    {
        if (_x getVariable ["AIC_marchRoad", false]) then {
            _x setVariable ["AIC_marchRoad", nil];
            [_x, "forceFollowRoad", false] call AIC_fnc_do;
        };
        if (_x getVariable ["AIC_marchSpeed", false]) then {
            _x setVariable ["AIC_marchSpeed", nil];
            // documented reset: a negative value does not clear the cap (it caps at 1 km/h),
            // and maxSpeed == 0 must not pass limitSpeed 0
            private _maxSpd = getNumber (configOf _x >> "maxSpeed");
            if (_maxSpd > 0) then {
                [_x, "limitSpeed", 2 * _maxSpd] call AIC_fnc_do;
            };
        };
        if (_x getVariable ["AIC_marchConvoy", false]) then {
            _x setVariable ["AIC_marchConvoy", nil];
            [_x, "setConvoySeparation", -1] call AIC_fnc_do;
        };
    } forEach _vehicles;
};

_on
