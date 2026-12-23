/*
 * Name: AIC_fnc_waitSpot
 * Description:
 *   A place for a vehicle to wait, or for a squad to get off, that none of the places the enemy
 *   holds can see (setting "safeWaiting", AIC_fnc_safeRoads): the terrain lies between it and the
 *   middle and the near edge of each of them within AIC_ROAD_SEEN m. Looked for from the given place
 *   up to 300 m back and 150 m to each side, the nearest first; free of water and of other
 *   objects, not steep, near a road and not nearer to such a place than a road round it
 *   would lead (AIC_ROAD_OFF). Trees and houses are not counted as cover.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - where it would wait without this
 *   2: NUMBER  - direction that leads back, away from the enemy
 *   3: STRING  - class of the vehicle
 *   4: ARRAY   - (optional) spots that are taken: 40 m from each, default []
 *   5: NUMBER  - (optional) how far from a road it may lie (m), default 200
 *   6: NUMBER  - (optional) only places whose edge is nearer than this count (m), default AIC_ROAD_SEEN
 *
 * Returns:
 *   ARRAY - position, [] when there is none
 *
 * Example:
 *   private _spot = [_cmd, _pos, _enemy getDir _pos, typeOf _veh] call AIC_fnc_waitSpot;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_centre", [], [[]]], ["_back", 0, [0]], ["_type", "", [""]], ["_taken", [], [[]]], ["_road", 200, [0]], ["_reach", AIC_ROAD_SEEN, [0]]];

if (count _centre < 2) exitWith {[]};
private _places = [_cmd, 0] call AIC_fnc_enemyPlaces;
private _eyes = [];
{
    _x params ["_p", "_r"];
    if ((_p distance2D _centre) > _reach + _r) then {continue};
    // (from a roof in the middle, and from the ground at the edge)
    private _edge = _p getPos [0.8 * _r, _p getDir _centre];
    _eyes pushBack (AGLToASL [_p select 0, _p select 1, 8]);
    _eyes pushBack (AGLToASL [_edge select 0, _edge select 1, 2]);
} forEach _places;

private _tries = [];
for "_i" from 0 to 6 do {
    for "_k" from -3 to 3 do {_tries pushBack [50 * sqrt (_i * _i + _k * _k), _i, _k]};
};
_tries sort true;
private _found = [];
{
    _x params ["", "_i", "_k"];
    private _q = (_centre getPos [50 * _i, _back]) getPos [50 * _k, _back + 90];
    _q set [2, 0];
    if (surfaceIsWater _q || {(_taken findIf {(_x distance2D _q) < 40}) >= 0} || {(_places findIf {(_q distance2D (_x select 0)) < (_x select 1) + AIC_ROAD_OFF}) >= 0}) then {continue};
    private _top = (AGLToASL _q) vectorAdd [0, 0, 2.5];
    if ((_eyes findIf {!terrainIntersectASL [_top, _x]}) >= 0 || {(_q nearRoads _road) isEqualTo []}) then {continue};
    private _free = _q findEmptyPosition [0, 20, _type];
    if (_free isEqualTo [] || {surfaceIsWater _free} || {((surfaceNormal _free) select 2) < 0.94}) then {continue};
    _found = [_free select 0, _free select 1, 0];
    break;
} forEach _tries;
_found
