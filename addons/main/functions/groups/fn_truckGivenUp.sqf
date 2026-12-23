/*
 * Name: AIC_fnc_truckGivenUp
 * Description:
 *   Tells whether a truck with wounded men or prisoners aboard will not get
 *   home any more: it stands, nobody tows it or is asked to
 *   (AIC_fnc_towCycle), and its driver is dead or gone, it cannot move, or
 *   they have been aboard for longer than AIC_CONVOY_TIMEOUT s. Then they
 *   get out and wait for the next one (AIC_fnc_woundedCycle,
 *   AIC_fnc_surrenderCycle); a truck with living men in it is not recovered.
 *
 * Parameters:
 *   0: OBJECT - truck
 *   1: NUMBER - time since when they are aboard
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_truck, _entry get "since"] call AIC_fnc_truckGivenUp) then {moveOut _u};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_truck", objNull, [objNull]], ["_since", 0, [0]]];

(abs (speed _truck)) < 1
&& {isNull (_truck getVariable ["AIC_towBy", grpNull])}
&& {(time - (_truck getVariable ["AIC_towWanted", -1e6])) > 300}
&& {!alive (driver _truck) || {!canMove _truck} || {(time - _since) > AIC_CONVOY_TIMEOUT}}
