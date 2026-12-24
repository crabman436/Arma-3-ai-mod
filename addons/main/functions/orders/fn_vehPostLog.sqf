/*
 * Name: AIC_fnc_vehPostLog
 * Description:
 *   Writes into the log that a vehicle stands at its post in a place taken less than
 *   AIC_SECURE_TIME s ago: how long after the capture, and how far from the post (it may
 *   have stopped short of it). Nothing for other places, there are too many of them.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the vehicle's group
 *   2: OBJECT  - the vehicle (with "AIC_vehPost")
 *
 * Returns:
 *   BOOL - true when a line was written
 *
 * Example:
 *   [_cmd, _rec, _veh] call AIC_fnc_vehPostLog;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

private _post = _veh getVariable ["AIC_vehPost", []];
if (isNull _veh || {_post isEqualTo []} || {count _rec == 0}) exitWith {false};
private _obj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
private _ago = time - (_obj getOrDefault ["takenTime", -1e6]);
if (_ago > AIC_SECURE_TIME) exitWith {false};
["%1: '%2': %3 of %4 stands at its post %5 s after the capture, %6 m from it", [
    _cmd getOrDefault ["side", sideUnknown], _obj getOrDefault ["name", ""], typeOf _veh, groupId (_rec getOrDefault ["group", grpNull]), round _ago, round (_veh distance2D (_post select 0))
]] call AIC_fnc_log;
true
