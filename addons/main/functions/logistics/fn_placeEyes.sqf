/*
 * Name: AIC_fnc_placeEyes
 * Description:
 *   From where the places the enemy is known to hold look at a spot: from a roof in the
 *   middle and from the ground at the near edge of each place whose edge is within the given
 *   distance. Only the terrain between is asked about with these points: trees and houses
 *   are not counted as cover (AIC_fnc_placeSees, AIC_fnc_waitSpot).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - the spot
 *   2: NUMBER  - m from the edge of a place
 *
 * Returns:
 *   ARRAY - positions ASL, two for each place
 *
 * Example:
 *   private _eyes = [_cmd, _pos, AIC_ROAD_SEEN] call AIC_fnc_placeEyes;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_spot", [], [[]]], ["_m", 0, [0]]];

if (count _spot < 2) exitWith {[]};
private _eyes = [];
{
    _x params ["_p", "_r"];
    if ((_p distance2D _spot) > _m + _r) then {continue};
    private _edge = _p getPos [0.8 * _r, _p getDir _spot];
    _eyes pushBack (AGLToASL [_p select 0, _p select 1, 8]);
    _eyes pushBack (AGLToASL [_edge select 0, _edge select 1, 2]);
} forEach ([_cmd, 0] call AIC_fnc_enemyPlaces);
_eyes
