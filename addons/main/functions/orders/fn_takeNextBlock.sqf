/*
 * Name: AIC_fnc_takeNextBlock
 * Description:
 *   A squad gives its block of a town up and takes one behind it: at most
 *   AIC_FALLBACK_MAX m away, not farther out, at least 60 m farther from the
 *   nearest enemy, with no enemy seen within 120 m; the nearest of these,
 *   one without another squad first. One man covers it with smoke. A block
 *   nobody else holds is lost (commander key "lostBlocks"). Used by a squad
 *   under heavy pressure (AIC_fnc_townDefence) and by one that broke in its
 *   houses (AIC_fnc_holdOut).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: HASHMAP - its record
 *   3: HASHMAP - objective record of the place
 *   4: ARRAY   - enemies on the ground seen lately, [position, power] each
 *
 * Returns:
 *   STRING - id of the new block, "" when there is none (nothing changes)
 *
 * Example:
 *   private _to = [_cmd, _group, _rec, _obj, _enemies] call AIC_fnc_takeNextBlock;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]],
    ["_obj", createHashMap, [createHashMap]],
    ["_enemies", [], [[]]]
];

private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader || {_enemies isEqualTo []} || {count _obj == 0}) exitWith {""};
private _lp = getPosATL _leader;
private _blocks = ([_obj] call AIC_fnc_garrisonLayout) getOrDefault ["blocks", []];
private _bid = _rec getOrDefault ["defendBlock", ""];
private _i = _blocks findIf {(_x select 0) isEqualTo _bid};
if (_i < 0) exitWith {""};
(_blocks select _i) params ["", "_post", "_dist"];
private _lost = _cmd getOrDefault ["lostBlocks", createHashMap, true];
private _claims = _cmd getOrDefault ["blockClaims", createHashMap];

// the enemy nearest to it: the new block lies behind it
private _near = [];
private _nearD = 1e9;
{private _d = (_x select 0) distance2D _lp; if (_d < _nearD) then {_nearD = _d; _near = _x select 0}} forEach _enemies;
private _to = "";
private _bestCost = 1e9;
{
    _x params ["_b", "_p", "_d"];
    private _way = _lp distance2D _p;
    if (_b isEqualTo _bid || {_b in _lost} || {_way > AIC_FALLBACK_MAX} || {_d > _dist + 30}
        || {(_near distance2D _p) < _nearD + 60} || {(_enemies findIf {((_x select 0) distance2D _p) < 120}) >= 0}) then {continue};
    private _cost = _way + 150 * count (_claims getOrDefault [_b, []]);
    if (_cost < _bestCost) then {_bestCost = _cost; _to = _b};
} forEach _blocks;
if (_to isEqualTo "") exitWith {""};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _shared = (_claims getOrDefault [_bid, []]) findIf {
    !isNull _x && {_x isNotEqualTo _group}
    && {((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["defendBlock", ""]) isEqualTo _bid}
    && {
        private _l = [_x, false] call AIC_fnc_groupLeader;
        !isNull _l && {(_l distance2D _post) < 130}
    }
};
if (_shared < 0) then {_lost set [_bid, [time, _post, _obj getOrDefault ["id", ""]]]};
_rec set ["fallbackTime", time];
// the man nearest to the enemy covers it with smoke
private _men = ((units _group) select {alive _x && {!isPlayer _x} && {isNull objectParent _x} && {"SmokeShell" in (magazines _x)}}) apply {[_x distance2D _near, _x]};
if (_men isNotEqualTo []) then {
    private _d = selectMin (_men apply {_x select 0});
    private _u = (_men select (_men findIf {(_x select 0) == _d})) select 1;
    [_u, "forceWeaponFire", ["SmokeShellMuzzle", "SmokeShellMuzzle"]] call AIC_fnc_do;
};
_rec set ["takeBlock", _to];
[_cmd, _group, "DEFEND", _obj get "pos", _obj getOrDefault ["id", ""], true] call AIC_fnc_issueOrder;
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
_to
