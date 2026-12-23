/*
 * Name: AIC_fnc_meetTruck
 * Description:
 *   The truck that drives after a squad on the march already (server; errand "MEET",
 *   AIC_fnc_sendAfter), or one that drives after another squad within AIC_MEET_SHARE m of it
 *   that goes to the same place, when it has seats for both.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - squad
 *   2: ARRAY   - where it is ordered to
 *   3: STRING  - objective id, "" for none
 *
 * Returns:
 *   GROUP - crew of the truck, grpNull for none
 *
 * Example:
 *   private _tGroup = [_cmd, _group, _pos, _objective] call AIC_fnc_meetTruck;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_pos", [], [[]]], ["_objective", "", [""]]];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader || {count _pos < 2}) exitWith {grpNull};
private _men = {alive _x} count (units _group);
private _found = grpNull;
{
    if !(_y isEqualType createHashMap) then {continue};
    private _errand = _y getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "MEET" || {(_y getOrDefault ["task", ""]) isNotEqualTo "SUPPLY"}) then {continue};
    private _tGroup = _y get "group";
    private _v = [[_tGroup, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    if (isNull _v || {!canMove _v}) then {continue};
    private _squads = (_errand getOrDefault ["squads", []]) select {({alive _x} count (units _x)) > 0};
    // (another place than the one it was sent after it for: it still is the nearest that is free)
    if (_group in _squads) exitWith {_found = _tGroup};
    if (_squads isEqualTo [] || {"holdSince" in _errand}) then {continue};
    private _first = _squads select 0;
    ((_groupData getOrDefault [hashValue _first, createHashMap]) getOrDefault ["rideMeet", []]) params ["", "", "", ["_to", []], ["_toObj", ""]];
    if (count _to < 2 || {_toObj isNotEqualTo _objective} || {(_to distance2D _pos) > 600} || {(_leader distance2D (leader _first)) > AIC_MEET_SHARE}) then {continue};
    private _need = _men;
    {_need = _need + ({alive _x} count (units _x))} forEach _squads;
    if (([_v, _tGroup, grpNull] call AIC_fnc_freeSeats) >= _need) exitWith {_found = _tGroup};
} forEach _groupData;
_found
