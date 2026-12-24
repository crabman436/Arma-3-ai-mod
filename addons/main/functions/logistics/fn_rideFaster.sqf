/*
 * Name: AIC_fnc_rideFaster
 * Description:
 *   Is a squad there sooner with a vehicle that has to come first, or on foot?
 *   Reckoned with AIC_RIDES_BOARD s to get in, AIC_RIDES_PER_KM s per km for the
 *   way of the vehicle to it and the ride (a helicopter: AIC_AIR_SPEED and
 *   AIC_AIR_LAND), and AIC_RIDES_WALK s per km on foot.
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

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]], ["_man", objNull, [objNull]], ["_left", 0, [0]]];

if (isNull _veh || {isNull _man}) exitWith {false};
private _air = _veh isKindOf "Air";
private _perKm = [AIC_RIDES_PER_KM, 1000 / AIC_AIR_SPEED] select _air;
(AIC_RIDES_BOARD + ([0, AIC_AIR_LAND] select _air) + _perKm * ((_veh distance2D _man) + _left) / 1000) < (AIC_RIDES_WALK * _left / 1000)
