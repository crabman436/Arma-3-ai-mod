/*
 * Name: AIC_fnc_errandPause
 * Description:
 *   A truck on an errand was lost or had to turn back: for AIC_ERRAND_PAUSE s
 *   no other of that kind is sent to the same place (within
 *   AIC_ERRAND_PAUSE_NEAR m), or one after the other would drive into the same
 *   trouble, which nobody has seen. Commander key "errandPauses":
 *   [[kind, position, until], ...].
 *   Used by AIC_fnc_squadAmmoCycle (kind "AMMO"), which looks for its lost
 *   trucks itself, AIC_fnc_woundedCycle ("EVAC") and AIC_fnc_ridesAhead
 *   ("AHEAD", "MEET"). Trucks on those three are noted by AIC_fnc_errandStart
 *   in the commander key "errandsOut" (group hash -> [kind, position or the
 *   squad that is met, truck, group]), because one that dies with its crew
 *   leaves no record behind; they are looked at here, every cycle.
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - (optional) kind of errand (AIC_fnc_errandStart), default "" (only look for lost trucks)
 *   2: ARRAY   - (optional) where it was going, or is to go
 *   3: BOOL    - (optional) true: one was lost or turned back now, default false
 * Returns: BOOL - nobody is sent there for now
 * Example: if ([_cmd, "AMMO", _pos] call AIC_fnc_errandPause) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_kind", "", [""]], ["_pos", [], [[]]], ["_failed", false, [false]]];

private _out = _cmd getOrDefault ["errandsOut", createHashMap];
{
    // (the call below may have seen to it already)
    if !(_x in _out) then {continue};
    (_out get _x) params ["_k", "_to", "_truck", "_grp"];
    private _errand = ((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [_x, createHashMap]) getOrDefault ["errand", createHashMap];
    // (not one that has another order now, or a player in it)
    private _lost = !alive _truck || {({alive _x} count (units _grp)) == 0 && {((crew _truck) findIf {alive _x}) < 0}};
    if (!_lost && {(_errand getOrDefault ["kind", ""]) isEqualTo _k}) then {continue};
    _out deleteAt _x;
    if (!_lost) then {continue};
    if (_to isEqualType grpNull) then {_to = if (isNull _to) then {[]} else {getPosATL (leader _to)}};
    if (count _to < 2) then {continue};
    [_cmd, _k, _to, true] call AIC_fnc_errandPause;
    ["%1: a truck to %2 is lost (%3), no other one for the next %4 s", [_cmd getOrDefault ["side", sideUnknown], mapGridPosition _to, _k, AIC_ERRAND_PAUSE]] call AIC_fnc_log;
} forEach (keys _out);

if (count _pos < 2) exitWith {false};
private _pauses = (_cmd getOrDefault ["errandPauses", []]) select {(_x select 2) > time};
if (_failed) then {
    _pauses = _pauses select {(_x select 0) isNotEqualTo _kind || {((_x select 1) distance2D _pos) >= AIC_ERRAND_PAUSE_NEAR}};
    _pauses pushBack [_kind, [_pos select 0, _pos select 1, 0], time + AIC_ERRAND_PAUSE];
};
_cmd set ["errandPauses", _pauses];
(_pauses findIf {(_x select 0) isEqualTo _kind && {((_x select 1) distance2D _pos) < AIC_ERRAND_PAUSE_NEAR}}) >= 0
