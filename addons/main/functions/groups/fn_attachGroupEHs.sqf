/*
    Function: AIC_fnc_attachGroupEHs

    Description:
        Adds AIC's engine event handlers to a commanded group (group
        handlers once, guarded by "AIC_ehAttached"; re-entry still runs
        idempotent per-object unit/vehicle handlers). Called by
        AIC_fnc_registerGroups for every group it takes under command.
        Event handlers only run when the event happens, so they replace
        polling in the 30 s commander cycle for everything that is a
        reaction rather than a plan. All handler code is unscheduled and
        cheap: it finds the commander with AIC_fnc_getCommander
        [side group], flips a few record keys and returns. Handlers of a
        group that is no longer commanded (no record) do nothing.

        Group event handlers (Arma 3 2.10+); what EnemyDetected,
        UnitKilled and Empty do is AIC_fnc_groupEvent (also called by the
        forwarding handlers of a headless client, AIC_fnc_hcAttach, since
        engine events fire only where the group is local):
          - "EnemyDetected": AIC_fnc_groupEngaged (stamp "lastEngaged",
            wake the group at once if it is parked). A sighting is no
            contact under fire: it does not stamp "lastHit". Seeing a small
            unarmed drone (AIC_fnc_scoutDrone) is none at all.
          - "UnitKilled": stamps the unit's "AIC_killedAt" (time); if the
            group still has a record, queues the body in the commander's
            "deadQueue" for AIC_fnc_cleanupCycle (if "manageCleanup") and
            calls AIC_fnc_groupEngaged (under fire: "lastHit" too). If the
            unit was the group's leader
            (record "leaderUnit": the leader at registration, refreshed by
            AIC_fnc_updateGroups each cycle) it sets the record's
            "leaderLost" true and "leaderLostTime" (morale, updateGroups).
            A RECON group's loss ends its job through "lastHit"
            (AIC_fnc_monitorOrders, "engaged": "reconTime" and
            "reconContacts" set there; a scout wiped out is handled by
            AIC_fnc_allocateForces).
          The UnitKilled, Empty and vehicle MPKilled handlers also append
          [time, kind, hashValue group, objective] to the commander's
          "lossLog" (kind "U" unit, "G" group wiped out, "V" vehicle
          destroyed with hash ""; objective: the id the group was attacking
          (task ATTACK, or TRANSPORTED with a final ATTACK), else ""; at
          most AIC_LOSS_LOG_MAX entries), the casualty count
          AIC_fnc_jevState reports to the Jev decision model. The log is
          replaced by a new array, never changed in place: the scheduled
          commander cycle may be iterating the old one.
          - "Empty": deletes the record's "lz" / "pickupLz" helipads, logs a
            "G" loss unless the record is "merged" (AIC_fnc_teamCycle
            emptied it), marks the record "removed" and takes the group out of "groups" (a new
            array), then deletes the group (AIC_fnc_deleteGroup) if
            "manageCleanup" is on and the group has no "AIC_keep" variable.
            The record itself is NOT deleted here: the commander cycle runs
            scheduled and may be iterating "groupData" right now, so the
            record is dropped by the next AIC_fnc_registerGroups sweep.
          - "UnitJoined": attaches the unit handlers to the new unit.
          - "VehicleAdded": attaches the vehicle handlers to the vehicle.
          (both by calling this function again with the object as 3rd
          parameter)
        Unit event handlers (every unit, guarded by "AIC_ehAttached" on the
        unit): "HandleDamage" (AIC_fnc_manHit; not with ACE medical, and works
        only in groups with the public variable "AIC_wounds": setting "woundedCare"),
        "Hit" and "FiredNear" (both with a hostile shooter only: a
        fall, a collision or rotor wash is no enemy fire) call
        AIC_fnc_groupEngaged with the under-fire flag ("lastHit"), so a
        parked group wakes the instant it is engaged. They are throttled to
        once per AIC_EH_THROTTLE s per group while the group is awake (on
        the group variable "AIC_hitAt", so a sighting just before does not
        swallow the first hit). "FiredNear" also stamps the group variable
        "AIC_closeAt": somebody hostile shoots from close by.
        "Suppressed" (a bullet of a hostile shooter passes within some 6 m of
        the man, from any distance, while "FiredNear" only knows shooters
        within 69 m) stamps the record's "lastPassed" and nothing else
        (AIC_fnc_groupEvent, "passed"; throttled the same way on
        "AIC_passedAt"). It is no "lastHit": one stray bullet is not enough
        to call off a pickup or to send an assault in early.
        Vehicle event handlers (vehicles the group uses, guarded by
        "AIC_ehAttached" on the vehicle): "Hit" (AIC_fnc_groupEngaged for
        the crew's group, under fire, same throttle), "GetOut" (whoever leaves
        the driver's seat can walk) and "MPKilled" (fires on the server
        whatever the vehicle's locality): stamps "AIC_killedAt" and queues
        the wreck in "deadQueue" of the commander of the side stored in the
        vehicle variable "AIC_side".

    Parameters:
        0: HASHMAP - commander (may be empty when called from a handler;
                     the group's side is used then)
        1: GROUP   - group to attach the handlers to
        2: OBJECT  - (optional) only attach the unit handlers (a unit) or
                     the vehicle handlers (anything else) to this object;
                     used by the UnitJoined / VehicleAdded handlers

    Returns:
        BOOL - true if handlers were attached now, false if already
               attached or the group is invalid

    Example:
        [_cmd, _group] call AIC_fnc_attachGroupEHs;
        [createHashMap, _group, _newUnit] call AIC_fnc_attachGroupEHs;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_object", objNull, [objNull]]
];

if (!isServer) exitWith { false };
if (isNull _group) exitWith { false };
if (_group getVariable ["AIC_exclude", false]) exitWith { false };
if (isPlayer (leader _group)) exitWith { false };

if (count _cmd == 0) then { _cmd = [side _group] call AIC_fnc_getCommander; };
if (count _cmd == 0) exitWith { false };
if (([_cmd, "excludePlayerGroups"] call AIC_fnc_getSetting) isEqualTo true && { ((units _group) findIf { isPlayer _x }) >= 0 }) exitWith { false };

private _side = _cmd getOrDefault ["side", side _group];

// ------------------------------------------------------------------ vehicles
private _fnc_attachVehicle = {
    params [["_veh", objNull, [objNull]], ["_vehSide", sideUnknown, [sideUnknown]]];
    if (isNull _veh || { !alive _veh } || { _veh isKindOf "CAManBase" }) exitWith {};
    // the side crewing it now, refreshed on every attach (VehicleAdded of a
    // later group), so a captured vehicle's wreck goes to the right commander
    _veh setVariable ["AIC_side", _vehSide];
    if (_veh getVariable ["AIC_ehAttached", false]) exitWith {};
    _veh setVariable ["AIC_ehAttached", true];
    _veh addEventHandler ["Hit", {
        params ["_veh", "_source", "", "_instigator"];
        private _grp = group (effectiveCommander _veh);
        if (isNull _grp) exitWith {};
        if (!dynamicSimulationEnabled _grp && { (time - (_grp getVariable ["AIC_hitAt", -1e6])) < AIC_EH_THROTTLE }) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _grp getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        [_grp, true] call AIC_fnc_groupEngaged;
    }];
    // a vehicle made to stand (forceSpeed 0: at its post, before mines, behind its squad) passes that speed on to the
    // man who drives it, and he keeps it on foot: he stands beside it for good, whatever his orders. Once he is out only
    // -1 to him helps, not to the vehicle
    _veh addEventHandler ["GetOut", {
        params ["", "_role", "_unit"];
        if ((toLowerANSI _role) isNotEqualTo "driver" || { !alive _unit } || { isPlayer _unit }) exitWith {};
        private _ops = [["forceSpeed", -1]];
        // his movement off as well (AIC_fnc_holdVehicle). A prisoner's is off for another reason: AIC_fnc_surrenderCycle
        if (_unit getVariable ["AIC_driveOff", false] && { !captive _unit }) then {
            _unit setVariable ["AIC_driveOff", nil];
            _ops pushBack ["enableAI", "MOVE"];
        };
        [_unit, "batch", _ops] call AIC_fnc_do;
    }];
    _veh addMPEventHandler ["MPKilled", {
        params ["_veh"];
        if (!isServer) exitWith {};
        _veh setVariable ["AIC_killedAt", time];
        private _cmd = [_veh getVariable ["AIC_side", sideUnknown]] call AIC_fnc_getCommander;
        if (count _cmd == 0) exitWith {};
        // casualty log for the Jev state (AIC_fnc_jevState): [time, kind, group hash]
        // a new array: the scheduled cycle may be iterating the old one
        private _log = (_cmd getOrDefault ["lossLog", []]) + [[time, "V", "", ""]];
        if (count _log > AIC_LOSS_LOG_MAX) then { _log = _log select [count _log - AIC_LOSS_LOG_MAX]; };
        _cmd set ["lossLog", _log];
        if (([_cmd, "replanOnContact"] call AIC_fnc_getSetting) isEqualTo true) then {
            [_cmd, format ["vehicle lost (%1)", typeOf _veh], true] call AIC_fnc_requestReplan;
        };
        if !(([_cmd, "manageCleanup"] call AIC_fnc_getSetting) isEqualTo true) exitWith {};
        private _queue = _cmd getOrDefault ["deadQueue", []];
        _queue pushBack _veh;
        _cmd set ["deadQueue", _queue];
    }];
};

// ------------------------------------------------------------------ units
private _fnc_attachUnit = {
    params [["_unit", objNull, [objNull]]];
    if (isNull _unit || { !alive _unit }) exitWith {};
    if (_unit getVariable ["AIC_ehAttached", false]) exitWith {};
    _unit setVariable ["AIC_ehAttached", true];
    // badly wounded instead of dead (does nothing without the group's "AIC_wounds")
    // (ACE medical works out every hit itself: nothing of ours in between)
    if (!isClass (configFile >> "CfgPatches" >> "ace_medical")) then {
        _unit addEventHandler ["HandleDamage", { _this call AIC_fnc_manHit }];
    };

    // shared by Hit and FiredNear: wake a parked group the instant it is engaged
    _unit addEventHandler ["Hit", {
        params ["_unit", "_source", "", "_instigator"];
        private _grp = group _unit;
        if (isNull _grp) exitWith {};
        if (!dynamicSimulationEnabled _grp && { (time - (_grp getVariable ["AIC_hitAt", -1e6])) < AIC_EH_THROTTLE }) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _grp getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        [_grp, true] call AIC_fnc_groupEngaged;
    }];
    // a bullet passes close by (many a second in a fire fight: the throttle comes first)
    _unit addEventHandler ["Suppressed", {
        params ["_unit", "", "_source", "_instigator"];
        private _grp = group _unit;
        if (isNull _grp || { (time - (_grp getVariable ["AIC_passedAt", -1e6])) < AIC_EH_THROTTLE }) exitWith {};
        private _src = [_instigator, _source] select (isNull _instigator);
        private _shooter = if (isNull _src || { _src isKindOf "CAManBase" }) then { _src } else { effectiveCommander _src };
        if (isNull _shooter || { (side _grp getFriend side group _shooter) >= AIC_HOSTILE_FRIEND }) exitWith {};
        _grp setVariable ["AIC_passedAt", time];
        ["passed", [_grp]] call AIC_fnc_groupEvent;
    }];
    _unit addEventHandler ["FiredNear", {
        params ["_unit", "_firer"];
        private _grp = group _unit;
        if (isNull _grp || { isNull _firer } || { (group _firer) isEqualTo _grp }) exitWith {};
        // (a hit from far away must not hide a shot from close by: AIC_fnc_marchContact tells them apart)
        if (!dynamicSimulationEnabled _grp && { (time - (_grp getVariable ["AIC_hitAt", -1e6])) < AIC_EH_THROTTLE }
            && { (time - (_grp getVariable ["AIC_closeAt", -1e6])) < AIC_EH_THROTTLE }) exitWith {};
        // vehicle weapons report the vehicle as firer (its group is grpNull):
        // judge hostility by whoever commands it; skip caching empty vehicles
        // and include shooter side so a side flip within 1 s cannot mask fire
        private _shooter = if (_firer isKindOf "CAManBase") then { _firer } else { effectiveCommander _firer };
        if (isNull _shooter) exitWith {};
        private _fHash = hashValue _firer;
        private _fSide = side group _shooter;
        if ([_fHash, _fSide] isEqualTo (_grp getVariable ["AIC_lastFriendlyFirer", []]) && { (time - (_grp getVariable ["AIC_firedAt", -1e6])) < 1 }) exitWith {};
        if (((side _grp) getFriend _fSide) >= AIC_HOSTILE_FRIEND) exitWith {
            _grp setVariable ["AIC_lastFriendlyFirer", [_fHash, _fSide]];
            _grp setVariable ["AIC_firedAt", time];
        };
        // (this handler hears nobody farther off than about 70 m: AIC_fnc_marchContact)
        _grp setVariable ["AIC_closeAt", time];
        [_grp, true] call AIC_fnc_groupEngaged;
    }];
};

// --- single object (UnitJoined / VehicleAdded / refill / uncache)
if (!isNull _object) exitWith {
    // do not attach EHs or set AIC_side once the group has been released
    private _gd = _cmd getOrDefault ["groupData", createHashMap];
    private _rec = if (_gd isEqualType createHashMap) then { _gd getOrDefault [hashValue _group, createHashMap] } else { createHashMap };
    if (!(_rec isEqualType createHashMap) || { count _rec == 0 } || { (_rec getOrDefault ["removed", false]) isEqualTo true }) exitWith { false };
    if (_object isKindOf "CAManBase" && { isPlayer _object }) exitWith { false };
    if (_object isKindOf "CAManBase") then {
        [_object] call _fnc_attachUnit;
    } else {
        [_object, _side] call _fnc_attachVehicle;
    };
    true
};

// --- whole group: unit/vehicle handlers are idempotent per object, so re-entry
// attaches objects gained while uncommanded without duplicating group EHs
private _groupDone = _group getVariable ["AIC_ehAttached", false];

// the leader at registration, for the morale "leaderLost" test of the UnitKilled handler
private _gd = _cmd getOrDefault ["groupData", createHashMap];
if (_gd isEqualType createHashMap) then {
    private _rec = _gd getOrDefault [hashValue _group, createHashMap];
    if (_rec isEqualType createHashMap && {count _rec > 0}) then {
        if (!_groupDone || { isNull (_rec getOrDefault ["leaderUnit", objNull]) }) then {
            _rec set ["leaderUnit", leader _group];
        };
    };
};

{
    if (!isPlayer _x) then { [_x] call _fnc_attachUnit; };
    private _veh = objectParent _x;
    if (!isNull _veh) then { [_veh, _side] call _fnc_attachVehicle; };
    private _assigned = assignedVehicle _x;
    if (!isNull _assigned) then { [_assigned, _side] call _fnc_attachVehicle; };
} forEach (units _group);

if (_groupDone) exitWith { false };
_group setVariable ["AIC_ehAttached", true];
// (a medical mod looks after its own wounded)
if (([_cmd, "woundedCare"] call AIC_fnc_getSetting) isEqualTo true && { !isClass (configFile >> "CfgPatches" >> "ace_medical") }) then {
    _group setVariable ["AIC_wounds", true, true];
};

// ------------------------------------------------------------------ group
// (the reactions themselves are AIC_fnc_groupEvent, shared with the
// forwarding handlers a headless client adds to its groups, AIC_fnc_hcAttach)
_group addEventHandler ["EnemyDetected", {
    params ["_group", ["_new", objNull]];
    if ([_new] call AIC_fnc_scoutDrone) exitWith {};
    // (on the march one seen far away must not hide the next one close by)
    if (!dynamicSimulationEnabled _group && { (time - (_group getVariable ["AIC_seenAt", -1e6])) < AIC_EH_THROTTLE }
        && { !(_group getVariable ["AIC_marching", false]) || { !([_group] call AIC_fnc_marchContact) } }) exitWith {};
    _group setVariable ["AIC_seenAt", time];
    ["engaged", [_group, false]] call AIC_fnc_groupEvent;
}];

_group addEventHandler ["UnitKilled", {
    params ["_group", "_unit", ["_killer", objNull], ["_instigator", objNull]];
    ["UnitKilled", [_group, _unit, "", sideUnknown, false, [_instigator, _killer] select (isNull _instigator)]] call AIC_fnc_groupEvent;
}];

_group addEventHandler ["Empty", {
    params ["_group"];
    ["Empty", [_group]] call AIC_fnc_groupEvent;
}];

_group addEventHandler ["UnitJoined", {
    params ["_group", "_unit"];
    [[side _group] call AIC_fnc_getCommander, _group, _unit] call AIC_fnc_attachGroupEHs;
}];

_group addEventHandler ["VehicleAdded", {
    params ["_group", "_veh"];
    [[side _group] call AIC_fnc_getCommander, _group, _veh] call AIC_fnc_attachGroupEHs;
}];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["attachGroupEHs: %1 handlers attached to group %2", [_side, groupId _group]] call AIC_fnc_log;
};

true
