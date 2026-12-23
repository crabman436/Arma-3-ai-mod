/*
    Function: AIC_fnc_transportRelocateLz

    Description:
        Relocates a transport helicopter's pickup LZ, drop LZ, or hot-LZ rope
        spot away from unusable terrain, threats, and other active transport
        helicopters' LZs (server only; I02 extraction from
        AIC_fnc_transportCycle). Updates the cargo record flag, tries counter,
        transport "lzMoveState" (shared across promoted riders), helipad
        (except "hotRope"), position keys, and transport waypoint.
        The drop LZ is moved up to AIC_LZ_MOVES times per ride, away from every
        LZ the helicopter could not land at (transport "badLz": [ride id,
        positions]); pickup, hot LZ and rope spot once. Leg "home" brings the
        ride back to the centre given, whatever was moved before, and starts
        the list anew.

    Parameters:
        0: HASHMAP - commander
        1: HASHMAP - cargo group record
        2: HASHMAP - transport group record
        3: GROUP   - transport group
        4: OBJECT  - transport helicopter
        5: STRING  - leg: "pickup", "drop", "home" or "hotRope"
        6: ARRAY   - active transport helicopters to keep clear of
        7: ARRAY   - active transport group records
        8: HASHMAP - commander groupData
        9: ARRAY   - (optional) search centre override, default []
        10: STRING - (optional) move flag override, default ""

    Returns:
        BOOL - true if the LZ or rope spot was relocated

    Example:
        [_cmd, _rec, _tRec, _tGroup, _veh, "drop", _heliVehs, _transportRecs, _groupData] call AIC_fnc_transportRelocateLz;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_rec", createHashMap, [createHashMap]],
    ["_tRec", createHashMap, [createHashMap]],
    ["_tGroup", grpNull, [grpNull]],
    ["_veh", objNull, [objNull]],
    ["_leg", "drop", [""]],
    ["_heliVehs", [], [[]]],
    ["_transportRecs", [], [[]]],
    ["_groupData", createHashMap, [createHashMap]],
    ["_center", [], [[]]],
    ["_flag", "", [""]]
];

if (!isServer || { count _cmd == 0 } || { count _rec == 0 } || { count _tRec == 0 } || { isNull _tGroup } || { isNull _veh }) exitWith { false };

private _fnc_validPos = {
    params [["_p", []]];
    _p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 }
};

// busy LZs and other active transport helicopters to keep clear of
private _busy = [];
{
    if (_x isNotEqualTo _veh && { alive _x }) then { _busy pushBack (getPosATL _x); };
} forEach _heliVehs;
{
    if (_x isEqualTo _tRec || { (_x getOrDefault ["type", ""]) isNotEqualTo "HELI" }) then { continue };
    private _d = _x getOrDefault ["dropPos", []];
    if ([_d] call _fnc_validPos) then { _busy pushBack _d; };
    private _cg = _x getOrDefault ["transport", grpNull];
    private _cr = if (_cg isEqualType grpNull && { !isNull _cg }) then { _groupData getOrDefault [hashValue _cg, createHashMap] } else { createHashMap };
    if ((_cr getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP") then {
        private _p = _x getOrDefault ["pickupPos", []];
        if ([_p] call _fnc_validPos) then { _busy pushBack _p; };
    };
} forEach _transportRecs;

private _fnc_clearBusy = {
    params ["_q"];
    (_busy findIf { (_x distance2D _q) < AIC_LZ_SEPARATION }) < 0
};

// hot-LZ fallback for a rope insertion: find a clear safe rope spot near _center
if (_leg isEqualTo "hotRope") exitWith {
    private _rid = _tRec getOrDefault ["rideId", -1];
    private _ms = _tRec getOrDefault ["lzMoveState", [-2, []]];
    if (_ms isEqualType [] && { count _ms >= 2 } && { (_ms select 0) isEqualTo _rid } && { "hotLzMoved" in (_ms select 1) }) exitWith { false };
    if !([_center] call _fnc_validPos) exitWith { false };
    private _c = [_center select 0, _center select 1, 0];
    private _rp = [_c, 150] call AIC_fnc_ropePoint;
    if (_rp isNotEqualTo [] && { !([_rp] call _fnc_clearBusy) }) then {
        private _altRp = [];
        {
            private _q = [_c getPos [AIC_LZ_SEPARATION + 40, _x], 40] call AIC_fnc_ropePoint;
            if (_q isNotEqualTo [] && { [_q] call _fnc_clearBusy }
                && { ([_cmd, _q, AIC_ROPE_SAFE_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }) exitWith { _altRp = _q; };
        } forEach [0, 90, 180, 270, 45, 135, 225, 315];
        if (_altRp isNotEqualTo []) then { _rp = _altRp; };
    };
    if (_rp isEqualTo [] || { !([_rp] call _fnc_clearBusy) }
        || { ([_cmd, _rp, AIC_ROPE_SAFE_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo [] }) exitWith { false };
    _rec set ["hotLzMoved", true];
    private _mf = if (_ms isEqualType [] && { count _ms >= 2 } && { (_ms select 0) isEqualTo _rid }) then { +(_ms select 1) } else { [] };
    _mf pushBackUnique "hotLzMoved";
    _tRec set ["lzMoveState", [_rid, _mf]];
    _rec set ["dropPos", +_rp];
    _tRec set ["dropPos", +_rp];
    _tRec set ["taskPos", +_rp];
    private _iU = _tRec getOrDefault ["wpUnload", -1];
    if (_iU isEqualType 0 && { _iU >= 0 } && { _iU < count (waypoints _tGroup) }) then {
        [_tGroup, _iU] setWaypointPosition [_rp, 0];
    };
    true
};

private _isPickup = _leg isEqualTo "pickup";
if (_flag isEqualTo "") then { _flag = ["dropLzMoved", "pickupLzMoved"] select _isPickup; };
private _isHome = _leg isEqualTo "home";
private _ridPre = _tRec getOrDefault ["rideId", -1];
// LZs of this ride it could not land at (drop LZ only)
private _badRec = _tRec getOrDefault ["badLz", [-2, []]];
private _bad = if (!_isHome && { _badRec isEqualType [] } && { count _badRec >= 2 } && { (_badRec select 0) isEqualTo _ridPre }) then { +(_badRec select 1) } else { [] };
private _isDropMove = _flag isEqualTo "dropLzMoved";
if (_isDropMove && { count _bad >= AIC_LZ_MOVES }) exitWith { false };
if (!_isDropMove && { _rec getOrDefault [_flag, false] }) exitWith { false };
private _msPre = _tRec getOrDefault ["lzMoveState", [-2, []]];
if (!_isDropMove && { _msPre isEqualType [] } && { count _msPre >= 2 } && { (_msPre select 0) isEqualTo _ridPre } && { _flag in (_msPre select 1) }) exitWith { false };
// (a search that finds nothing does not use the move up; three tries)
private _tries = if (_isHome) then { 1 } else { (_rec getOrDefault [_flag + "Tries", 0]) + 1 };
_rec set [_flag + "Tries", _tries];
if (_tries > 3) exitWith { false };
private _posKey = ["dropPos", "pickupPos"] select _isPickup;
private _padKey = ["lz", "pickupLz"] select _isPickup;
private _wpKey = ["wpUnload", "wpLoad"] select _isPickup;

private _old = if (_center isEqualTo []) then { _rec getOrDefault [_posKey, getPosATL _veh] } else { _center };
private _c = [_old select 0, _old select 1, 0];
// a hot LZ is moved AIC_LZ_OFFSET_HELI short of the threat: search only so
// far around that spot that the new pad stays out of AIC_HOT_LZ_RADIUS
private _maxR = [400, (AIC_LZ_OFFSET_HELI - AIC_HOT_LZ_RADIUS - 20) max 50] select (_flag isEqualTo "hotLzMoved");
// (nor back to an LZ that did not work)
if (_isDropMove && { !_isHome }) then { _bad pushBack _c; };
private _fnc_notBad = {
    params ["_q"];
    count _bad < 2 || { (_bad findIf { (_x distance2D _q) < AIC_LZ_BAD_RADIUS }) < 0 }
};
private _p = [_c, 20, _maxR, 15, 0, 0.2, 0, [], [_c, _c]] call BIS_fnc_findSafePos;
if (_p isEqualType [] && { count _p >= 2 }) then {
    // with room for its rotors (AIC_fnc_clearLz)
    _p = [[_p select 0, _p select 1, 0], _veh, 60 min _maxR] call AIC_fnc_clearLz;
    if (_p isEqualTo [] || { (_p distance2D _c) < 20 } || { (_p distance2D _c) > _maxR } || { !([_p] call _fnc_clearBusy) } || { !([_p] call _fnc_notBad) }) then { _p = []; };
} else {
    _p = [];
};
if (_p isEqualTo []) then {
    // with room for the rotors, else at least flat and empty
    private _r1 = ((AIC_LZ_SEPARATION + 40) min _maxR) max 25;
    {
        _x params ["_rad", "_roomy"];
        {
            private _q = _c getPos [_rad, _x];
            _q = [_q select 0, _q select 1, 0];
            if (!surfaceIsWater _q && { (_q distance2D _c) >= 20 } && { (_q distance2D _c) <= _maxR }
                && { [_q] call _fnc_clearBusy } && { [_q] call _fnc_notBad }
                && { (_q isFlatEmpty [12, -1, 0.25, 12, 0, false]) isNotEqualTo [] }
                && { !_roomy || { ([_q, _veh, 0] call AIC_fnc_clearLz) isNotEqualTo [] } }) exitWith { _p = _q; };
        } forEach [0, 90, 180, 270, 45, 135, 225, 315];
        if (_p isNotEqualTo []) exitWith {};
    } forEach [[_r1, true], [_maxR, true], [_r1, false], [_maxR, false]];
};
// (home: the spot itself rather than nothing, it took off from there)
if (_p isEqualTo [] && { _isHome }) then { _p = _c; };
if (_p isEqualTo []) exitWith { false };

if (_isDropMove) then {
    _tRec set ["badLz", [_ridPre, _bad]];
    // the next move gets its own three tries
    _rec set [_flag + "Tries", 0];
};
_rec set [_flag, true];
private _rid = _tRec getOrDefault ["rideId", -1];
private _ms = _tRec getOrDefault ["lzMoveState", [-2, []]];
private _mf = if (_ms isEqualType [] && { count _ms >= 2 } && { (_ms select 0) isEqualTo _rid }) then { +(_ms select 1) } else { [] };
_mf pushBackUnique _flag;
_tRec set ["lzMoveState", [_rid, _mf]];
private _pad = _tRec getOrDefault [_padKey, objNull];
if (_pad isEqualType objNull && { !isNull _pad }) then { deleteVehicle _pad; };
_pad = createVehicle ["Land_HelipadEmpty_F", _p, [], 0, "CAN_COLLIDE"];
_tRec set [_padKey, _pad];
_rec set [_posKey, +_p];
_tRec set [_posKey, +_p];
if (!_isPickup) then { _tRec set ["taskPos", +_p]; };

private _i = _tRec getOrDefault [_wpKey, -1];
if (_i isEqualType 0 && { _i >= 0 } && { _i < count (waypoints _tGroup) }) then {
    [_tGroup, _i] setWaypointPosition [_p, 0];
    // also re-arms a TR UNLOAD the helicopter had already completed
    if ((currentWaypoint _tGroup) >= _i) then { [_tGroup, "setCurrentWaypoint", [_tGroup, _i]] call AIC_fnc_do; };
};
[_veh, "land", "NONE"] call AIC_fnc_do;
true
