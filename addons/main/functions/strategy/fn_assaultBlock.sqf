/*
 * Name: AIC_fnc_assaultBlock
 * Description:
 *   The next block of a town for a group of an assault (assault "blocks",
 *   AIC_fnc_assaultFor; block by block, AIC_fnc_sweepBlocks). Of the blocks
 *   not cleared yet the nearest to the group, every other group already on a
 *   block counting as AIC_SWEEP_SHARE m, so the assault comes in on a broad
 *   front, works inwards from the edge, and doubles up where few blocks are
 *   left. Writes the group record's "assaultBlock" (block id, "" for none)
 *   and drops its "assaultBlockTime".
 *
 * Parameters:
 *   0: HASHMAP - the assault
 *   1: GROUP   - the group
 *   2: HASHMAP - its group record
 *
 * Returns:
 *   ARRAY - post of the block [x, y, 0], [] when the place has no blocks or
 *           all are cleared
 *
 * Example:
 *   private _post = [_assault, _group, _record] call AIC_fnc_assaultBlock;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_assault", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_record", createHashMap, [createHashMap]]
];

_record set ["assaultBlock", ""];
_record deleteAt "assaultBlockTime";
private _blocks = _assault getOrDefault ["blocks", []];
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (_blocks isEqualTo [] || {isNull _leader}) exitWith {[]};

private _cleared = _assault getOrDefault ["cleared", []];
// block id -> groups on it (kept by hash, so a group that is gone drops out)
private _on = _assault getOrDefault ["blockGroups", createHashMap];
_assault set ["blockGroups", _on];
{
    _on set [_x, (_on get _x) select {!isNull _x && {_x isNotEqualTo _group} && {((units _x) findIf {alive _x}) >= 0}}];
} forEach (keys _on);

private _post = [];
private _id = "";
private _bestCost = 1e9;
{
    _x params ["_b", "_p"];
    if (_b in _cleared) then {continue};
    private _cost = (_leader distance2D _p) + AIC_SWEEP_SHARE * count (_on getOrDefault [_b, []]);
    if (_cost < _bestCost) then {_bestCost = _cost; _id = _b; _post = _p};
} forEach _blocks;
if (_id isEqualTo "") exitWith {[]};

private _list = _on getOrDefault [_id, []];
_list pushBack _group;
_on set [_id, _list];
_record set ["assaultBlock", _id];
+_post
