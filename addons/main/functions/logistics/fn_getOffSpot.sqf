/*
 * Name: AIC_fnc_getOffSpot
 * Description:
 *   Where a truck sets a squad down when every road leads past the enemy
 *   (setting "safeWaiting", AIC_fnc_safeRoads): beside the road it comes on,
 *   the first spot back from the enemy that lies AIC_ROAD_SHOT m or more from
 *   the edge of each of his places, or nearer (AIC_ROAD_OFF at least) where
 *   the terrain hides the truck from the middle and the near edge of the place;
 *   the same goes for the road beside it (the truck may stop there already).
 *   A spot from which the squad has a way on foot round his places
 *   (AIC_fnc_footWay) goes before one without. When it would have too far to walk
 *   from any, the spot within the limit that lies farthest from their edge.
 *   40 m off the road, else AIC_ROAD_POINT m, free of water, of other objects
 *   and not steep. Trees and houses are not counted as cover.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - points of the road, the one nearest to the enemy first
 *                (AIC_fnc_safeRoute)
 *   2: STRING  - class of the truck
 *   3: ARRAY   - (optional) spots that are taken: AIC_DROP_APART m from each, default []
 *   4: ARRAY   - (optional) limits of the walk: [[position, m], ...], not
 *                farther than that from any of them, default []
 *   5: ARRAY   - (optional) where the squad walks from there: what
 *                AIC_fnc_footWay wants after the start, [position, objective
 *                id of its target, the places], default [] = do not ask
 *
 * Returns:
 *   ARRAY - position, [] when there is none
 *
 * Example:
 *   private _spot = [_cmd, _points, typeOf _truck] call AIC_fnc_getOffSpot;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_way", [], [[]]], ["_type", "", [""]], ["_taken", [], [[]]], ["_limits", [], [[]]], ["_walk", [], [[]]]];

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
private _fnc_free = {
    params ["_q"];
    private _free = _q findEmptyPosition [0, 15, _type];
    if (_free isEqualTo [] || {surfaceIsWater _free} || {((surfaceNormal _free) select 2) < 0.94}
        || {(_taken findIf {(_x distance2D _free) < AIC_DROP_APART}) >= 0}) exitWith {[]};
    [_free select 0, _free select 1, 0]
};
private _found = [];
private _second = []; // no way round on foot from there
private _asked = [];
private _rest = []; // [- m from the edge of the nearest place, number, spot]: those he can hit
private _last = [];
{
    private _p = _x;
    if (_last isNotEqualTo [] && {(_p distance2D _last) < 40}) then {continue};
    private _next = _way param [_forEachIndex + 1, []];
    private _dir = if (_next isNotEqualTo []) then {_p getDir _next} else {if (_last isEqualTo []) then {0} else {_last getDir _p}};
    _last = _p;
    private _open = [_p] call _fnc_shot;
    {
        private _q = _p getPos [_x select 0, _dir + (_x select 1)];
        _q set [2, 0];
        if (surfaceIsWater _q || {(_limits findIf {((_x select 0) distance2D _q) > (_x select 1)}) >= 0}) then {continue};
        if (_open || {[_q] call _fnc_shot}) then {
            private _m = selectMin (_places apply {((_x select 0) distance2D _q) - (_x select 1)});
            if (_m >= AIC_ROAD_OFF) then {_rest pushBack [-_m, count _rest, _q]};
            continue;
        };
        private _spot = [_q] call _fnc_free;
        if (_spot isEqualTo []) then {continue};
        if (_walk isEqualTo []) then {_found = _spot; break};
        // (a few steps farther on the answer is the same: asked again after AIC_ROAD_ASK m)
        if (_asked isNotEqualTo [] && {(_asked distance2D _spot) < AIC_ROAD_ASK}) then {break};
        _asked = _spot;
        if ((([_cmd, _spot] + _walk) call AIC_fnc_footWay) select 0 isNotEqualTo "NONE") then {_found = _spot} else {
            if (_second isEqualTo []) then {_second = _spot};
        };
        // (the other spots at this point of the road are no better)
        break;
    } forEach [[40, 90], [40, -90], [AIC_ROAD_POINT, 90], [AIC_ROAD_POINT, -90]];
    if (_found isNotEqualTo []) exitWith {};
} forEach _way;
if (_found isEqualTo []) then {_found = _second};
if (_found isEqualTo []) then {
    _rest sort true;
    {
        _found = [_x select 2] call _fnc_free;
        if (_found isNotEqualTo []) exitWith {};
    } forEach _rest;
};
_found
