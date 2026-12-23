/*
 * Name: AIC_fnc_roadDangers
 * Description:
 *   The places the enemy holds (AIC_fnc_enemyPlaces) that may lie on the
 *   road from one position to another, as dangers for AIC_fnc_safeRoute:
 *   those within a way AIC_ROAD_BENT times as long as the straight line. Kept
 *   away from is AIC_ROAD_OFF m beyond the edge of the place, less when the
 *   way starts or ends nearer to it than that (the assembly area in front of
 *   a town: not through the town itself). A place the way starts or ends in
 *   is none.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - from
 *   2: ARRAY   - to
 *
 * Returns:
 *   ARRAY - [position, distance to keep (m)] each
 *
 * Example:
 *   private _dangers = [_cmd, _from, _to] call AIC_fnc_roadDangers;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]]];

if (count _from < 2 || {count _to < 2}) exitWith {[]};
private _longest = AIC_ROAD_BENT * (_from distance2D _to);
private _out = [];
{
    _x params ["_pos", "_keep"];
    private _a = _pos distance2D _from;
    private _b = _pos distance2D _to;
    if ((_a min _b) < _keep - AIC_ROAD_OFF) then {continue};
    _keep = _keep min (0.8 * (_a min _b));
    if (_a + _b < _longest + 2 * _keep) then {_out pushBack [_pos, _keep]};
} forEach ([_cmd, AIC_ROAD_OFF] call AIC_fnc_enemyPlaces);
_out
