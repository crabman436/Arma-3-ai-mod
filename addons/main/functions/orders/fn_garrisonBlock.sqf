/*
 * Name: AIC_fnc_garrisonBlock
 * Description:
 *   Gives an infantry group a block of its own in a large place it defends
 *   (AIC_fnc_garrisonLayout "blocks": squares of AIC_BLOCK_SIZE m with
 *   houses in them, on one grid for the whole map, so two objectives that
 *   overlap, a town and the HQ inside it, share the same blocks). Chosen:
 *   of the blocks with the fewest squads of the side on them the next ones
 *   in the layout's fill order (which spreads a garrison of any size
 *   evenly), and of these the nearest to the group. With a known threat, or
 *   a sector the group was told to take (record "defendSector"), it looks
 *   further down the order and that side comes first. Blocks lost to the
 *   enemy (commander key "lostBlocks", AIC_fnc_townDefence) are left out,
 *   and a block it names (record "takeBlock", used once) is taken as told. A
 *   group keeps its block while it defends the same objective.
 *   Claims: commander key "blockClaims", HashMap block id -> groups; a
 *   claim counts while the group's record "defendBlock" names the block and
 *   its task is DEFEND, or while its DEFEND order is being given.
 *   Writes the record's "defendBlock", "defendSector", "defendSectorObj"
 *   and "defendBand" ("core" within 0.3 x the built-up radius, else "belt").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - infantry group
 *   2: HASHMAP - objective record
 *   3: ARRAY   - (optional) position of the nearest threat, default []
 *
 * Returns:
 *   ARRAY - [post [x, y, 0], local radius, sector (bearing from the centre)];
 *           [] when the place has no blocks (small, or open ground)
 *
 * Example:
 *   private _block = [_cmd, _group, _objRec, _threatPos] call AIC_fnc_garrisonBlock;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_threatPos", [], [[]]]
];

if (isNull _group || {count _obj == 0}) exitWith {[]};
private _blocks = ([_obj] call AIC_fnc_garrisonLayout) getOrDefault ["blocks", []];
if (_blocks isEqualTo []) exitWith {[]};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
if (count _rec == 0) exitWith {[]};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {[]};

private _id = _obj getOrDefault ["id", ""];
private _c = _obj get "pos";
private _fnc_angDiff = {params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180)};
private _claims = _cmd getOrDefault ["blockClaims", createHashMap];
_cmd set ["blockClaims", _claims];

// the squads on a block (claims that lapsed are dropped)
private _fnc_on = {
    params ["_bid"];
    private _list = (_claims getOrDefault [_bid, []]) select {
        !isNull _x && {_x isNotEqualTo _group} && {
            private _r = _groupData getOrDefault [hashValue _x, createHashMap];
            (_r getOrDefault ["defendBlock", ""]) isEqualTo _bid && {(_r getOrDefault ["task", ""]) isEqualTo "DEFEND"}
        } && {({alive _x} count (units _x)) > 0}
    };
    _claims set [_bid, _list];
    count _list
};

private _sector = _rec getOrDefault ["defendSector", -1];
private _same = (_rec getOrDefault ["defendSectorObj", ""]) isEqualTo _id && {(_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"};
private _bid = _rec getOrDefault ["defendBlock", ""];
private _i = if (_same && {_bid isNotEqualTo ""}) then {_blocks findIf {(_x select 0) isEqualTo _bid}} else {-1};
private _lost = _cmd getOrDefault ["lostBlocks", createHashMap];
private _told = _rec getOrDefault ["takeBlock", ""];
_rec deleteAt "takeBlock";
if (_told isNotEqualTo "") then {_told = _blocks findIf {(_x select 0) isEqualTo _told}} else {_told = -1};
if (_told >= 0) then {_i = _told};
// sent to another side meanwhile (AIC_fnc_garrisonStandTo): a new block there
private _want = -1;
if (_told < 0 && {_i >= 0} && {_sector < 0 || {([_sector, (_blocks select _i) select 3] call _fnc_angDiff) > 5}}) then {
    _want = _sector;
    _i = -1;
};

if (_i < 0) then {
    // how many of the next blocks to choose from, what an angle and another
    // squad on the block cost (m)
    private _pick = 3;
    private _perDeg = 0;
    private _perSquad = 1e6;
    if (_want >= 0) then {
        // told to take that side: anywhere there, next to others if need be
        _pick = count _blocks;
        _perDeg = 10;
        _perSquad = 200;
    } else {
        if (count _threatPos >= 2) then {
            _want = _c getDir _threatPos;
            _pick = 8;
            _perDeg = 3;
        };
    };
    private _order = [];
    {if !((_x select 0) in _lost) then {_order pushBack [[_x select 0] call _fnc_on, _forEachIndex]}} forEach _blocks;
    if (_order isEqualTo []) then {{_order pushBack [[_x select 0] call _fnc_on, _forEachIndex]} forEach _blocks};
    _order sort true;
    private _bestCost = 1e12;
    {
        _x params ["_on", "_k"];
        if (_forEachIndex >= _pick) exitWith {};
        (_blocks select _k) params ["", "_p", "", "_dir"];
        private _cost = _on * _perSquad + (_leader distance2D _p);
        if (_want >= 0) then {_cost = _cost + ([_dir, _want] call _fnc_angDiff) * _perDeg};
        if (_cost < _bestCost) then {_bestCost = _cost; _i = _k};
    } forEach _order;
};

(_blocks select _i) params ["_newId", "_post", "_dist", "_dir"];
if (_bid isNotEqualTo "" && {_bid isNotEqualTo _newId}) then {
    _claims set [_bid, (_claims getOrDefault [_bid, []]) - [_group]];
};
[_newId] call _fnc_on;
(_claims get _newId) pushBack _group;
_rec set ["defendBlock", _newId];
_rec set ["defendSector", _dir];
_rec set ["defendSectorObj", _id];
private _builtR = ([_obj] call AIC_fnc_garrisonLayout) getOrDefault ["builtR", 1];
_rec set ["defendBand", ["belt", "core"] select (_dist < 0.3 * _builtR)];

[+_post, AIC_BLOCK_SIZE * 0.6, _dir]
