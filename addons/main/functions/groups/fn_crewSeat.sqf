/*
 * Name: AIC_fnc_crewSeat
 * Description:
 *   Is this seat one of the vehicle's crew, or one for passengers? The one
 *   rule for everybody who goes through "fullCrew", whether somebody sits
 *   there or not. Do not ask its fifth entry (person turret, a seat to fire
 *   from): it is true for the commander of the Marshall and others as well
 *   (AIC_fnc_crewTurrets). Driver, gunner and commander are always crew,
 *   cargo never.
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: ARRAY  - one row of fullCrew: [man, role, cargo index, turret path, ...]
 *
 * Returns:
 *   BOOL - a seat of the crew
 *
 * Example:
 *   private _crew = (fullCrew [_veh, "", false]) select { [_veh, _x] call AIC_fnc_crewSeat };
 */

params [["_veh", objNull, [objNull]], ["_seat", [], [[]]]];
_seat params ["", ["_role", "", [""]], "", ["_path", [], [[]]]];

_role = toLowerANSI _role;
_role in ["driver", "gunner", "commander"] || { _role isEqualTo "turret" && { _path in ([_veh] call AIC_fnc_crewTurrets) } }
