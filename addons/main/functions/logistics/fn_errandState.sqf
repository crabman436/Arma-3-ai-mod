/*
 * Name: AIC_fnc_errandState
 * Description:
 *   How a truck on an errand is doing (server; AIC_fnc_errandStart). The
 *   errand key "at" keeps when it got there.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the truck
 *
 * Returns:
 *   ARRAY - [state, detail]:
 *     ["LOST", why]     - the truck is destroyed, stands broken down or was
 *                         given another order,
 *     ["BACK", why]     - it had better turn round: enemies known within
 *                         AIC_CONVOY_DANGER m, its escort is in a fight
 *                         (errand key "ambushed", AIC_fnc_escortWatch), or
 *                         not there in AIC_CONVOY_TIMEOUT s (errand
 *                         key "extra": and as many more),
 *     ["GO", ""]        - on its way,
 *     ["THERE", s]      - there for s seconds
 *
 * Example:
 *   ([_cmd, _rec] call AIC_fnc_errandState) params ["_state", "_detail"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _errand = _rec getOrDefault ["errand", createHashMap];
private _l = [_rec getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader;
private _truck = if (isNull _l) then {objNull} else {objectParent _l};
if (count _errand == 0 || {isNull _truck} || {!alive _truck}) exitWith {["LOST", "destroyed"]};
if (!canMove _truck) exitWith {["LOST", "broken down"]};
if ((_rec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY") exitWith {["LOST", "another order"]};
if ((_truck distance2D (_errand get "pos")) < (_errand get "radius")) exitWith {["THERE", time - (_errand getOrDefault ["at", time, true])]};
if ((time - (_errand get "since")) > AIC_CONVOY_TIMEOUT + (_errand getOrDefault ["extra", 0])) exitWith {["BACK", "it does not get there"]};
if (_errand getOrDefault ["ambushed", false]) exitWith {["BACK", "attacked on the road"]};
if (([_cmd, getPosATL _truck, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith {["BACK", "enemies on the road"]};
["GO", ""]
