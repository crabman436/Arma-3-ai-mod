/*
 * Name: AIC_fnc_getOffSpot
 * Description:
 *   Where a truck sets a squad down when every road leads past the enemy
 *   (setting "safeWaiting", AIC_fnc_safeRoads): beside the road it comes on,
 *   the first spot back from the enemy that lies AIC_ROAD_SHOT m or more from
 *   the edge of each of his places, or nearer (AIC_ROAD_OFF at least) where
 *   the terrain hides the truck from the middle and the near edge of the place;
 *   the same goes for the road beside it (the truck may stop there already).
 *   40 m off the road, else AIC_ROAD_POINT m, free of water, of other objects
 *   and not steep. Trees and houses are not counted as cover.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - points of the road, the one nearest to the enemy first
 *                (AIC_fnc_safeRoute)
 *   2: STRING  - class of the truck
 *   3: ARRAY   - (optional) spots that are taken: 40 m from each, default []
 *
 * Returns:
 *   ARRAY - position, [] when there is none
 *
 * Example:
 *   private _spot = [_cmd, _points, typeOf _truck] call AIC_fnc_getOffSpot;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_way", [], [[]]], ["_type", "", [""]], ["_taken", [], [[]]]];

private _places = [_cmd, 0] call AIC_fnc_enemyPlaces;
private _fnc_shot = {
    params ["_q"];
    private _top = (AGLToASL _q) vectorAdd [0, 0, 2.5];
    (_places findIf {
        _x params ["_p", "_r"];
        private _d = _p distance2D _q;
        _d < _r + AIC_ROAD_OFF || {_d < _r + AIC_ROAD_SHOT && {
            // (from a roof in the middle, and from the ground at the edge)
            private _edge = _p getPos [0.8 * _r, _p getDir _q];
            !terrainIntersectASL [_top, AGLToASL [_p select 0, _p select 1, 8]] || {!terrainIntersectASL [_top, AGLToASL [_edge select 0, _edge select 1, 2]]}
        }}
    }) >= 0
};
private _found = [];
private _last = [];
{
    private _p = _x;
    if (_last isNotEqualTo [] && {(_p distance2D _last) < 40}) then {continue};
    private _next = _way param [_forEachIndex + 1, []];
    private _dir = if (_next isNotEqualTo []) then {_p getDir _next} else {if (_last isEqualTo []) then {0} else {_last getDir _p}};
    _last = _p;
    if ([_p] call _fnc_shot) then {continue};
    {
        private _q = _p getPos [_x select 0, _dir + (_x select 1)];
        _q set [2, 0];
        if (surfaceIsWater _q || {(_taken findIf {(_x distance2D _q) < 40}) >= 0} || {[_q] call _fnc_shot}) then {continue};
        private _free = _q findEmptyPosition [0, 15, _type];
        if (_free isEqualTo [] || {surfaceIsWater _free} || {((surfaceNormal _free) select 2) < 0.94}) then {continue};
        _found = [_free select 0, _free select 1, 0];
        break;
    } forEach [[40, 90], [40, -90], [AIC_ROAD_POINT, 90], [AIC_ROAD_POINT, -90]];
    if (_found isNotEqualTo []) exitWith {};
} forEach _way;
_found
