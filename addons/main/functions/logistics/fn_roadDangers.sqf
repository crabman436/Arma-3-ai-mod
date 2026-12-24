/*
 * Name: AIC_fnc_roadDangers
 * Description:
 *   The places the enemy holds (AIC_fnc_enemyPlaces) that may lie on the
 *   road from one position to another, as dangers for AIC_fnc_safeRoute:
 *   those within a way AIC_ROAD_BENT times as long as the straight line. Kept
 *   away from is AIC_ROAD_OFF m beyond the edge of the place, less when the
 *   way starts or ends nearer to it than that (the assembly area in front of
 *   a town: not through the town itself), AIC_ROAD_BASE m more round his main
 *   bases (setting "safeWaiting"). A place the way starts or ends in
 *   is none.
 *   A road round these places leads farther out (AIC_fnc_safeRoute, up to
 *   AIC_ROUTE_LONGER times the direct one): whoever asks for one hands over
 *   all places of the enemy, so that it does not lead through the next one.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - from
 *   2: ARRAY   - to
 *   3: BOOL    - (optional) all of them, also those far from the straight
 *                line, default false
 *
 * Returns:
 *   ARRAY - [position, distance to keep (m)] each
 *
 * Example:
 *   private _dangers = [_cmd, _from, _to] call AIC_fnc_roadDangers;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]], ["_all", false, [false]]];

if (count _from < 2 || {count _to < 2}) exitWith {[]};
private _longest = AIC_ROAD_BENT * (_from distance2D _to);
private _out = [];
// (in four of eight battles vehicles were lost 310 to 540 m outside the edge of the enemy's base)
private _bases = if (([_cmd, "safeWaiting"] call AIC_fnc_getSetting) isEqualTo true) then {([_cmd] call AIC_fnc_enemyBases) apply {_x getOrDefault ["pos", []]}} else {[]};
{
    _x params ["_pos", "_keep"];
    private _a = _pos distance2D _from;
    private _b = _pos distance2D _to;
    if ((_a min _b) < _keep - AIC_ROAD_OFF) then {continue};
    if ((_bases findIf {_x isEqualTo _pos}) >= 0) then {_keep = _keep + AIC_ROAD_BASE};
    _keep = _keep min (0.8 * (_a min _b));
    if (_all || {_a + _b < _longest + 2 * _keep}) then {_out pushBack [_pos, _keep]};
} forEach ([_cmd, AIC_ROAD_OFF] call AIC_fnc_enemyPlaces);
_out
