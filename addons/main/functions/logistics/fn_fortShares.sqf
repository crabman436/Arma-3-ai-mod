/*
 * Name: AIC_fnc_fortShares
 * Description:
 *   Shares out the objects a commander may build (setting "fortifyMaxObjects")
 *   among the places he holds when he starts (AIC_fnc_readyStart).
 *   AIC_READY_SPEND of them go to these places, the rest is kept for places
 *   taken later. Bases and airfields come first, then the places nearest to
 *   the enemy: up to half of what there is they get all of their plan
 *   (AIC_READY_PIECES); those after them share what is left, in whole nests
 *   (a gun and its three sandbag walls), the more important ones first.
 *   Objective key "fortShare": [rank (0 = first), objects]. A place that is
 *   lost loses it (AIC_fnc_fortifyCycle).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - objective records of the places he holds
 *
 * Returns:
 *   NUMBER - objects handed out
 *
 * Example:
 *   [_cmd, _held] call AIC_fnc_fortShares;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_held", [], [[]]]];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _enemy = (((_cmd getOrDefault ["objectives", []]) + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
}) apply {_x getOrDefault ["pos", []]};
{_enemy pushBack (_x getOrDefault ["pos", []])} forEach (_cmd getOrDefault ["knownEnemies", []]);
_enemy = _enemy select {count _x >= 2};
private _fields = call AIC_fnc_airfields;

private _order = [];
{
    private _pos = _x get "pos";
    private _reach = (_x getOrDefault ["radius", 250]) + 600;
    private _major = (_x getOrDefault ["isBase", false]) isEqualTo true || {(_fields findIf {((_x select 1) distance2D _pos) < _reach}) >= 0};
    private _far = 1e6;
    {_far = _far min (_x distance2D _pos)} forEach _enemy;
    _order pushBack [parseNumber !_major, round _far, -(_x getOrDefault ["priority", 1]), _forEachIndex];
} forEach _held;
_order sort true;

private _all = floor (AIC_READY_SPEND * ([_cmd, "fortifyMaxObjects"] call AIC_fnc_getSetting));
private _left = _all;
{
    _x params ["_kind", "", "", "_i"];
    private _want = AIC_READY_PIECES select _kind;
    private _part = if ((_all - _left) + _want <= _all / 2) then {_want} else {
        _want min (4 * ceil (_left / (4 * ((count _order) - _forEachIndex))))
    };
    _part = _part min _left;
    (_held select _i) set ["fortShare", [_forEachIndex, _part]];
    _left = _left - _part;
} forEach _order;
_all - _left
