/*
 * Name: AIC_fnc_placeSees
 * Description:
 *   Is a spot no place to wait for a vehicle or to get in, because a place the enemy is known
 *   to hold looks at it from less than AIC_PICKUP_SEEN m from its edge (setting
 *   "hiddenPickup")? A squad there goes on foot first and is picked up when it is out of view
 *   (AIC_fnc_issueOrder, AIC_fnc_ridesAhead, AIC_fnc_meetDrive, AIC_fnc_meetCycle,
 *   AIC_fnc_recoverCycle). Not inside a place of our own: its houses cover, and its vehicles
 *   stand there anyway.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - the spot
 *
 * Returns:
 *   BOOL - true: not there. Always false with the setting off
 *
 * Example:
 *   if ([_cmd, getPosATL _leader] call AIC_fnc_placeSees) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_spot", [], [[]]]];

if (count _spot < 2 || {!(([_cmd, "hiddenPickup"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
private _eyes = [_cmd, _spot, AIC_PICKUP_SEEN] call AIC_fnc_placeEyes;
if (_eyes isEqualTo []) exitWith {false};
private _side = _cmd getOrDefault ["side", sideUnknown];
if (((_cmd getOrDefault ["objectives", []]) findIf {
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {((_x getOrDefault ["pos", [-1e6, -1e6, 0]]) distance2D _spot) < (_x getOrDefault ["radius", 300])}
}) >= 0) exitWith {false};
// (the roof of a truck)
private _top = AGLToASL [_spot select 0, _spot select 1, 2.5];
(_eyes findIf {!terrainIntersectASL [_top, _x]}) >= 0
