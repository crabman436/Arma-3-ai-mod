/*
    Function: AIC_fnc_hcAttach

    Description:
        Headless client side of AIC_fnc_attachGroupEHs: adds forwarding
        handlers to a commanded group that is local here (engine group and
        unit events fire only where the group / unit is local, so the
        server's own handlers stay silent for it). Each handler sends the
        event to the server (AIC_fnc_groupEvent, remoteExecCall):
          - group "EnemyDetected" -> "engaged" (no fire; not for a small
            unarmed drone, AIC_fnc_scoutDrone),
          - group "UnitKilled" -> "UnitKilled",
          - group "Empty" -> "Empty",
          - group "VehicleAdded" -> "VehicleAdded" (the server adds the
            vehicle's MPKilled handler),
          - group "UnitJoined" -> attaches the unit handlers here,
          - unit "HandleDamage" -> AIC_fnc_manHit (here), which reports a
            man who goes down as "UnitDown",
          - unit "Hit" and hostile "FiredNear", and "Hit" of the vehicles
            the group uses (added when the vehicle is) -> "engaged" under fire,
          - unit "Suppressed" by a hostile -> "passed".
        "engaged" and "passed" are throttled to once per AIC_EH_THROTTLE s per group and
        kind (preventing repeated RPC spam while a parked group wakes; for a
        squad on the march a hit from far away does not swallow the shot from close by).
        "engaged" says as fifth argument whether that is real contact for a
        squad on the march: a hostile shot from close by ("FiredNear"), or
        AIC_fnc_marchContact asked here, where the squad's knowledge is.
        Every event carries [group, argument, record key, side] (group
        variable "AIC_hc"): an emptied group may be deleted by the engine
        before the message arrives. "UnitKilled" and "UnitDown" add false and who shot. Guarded by local (not public) variables
        "AIC_hcEH" on the group and the units, so a group that comes back
        keeps one set.

    Parameters:
        0: GROUP  - group local here
        1: OBJECT - (optional) only attach the handlers of this unit or vehicle

    Returns:
        Nothing

    Example:
        [_group] call AIC_fnc_hcAttach;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_unit", objNull, [objNull]]];

if (isNull _group) exitWith {};

// "engaged" to the server, throttled per group (variable: last report time)
private _fnc_unit = {
    params ["_u"];
    if (isNull _u || { !alive _u } || { _u getVariable ["AIC_hcEH", false] }) exitWith {};
    _u setVariable ["AIC_hcEH", true];
    // (one the server made has the handler there only: they fire where the unit is local)
    _u addEventHandler ["HandleDamage", { _this call AIC_fnc_manHit }];
    _u addEventHandler ["Hit", {
        params ["_u", "_source", "", "_instigator"];
        private _g = group _u;
        if (isNull _g || { !local _g }) exitWith {};
        private _hc = _g getVariable ["AIC_hc", []];
        if (_hc isEqualTo []) exitWith {};
        if ((time - (_g getVariable ["AIC_hcHitAt", -1e6])) < AIC_EH_THROTTLE) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _g getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        _g setVariable ["AIC_hcHitAt", time];
        _g setVariable ["AIC_hitAt", time]; // (AIC_fnc_marchContact: under fire one they only heard counts too)
        ["engaged", [_g, true] + _hc + [[_g] call AIC_fnc_marchContact]] remoteExecCall ["AIC_fnc_groupEvent", 2];
    }];
    _u addEventHandler ["Suppressed", {
        params ["_u", "", "_source", "_instigator"];
        private _g = group _u;
        if (isNull _g || { !local _g } || { (time - (_g getVariable ["AIC_hcPassedAt", -1e6])) < AIC_EH_THROTTLE }) exitWith {};
        private _hc = _g getVariable ["AIC_hc", []];
        if (_hc isEqualTo []) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _g getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        _g setVariable ["AIC_hcPassedAt", time];
        ["passed", [_g, true] + _hc] remoteExecCall ["AIC_fnc_groupEvent", 2];
    }];
    _u addEventHandler ["FiredNear", {
        params ["_u", "_firer"];
        private _g = group _u;
        if (isNull _g || { !local _g } || { isNull _firer }) exitWith {};
        private _hc = _g getVariable ["AIC_hc", []];
        if (_hc isEqualTo []) exitWith {};
        // (on the march, its men's automatic combat mode is off then, a hit from far away does not swallow it)
        if ((time - (_g getVariable ["AIC_hcHitAt", -1e6])) < AIC_EH_THROTTLE
            && { _u checkAIFeature "AUTOCOMBAT" || { (time - (_g getVariable ["AIC_hcCloseAt", -1e6])) < AIC_EH_THROTTLE } }) exitWith {};
        private _shooter = if (_firer isKindOf "CAManBase") then { _firer } else { effectiveCommander _firer };
        if (isNull _shooter || { ((side _g) getFriend (side group _shooter)) >= AIC_HOSTILE_FRIEND }) exitWith {};
        _g setVariable ["AIC_hcHitAt", time];
        _g setVariable ["AIC_hcCloseAt", time];
        // (this handler hears nobody farther off than about 70 m)
        ["engaged", [_g, true] + _hc + [true]] remoteExecCall ["AIC_fnc_groupEvent", 2];
    }];
};

// a vehicle the group uses: "Hit" -> "engaged" under fire for its crew's group
private _fnc_veh = {
    params ["_v"];
    if (isNull _v || { _v isKindOf "CAManBase" } || { _v getVariable ["AIC_hcEH", false] }) exitWith {};
    _v setVariable ["AIC_hcEH", true];
    _v addEventHandler ["Hit", {
        params ["_v", "_source", "", "_instigator"];
        private _g = group (effectiveCommander _v);
        if (isNull _g || { !local _g }) exitWith {};
        private _hc = _g getVariable ["AIC_hc", []];
        if (_hc isEqualTo []) exitWith {};
        if ((time - (_g getVariable ["AIC_hcHitAt", -1e6])) < AIC_EH_THROTTLE) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _g getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        _g setVariable ["AIC_hcHitAt", time];
        ["engaged", [_g, true] + _hc] remoteExecCall ["AIC_fnc_groupEvent", 2];
    }];
};

if (!isNull _unit) exitWith { if (_unit isKindOf "CAManBase") then { [_unit] call _fnc_unit; } else { [_unit] call _fnc_veh; }; };

// always ensure every current unit/vehicle has local handlers (uncached / new
// units or vehicles joined off-HC still need them even when group AIC_hcEH is true)
{
    [_x] call _fnc_unit;
    [objectParent _x] call _fnc_veh;
    [assignedVehicle _x] call _fnc_veh;
} forEach (units _group);
if (_group getVariable ["AIC_hcEH", false]) exitWith {};
_group setVariable ["AIC_hcEH", true];

_group addEventHandler ["EnemyDetected", {
    params ["_g", ["_new", objNull]];
    if ([_new] call AIC_fnc_scoutDrone) exitWith {};
    private _hc = _g getVariable ["AIC_hc", []];
    if (_hc isEqualTo []) exitWith {};
    // (on the march, its men's automatic combat mode is off then, one seen far away must not hide the next one close by)
    private _calm = (time - (_g getVariable ["AIC_hcSeenAt", -1e6])) < AIC_EH_THROTTLE;
    if (_calm && { (leader _g) checkAIFeature "AUTOCOMBAT" }) exitWith {};
    private _contact = [_g] call AIC_fnc_marchContact;
    if (_calm && { !_contact }) exitWith {};
    _g setVariable ["AIC_hcSeenAt", time];
    ["engaged", [_g, false] + _hc + [_contact]] remoteExecCall ["AIC_fnc_groupEvent", 2];
}];
_group addEventHandler ["UnitKilled", {
    params ["_g", "_u", ["_killer", objNull], ["_instigator", objNull]];
    private _hc = _g getVariable ["AIC_hc", []];
    if (_hc isEqualTo []) exitWith {};
    ["UnitKilled", [_g, _u] + _hc + [false, [_instigator, _killer] select (isNull _instigator)]] remoteExecCall ["AIC_fnc_groupEvent", 2];
}];
_group addEventHandler ["Empty", {
    params ["_g"];
    private _hc = _g getVariable ["AIC_hc", []];
    if (_hc isEqualTo []) exitWith {};
    ["Empty", [_g, objNull] + _hc] remoteExecCall ["AIC_fnc_groupEvent", 2];
}];
_group addEventHandler ["VehicleAdded", {
    params ["_g", "_veh"];
    private _hc = _g getVariable ["AIC_hc", []];
    if (_hc isEqualTo []) exitWith {};
    [_g, _veh] call AIC_fnc_hcAttach;
    ["VehicleAdded", [_g, _veh] + _hc] remoteExecCall ["AIC_fnc_groupEvent", 2];
}];
_group addEventHandler ["UnitJoined", {
    params ["_g", "_u"];
    if (!isNull _u && { alive _u } && { (_g getVariable ["AIC_hc", []]) isNotEqualTo [] }) then {
        [_g, _u] call AIC_fnc_hcAttach;
    };
}];
