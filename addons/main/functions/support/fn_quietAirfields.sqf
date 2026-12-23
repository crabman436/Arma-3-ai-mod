/*
 * Name: AIC_fnc_quietAirfields
 * Description:
 *   Of some airfields those where no enemy is known within AIC_AIRFIELD_QUIET
 *   m, so that no plane lands beside one to rearm. A plane all but out of
 *   fuel has no choice: it gets all of them, the next one may be too far.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - airfields, each [id, position]
 *   2: NUMBER  - (optional) the plane's fuel, 0..1, default 1
 *
 * Returns:
 *   ARRAY - airfields
 *
 * Example:
 *   private _fields = [_cmd, _held, fuel _plane] call AIC_fnc_quietAirfields;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_fields", [], [[]]], ["_fuel", 1, [0]]];

if (_fuel < 0.1) exitWith {_fields};
_fields select {([_cmd, _x select 1, AIC_AIRFIELD_QUIET] call AIC_fnc_nearestThreat) isEqualTo []}
