/*
 * Name: AIC_fnc_sweepBlocks
 * Description:
 *   Takes a town block by block: the running phase of an assault on a place
 *   divided into blocks (assault "blocks"; server, called every cycle by
 *   AIC_fnc_assaultCycle while the assault is on). An infantry group that
 *   goes in (not support by fire or reserve) and stands on its block for
 *   AIC_SWEEP_TIME s with no enemy seen within AIC_SWEEP_CLEAR m of its post
 *   has cleared it (assault "cleared", block ids) and goes for the next one
 *   (AIC_fnc_assaultBlock through AIC_fnc_issueOrder). A block cleared
 *   before that has enemies in it again counts as not cleared. A group whose
 *   block another group has cleared goes on too. With no block left the
 *   groups keep their last order until the place is taken.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the assault
 *   2: ARRAY   - records of the groups on ATTACK there
 *
 * Returns:
 *   NUMBER - groups sent on to another block
 *
 * Example:
 *   [_cmd, _assault, _attacking] call AIC_fnc_sweepBlocks;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_assault", createHashMap, [createHashMap]],
    ["_attacking", [], [[]]]
];

private _blocks = _assault getOrDefault ["blocks", []];
if (!isServer || {_blocks isEqualTo []}) exitWith {0};
private _id = _assault get "id";
private _posts = createHashMap;
{_posts set [_x select 0, _x select 1]} forEach _blocks;
private _cleared = _assault getOrDefault ["cleared", []];
_assault set ["cleared", _cleared];
private _roles = _assault getOrDefault ["roles", createHashMap];
if !(_roles isEqualType createHashMap) then {_roles = createHashMap};

private _enemies = (_cmd getOrDefault ["knownEnemies", []]) select {
    _x isEqualType createHashMap && {(time - (_x getOrDefault ["lastSeen", -1e6])) < AIC_SWEEP_FRESH}
    && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}
} apply {_x getOrDefault ["pos", [0, 0, 0]]};
private _fnc_enemies = {params ["_p", "_r"]; {(_x distance2D _p) < _r} count _enemies};

// enemies back in a cleared block
{
    if (([_posts getOrDefault [_x, [0, 0, 0]], AIC_BLOCK_SIZE * 0.4] call _fnc_enemies) > 0) then {_cleared deleteAt (_cleared find _x)};
} forEach (+_cleared);

private _next = [];
{
    private _rec = _x;
    private _g = _rec getOrDefault ["group", grpNull];
    if ((_rec getOrDefault ["type", ""]) isNotEqualTo "INF"
        || {(_roles getOrDefault [hashValue _g, ""]) in ["SBF", "RESERVE"]}
        || {(_rec getOrDefault ["staged", false]) isEqualTo true}) then {continue};
    private _bid = _rec getOrDefault ["assaultBlock", ""];
    if (_bid isEqualTo "") then {
        if (count _cleared < count _blocks) then {_next pushBack _g};
        continue;
    };
    if (_bid in _cleared) then {_next pushBack _g; continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l) then {continue};
    private _post = _posts getOrDefault [_bid, getPosATL _l];
    if ((_l distance2D _post) > AIC_SWEEP_NEAR) then {_rec deleteAt "assaultBlockTime"; continue};
    private _since = _rec getOrDefault ["assaultBlockTime", -1];
    if (_since < 0) then {_since = time; _rec set ["assaultBlockTime", time]};
    if ((time - _since) >= AIC_SWEEP_TIME && {([_post, AIC_SWEEP_CLEAR] call _fnc_enemies) == 0}) then {
        _cleared pushBackUnique _bid;
        _next pushBack _g;
    };
} forEach _attacking;

if (count _cleared >= count _blocks) exitWith {0};
private _sent = 0;
{
    if ([_cmd, _x, "ATTACK", _assault get "pos", _id, true] call AIC_fnc_issueOrder) then {_sent = _sent + 1};
} forEach _next;
if (_sent > 0) then {
    ["%1: assault on '%2': %3 of %4 blocks cleared, %5 groups go on to the next", [
        _cmd getOrDefault ["side", sideUnknown], _id, count _cleared, count _blocks, _sent
    ]] call AIC_fnc_log;
};
_sent
