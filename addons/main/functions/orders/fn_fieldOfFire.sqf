/*
 * Name: AIC_fnc_fieldOfFire
 * Description:
 *   How far a vehicle standing at a place could see and shoot to its front:
 *   five lines from the height of its gun (2.2 m) to 1.5 m above the ground
 *   AIC_FIRE_FAR m away, within 30 degrees either side of the bearing, each
 *   as long as nothing is in the way (ground, houses, walls, trees). Asked
 *   by AIC_fnc_garrisonLayout for the posts of vehicles.
 *
 * Parameters:
 *   0: ARRAY  - place [x, y, 0]
 *   1: NUMBER - bearing the vehicle faces
 *
 * Returns:
 *   NUMBER - mean length of the lines (m), at most AIC_FIRE_FAR
 *
 * Example:
 *   private _field = [_post, _facing] call AIC_fnc_fieldOfFire;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_dir", 0, [0]]];

if (count _pos < 2) exitWith {0};
private _eye = [_pos select 0, _pos select 1, (getTerrainHeightASL _pos) + 2.2];
private _sum = 0;
{
    private _to = _pos getPos [AIC_FIRE_FAR, _dir + _x];
    _to = [_to select 0, _to select 1, ((getTerrainHeightASL _to) max 0) + 1.5];
    // (men and vehicles that happen to stand there do not count)
    private _hits = (lineIntersectsSurfaces [_eye, _to, objNull, objNull, true, 5, "VIEW", "FIRE"]) select {
        isNull (_x select 2) || {!((_x select 2) isKindOf "AllVehicles")}
    };
    _sum = _sum + (if (_hits isEqualTo []) then {AIC_FIRE_FAR} else {_eye distance ((_hits select 0) select 0)});
} forEach [-30, -15, 0, 15, 30];
_sum / 5
