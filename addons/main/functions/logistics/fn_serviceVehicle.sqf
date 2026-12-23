/*
 * Name: AIC_fnc_serviceVehicle
 * Description:
 *   Repairs, refuels and / or rearms a vehicle (server only) and notes when
 *   it got what (vehicle variable "AIC_topUp", read by AIC_fnc_vehicleNeeds).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: ARRAY  - what to do: any of "repair", "fuel", "ammo"
 *
 * Returns:
 *   BOOL - true when something was done
 *
 * Example:
 *   [_veh, ["fuel", "ammo"]] call AIC_fnc_serviceVehicle;
 */

params [["_v", objNull, [objNull]], ["_todo", [], [[]]]];

if (!isServer || {isNull _v} || {!alive _v} || {_todo isEqualTo []}) exitWith {false};
if ("repair" in _todo) then {_v setDamage 0};
if ("fuel" in _todo) then {[_v, "setFuel", 1] call AIC_fnc_do};
if ("ammo" in _todo) then {[_v] call AIC_fnc_rearmVehicle};
private _at = _v getVariable ["AIC_topUp", createHashMap];
{_at set [_x, time]} forEach _todo;
_v setVariable ["AIC_topUp", _at];
true
