/*
 * Name: AIC_fnc_setMarch
 * Description:
 *   Puts a group on the march, or takes it off again. On the march:
 *     - no automatic combat mode (disableAI "AUTOCOMBAT"): the engine
 *       otherwise drops a group into COMBAT the moment it sees an enemy and
 *       it crawls the rest of the way. The group still fires back and still
 *       follows its waypoints' own behaviour. Each unit's pre-march
 *       AUTOCOMBAT state is saved and restored on its owning machine
 *       ("marchAutoCombat" command via AIC_fnc_do);
 *     - a convoy of several vehicles keeps column spacing
 *       (AIC_CONVOY_SEPARATION) with its lead vehicle held to
 *       AIC_CONVOY_SPEED so the others keep up. No forceFollowRoad: drivers
 *       take the roads anyway, and with it they stop for good at junctions
 *       where the engine's road network has a gap. Since Arma 3 has no
 *       getters for limitSpeed / setConvoySeparation, each
 *       AIC-applied override is marked on the vehicle so off-march only
 *       clears what AIC set (never clobbering pre-existing single-vehicle
 *       speed limits or spacing, and guarding maxSpeed 0). The limit of a
 *       column, of the squad it goes behind or of a post near by stays
 *       (AIC_fnc_columnWatch, AIC_fnc_followWatch, AIC_fnc_vehiclePostWatch):
 *       they send theirs again only when it changes.
 *   The state is kept in the group variable "AIC_marching". AIC_fnc_issueOrder
 *   starts a march for long moves, AIC_fnc_monitorOrders ends it near the
 *   target, at the assembly area, or on contact. A squad that ended it for
 *   contact takes it up again there (group variable "AIC_marchHeld", time of
 *   the last contact; every call here clears it, except one that ends the
 *   march for a contact drill).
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
// a march AIC_fnc_hcBalance means to take up again: any later word on the
// group's march (a new order, idle, contact) settles it instead
_group setVariable ["AIC_marchResume", nil];
// (but a squad in its contact drill, group variable "AIC_drill", marches on when that is over)
if (_on || {isNil {_group getVariable "AIC_drill"}}) then {_group setVariable ["AIC_marchHeld", nil]};
if ((_group getVariable ["AIC_marching", false]) isEqualTo _on) exitWith {_on};
_group setVariable ["AIC_marching", _on];

private _autoUnits = [];
private _vehicles = [];
{
    if (alive _x && {!isPlayer _x}) then {
        _autoUnits pushBack _x;
        private _veh = [_x] call AIC_fnc_vehicleOf;
        if (!isNull _veh && {(group ([_veh] call AIC_fnc_driverOf)) isEqualTo _group} && {_veh isKindOf "LandVehicle"} && {!(_veh isKindOf "StaticWeapon")}) then {
            _vehicles pushBackUnique _veh;
        };
    };
} forEach (units _group);
if (_autoUnits isNotEqualTo []) then {
    [_autoUnits, "batch", [["marchAutoCombat", _on]]] call AIC_fnc_do;
};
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

// km/h another script holds a vehicle to now, 0 none
private _fnc_other = {
    params ["_v"];
    switch (true) do {
        case ((_v getVariable ["AIC_followSpeed", 0]) > 0): {_v getVariable "AIC_followSpeed"};
        case ((_v getVariable ["AIC_columnSpeed", 0]) > 0): {_v getVariable "AIC_columnSpeed"};
        case (_v getVariable ["AIC_vehSlow", false]): {AIC_VEHPOST_SLOW_KMH};
        default {0};
    }
};

if (_on) then {
    // the convoy follows its lead vehicle (one of its own land vehicles);
    // spacing and lead speed limit apply only to multi-vehicle convoys,
    // leaving single vehicles' limits and spacing untouched
    if (count _vehicles > 1) then {
        {
            _x setVariable ["AIC_marchConvoy", true];
            [_x, "setConvoySeparation", AIC_CONVOY_SEPARATION] call AIC_fnc_do;
        } forEach _vehicles;
        private _lead = [leader _group] call AIC_fnc_vehicleOf;
        if !(_lead in _vehicles) then {_lead = _vehicles select 0};
        if ((getNumber (configOf _lead >> "maxSpeed")) > 0) then {
            _lead setVariable ["AIC_marchSpeed", true];
            if (([_lead] call _fnc_other) <= 0) then {[_lead, "limitSpeed", AIC_CONVOY_SPEED] call AIC_fnc_do};
        };
    };
    _group setVariable ["AIC_marchVehicles", _vehicles];
} else {
    {
        if (_x getVariable ["AIC_marchSpeed", false]) then {
            _x setVariable ["AIC_marchSpeed", nil];
            // documented reset: a negative value does not clear the cap (it caps at 1 km/h),
            // and maxSpeed == 0 must not pass limitSpeed 0
            private _maxSpd = getNumber (configOf _x >> "maxSpeed");
            private _other = [_x] call _fnc_other;
            if (_maxSpd > 0) then {
                [_x, "limitSpeed", [2 * _maxSpd, _other] select (_other > 0)] call AIC_fnc_do;
            };
        };
        if (_x getVariable ["AIC_marchConvoy", false]) then {
            _x setVariable ["AIC_marchConvoy", nil];
            // BI wiki documents distance in meters with no -1 reset sentinel
            // (values < 10 m make AI drivers leave roads); reset to safe spacing
            [_x, "setConvoySeparation", 50] call AIC_fnc_do;
        };
    } forEach _vehicles;
};

_on
