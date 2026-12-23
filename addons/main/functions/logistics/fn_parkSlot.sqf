/*
 * Name: AIC_fnc_parkSlot
 * Description:
 *   A parking place at a base for a vehicle group (server only, setting
 *   "useVehicleParks"). Each base lays out, the first time it is asked, a
 *   motor pool on open flat ground (AIC_fnc_bestPlace): up to 20 places in rows for ground
 *   vehicles ("parkSlots"; 7 m side by side, rows 13 m apart, off roads and
 *   runways (AIC_fnc_onRunway), facing out of the base: "parkDir") and up
 *   to 6 for helicopters ("heliSlots"; helipads that stand there come
 *   first), each helicopter place with an invisible helipad so the pilot lands there
 *   (base key "heliPads", deleted by AIC_fnc_removeCommander).
 *   A group keeps its place while its record "home" is this base, also
 *   while it is away on a ride or an attack; a group that moves home gives
 *   it up. A group without a home (helicopters) keeps it while its
 *   "parkBase" (set here: the base it was last given a place at) is this
 *   base, and gives it up when it parks at another base.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - vehicle group
 *   2: HASHMAP - base objective record
 *   3: BOOL    - (optional) helicopter place, default false
 *
 * Returns:
 *   ARRAY - [x, y, 0], [] if there is no base, no park or no free place
 *
 * Example:
 *   private _slot = [_cmd, _group, _baseRecord, true] call AIC_fnc_parkSlot;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_isHeli", false, [false]]
];

if (!isServer || {isNull _group} || {count _obj == 0}) exitWith {[]};
if !((_obj getOrDefault ["isBase", false]) isEqualTo true) exitWith {[]};
if !(([_cmd, "useVehicleParks"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
    if (count _rec > 0 && { "parkPad" in _rec }) then { _rec set ["parkPad", objNull]; };
    []
};

private _key = ["parkSlots", "heliSlots"] select _isHeli;

// --- lay the park out once ------------------------------------------------------
if !(_key in _obj) then {
    private _c = _obj get "pos";
    _c = [_c select 0, _c select 1, 0];
    private _otherKey = ["heliSlots", "parkSlots"] select _isHeli;
    private _otherSlots = +(_obj getOrDefault [_otherKey, []]);
    if !(_otherSlots isEqualType []) then { _otherSlots = []; };
    private _minCentreGap = [55, 65] select _isHeli;
    private _minSlotGap = [20, 30] select _isHeli;
    // ground: side by side 7 m apart, rows 13 m apart (room to drive out);
    // helicopters: 40 m all round
    private _size = [13, 40] select _isHeli;
    private _gap = [7, 40] select _isHeli;
    private _cols = [5, 3] select _isHeli;
    private _rows = [4, 2] select _isHeli;
    private _reach = ((_obj getOrDefault ["radius", 300]) min 250) max 60;
    // open flat ground by the engine's terrain scoring, else the old safe-spot search
    private _centre = [_c, _reach, "meadow - forest - 2*trees - 3*houses - 10*sea - 2*hills", _size] call AIC_fnc_bestPlace;
    if (_centre isEqualTo []) then {
        _centre = [_c, 30, _reach, 20, 0, 0.15, 0, [], [_c, _c]] call BIS_fnc_findSafePos;
    };
    if (_otherSlots isNotEqualTo [] && { (_otherSlots findIf { (_x distance2D _centre) < _minCentreGap }) >= 0 }) then {
        private _baseDir = _c getDir _centre;
        private _shiftDist = (_reach * 0.65) max 65;
        {
            private _cand = _c getPos [_shiftDist, _x];
            _cand = [_cand select 0, _cand select 1, 0];
            if (!surfaceIsWater _cand && { !([_cand] call AIC_fnc_onRunway) }
                && { (_otherSlots findIf { (_x distance2D _cand) < _minCentreGap }) < 0 }
                && { (_cand isFlatEmpty [15, -1, 0.25, 15, 0, false]) isNotEqualTo [] }) exitWith {
                _centre = _cand;
            };
        } forEach [_baseDir + 180, _baseDir + 90, _baseDir - 90, _baseDir + 135, _baseDir - 135, _baseDir + 45, _baseDir - 45];
    };
    private _dir = _c getDir _centre;
    private _slots = [];
    if (_isHeli) then {
        // the base's own helipads first (not the invisible ones of rides), and
        // clear of the places vehicles were given (AIC_fnc_parkVehicles)
        {
            private _p = getPosATL _x;
            _p = [_p select 0, _p select 1, 0];
            if ((_slots findIf {(_x distance2D _p) < 25}) < 0 && {count _slots < 8}) then {_slots pushBack _p};
        } forEach ((nearestObjects [_c, ["HeliH"], (_obj getOrDefault ["radius", 300]) max 150]) select {!(_x isKindOf "Land_HelipadEmpty_F")});
        private _places = _obj getOrDefault ["parkPlaces", []];
        {
            private _at = _places param [_x, []];
            if (_at isNotEqualTo []) then {_otherSlots pushBackUnique (_at select 0)};
        } forEach (keys (_obj getOrDefault ["parkClaims", createHashMap]));
        private _pads = _slots apply {createVehicle ["Land_HelipadEmpty_F", _x, [], 0, "CAN_COLLIDE"]};
        if (_pads isNotEqualTo []) then {_obj set ["heliPads", _pads]};
    };
    private _real = +_slots;
    // what is still to be dug in here (AIC_fnc_fortifyPlan)
    private _dug = (((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]) select { (_x select 2) isEqualType [] }) apply { _x select 2 };
    // and the stacks of its depot (AIC_fnc_depotSpots)
    {{_dug pushBack (_x select 0)} forEach _y} forEach ((_obj getOrDefault ["depot", createHashMap]) getOrDefault ["spots", createHashMap]);
    private _digRoom = [8, AIC_HELI_ROOM] select _isHeli;
    for "_r" from 0 to (_rows - 1) do {
        for "_col" from 0 to (_cols - 1) do {
            private _p = (_centre getPos [(_r - (_rows - 1) / 2) * _size, _dir]) getPos [(_col - (_cols - 1) / 2) * _gap, _dir + 90];
            _p = [_p select 0, _p select 1, 0];
            // dry, flat and empty, off the roads and the runways, clear of the opposite park
            if (!surfaceIsWater _p && {!isOnRoad _p} && {!([_p] call AIC_fnc_onRunway)}
                && {(_otherSlots findIf { (_x distance2D _p) < _minSlotGap }) < 0}
                && {(_real findIf { (_x distance2D _p) < 35 }) < 0}
                && {(_dug findIf { (_x distance2D _p) < _digRoom }) < 0}
                && {(_p isFlatEmpty [_gap * 0.4, -1, 0.3, _gap * 0.4, 0, false]) isNotEqualTo []}) then {
                _slots pushBack _p;
                if (_isHeli) then {
                    private _pads = _obj getOrDefault ["heliPads", []];
                    _pads pushBack (createVehicle ["Land_HelipadEmpty_F", _p, [], 0, "CAN_COLLIDE"]);
                    _obj set ["heliPads", _pads];
                };
            };
        };
    };
    // cache empty layouts too so unsuitable terrain is not re-scanned every call
    _obj set [_key, _slots];
    if (_slots isNotEqualTo []) then {
        // the way parked vehicles face: out of the base (AIC_fnc_fortifyCycle lines them up)
        if (!_isHeli) then {_obj set ["parkDir", _dir]};
        ["%1: %2 park at '%3' with %4 places", [
            _cmd getOrDefault ["side", sideUnknown], ["vehicle", "helicopter"] select _isHeli,
            _obj getOrDefault ["name", ""], count _slots
        ]] call AIC_fnc_log;
    };
};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _slots = _obj getOrDefault [_key, []];
if (_slots isEqualTo []) exitWith {
    if (_isHeli && { count _rec > 0 }) then { _rec set ["parkPad", objNull]; };
    []
};

// --- find its place --------------------------------------------------------------
private _claimKey = _key + "Claims";
private _claims = _obj getOrDefault [_claimKey, createHashMap];
_obj set [_claimKey, _claims];
private _id = _obj getOrDefault ["id", ""];
private _clearRadius = [5, 14] select _isHeli;

private _free = -1;
private _own = -1;
{
    private _holder = _claims getOrDefault [_forEachIndex, grpNull];
    if (_holder isEqualTo _group) exitWith {_own = _forEachIndex};
    if (_free < 0) then {
        private _canReclaim = if (isNull _holder || {({alive _x} count (units _holder)) == 0}) then {
            true
        } else {
            // the holder still parks here: its home, or for a group without a
            // home (helicopters) the base it was given this place at
            private _hRec = _groupData getOrDefault [hashValue _holder, createHashMap];
            private _hHome = _hRec getOrDefault ["home", ""];
            _hHome isNotEqualTo _id && {_hHome isNotEqualTo "" || {(_hRec getOrDefault ["parkBase", ""]) isNotEqualTo _id}}
        };
        // a vehicle, helicopter or wreck still standing on the slot keeps it taken
        if (_canReclaim && {(nearestObjects [_slots select _forEachIndex, ["LandVehicle", "Air"], _clearRadius]) isEqualTo []}) then {
            _free = _forEachIndex;
        };
    };
} forEach _slots;

private _index = if (_own >= 0) then {_own} else {_free};
if (_index < 0) exitWith {
    // no place here: a pad of another base must not be landed on
    if (_isHeli && { count _rec > 0 }) then { _rec set ["parkPad", objNull]; };
    []
};

_claims set [_index, _group];
if (count _rec > 0) then {
    // a group without a home keeps the claim by it while away (a sortie, a
    // ride); a place at another base frees this one
    _rec set ["parkBase", _id];
    // a helicopter is told to land on its own pad (AIC_fnc_monitorOrders, RTB)
    if (_isHeli) then {
        _rec set ["parkPad", (_obj getOrDefault ["heliPads", []]) param [_index, objNull]];
    };
};
+(_slots select _index)
