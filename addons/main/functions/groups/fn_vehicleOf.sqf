/*
 * Name: AIC_fnc_vehicleOf
 * Description:
 *   A man's vehicle: the one he sits in, or the one he rests or works
 *   beside and gets back into with the next order (AIC_fnc_crewOut,
 *   AIC_fnc_crewBack). For whatever deals with a vehicle group right after
 *   its order: where a player watches, its crew is still on the way to its
 *   seats then. Its driver: AIC_fnc_driverOf.
 *
 * Parameters:
 *   0: OBJECT - man
 *
 * Returns:
 *   OBJECT - vehicle, objNull for a man on foot
 *
 * Example:
 *   private _veh = [leader _group] call AIC_fnc_vehicleOf;
 */

params [["_man", objNull, [objNull]]];

private _veh = objectParent _man;
if (isNull _man || {!isNull _veh}) exitWith {_veh};
_man getVariable ["AIC_rest", objNull]
