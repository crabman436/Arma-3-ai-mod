/*
 * Name: AIC_fnc_postPlace
 * Description:
 *   Room for a command post at a base: level and empty ground near its
 *   middle, dry, off the roads and runways, away from the vehicle park and
 *   from what is or will be dug in there.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective record of the base
 *
 * Returns:
 *   ARRAY - [position, direction the table faces], [] without room
 *
 * Example:
 *   private _place = [_cmd, _base] call AIC_fnc_postPlace;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_obj", createHashMap, [createHashMap]]];

private _c = _obj getOrDefault ["pos", []];
if (count _c < 2) exitWith {[]};
private _keep = ((_obj getOrDefault ["parkSlots", []]) apply {[_x, 14]}) + ((_obj getOrDefault ["heliSlots", []]) apply {[_x, 25]})
    // (the places and supply stops of vehicles that are out just now: AIC_fnc_parkPlaces)
    + ((_obj getOrDefault ["parkPlaces", []]) apply {[_x select 0, 12]})
    + (((_obj getOrDefault ["parkPlaces", []]) select {count _x > 5}) apply {[_x select 5, 10]})
    + (((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]) select {(_x select 2) isEqualType []} apply {[_x select 2, 9]});
private _found = [];
// (room for the whole net first, 22 x 12 m; in a narrow place it may touch a tree)
{
    _x params ["_d", "_room"];
    for "_b" from 0 to 330 step 30 do {
        private _p = _c getPos [_d, _b];
        _p set [2, 0];
        if (surfaceIsWater _p || {isOnRoad _p} || {[_p] call AIC_fnc_onRunway}
            || {(_keep findIf {(_p distance2D (_x select 0)) < (_x select 1)}) >= 0}
            || {(nearestTerrainObjects [_p, ["BUILDING", "HOUSE", "CHURCH", "CHAPEL", "FUELSTATION", "HOSPITAL", "RUIN", "BUNKER", "FORTRESS", "WALL", "FENCE", "TREE", "ROCK", "ROCKS"], _room, false, true]) isNotEqualTo []}
            || {(_p nearRoads 8) isNotEqualTo []}
            || {(_p isFlatEmpty [6, -1, 0.2, 7, 0, false, objNull]) isEqualTo []}) then {continue};
        _found = [_p, _p getDir _c];
        break;
    };
    if (_found isNotEqualTo []) exitWith {};
} forEach (([20, 35, 50, 70, 95, 125] apply {[_x, 11]}) + ([20, 35, 50, 70, 95, 125] apply {[_x, 6]}));
_found
