/*
 * Name: AIC_fnc_fieldOfFire
 * Description:
 *   In how many directions a vehicle standing at a place could shoot to its
 *   front: AIC_FIRE_LINES lines from the height of its gun (2.2 m) to 1.5 m
 *   above the ground AIC_FIRE_OPEN m away, spread over 45 degrees either side
 *   of the bearing. One is free when nothing is in the way (ground, houses,
 *   walls, trees). Not the mean length of them: one long gap between two
 *   houses made that a good place. Asked by AIC_fnc_garrisonLayout for the
 *   posts of vehicles.
 *
 * Parameters:
 *   0: ARRAY  - place [x, y, 0]
 *   1: NUMBER - bearing the vehicle faces
 *
 * Returns:
 *   NUMBER - free directions, at most AIC_FIRE_LINES
 *
 * Example:
 *   private _free = [_post, _facing] call AIC_fnc_fieldOfFire;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_dir", 0, [0]]];

if (count _pos < 2) exitWith {0};
private _eye = [_pos select 0, _pos select 1, (getTerrainHeightASL _pos) + 2.2];
private _free = 0;
for "_i" from 0 to (AIC_FIRE_LINES - 1) do {
    private _to = _pos getPos [AIC_FIRE_OPEN, _dir - 45 + _i * 90 / (AIC_FIRE_LINES - 1)];
    _to = [_to select 0, _to select 1, ((getTerrainHeightASL _to) max 0) + 1.5];
    // (men and vehicles that happen to stand there do not count)
    if (((lineIntersectsSurfaces [_eye, _to, objNull, objNull, true, 5, "VIEW", "FIRE"]) findIf {
        isNull (_x select 2) || {!((_x select 2) isKindOf "AllVehicles")}
    }) < 0) then {_free = _free + 1};
};
_free
