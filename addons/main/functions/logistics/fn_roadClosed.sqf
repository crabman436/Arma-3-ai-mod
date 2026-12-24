/*
 * Name: AIC_fnc_roadClosed
 * Description:
 *   Is it known that a vehicle has no road to a position but past the enemy (setting
 *   "safeWaiting")? AIC_fnc_safeRoads writes it down when one gives an errand up or waits for
 *   that reason (commander key "roadClosed"), so that neither it nor another one from the same
 *   place (within AIC_ROAD_LEAST m) is sent there again: until one of the places in the way
 *   is no longer the enemy's, for AIC_ROAD_SHUT s at most. For attacks: AIC_fnc_roadShut.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the vehicle
 *   2: ARRAY   - position
 *   3: ARRAY   - (optional) write it down: positions of the places in the way, default []
 *   4: ARRAY   - (optional) with 3: where the road was asked from, default where it is
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _rec, _pos] call AIC_fnc_roadClosed) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_pos", [], [[]]], ["_in", [], [[]]], ["_from", [], [[]]]];

private _notes = _cmd getOrDefault ["roadClosed", []];
if (count _pos < 2 || {_notes isEqualTo [] && {_in isEqualTo []}}) exitWith {false};
private _here = if (count _from >= 2) then {_from} else {getPosATL ([_rec getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader)};
private _fnc_same = {((_x select 0) distance2D _pos) < AIC_ROAD_SAME && {((_x select 3) distance2D _here) < AIC_ROAD_LEAST}};
if (_in isNotEqualTo []) exitWith {
    _notes = _notes select {!(call _fnc_same)};
    _notes pushBack [[_pos select 0, _pos select 1, 0], +_in, time, +_here];
    _cmd set ["roadClosed", _notes];
    true
};
// (the places only when there is a note about this road: asked for many vehicles in a row)
private _mine = _notes select {call _fnc_same};
if (_mine isEqualTo []) exitWith {false};
private _places = [_cmd, 0] call AIC_fnc_enemyPlaces;
private _over = _mine select {
    _x params ["", "_was", "_since"];
    (time - _since) >= AIC_ROAD_SHUT || {(_was findIf {private _p = _x; (_places findIf {(_x select 0) isEqualTo _p}) < 0}) >= 0}
};
if (_over isNotEqualTo []) then {_cmd set ["roadClosed", _notes - _over]};
count _over < count _mine
