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
            is assigned and told to land there via AIC_fnc_landAtAirfield
            (assignToAirport when local; landAt, or for VTOLs an invisible
            pad "pickupLz" along the runway with airport-id fallback). Task
            "RTB", taskPos the airfield, record "airfield" its id,
            "turnaround" -1. Without one the plane stays up as it is.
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
            down anywhere else is not serviced). While a supply truck can come
            (AIC_fnc_supplyTruckNear) it waits for the trucks
            (AIC_fnc_supplyCycle), up to AIC_TURNAROUND_TRUCK seconds, and is
            ready as soon as it needs nothing more; without one it is rearmed
            (AIC_fnc_rearmVehicle), refuelled and repaired after
            AIC_TURNAROUND_TIME seconds. Then
            "pickupLz"/"airfield" are cleared and the task becomes IDLE, so
            AIC_fnc_supportCycle can send it up again. Not down after
            AIC_REARM_TIMEOUT seconds -> given up ("rearmGaveUp" set to now,
            retried after AIC_REARM_RETRY s), the plane goes on as it is.
          - on the ground without a job (setting "planesWait"): held there,
            CARELESS with its landing order dropped (group variable
            "AIC_parked"), until AIC_fnc_clearWaypoints lets it go for its
            next order. An AI pilot starts up and taxies about by himself
            otherwise, and wrecks the plane as soon as it leaves the taxiways.
            Not a plane with waypoints of its own, or with a player aboard.
        The airfield is one without a known enemy near it, unless the plane
        is all but out of fuel (AIC_fnc_quietAirfields) or on the ground
        already: it is served where it stands. Helicopters land in
        their parks and are served by the supply trucks (AIC_fnc_supplyCycle),
        or without a truck by AIC_fnc_heliService, called here first.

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
if (([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true) then {[_cmd] call AIC_fnc_heliService};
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

private _fnc_clearTurnaround = {
    params ["_rec"];
    if !((_rec getOrDefault ["task", "IDLE"]) in ["TRANSPORT", "TRANSPORTED"]) then {
        [_rec] call AIC_fnc_deleteHelipads;
    };
    _rec set ["airfield", -1];
    _rec set ["turnaround", -1];
};

// a plane on the ground without a job stays where it is
private _planesWait = ([_cmd, "planesWait"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_hold = {
    params ["_grp", "_plane"];
    if (!_planesWait || { !isTouchingGround _plane } || { (abs (speed _plane)) > AIC_PLANE_TAXI_SPEED }) exitWith {};
    if ((_grp getVariable ["AIC_parked", false]) || { ((crew _plane) findIf { isPlayer _x }) >= 0 }) exitWith {};
    // somewhere to go by the mission maker's waypoints
    private _cur = currentWaypoint _grp;
    if (((waypoints _grp) findIf { (_x select 1) >= _cur && { ((waypointPosition _x) distance2D _plane) > 200 } }) >= 0) exitWith {};
    [_plane, "land", "NONE"] call AIC_fnc_do;
    [_grp, "setBehaviour", "CARELESS"] call AIC_fnc_do;
    [_grp, "setCombatMode", "GREEN"] call AIC_fnc_do;
    [_plane, "engineOn", false] call AIC_fnc_do;
    _grp setVariable ["AIC_parked", true];
};

private _fnc_releasePlane = {
    params ["_grp", "_rec", "_plane"];
    [_rec] call AIC_fnc_deleteHelipads;
    [_plane, "land", "NONE"] call AIC_fnc_do;
    [_plane, "engineOn", true] call AIC_fnc_do;
    [_grp] call AIC_fnc_clearWaypoints;
    if (!isTouchingGround _plane) then {
        private _hq = _cmd getOrDefault ["hq", []];
        if !(_hq isEqualType [] && { count _hq >= 2 }) then { _hq = getPosATL _plane; };
        private _wp = _grp addWaypoint [[_hq select 0, _hq select 1, 0], 0];
        _wp setWaypointType "LOITER";
        _wp setWaypointLoiterType "CIRCLE_L";
        _wp setWaypointLoiterRadius 1200;
        _wp setWaypointBehaviour "AWARE";
        _wp setWaypointCombatMode "YELLOW";
        _wp setWaypointSpeed "NORMAL";
        _wp setWaypointCompletionRadius 100;
        [_grp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
        _grp setVariable ["AIC_airLoiterWp", _wp select 1];
    };
    [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_rec] call AIC_fnc_setIdle;
};

{
    private _rec = _x;
    private _field = _rec getOrDefault ["airfield", -1];
    private _hasField = _field isEqualType 0 && { _field >= 0 };
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _grp = _rec getOrDefault ["group", grpNull];
    if (isNull _grp) then {
        if (_hasField) then { [_rec] call _fnc_clearTurnaround; };
        continue;
    };
    private _leader = [_grp] call AIC_fnc_groupLeader;
    private _plane = if (!isNull _leader && { alive _leader }) then { objectParent _leader } else { objNull };
    if (isNull _plane || { !(_plane isKindOf "Plane") } || { !alive _plane } || { !alive (driver _plane) }) then {
        _plane = objNull;
        {
            private _pv = objectParent _x;
            if (alive _x && { !isNull _pv } && { _pv isKindOf "Plane" } && { alive _pv } && { alive (driver _pv) }) exitWith {
                _plane = _pv;
            };
        } forEach (units _grp);
    };
    if (isNull _plane) then {
        if (_hasField) then { [_rec] call _fnc_clearTurnaround; };
        continue;
    };

    // task left RTB externally: drop stale turnaround state without clobbering the new task
    if (_hasField && { _task isNotEqualTo "RTB" }) then {
        [_rec] call _fnc_clearTurnaround;
        _field = -1;
        _hasField = false;
    };

    // useAir turned off live: release any plane currently RTB to an airfield
    if (!_useAir) then {
        if (_hasField) then {
            [_grp, _rec, _plane] call _fnc_releasePlane;
            _changes = _changes + 1;
            ["%1: %2 (%3) released from airfield %4 turnaround (useAir disabled)", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
        };
        continue;
    };

    // ------------------------------------------------------------ on the way or down
    if (_hasField) then {
        private _fieldPos = _rec getOrDefault ["taskPos", []];
        if (!(_fieldPos isEqualType []) || { count _fieldPos < 2 }) then { _fieldPos = getPosATL _plane; };
        // still ours? The nearest held airfield to it is itself while it is
        private _heldList = call _fnc_ensureHeldAirfields;
        private _held = [_cmd, _fieldPos, _heldList] call AIC_fnc_heldAirfield;
        if ((_held param [0, -1]) isNotEqualTo _field) then {
            private _alt = [_cmd, getPosATL _plane, _heldList] call AIC_fnc_heldAirfield;
            if (_alt isEqualTo [] || { !canMove _plane }) then {
                [_grp, _rec, _plane] call _fnc_releasePlane;
                ["%1: %2 (%3) airfield %4 is lost and cannot divert, carries on as it is", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
            } else {
                _alt params ["_altId", "_altPos"];
                [_rec] call AIC_fnc_deleteHelipads;
                [_plane, "land", "NONE"] call AIC_fnc_do;
                [_plane, "engineOn", true] call AIC_fnc_do;
                [_plane, _altId, _rec, "LAND"] call AIC_fnc_landAtAirfield;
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
            private _left = [_plane, true] call AIC_fnc_vehicleNeeds;
            private _byTruck = [_cmd, getPosATL _plane, _left] call AIC_fnc_supplyTruckNear;
            if (_byTruck && { (time - _since) < AIC_TURNAROUND_TRUCK }) then { continue };
            if (_left isNotEqualTo [] && { (time - _since) < AIC_TURNAROUND_TIME }) then { continue };
            [_plane, _left] call AIC_fnc_serviceVehicle;
            // back to the combat posture the landing took away; a VTOL's
            // landing pad (transport record "pickupLz") is not needed now
            [_rec] call AIC_fnc_deleteHelipads;
            [_plane, "land", "NONE"] call AIC_fnc_do;
            [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
            [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            [_rec] call AIC_fnc_setIdle;
            [_grp, _plane] call _fnc_hold;
            _changes = _changes + 1;
            ["%1: %2 (%3) rearmed, refuelled and repaired at airfield %4 after %5 s%6", [
                _side, groupId _grp, typeOf _plane, _field, round (time - _since), ["", " by the trucks"] select (_left isEqualTo [])
            ]] call AIC_fnc_log;
        } else {
            _rec set ["turnaround", -1];
            if ((time - (_rec getOrDefault ["taskTime", time])) > AIC_REARM_TIMEOUT) then {
                [_grp, _rec, _plane] call _fnc_releasePlane;
                _rec set ["rearmGaveUp", time];
                _changes = _changes + 1;
                ["%1: %2 (%3) never made it down at airfield %4, carries on as it is", [_side, groupId _grp, typeOf _plane, _field]] call AIC_fnc_log;
            };
        };
        continue;
    };

    // ------------------------------------------------------------ on the ground without a job
    if (_task isEqualTo "IDLE") then { [_grp, _plane] call _fnc_hold; };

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
    // ground-capable aircraft rearm when out of ground ordnance even if
    // air-to-air missiles remain, while pure AA fighters check any combat ammo)
    private _pylons = getPylonMagazines _plane;
    private _hasGroundWep = (_pylons findIf { _x isNotEqualTo "" && { [_x, true] call AIC_fnc_isCombatMag } }) >= 0;
    if (!_hasGroundWep) then {
        _hasGroundWep = (([_plane] call AIC_fnc_vehicleWeapons) findIf {
            private _w = _x;
            ((compatibleMagazines _w) findIf { [_x, true] call AIC_fnc_isCombatMag }) >= 0
        }) >= 0;
    };
    private _armed = ([_plane] call AIC_fnc_vehicleArmament) > 0 || {
        (_pylons findIf {
            _x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag }
        }) >= 0
    };
    private _hasAmmo = !_armed || { [_plane, _hasGroundWep] call AIC_fnc_hasCombatAmmo };
    private _needs = !_hasAmmo || { (fuel _plane) < AIC_PLANE_RTB_FUEL } || { (damage _plane) > 0.3 };
    if (!_needs) then { continue };

    private _fields = call _fnc_ensureHeldAirfields;
    if (!isTouchingGround _plane) then { _fields = [_cmd, _fields, fuel _plane] call AIC_fnc_quietAirfields; };
    private _af = [_cmd, getPosATL _plane, _fields] call AIC_fnc_heldAirfield;
    if (_af isEqualTo []) then { continue };
    _af params ["_id", "_fPos"];

    private _alreadyDown = isTouchingGround _plane && { (abs (speed _plane)) < 2 }
        && { (_plane distance2D _fPos) < AIC_AIRFIELD_TURNAROUND_RANGE };
    if (!_alreadyDown && { !canMove _plane }) then { continue };

    [_cmd, _grp, false] call AIC_fnc_setGroupSim;
    [_grp] call AIC_fnc_clearWaypoints;
    [_grp, "setBehaviour", "CARELESS"] call AIC_fnc_do;
    [_grp, "setCombatMode", "GREEN"] call AIC_fnc_do;
    [_rec] call AIC_fnc_deleteHelipads;
    if (!_alreadyDown) then {
        [_plane, _id, _rec, "LAND"] call AIC_fnc_landAtAirfield;
    };

    _rec set ["task", "RTB"];
    _rec set ["taskPos", +_fPos];
    _rec set ["taskTime", time];
    _rec set ["objective", ""];
    _rec set ["airfield", _id];
    _rec set ["turnaround", [-1, time] select _alreadyDown];
    _rec set ["lastPos", if (!isNull _leader && { alive _leader }) then { getPosATL _leader } else { getPosATL _plane }];
    _rec set ["lastMoveTime", time];
    _changes = _changes + 1;

    ["%1: %2 (%3) goes to airfield %4 to rearm (%5)", [
        _side, groupId _grp, typeOf _plane, _id,
        [["no ammunition", "low fuel"] select _hasAmmo, "damaged"] select ((damage _plane) > 0.3 && { _hasAmmo } && { (fuel _plane) >= AIC_PLANE_RTB_FUEL })
    ]] call AIC_fnc_log;
} forEach _planes;

_changes
