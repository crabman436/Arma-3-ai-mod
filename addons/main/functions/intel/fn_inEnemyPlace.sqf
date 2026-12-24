/*
 * Name: AIC_fnc_inEnemyPlace
 * Description:
 *   Does a position lie in a place the commander knows an enemy holds, or
 *   nearer to its edge than the given distance (AIC_fnc_enemyPlaces)? Whether an
 *   enemy is known there at this moment (AIC_fnc_nearestThreat) says nothing
 *   about that: nobody may have looked for a few minutes. A position in a
 *   place of the own side does not count, however near the next town is.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position
 *   2: NUMBER  - (optional) distance to keep from the edge (m), default 0
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _pos, AIC_ROAD_OFF] call AIC_fnc_inEnemyPlace) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]], ["_keep", 0, [0]]];

if (count _cmd == 0 || {count _pos < 2}) exitWith {false};
if ((([_cmd, _keep] call AIC_fnc_enemyPlaces) findIf {(_pos distance2D (_x select 0)) < (_x select 1)}) < 0) exitWith {false};
private _side = _cmd getOrDefault ["side", sideUnknown];
((_cmd getOrDefault ["objectives", []]) findIf {
    _x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
        && {(_pos distance2D (_x getOrDefault ["pos", [1e6, 1e6, 0]])) < (_x getOrDefault ["radius", 300])}
}) < 0
