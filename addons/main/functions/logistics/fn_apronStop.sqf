/*
 * Name: AIC_fnc_apronStop
 * Description:
 *   Where a supply truck stops at an aircraft on the ground, and how it gets
 *   there (AIC_fnc_supplyCycle, setting "carefulTrucks"). Three places: on the
 *   right, on the left (6 m outside the wing tip or the rotor, level with the
 *   middle) and behind the tail. The truck gets the nearer side, another truck
 *   for the same aircraft the other one. A place is out where another vehicle
 *   or aircraft stands, or a wall; one on a runway or taxiway comes last. All of
 *   them in use: it waits AIC_APRON_WAIT m away, not ahead of the nose (0). All of
 *   them blocked and no other truck there: the nearer side after all (3).
 *   An aircraft with very long wings (more than 18 m each) is served from
 *   behind only: beside it a truck would be out of reach or under the wing.
 *   The truck comes along the aircraft, from the front or from behind,
 *   and drives on the same way afterwards. To the far side it goes round the
 *   tail, or crosses at least 25 m ahead of the nose when it comes from there.
 *
 * Parameters:
 *   0: OBJECT - truck
 *   1: OBJECT - aircraft
 *   2: ARRAY  - (optional) places (numbers as below) other trucks have there, default []
 *
 * Returns:
 *   ARRAY - [place: 1 right, -1 left, 2 behind, 3 as good as it gets, 0 waits; where
 *           it stops, points on the way there, the point it drives on to when it is
 *           done ([] = none)]
 *
 * Example:
 *   ([_truck, _plane, [1]] call AIC_fnc_apronStop) params ["_side", "_stop", "_way", "_exit"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_truck", objNull, [objNull]], ["_air", objNull, [objNull]], ["_used", [], [[]]]];

if (isNull _truck || {isNull _air}) exitWith {[0, [], [], []]};
private _c = getPosATL _air;
private _d = getDir _air;
// m to its right, m ahead of its middle -> position on the ground
private _fnc_at = {
    params ["_x", "_y"];
    [(_c select 0) + _x * cos _d + _y * sin _d, (_c select 1) - _x * sin _d + _y * cos _d, 0]
};
// (AIC_fnc_onRunway: lines along the middle of runways and taxiways; an aircraft often stands on one)
private _fnc_rolls = {
    params ["_p"];
    [_p, AIC_APRON_RUNWAY] call AIC_fnc_onRunway
};
// half the width and half the length; a rotor counts whole (the blades may stand at an angle)
private _fnc_half = {
    params ["_v"];
    private _turns = _v isKindOf "Helicopter" || {getNumber (configOf _v >> "vtol") > 0};
    (if (_turns) then {boundingBoxReal _v} else {boundingBoxReal [_v, "Geometry"]}) params ["_lo", "_hi"];
    private _hx = (abs (_lo select 0)) max (_hi select 0);
    [if (_turns) then {1.1 * _hx + 0.5} else {_hx}, (abs (_lo select 1)) max (_hi select 1)]
};
([_air] call _fnc_half) params ["_hx", "_hy"];
private _wide = _hx > 18;
// (so that the truck reaches it: AIC_SUPPLY_REACH)
_hx = _hx min 18;
_hy = _hy min 17;
private _off = _hx + 6;
private _back = _hy + 7;

// what stands about there
private _around = ((_c nearEntities [["LandVehicle", "Air", "Ship"], AIC_APRON_WAIT + 40]) - [_truck, _air]) select {(abs (speed _x)) < 3 && {_x isKindOf "LandVehicle" || {isTouchingGround _x}}};
_around = _around apply {[_x, [_x] call _fnc_half]};
private _fnc_free = {
    // (5 m: half a lorry)
    params ["_p"];
    !surfaceIsWater _p && {(_around findIf {
        _x params ["_v", "_half"];
        private _m = _v worldToModel _p;
        (abs (_m select 0)) < (_half select 0) + 5 && {(abs (_m select 1)) < (_half select 1) + 5}
    }) < 0}
};
// walls, crates, barriers in the outline of a truck that stands there (nose this way)
private _fnc_clear = {
    params ["_p", "_dir"];
    private _corners = [[-1.8, 5], [1.8, 5], [1.8, -5], [-1.8, -5]] apply {
        private _q = (_p getPos [_x select 1, _dir]) getPos [_x select 0, _dir + 90];
        [_q select 0, _q select 1, (getTerrainHeightASL _q) + 0.7]
    };
    ([[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]] findIf {
        (lineIntersectsSurfaces [_corners select (_x select 0), _corners select (_x select 1), _truck, _air, true, 1, "GEOM", "FIRE"]) isNotEqualTo []
    }) < 0
};

// (not on the other side of a hangar's wall)
private _fnc_open = {
    params ["_p"];
    private _z = [0, 0, 1];
    (lineIntersectsSurfaces [(ATLToASL [_c select 0, _c select 1, 0]) vectorAdd _z, (ATLToASL _p) vectorAdd _z, _truck, _air, true, 1, "GEOM", "FIRE"]) isEqualTo []
};

(_air worldToModel (getPosATL _truck)) params ["_tx", "_ty"];
private _near = [-1, 1] select (_tx >= 0);
private _places = [[_near, [_near * _off, 0] call _fnc_at, _d], [-_near, [-_near * _off, 0] call _fnc_at, _d], [2, [0, -_back] call _fnc_at, _d + 90]];
if (_wide) then {_places = [_places select 2]};
private _good = _places select {
    _x params ["_n", "_p", "_dir"];
    !(_n in _used) && {[_p] call _fnc_free} && {[_p, _dir] call _fnc_clear} && {[_p] call _fnc_open}
};
if (3 in _used) then {_good = []};
private _pick = _good findIf {!([_x select 1] call _fnc_rolls)};
private _place = switch (true) do {
    case (_pick >= 0): {_good select _pick};
    case (_good isNotEqualTo []): {_good select 0};
    case ((_used findIf {_x != 0}) < 0): {[3, (_places select 0) select 1]};
    default {[0]};
};
private _side = _place select 0;

if (_side == 0) exitWith {
    // on this side of the aircraft, out of everybody's way
    private _dir = _air getDir _truck;
    private _wait = [];
    {
        private _p = _c getPos [AIC_APRON_WAIT, _dir + _x];
        _p set [2, 0];
        (_air worldToModel _p) params ["_wx", "_wy"];
        if (!(_wy > 0 && {abs _wx < 25}) && {[_p] call _fnc_free} && {!([_p] call _fnc_rolls)}) exitWith {_wait = _p};
    } forEach [0, 20, -20, 40, -40, 60, -60, 90, -90];
    if (_wait isEqualTo []) then {_wait = [_near * AIC_APRON_WAIT, 0] call _fnc_at};
    [0, _wait, [], []]
};

private _stop = _place select 1;
private _s = [_side, _near] select (_side == 3);
private _way = [];
private _exit = [];
// (where it drives on to must be free too, and no runway: else back the way it came, else nowhere)
private _fnc_exit = {_this findIf {[_x] call _fnc_free && {!([_x] call _fnc_rolls)}}};
private _exits = [];
// (past the wing on the truck's side)
private _past = [_near * (_off + 8), 0] call _fnc_at;
if (_side == 2 || {_wide}) then {
    // across behind the tail
    if (abs _tx > 18 || {_ty > -_hy}) then {_way pushBack ([_near * AIC_APRON_LANE, -_back] call _fnc_at)};
    if (_ty > 0 && {abs _tx < _off + 6}) then {_way insert [0, [_past]]};
    _exits = [[-_near * AIC_APRON_LANE, -_back - 6] call _fnc_at, [_near * AIC_APRON_LANE, -_back - 6] call _fnc_at];
} else {
    private _from = [-1, 1] select (_ty >= 0);
    if (_s != _near) then {
        // m ahead of its middle where the straight way from the front would cross
        private _cross = AIC_APRON_LANE + (_ty - AIC_APRON_LANE) * _off / (_off + abs _tx);
        if (_ty > AIC_APRON_LANE && {_cross >= _hy + 25 || {!([_past] call _fnc_free)}}) then {
            if (_cross < _hy + 25) then {_way pushBack ([0, _hy + 30] call _fnc_at)};
        } else {
            // round the tail
            _from = -1;
            if (_ty > -_hy) then {_way pushBack _past};
            _way pushBack ([0, -_hy - 22] call _fnc_at);
        };
    };
    if ((_truck distance2D _stop) > 20) then {_way pushBack ([_s * _off, _from * AIC_APRON_LANE] call _fnc_at)};
    _exits = [[_s * (_off + 12), -_from * AIC_APRON_LANE] call _fnc_at, [_s * (_off + 12), _from * AIC_APRON_LANE] call _fnc_at];
};
_way = _way select {[_x] call _fnc_free};
private _i = _exits call _fnc_exit;
if (_side != 3 && {_i >= 0}) then {_exit = _exits select _i};
[_side, _stop, _way, _exit]
