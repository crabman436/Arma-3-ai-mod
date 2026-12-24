/*
 * Name: AIC_fnc_roadHolds
 * Description:
 *   Does a vehicle wait where it stood because every road to its goal leads past the enemy
 *   (setting "safeWaiting", AIC_fnc_safeRoads, record "roadHold": [order token, positions of
 *   the places in the way, time])? Asked by AIC_fnc_monitorOrders: such a group is not
 *   stuck. When one of these places is no longer the enemy's, when its goal is attacked and
 *   needs it, when enemies come near it (AIC_CONVOY_DANGER m) or after AIC_ROAD_SHUT s it
 *   gets its order again, and the road is looked at anew.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _rec] call AIC_fnc_roadHolds) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _hold = _rec getOrDefault ["roadHold", []];
if (_hold isEqualTo []) exitWith {false};
_hold params ["_token", "_in", "_since"];
private _group = _rec getOrDefault ["group", grpNull];
if (isNull _group || {(_group getVariable ["AIC_orderToken", 0]) isNotEqualTo _token}) exitWith {_rec deleteAt "roadHold"; false};
private _places = [_cmd, 0] call AIC_fnc_enemyPlaces;
private _objective = _rec getOrDefault ["objective", ""];
if ((time - _since) < AIC_ROAD_SHUT && {(_in findIf {private _p = _x; (_places findIf {(_x select 0) isEqualTo _p}) < 0}) < 0}
    && {([_cmd, getPosATL (leader _group), AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isEqualTo []}
    && {_objective isEqualTo "" || {!([_cmd, _objective] call AIC_fnc_placeAttacked)}}) exitWith {
    _rec set ["lastMoveTime", time];
    true
};
_rec deleteAt "roadHold";
private _pos = _rec getOrDefault ["taskPos", []];
if (count _pos >= 2) then {[_cmd, _group, _rec get "task", +_pos, _objective, true] call AIC_fnc_issueOrder};
true
