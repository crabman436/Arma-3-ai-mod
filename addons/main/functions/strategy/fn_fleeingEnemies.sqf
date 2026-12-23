/*
 * Name: AIC_fnc_fleeingEnemies
 * Description:
 *   Enemies on the ground that were seen outside a place in the last
 *   AIC_PURSUE_FRESH s, within AIC_PURSUE_DIST m of its edge and not near a
 *   place of their own (AIC_PURSUE_KEEP m), without those who come towards
 *   the place: the ones a pursuit can go after
 *   (AIC_fnc_pursuitCycle, AIC_fnc_pursueWatch).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective record of the place
 *
 * Returns:
 *   ARRAY - known-enemy records (commander "knownEnemies"), nearest to the place first
 *
 * Example:
 *   private _fleeing = [_cmd, _obj] call AIC_fnc_fleeingEnemies;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_obj", createHashMap, [createHashMap]]];

private _pos = _obj getOrDefault ["pos", []];
if (count _pos < 2) exitWith {[]};
private _radius = _obj getOrDefault ["radius", 300];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _theirs = ((_cmd getOrDefault ["objectives", []]) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
}) apply {_x get "pos"};
private _list = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _p = _x getOrDefault ["pos", []];
    if (count _p < 2 || {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL", "STATIC"]}
        || {(time - (_x getOrDefault ["lastSeen", -1e6])) > AIC_PURSUE_FRESH}) then {continue};
    private _d = _p distance2D _pos;
    if (_d < _radius || {_d > _radius + AIC_PURSUE_DIST} || {(_theirs findIf {(_x distance2D _p) < AIC_PURSUE_KEEP}) >= 0}) then {continue};
    // (one who comes to take it back is no one to pursue)
    private _v = _x getOrDefault ["vel", [0, 0, 0]];
    private _out = _pos getDir _p;
    if (((_v select 0) * (sin _out) + (_v select 1) * (cos _out)) < -0.5) then {continue};
    _list pushBack [_d, _forEachIndex, _x];
} forEach (_cmd getOrDefault ["knownEnemies", []]);
_list sort true;
_list apply {_x select 2}
