/*
 * Name: AIC_fnc_roadShut
 * Description:
 *   The attacks a vehicle group cannot take part in for now, because every
 *   road there leads past another place the enemy holds (setting "shutRoads",
 *   AIC_fnc_safeRoads writes them down in record "roadShut": HashMap objective
 *   id -> [[positions of the places in the way], time]). The planner
 *   (AIC_fnc_allocateForces) sends something else there. Such a note is
 *   dropped when one of these places is no longer the enemy's, or after
 *   AIC_ROAD_SHUT s: then the road is worth another look. In the first case
 *   an attack that was put off for this reason (objective "failReason"
 *   "roads", AIC_fnc_assaultCycle) may begin again at once.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record
 *
 * Returns:
 *   ARRAY - objective ids
 *
 * Example:
 *   if (_objective in ([_cmd, _rec] call AIC_fnc_roadShut)) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _shut = _rec getOrDefault ["roadShut", createHashMap];
if (isNil "_shut" || {!(_shut isEqualType createHashMap)} || {count _shut == 0}) exitWith {[]};
private _places = [_cmd, 0] call AIC_fnc_enemyPlaces;
{
    (_shut get _x) params ["_in", "_since"];
    private _open = (_in findIf {private _p = _x; (_places findIf {(_x select 0) isEqualTo _p}) < 0}) >= 0;
    if (_open || {(time - _since) > AIC_ROAD_SHUT}) then {_shut deleteAt _x};
    if (_open) then {
        private _obj = [_cmd, _x] call AIC_fnc_getObjective;
        if ((_obj getOrDefault ["failReason", ""]) isEqualTo "roads") then {_obj set ["failedUntil", -1]; _obj deleteAt "failReason"};
    };
} forEach (keys _shut);
keys _shut
