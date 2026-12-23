/*
 * Name: AIC_fnc_depotSpots
 * Description:
 *   Where the stacks of a depot stand: up to AIC_DEPOT_STACKS for each supply
 *   spot of the base (AIC_fnc_parkPlaces), behind the place of its truck and
 *   on the side away from the vehicle being served. Nothing on a road or a
 *   runway, in a wall or a tree, near a helipad or where something is to be
 *   dug in; nothing where a vehicle parks, in front of one, or between a
 *   parking place and the road. Worked out once (depot key "spots"), as soon
 *   as the parking places are known.
 *
 * Parameters:
 *   0: HASHMAP - objective record of the base
 *
 * Returns:
 *   HASHMAP - "ammo", "fuel", "repair" -> [[position [x, y, 0], bearing], ...],
 *             the first ones nearest to the truck; without the things there
 *             is no supply spot or no room for
 *
 * Example:
 *   private _spots = [_base] call AIC_fnc_depotSpots;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_base", createHashMap, [createHashMap]]];

private _depot = [_base] call AIC_fnc_depotAt;
if ("spots" in _depot) exitWith {_depot get "spots"};
private _spots = createHashMap;
if !("parkPlaces" in _base) exitWith {_spots};
private _tick = diag_tickTime;
private _places = _base get "parkPlaces";
private _supply = _places select {(_x select 4) isEqualTo "SUPPLY"};

// helicopters, and what is still to be dug in: [position, m to keep from it]
private _keep = (_base getOrDefault ["heliSlots", []]) apply {[_x, AIC_HELI_ROOM]};
{_keep pushBack [_x, 8]} forEach (_base getOrDefault ["parkSlots", []]);
{
    if ((_x select 2) isEqualType []) then {_keep pushBack [_x select 2, [4, 8] select ((_x select 1) isEqualTo AIC_FORT_TOWER)]};
} forEach ((_base getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]);

private _fnc_clear = {
    params ["_p"];
    private _corners = [[-1.4, -1.4], [-1.4, 1.4], [1.4, 1.4], [1.4, -1.4]] apply {
        private _q = _p vectorAdd [_x select 0, _x select 1, 0];
        [_q select 0, _q select 1, (getTerrainHeightASL _q) + 0.7]
    };
    private _z = (getTerrainHeightASL _p) + 0.7;
    ([[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]] findIf {
        (lineIntersectsSurfaces [_corners select (_x select 0), _corners select (_x select 1), objNull, objNull, true, 1, "GEOM", "FIRE"]) isNotEqualTo []
    }) < 0
    && {(lineIntersectsSurfaces [[_p select 0, _p select 1, _z + 6], [_p select 0, _p select 1, _z - 0.5], objNull, objNull, true, 1, "GEOM", "FIRE"]) isEqualTo []}
};
// m from a point to the way between two others
private _fnc_offWay = {
    params ["_p", "_a", "_b"];
    private _d = _a distance2D _b;
    private _to = _a getDir _b;
    private _along = (((_a distance2D _p) * cos ((_a getDir _p) - _to)) max 0) min _d;
    _p distance2D (_a getPos [_along, _to])
};

{
    _x params ["_at", "_dir", "_role", "", "", "_stop"];
    // vehicles near by: [position, bearing], and the ways that have to stay open
    private _cars = [[_stop, _dir]];
    {if ((_x select 0) distance2D _at < 60) then {_cars pushBack [_x select 0, _x select 1]}} forEach _places;
    private _ways = [[_at, _stop]];
    {
        private _p = _x select 0;
        private _road = (_p nearRoads AIC_PARK_ROAD) param [0, objNull];
        if (!isNull _road) then {_ways pushBack [_p, getPosATL _road]};
    } forEach _cars;
    private _pads = ((nearestObjects [_at, ["HeliH"], 60]) select {!(_x isKindOf "Land_HelipadEmpty_F")}) apply {[getPosATL _x, AIC_HELI_ROOM]};
    private _near = (_keep select {((_x select 0) distance2D _at) < 60}) + _pads;
    // the side of the truck where nobody is served
    private _out = [1, -1] select (sin ((_at getDir _stop) - _dir) > 0);
    private _found = [];
    {
        _x params ["_across", "_along"];
        private _p = (_at getPos [_along, _dir]) getPos [_across * _out, _dir + 90];
        _p = [_p select 0, _p select 1, 0];
        if (!surfaceIsWater _p && {!([_p] call AIC_fnc_onRunway)}
            && {([[0, 0], [1.5, 1.5], [-1.5, 1.5], [1.5, -1.5], [-1.5, -1.5]] findIf {isOnRoad (_p vectorAdd [_x select 0, _x select 1, 0])}) < 0}
            && {(_near findIf {((_x select 0) distance2D _p) < (_x select 1)}) < 0}
            && {(_cars findIf {
                _x params ["_c", "_to"];
                private _d = _c distance2D _p;
                private _a = (_c getDir _p) - _to;
                (abs (_d * sin _a)) < 4 && {_d * cos _a > -AIC_DEPOT_BEHIND} && {_d * cos _a < 20}
            }) < 0}
            && {(_ways findIf {([_p, _x select 0, _x select 1] call _fnc_offWay) < 4}) < 0}
            && {(_p isFlatEmpty [-1, -1, 0.3, 3, 0, false]) isNotEqualTo []}
            && {(nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "ROCK", "ROCKS", "WALL", "FENCE", "POWER LINES"], 2.5, false, true]) isEqualTo []}
            && {[_p] call _fnc_clear}) then {_found pushBack [_p, (_dir + 360) % 360]};
        if (count _found >= AIC_DEPOT_STACKS) exitWith {};
    } forEach [
        [0, -8], [3, -8], [-3, -8], [6, -8], [-6, -8], [0, -11], [3, -11], [-3, -11], [6, -11], [-6, -11],
        [6, -5], [6, -2], [9, -5], [9, -2], [9, -8], [9, -11], [0, -14], [3, -14], [-3, -14], [6, -14], [-6, -14]
    ];
    if (_found isNotEqualTo []) then {_spots set [_role, _found]};
} forEach _supply;

_depot set ["spots", _spots];
["depot at '%1': room for %2, worked out in %3 ms", [
    _base getOrDefault ["name", ""], (keys _spots) apply {format ["%1 stacks of %2", count (_spots get _x), _x]}, round ((diag_tickTime - _tick) * 1000)
]] call AIC_fnc_log;
_spots
