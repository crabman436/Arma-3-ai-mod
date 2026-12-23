/*
 * Name: AIC_fnc_airPickup
 * Description:
 *   May a helicopter come down at this place to take a squad up (server;
 *   AIC_fnc_findTransport, AIC_fnc_waitForRide)? With setting "safeFlights"
 *   not where the enemy can see and hit it on the ground: he is known within
 *   AIC_AIR_PICKUP_KEEP m, or he stands that near to the edge of the place
 *   of ours the squad is in (AIC_fnc_garrisonStatus, "threatDist"), whose
 *   streets he may have reached before anybody has reported him. A truck
 *   may still come.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position of the squad
 *
 * Returns:
 *   BOOL - true: a helicopter may come
 *
 * Example:
 *   if !([_cmd, getPosATL _leader] call AIC_fnc_airPickup) then {_useAir = false};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

if (count _pos < 2 || {!(([_cmd, "safeFlights"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {true};
if (([_cmd, _pos, AIC_AIR_PICKUP_KEEP] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith {false};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
if !(_garrisons isEqualType createHashMap) exitWith {true};
((_cmd getOrDefault ["objectives", []]) findIf {
    private _r = _x getOrDefault ["radius", 300];
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side
        && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _pos) <= _r}
        && {((_garrisons getOrDefault [_x getOrDefault ["id", ""], createHashMap]) getOrDefault ["threatDist", 1e6]) <= _r + AIC_AIR_PICKUP_KEEP}
}) < 0
