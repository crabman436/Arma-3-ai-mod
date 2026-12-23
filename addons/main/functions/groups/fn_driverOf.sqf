/*
 * Name: AIC_fnc_driverOf
 * Description:
 *   Who drives a vehicle: its driver, or the one who rests or works beside
 *   it and gets back in with the next order (AIC_fnc_crewOut,
 *   AIC_fnc_crewBack). For whoever asks whether a vehicle can be sent
 *   somewhere.
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   OBJECT - the driver, objNull without one
 *
 * Example:
 *   if (alive ([_veh] call AIC_fnc_driverOf)) then {...};
 */

params [["_veh", objNull, [objNull]]];

private _driver = driver _veh;
if (isNull _veh || {!isNull _driver}) exitWith {_driver};
private _crew = _veh getVariable ["AIC_restCrew", []];
private _i = _crew findIf {(_x select 1) isEqualTo "driver" && {alive (_x select 0)}};
if (_i < 0) then {objNull} else {(_crew select _i) select 0}
