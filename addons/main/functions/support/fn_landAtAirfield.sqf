/*
    Function: AIC_fnc_landAtAirfield

    Description:
        Assigns a plane to an airfield and orders it to land (server only).
        For a local plane, assignToAirport is called first. For a VTOL with
        a non-empty group record, resolves the airport's runway touchdown
        point from CfgWorlds ("ilsPosition" / "ilsDirection", SecondaryAirports
        indexed by _fId - 1 with isClass guards), picks a flat clear spot
        along the runway (falling back to BIS_fnc_findSafePos near the
        airport position), reuses an existing valid "pickupLz" pad in _rec
        if within 30 m (otherwise deletes the old pad and creates a new
        Land_HelipadEmpty_F saved under "pickupLz"), and issues
        landAt [_pad, _mode] with airport-id fallback (via AIC_fnc_do when
        remote). A VTOL in the air has its pilot's open move order ended first
        (doStop), else it takes off again for it. Non-VTOLs, omitted/empty
        records, and missing airport configs fall back directly to landAt _fId (deleting any stale "pickupLz" pad on
        _rec without touching "lz"). Keeps the Land_HelipadEmpty_F path for
        Arma 3 2.18+ compatibility.

    Parameters:
        0: OBJECT  - aircraft to land
        1: NUMBER  - airfield id (0 = main airport, 1+ = SecondaryAirports)
        2: HASHMAP - (optional) record storing "pickupLz" for VTOL pad reuse/cleanup
        3: STRING  - (optional) landing mode for VTOL pad landing, default "LAND"

    Returns:
        BOOL - true if a landing command was issued, false on invalid input/non-server

    Example:
        [_plane, _id, _rec, "LAND"] call AIC_fnc_landAtAirfield;
*/

params [
    ["_veh", objNull, [objNull]],
    ["_fId", -1, [0]],
    ["_rec", createHashMap, [createHashMap]],
    ["_mode", "LAND", [""]]
];

if (!isServer) exitWith { false };
if (isNull _veh || { !alive _veh } || { _fId < 0 }) exitWith { false };

_fId = round _fId;
if !((toUpperANSI _mode) in ["LAND", "GET IN", "GET OUT", "NONE"]) then {
    _mode = "LAND";
};

if (local _veh) then { _veh assignToAirport _fId; };

private _usedPad = false;
if ((getNumber (configOf _veh >> "vtol")) > 0 && { count _rec > 0 }) then {
    private _cfg = configFile >> "CfgWorlds" >> worldName;
    if (_fId > 0) then {
        private _sec = _cfg >> "SecondaryAirports";
        private _subs = if (isClass _sec) then { "true" configClasses _sec } else { [] };
        _cfg = _subs param [_fId - 1, configNull];
    };

    private _spot = [];
    private _oldPad = _rec getOrDefault ["pickupLz", objNull];
    if !(_oldPad isEqualType objNull) then { _oldPad = objNull; };
    if (!isNull _cfg) then {
        private _ils = getArray (_cfg >> "ilsPosition");
        private _dir = getArray (_cfg >> "ilsDirection");
        if (count _ils >= 2 && { (_ils select 0) != 0 || { (_ils select 1) != 0 } }) then {
            private _fPos = [_ils select 0, _ils select 1, 0];
            if (count _dir >= 3) then {
                private _v = vectorNormalized [_dir select 0, _dir select 2, 0];
                if (_v isNotEqualTo [0, 0, 0]) then {
                    {
                        private _d = _x;
                        {
                            private _p = _fPos vectorAdd (_v vectorMultiply (_d * _x));
                            private _clear = !surfaceIsWater _p
                                && { (_p isFlatEmpty [25, -1, 0.15, 20, 0, false, objNull]) isNotEqualTo [] }
                                && { ((_p nearObjects ["Land_HelipadEmpty_F", 45]) findIf { _x isNotEqualTo _oldPad }) < 0 }
                                && { ((_p nearEntities ["Air", 45]) findIf { _x isNotEqualTo _veh && { alive _x } }) < 0 };
                            if (_clear) exitWith { _spot = _p; };
                        } forEach [-1, 1];
                        if (_spot isNotEqualTo []) exitWith {};
                    } forEach [250, 400, 150, 500, 100];
                };
            };
            if (_spot isEqualTo []) then {
                private _blacklist = [];
                {
                    if (_x isNotEqualTo _oldPad) then { _blacklist pushBack [getPosATL _x, 45, 45, 0, false]; };
                } forEach (_fPos nearObjects ["Land_HelipadEmpty_F", 350]);
                {
                    if (_x isNotEqualTo _veh && { alive _x }) then { _blacklist pushBack [getPosATL _x, 45, 45, 0, false]; };
                } forEach (_fPos nearEntities ["Air", 350]);
                _spot = [_fPos, 0, 300, 40, 0, 0.15, 0, _blacklist, [_fPos, _fPos]] call BIS_fnc_findSafePos;
            };
        };
    };

    if (_spot isNotEqualTo []) then {
        private _pad = objNull;
        if (!isNull _oldPad && { (_oldPad distance2D _spot) <= 30 }) then {
            _pad = _oldPad;
        } else {
            if (!isNull _oldPad && { _oldPad isNotEqualTo (_rec getOrDefault ["lz", objNull]) }) then { deleteVehicle _oldPad; };
            _pad = createVehicle ["Land_HelipadEmpty_F", [_spot select 0, _spot select 1, 0], [], 0, "CAN_COLLIDE"];
            _rec set ["pickupLz", _pad];
        };
        // (a move order that is still open, to a waypoint that is gone by now, outlives the landing: the pilot
        // starts again for it. AIC_fnc_clearWaypoints lets him go for the next order)
        if (!isTouchingGround _veh) then { [driver _veh, "doStop"] call AIC_fnc_do; };
        if (local _veh) then {
            if (_veh landAt [_pad, _mode]) then {
                _usedPad = true;
            };
        } else {
            [_veh, "landAt", [_pad, _mode, _fId]] call AIC_fnc_do;
            _usedPad = true;
        };
    };
};

if (!_usedPad) then {
    // Delete only stale "pickupLz" (not AIC_fnc_deleteHelipads, which also
    // deletes an active "lz"). Keep the helipad path above for Arma 3 2.18+
    // compatibility; on 2.20+ landAt Syntax 4 (landAt _veh) can report status
    // (e.g. landResult == "NotFound") for a future compatibility bump.
    if ("pickupLz" in _rec) then {
        private _oldPad = _rec getOrDefault ["pickupLz", objNull];
        if (_oldPad isEqualType objNull && { !isNull _oldPad } && { _oldPad isNotEqualTo (_rec getOrDefault ["lz", objNull]) }) then {
            deleteVehicle _oldPad;
        };
        _rec set ["pickupLz", objNull];
    };
    if (local _veh) then {
        _veh landAt _fId;
    } else {
        [_veh, "landAt", _fId] call AIC_fnc_do;
    };
};

true
