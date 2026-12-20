/*
    Function: AIC_fnc_rearmCycle

    Description:
        Sends planes home to rearm and turns them around (server only,
        setting "useAir"; turning it off live releases planes currently RTB
        to an airfield). For every PLANE group:
          - free (task IDLE, or SUPPORT with the strike done) and in need:
            no combat ammunition left (checked only for planes with
            AIC_fnc_vehicleArmament > 0 or a combat pylon),
            fuel below AIC_PLANE_RTB_FUEL, or damage above 0.3, and not
            waiting on a rearmGaveUp retry cooldown (AIC_REARM_RETRY). With
            an airfield the commander holds (AIC_fnc_heldAirfield) the plane
            is assigned to it (assignToAirport when local) and told to land
            there (landAt; VTOLs spawn an invisible pad "pickupLz" along the
            runway and call landAt [_pad, "LAND"] when local or
            AIC_fnc_do "landAt" with [_pad, "LAND", _fId] when remote, falling
            back to the airport id). Task "RTB", taskPos the airfield, record
            "airfield" its id, "turnaround" -1. Without one the plane stays up
            as it is.
          - on the way or down (record "airfield" set): if the group, leader
            or plane is gone, or the task left "RTB", "pickupLz" (unless task
            is "TRANSPORT" or "TRANSPORTED"), "airfield" and "turnaround" are
            cleaned up. Otherwise every cycle (including
            during turnaround) the airfield is checked to be still held
            (AIC_fnc_heldAirfield); a plane whose airfield was lost is
            diverted to the nearest one still held (turnaround reset to -1),
            or, with none, the trip is called off. Once it sits still on the
            ground (abs speed < 2) within AIC_AIRFIELD_TURNAROUND_RANGE of
            the airfield (record "taskPos") the turnaround starts (a plane
            down anywhere else is not serviced); AIC_TURNAROUND_TIME seconds
            later it is rearmed (AIC_fnc_rearmVehicle), refuelled and repaired,
            "pickupLz"/"airfield" are cleared and the task becomes IDLE, so
            AIC_fnc_supportCycle can send it up again. Not down after
            AIC_REARM_TIMEOUT seconds -> given up ("rearmGaveUp" set to now,
            retried after AIC_REARM_RETRY s), the plane goes on as it is.
        Helicopters land in their parks and are served by the supply trucks
        (AIC_fnc_supplyCycle), not here.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - planes sent to rearm plus planes turned around

    Example:
        [_cmd] call AIC_fnc_rearmCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith { 0 };
if (count _cmd == 0) exitWith { 0 };

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (!(_groupData isEqualType createHashMap) || { count _groupData == 0 }) exitWith { 0 };
private _planes = (values _groupData) select {
    _x isEqualType createHashMap && { (_x getOrDefault ["type", ""]) isEqualTo "PLANE" }
};
if (_planes isEqualTo []) exitWith { 0 };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };

private _useAir = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _changes = 0;

private _heldAirfields = -1;
private _fnc_ensureHeldAirfields = {
    if (_heldAirfields isEqualType []) exitWith { _heldAirfields };
    private _afs = call AIC_fnc_airfields;
    if (_afs isEqualTo []) exitWith { _heldAirfields = []; _heldAirfields };
    private _owned = (_cmd getOrDefault ["objectives", []]) select {
        _x isEqualType createHashMap
        && { count (_x getOrDefault ["pos", []]) >= 2 }
        && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side }
    };
    if (_owned isEqualTo []) exitWith { _heldAirfields = []; _heldAirfields };
    _heldAirfields = _afs select {
        private _fPos = _x select 1;
        (_owned findIf {
            (_fPos distance2D (_x get "pos")) <= ((_x getOrDefault ["radius", 300]) + AIC_AIRFIELD_HOLD_RANGE)
        }) >= 0
    };
    _heldAirfields
};

// assign airfield and land (VTOLs land on an invisible pad along the runway)
private _fnc_landPlane = {
    params ["_plane", "_rec", "_fId", "_fPos"];
    [_rec] call AIC_fnc_deleteHelipads;
    if (local _plane) then { _plane assignToAirport _fId; };
    if ((getNumber (configOf _plane >> "VTOL")) > 0) then {
        private _cfg = configFile >> "CfgWorlds" >> worldName;
        private _sec = _cfg >> "SecondaryAirports";
        if (_fId > 0 && { isClass _sec } && { (_fId - 1) < count _sec }) then {
            private _sub = _sec select (_fId - 1);
            if (isClass _sub) then { _cfg = _sub; };
        };
        private _ils = getArray (_cfg >> "ilsPosition");
        private _dir = getArray (_cfg >> "ilsDirection");
        private _spot = [];
        if (count _ils >= 2 && { count _dir >= 3 }) then {
            private _a = [_ils select 0, _ils select 1, 0];
            private _v = vectorNormalized [_dir select 0, _dir select 2, 0];
            {
                private _d = _x;
                {
                    private _p = _a vectorAdd (_v vectorMultiply (_d * _x));
                    if (!surfaceIsWater _p && { (_p isFlatEmpty [25, -1, 0.15, 20, 0, false, objNull]) isNotEqualTo [] }) exitWith { _spot = _p; };
                } forEach [-1, 1];
                if (_spot isNotEqualTo []) exitWith {};
            } forEach [250, 400, 150, 500, 100];
        };
        if (_spot isEqualTo []) then { _spot = [_fPos, 0, 300, 40, 0, 0.15, 0, [], [_fPos, _fPos]] call BIS_fnc_findSafePos; };
        private _pad = createVehicle ["Land_HelipadEmpty_F", [_spot select 0, _spot select 1, 0], [], 0, "CAN_COLLIDE"];
        _rec set ["pickupLz", _pad];
        if (local _plane) then {
            if !(_plane landAt [_pad, "LAND"]) then { _plane landAt _fId; };
        } else {
            [_plane, "landAt", [_pad, "LAND", _fId]] call AIC_fnc_do;
        };
    } else {
        [_plane, "landAt", _fId] call AIC_fnc_do;
    };
};

private _fnc_clearTurnaround = {
    params ["_rec"];
    if !((_rec getOrDefault ["task", "IDLE"]) in ["TRANSPORT", "TRANSPORTED"]) then {
        [_rec] call AIC_fnc_deleteHelipads;
    };
    _rec set ["airfield", -1];
    _rec set ["turnaround", -1];
};

{
    private _rec = _x;
    private _field = _rec getOrDefault ["airfield", -1];
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _grp = _rec getOrDefault ["group", grpNull];
    if (isNull _grp) then {
        if (_field >= 0) then { [_rec] call _fnc_clearTurnaround; };
        continue;
    };
    private _leader = leader _grp;
    private _plane = if (!isNull _leader && { alive _leader }) then { objectParent _leader } else { objNull };
    if (isNull _plane || { !(_plane isKindOf "Plane") } || { !alive _plane }) then {
        if (_field >= 0) then { [_rec] call _fnc_clearTurnaround; };
        continue;
    };

    // task left RTB externally: drop stale turnaround state without clobbering the new task
    if (_field >= 0 && { _task isNotEqualTo "RTB" }) then {
        [_rec] call _fnc_clearTurnaround;
        _field = -1;
    };

    // useAir turned off live: release any plane currently RTB to an airfield
    if (!_useAir) then {
        if (_field >= 0) then {
            [_rec] call AIC_fnc_deleteHelipads;
            [_plane, "land", "NONE"] call AIC_fnc_do;
            [_grp] call AIC_fnc_clearWaypoints;
            [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
            [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            [_rec] call AIC_fnc_setIdle;
            _changes = _changes + 1;
            ["%1: %2 (%3) released from airfield %4 turnaround (useAir disabled)", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
        };
        continue;
    };

    // ------------------------------------------------------------ on the way or down
    if (_field >= 0) then {
        private _fieldPos = _rec getOrDefault ["taskPos", []];
        if (!(_fieldPos isEqualType []) || { count _fieldPos < 2 }) then { _fieldPos = getPosATL _plane; };
        // still ours? The nearest held airfield to it is itself while it is
        private _heldList = call _fnc_ensureHeldAirfields;
        private _held = [_cmd, _fieldPos, _heldList] call AIC_fnc_heldAirfield;
        if ((_held param [0, -1]) isNotEqualTo _field) then {
            private _alt = [_cmd, getPosATL _plane, _heldList] call AIC_fnc_heldAirfield;
            if (_alt isEqualTo []) then {
                [_rec] call AIC_fnc_deleteHelipads;
                [_plane, "land", "NONE"] call AIC_fnc_do;
                [_grp] call AIC_fnc_clearWaypoints;
                [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
                [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
                [_rec] call AIC_fnc_setIdle;
                ["%1: %2 (%3) airfield %4 is lost and none is held, carries on as it is", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
            } else {
                _alt params ["_altId", "_altPos"];
                [_plane, _rec, _altId, _altPos] call _fnc_landPlane;
                _rec set ["airfield", _altId];
                _rec set ["turnaround", -1];
                _rec set ["taskPos", +_altPos];
                _rec set ["taskTime", time];
                ["%1: %2 (%3) airfield %4 is lost, diverts to airfield %5", [_side, groupId _grp, typeOf _plane, _field, _altId]] call AIC_fnc_log;
            };
            _changes = _changes + 1;
            continue;
        };
        private _down = isTouchingGround _plane && { (abs (speed _plane)) < 2 }
            && { (_plane distance2D _fieldPos) < AIC_AIRFIELD_TURNAROUND_RANGE };
        if (_down) then {
            private _since = _rec getOrDefault ["turnaround", -1];
            if (_since < 0) then {
                _rec set ["turnaround", time];
                ["%1: %2 (%3) is down at airfield %4, turnaround under way", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
                continue;
            };
            if ((time - _since) < AIC_TURNAROUND_TIME) then { continue };
            [_plane] call AIC_fnc_rearmVehicle;
            [_plane, "setFuel", 1] call AIC_fnc_do;
            _plane setDamage 0;
            // back to the combat posture the landing took away; a VTOL's
            // landing pad (transport record "pickupLz") is not needed now
            [_rec] call AIC_fnc_deleteHelipads;
            [_plane, "land", "NONE"] call AIC_fnc_do;
            [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
            [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            [_rec] call AIC_fnc_setIdle;
            _changes = _changes + 1;
            ["%1: %2 (%3) rearmed, refuelled and repaired at airfield %4", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
        } else {
            _rec set ["turnaround", -1];
            if ((time - (_rec getOrDefault ["taskTime", time])) > AIC_REARM_TIMEOUT) then {
                [_rec] call AIC_fnc_deleteHelipads;
                [_plane, "land", "NONE"] call AIC_fnc_do;
                [_grp] call AIC_fnc_clearWaypoints;
                [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
                [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
                [_rec] call AIC_fnc_setIdle;
                _rec set ["rearmGaveUp", time];
                _changes = _changes + 1;
                ["%1: %2 (%3) never made it down at airfield %4, carries on as it is", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
            };
        };
        continue;
    };

    // ------------------------------------------------------------ in need of a turnaround?
    private _free = switch (_task) do {
        case "IDLE": { true };
        case "SUPPORT": {
            private _loiterIdx = _grp getVariable ["AIC_airLoiterWp", -1];
            private _cur = currentWaypoint _grp;
            (_loiterIdx >= 0 && { _cur >= _loiterIdx }) || { _cur >= count waypoints _grp } || { (time - (_rec getOrDefault ["taskTime", 0])) > 600 }
        };
        default { false };
    };
    if (!_free) then { continue };
    // a plane that gave up on a landing tries again later, not every cycle
    if ((time - (_rec getOrDefault ["rearmGaveUp", -1e6])) < AIC_REARM_RETRY) then { continue };
    // (no ammunition counts only for a plane with weapons: an unarmed
    // transport has none to run out of, it is never sent back for it;
    // combat pylons count even without a turret weapon)
    private _armed = ([_plane] call AIC_fnc_vehicleArmament) > 0 || {
        (getPylonMagazines _plane) findIf {
            _x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag }
        } >= 0
    };
    private _hasAmmo = !_armed || { [_plane] call AIC_fnc_hasCombatAmmo };
    private _needs = !_hasAmmo || { (fuel _plane) < AIC_PLANE_RTB_FUEL } || { (damage _plane) > 0.3 };
    if (!_needs) then { continue };

    private _af = [_cmd, getPosATL _plane, call _fnc_ensureHeldAirfields] call AIC_fnc_heldAirfield;
    if (_af isEqualTo []) then { continue };
    _af params ["_id", "_fPos"];

    [_cmd, _grp, false] call AIC_fnc_setGroupSim;
    [_grp] call AIC_fnc_clearWaypoints;
    [_grp, "setBehaviour", "CARELESS"] call AIC_fnc_do;
    [_grp, "setCombatMode", "GREEN"] call AIC_fnc_do;
    [_plane, _rec, _id, _fPos] call _fnc_landPlane;

    _rec set ["task", "RTB"];
    _rec set ["taskPos", +_fPos];
    _rec set ["taskTime", time];
    _rec set ["objective", ""];
    _rec set ["airfield", _id];
    _rec set ["turnaround", -1];
    _rec set ["lastPos", getPosATL _leader];
    _rec set ["lastMoveTime", time];
    _changes = _changes + 1;

    ["%1: %2 (%3) goes to airfield %4 to rearm (%5)", [
        _side, groupId _grp, typeOf _plane, _id,
        [["no ammunition", "low fuel"] select _hasAmmo, "damaged"] select ((damage _plane) > 0.3 && { _hasAmmo } && { (fuel _plane) >= AIC_PLANE_RTB_FUEL })
    ]] call AIC_fnc_log;
} forEach _planes;

_changes
