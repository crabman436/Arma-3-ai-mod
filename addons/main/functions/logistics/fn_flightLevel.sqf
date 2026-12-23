/*
 * Name: AIC_fnc_flightLevel
 * Description:
 *   The height a transport helicopter flies at. AI pilots do not see each other:
 *   at one height two of them whose ways cross collide. With the commander's
 *   groupData the helicopter gets the level the fewest other transport
 *   helicopters in the air or under orders use (100, 125, 75, 150, 175 m), kept
 *   in its variable "AIC_flightLevel"; without it only that value is read.
 *
 * Parameters:
 *   0: OBJECT  - helicopter
 *   1: HASHMAP - (optional) commander groupData: assign a level
 *
 * Returns:
 *   NUMBER - m above the ground, 100 when it has none
 *
 * Example:
 *   [_veh, "flyInHeight", [_veh, _groupData] call AIC_fnc_flightLevel] call AIC_fnc_do;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]], ["_groupData", createHashMap, [createHashMap]]];

if (isNull _veh) exitWith { 100 };
if (count _groupData == 0) exitWith { _veh getVariable ["AIC_flightLevel", 100] };
private _levels = [100, 125, 75, 150, 175];
private _used = _levels apply { 0 };
{
    if (!(_y isEqualType createHashMap) || { (_y getOrDefault ["type", ""]) isNotEqualTo "HELI" }) then { continue };
    if !((_y getOrDefault ["task", ""]) in ["TRANSPORT", "RTB"]) then { continue };
    private _v = objectParent ([_y getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader);
    if (isNull _v || { _v isEqualTo _veh } || { !alive _v }) then { continue };
    private _i = _levels find (_v getVariable ["AIC_flightLevel", -1]);
    if (_i >= 0) then { _used set [_i, (_used select _i) + 1]; };
} forEach _groupData;
private _level = _levels select (_used find (selectMin _used));
_veh setVariable ["AIC_flightLevel", _level];
_level
