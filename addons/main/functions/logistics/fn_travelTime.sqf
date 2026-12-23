/*
 * Name: AIC_fnc_travelTime
 * Description:
 *   How long it takes to get somewhere: the one place where the mod reckons
 *   that. By the distance as the crow flies, with numbers counted in a test
 *   battle (19 rides, 22 marches): AIC_TRAVEL_WALK m/s on foot with no enemy in
 *   the way, AIC_TRAVEL_DRIVE m/s on roads that are AIC_TRAVEL_ROAD times as
 *   long as the straight line (also right with a detour of a few km),
 *   AIC_TRAVEL_BOARD s for a squad to get into a vehicle that stands beside it;
 *   by air AIC_AIR_SPEED m/s and AIC_AIR_LAND s to land.
 *   For a group with a record: AIC_fnc_arrivalTime.
 *
 * Parameters:
 *   0: NUMBER - m to go, as the crow flies
 *   1: STRING - "FOOT", "DRIVE" (also on tracks) or "AIR"
 *   2: NUMBER - (optional) m the vehicle has to come first, before the squad
 *               gets in; default -1: it is aboard already, or the vehicle is its own
 *
 * Returns:
 *   NUMBER - s
 *
 * Example:
 *   private _s = [3000, "DRIVE", _truck distance2D (leader _squad)] call AIC_fnc_travelTime;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_way", 0, [0]], ["_how", "FOOT", [""]], ["_fetch", -1, [0]]];

if (_how isEqualTo "FOOT") exitWith {_way / AIC_TRAVEL_WALK};
private _air = _how isEqualTo "AIR";
private _perM = [AIC_TRAVEL_ROAD / AIC_TRAVEL_DRIVE, 1 / AIC_AIR_SPEED] select _air;
([0, AIC_AIR_LAND] select _air) + _way * _perM + (if (_fetch < 0) then {0} else {AIC_TRAVEL_BOARD + _fetch * _perM})
