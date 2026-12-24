/*
 * Name: AIC_fnc_vehicleSpot
 * Description:
 *   Has a vehicle room at a place beside a road, and can it get there from
 *   the road? Dry, flat, off every road and runway, nothing within 2.5 m, and
 *   no wall, fence or house on the way.
 *
 * Parameters:
 *   0: ARRAY - place [x, y, 0]
 *   1: ARRAY - where it leaves the road [x, y, 0]
 *   2: BOOL  - (optional) farther from the road: the way has to be free over
 *              the width of a vehicle, and not up or down a bank of more than
 *              2 m, default false
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_place, _roadPos] call AIC_fnc_vehicleSpot) then {...};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_p", [], [[]]], ["_from", [], [[]]], ["_wide", false, [false]]];

if (count _p < 2 || {count _from < 2} || {surfaceIsWater _p} || {isOnRoad _p} || {[_p] call AIC_fnc_onRunway}
    || {(_p isFlatEmpty [3, -1, 0.4, 3, 0, false]) isEqualTo []}
    || {(nearestTerrainObjects [_p, ["BUILDING", "HOUSE", "WALL", "FENCE", "TREE", "ROCK", "ROCKS"], 2.5, false, true]) isNotEqualTo []}) exitWith {false};
if (_wide && {(abs ((getTerrainHeightASL _p) - (getTerrainHeightASL _from))) > 2}) exitWith {false};
private _across = (_from getDir _p) + 90;
([[0], [-1.5, 0, 1.5]] select _wide) findIf {
    private _a = _from getPos [_x, _across];
    private _b = _p getPos [_x, _across];
    ((lineIntersectsSurfaces [(AGLToASL [_a select 0, _a select 1, 0]) vectorAdd [0, 0, 0.6], (AGLToASL [_b select 0, _b select 1, 0]) vectorAdd [0, 0, 0.6], objNull, objNull, true, 5, "GEOM", "NONE"])
        findIf {!isNull (_x select 2)}) >= 0
} < 0
