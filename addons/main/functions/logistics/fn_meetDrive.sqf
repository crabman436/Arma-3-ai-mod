/*
 * Name: AIC_fnc_meetDrive
 * Description:
 *   Drives a truck to where it meets a squad on the march (server; errand "MEET"): the
 *   place on its way where the squad will be when the truck gets there
 *   (AIC_fnc_meetPlace), on a road near by. With enemies known near that place: where the squad is now.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the truck
 *   2: ARRAY   - squads it drives after, the first one is met
 *   3: ARRAY   - where they go
 *   4: BOOL    - (optional) enemies are near: stop where it is instead, or with one known
 *                within AIC_CONVOY_DANGER m of it go that far away from him, default false
 *
 * Returns:
 *   BOOL - true when it is on its way
 *
 * Example:
 *   [_cmd, _tRec, [_group], _pos] call AIC_fnc_meetDrive;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_squads", [], [[]]], ["_to", [], [[]]], ["_stop", false, [false]]];

private _tGroup = _tRec getOrDefault ["group", grpNull];
private _v = [[_tGroup, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
private _leader = [_squads param [0, grpNull], false] call AIC_fnc_groupLeader;
if (isNull _v || {isNull _leader} || {count _to < 2}) exitWith {false};
private _at = getPosATL _leader;
private _p = _at;
if (_stop) then {
    private _enemy = [_cmd, getPosATL _v, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat;
    _p = if (_enemy isEqualTo []) then {_v getPos [40, getDir _v]} else {[_v getPos [AIC_CONVOY_DANGER, _enemy getDir _v], AIC_MEET_REACH * 2] call AIC_fnc_roadPos};
} else {
    // (not in front of the assembly area: with less than that to go nobody is picked up)
    _p = [_v, _leader, _to, [_cmd, "transportMinDistance"] call AIC_fnc_getSetting] call AIC_fnc_meetPlace;
    if (surfaceIsWater _p || {([_cmd, _p, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {_p = _at};
    _p = [_p, AIC_MEET_REACH * 2] call AIC_fnc_roadPos;
};
private _more = [["squads", _squads], ["to", +_to], ["steered", time], ["lastD", _v distance2D _leader], ["began", (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["began", time]]];
if !([_cmd, _tRec, "MEET", _p, AIC_MEET_REACH, _more] call AIC_fnc_errandStart) exitWith {false};
// (as on a ride)
[_tGroup, "setBehaviour", "AWARE"] call AIC_fnc_do;
[_tGroup, "setSpeedMode", "FULL"] call AIC_fnc_do;
true
