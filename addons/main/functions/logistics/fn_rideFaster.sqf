/*
 * Name: AIC_fnc_rideFaster
 * Description:
 *   Is a squad there sooner with a vehicle that has to come first, or on foot?
 *   Reckoned with AIC_fnc_travelTime: the way of the vehicle to it, getting in
 *   and the ride against the walk.
 *
 * Parameters:
 *   0: OBJECT - the vehicle
 *   1: OBJECT - the leader of the squad
 *   2: NUMBER - m the squad has to go
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_veh, leader _group, 3000] call AIC_fnc_rideFaster) then { ... };
 */

params [["_veh", objNull, [objNull]], ["_man", objNull, [objNull]], ["_left", 0, [0]]];

if (isNull _veh || {isNull _man}) exitWith {false};
([_left, ["DRIVE", "AIR"] select (_veh isKindOf "Air"), _veh distance2D _man] call AIC_fnc_travelTime) < ([_left, "FOOT"] call AIC_fnc_travelTime)
