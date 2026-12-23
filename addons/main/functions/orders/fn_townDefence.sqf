/*
 * Name: AIC_fnc_townDefence
 * Description:
 *   Fights for a town block by block (server; setting "defenceInDepth"),
 *   for places divided into blocks (AIC_fnc_garrisonLayout "blocks",
 *   AIC_fnc_garrisonBlock) that the side holds or that are contested. Runs
 *   once per commander cycle, before the planner:
 *     1. Counter-attacks under way (record "townJob": [block, objective,
 *        until]). The enemy is gone from the block and one of the groups is
 *        there: the nearest squad takes the block over (a vehicle that got
 *        there first does not wait for it), the others go back to the
 *        garrison. Out of time or down to half strength: back to the
 *        garrison. While it runs AIC_fnc_allocateForces leaves the group
 *        alone.
 *     2. Fall back. A squad that was hit in the last minute and faces
 *        AIC_FALLBACK_RATIO times the strength of the defenders around it
 *        (or is down to AIC_FALLBACK_STRENGTH and still outmatched) gives
 *        its block up and takes one behind it: away from the enemy, not
 *        farther out, free of enemies. One man covers it with smoke. The
 *        core of the place (0.3 x the built-up radius) is held. A block
 *        nobody else holds is lost (commander key "lostBlocks": block ->
 *        [time, post, objective]): AIC_fnc_garrisonBlock hands it to
 *        nobody for AIC_BLOCK_LOST_TIME s.
 *     3. Counter-attack. A lost block with enemies in it is attacked by
 *        groups of the same garrison that are not in contact, the reserve
 *        first (record "townReserve", AIC_fnc_garrisonVehicles, and the
 *        squads in the core), with AIC_COUNTER_ODDS times the strength of
 *        the enemies there, at most AIC_COUNTER_MAX groups and half of
 *        those free. Not enough: no attack, the next line holds. A lost
 *        block the enemy has left is taken again by a squad that shares
 *        its block with another.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - orders given
 *
 * Example:
 *   [_cmd] call AIC_fnc_townDefence;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
if !(([_cmd, "defenceInDepth"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _lost = _cmd getOrDefault ["lostBlocks", createHashMap];
_cmd set ["lostBlocks", _lost];
private _claims = _cmd getOrDefault ["blockClaims", createHashMap];

// the enemies on the ground seen lately: [position, power]
private _enemies = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _p = _x getOrDefault ["pos", []];
    private _pw = _x getOrDefault ["power", 0];
    if (count _p >= 2 && {_pw > 0} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_EST_FRESH}
        && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}) then {
        _enemies pushBack [[_p select 0, _p select 1, 0], _pw];
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_enemies isEqualTo [] && {count _lost == 0}) exitWith {0};

private _fnc_enemyAt = {
    params ["_p", "_r"];
    private _sum = 0;
    {if (((_x select 0) distance2D _p) < _r) then {_sum = _sum + (_x select 1)}} forEach _enemies;
    _sum
};

// --- the garrisons: objective id -> [group, record, leader position, power, type] ------
private _byObj = createHashMap;
private _jobs = [];
{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g) then {continue};
    private _job = _rec getOrDefault ["townJob", []];
    private _type = _rec getOrDefault ["type", ""];
    if (_job isEqualTo [] && {
        !((_rec getOrDefault ["task", ""]) in ["DEFEND", "PATROL"])
        || {!(_type in ["INF", "MOTOR", "MECH", "ARMOR"])}
        || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true}
        || {(_rec getOrDefault ["antiAir", false]) isEqualTo true}
        || {count (_rec getOrDefault ["recover", createHashMap]) > 0}
    }) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l) then {continue};
    private _e = [_g, _rec, getPosATL _l, _rec getOrDefault ["power", 0], _type];
    if (_job isNotEqualTo []) then {_jobs pushBack _e} else {
        private _id = _rec getOrDefault ["objective", ""];
        if (_id isEqualTo "") then {continue};
        if !(_id in _byObj) then {_byObj set [_id, []]};
        (_byObj get _id) pushBack _e;
    };
} forEach _groupData;

private _all = +_jobs;
{_all append _y} forEach _byObj;
private _fnc_ownAt = {
    params ["_p", "_r"];
    private _sum = 0;
    {if (((_x select 2) distance2D _p) < _r) then {_sum = _sum + (_x select 3)}} forEach _all;
    _sum
};
private _fnc_defend = {
    params ["_g", "_rec", "_objId", ["_block", "", [""]]];
    _rec deleteAt "townJob";
    private _o = [_cmd, _objId] call AIC_fnc_getObjective;
    // given up (AIC_fnc_frontPostures) or lost while it fought there: free for another job
    private _owner = _o getOrDefault ["owner", sideUnknown];
    if ((_o getOrDefault ["givenUntil", -1]) > _now
        || {!(_owner isEqualTo _side || {_owner isEqualTo sideUnknown && {(_o getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}})}) exitWith {
        [_rec, true] call AIC_fnc_setIdle
    };
    if (_block isNotEqualTo "") then {_rec set ["takeBlock", _block]};
    [_cmd, _g, "DEFEND", _o getOrDefault ["pos", []], _objId, true] call AIC_fnc_issueOrder
};
private _orders = 0;

// --- 1. counter-attacks under way ---------------------------------------------------------
private _jobsAt = createHashMap;
// the blocks one of the groups has reached and found free: block -> [distance, squad to take it]
private _reached = createHashMap;
{
    private _bid = ((_x select 1) get "townJob") select 0;
    private _post = (_lost getOrDefault [_bid, []]) param [1, []];
    if (_post isEqualTo [] || {((_x select 2) distance2D _post) >= 90} || {([_post, 90] call _fnc_enemyAt) > 0}) then {continue};
    _reached set [_bid, [1e9, grpNull]];
} forEach _jobs;
{
    _x params ["_g", "_rec", "_lp", "", "_type"];
    private _bid = (_rec get "townJob") select 0;
    if (_type isNotEqualTo "INF" || {!(_bid in _reached)} || {!((_rec getOrDefault ["task", ""]) in ["ATTACK", "IDLE"])}) then {continue};
    private _d = _lp distance2D ((_lost get _bid) select 1);
    if (_d < ((_reached get _bid) select 0)) then {_reached set [_bid, [_d, _g]]};
} forEach _jobs;
{
    _x params ["_g", "_rec"];
    (_rec get "townJob") params ["_bid", "_objId", "_until"];
    switch (true) do {
        // (a ride, a retreat: another system has it now)
        case (!((_rec getOrDefault ["task", ""]) in ["ATTACK", "IDLE"])): {_rec deleteAt "townJob"};
        case (!(_bid in _lost) || {_bid in _reached}): {
            private _takes = _bid in _lost && {_g isEqualTo ((_reached getOrDefault [_bid, [0, grpNull]]) select 1)};
            if (_takes) then {_lost deleteAt _bid};
            [_g, _rec, _objId, ["", _bid] select _takes] call _fnc_defend;
            _orders = _orders + 1;
            ["%1: block %3 of '%4' is free again, group %2 %5", [_side, groupId _g, _bid, _objId, ["goes back to its garrison", "takes it over"] select _takes]] call AIC_fnc_log;
        };
        case (_now > _until || {(_rec getOrDefault ["task", ""]) isEqualTo "IDLE"} || {(_rec getOrDefault ["strength", 1]) <= AIC_FALLBACK_STRENGTH}): {
            [_g, _rec, _objId] call _fnc_defend;
            _orders = _orders + 1;
            ["%1: group %2 ends its counter-attack on block %3 of '%4'", [_side, groupId _g, _bid, _objId]] call AIC_fnc_log;
        };
        default {_jobsAt set [_bid, (_jobsAt getOrDefault [_bid, 0]) + 1]};
    };
} forEach _jobs;

{
    if !(_x isEqualType createHashMap) then {continue};
    private _obj = _x;
    private _objId = _obj getOrDefault ["id", ""];
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    if !(_owner isEqualTo _side || {_owner isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}}) then {continue};
    // given up as a whole (AIC_fnc_frontPostures)
    if ((_obj getOrDefault ["givenUntil", -1]) > _now) then {continue};
    private _garrison = _byObj getOrDefault [_objId, []];
    if (_garrison isEqualTo []) then {continue};
    private _layout = [_obj] call AIC_fnc_garrisonLayout;
    private _blocks = _layout getOrDefault ["blocks", []];
    if (_blocks isEqualTo []) then {continue};
    private _builtR = _layout get "builtR";
    private _c = _obj get "pos";
    if (([_c, _builtR + 300] call _fnc_enemyAt) <= 0 && {(_blocks findIf {(_x select 0) in _lost}) < 0}) then {continue};

    // --- 2. fall back ---------------------------------------------------------------------
    {
        _x params ["_g", "_rec", "_lp", "", "_type"];
        if (_type isNotEqualTo "INF" || {(_now - (_rec getOrDefault ["lastHit", -1e6])) > 60}
            || {(_now - (_rec getOrDefault ["fallbackTime", -1e6])) < AIC_FALLBACK_PAUSE}) then {continue};
        private _bid = _rec getOrDefault ["defendBlock", ""];
        private _i = _blocks findIf {(_x select 0) isEqualTo _bid};
        if (_i < 0) then {continue};
        (_blocks select _i) params ["", "_post", "_dist"];
        if (_dist < 0.3 * _builtR) then {continue};
        private _e = [_lp, 200] call _fnc_enemyAt;
        private _o = ([_lp, 130] call _fnc_ownAt) max 0.1;
        if !(_e >= AIC_FALLBACK_RATIO * _o || {_e > _o && {(_rec getOrDefault ["strength", 1]) <= AIC_FALLBACK_STRENGTH}}) then {continue};
        // the enemy nearest to it: the new block lies behind it
        private _near = [];
        private _nearD = 1e9;
        {private _d = (_x select 0) distance2D _lp; if (_d < _nearD) then {_nearD = _d; _near = _x select 0}} forEach _enemies;
        private _to = "";
        private _toDir = 0;
        private _bestCost = 1e9;
        {
            _x params ["_b", "_p", "_d", "_dir"];
            private _way = _lp distance2D _p;
            if (_b isEqualTo _bid || {_b in _lost} || {_way > AIC_FALLBACK_MAX} || {_d > _dist + 30}
                || {(_near distance2D _p) < _nearD + 60} || {([_p, 120] call _fnc_enemyAt) > 0}) then {continue};
            private _cost = _way + 150 * count (_claims getOrDefault [_b, []]);
            if (_cost < _bestCost) then {_bestCost = _cost; _to = _b; _toDir = _dir};
        } forEach _blocks;
        if (_to isEqualTo "") then {continue};
        private _others = {
            private _r = _x select 1;
            (_x select 0) isNotEqualTo _g && {(_r getOrDefault ["defendBlock", ""]) isEqualTo _bid} && {((_x select 2) distance2D _post) < 130}
        } count _all;
        if (_others == 0) then {_lost set [_bid, [_now, _post, _objId]]};
        _rec set ["fallbackTime", _now];
        // the man nearest to the enemy covers it with smoke
        private _men = ((units _g) select {alive _x && {!isPlayer _x} && {isNull objectParent _x} && {"SmokeShell" in (magazines _x)}}) apply {[_x distance2D _near, _x]};
        if (_men isNotEqualTo []) then {
            private _d = selectMin (_men apply {_x select 0});
            private _u = (_men select (_men findIf {(_x select 0) == _d})) select 1;
            [_u, "forceWeaponFire", ["SmokeShellMuzzle", "SmokeShellMuzzle"]] call AIC_fnc_do;
        };
        [_g, _rec, _objId, _to] call _fnc_defend;
        [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        _orders = _orders + 1;
        ["%1: group %2 (%3 pct) falls back from block %4 of '%5' to %6, %7 against %8", [
            _side, groupId _g, round (100 * (_rec getOrDefault ["strength", 1])), _bid, _objId, _to, _o toFixed 1, _e toFixed 1
        ]] call AIC_fnc_log;
    } forEach _garrison;

    // --- 3. counter-attack, or take an empty block again ----------------------------------
    private _used = []; // squads that got a block in this pass
    {
        private _bid = _x;
        private _l = _lost get _bid;
        if (isNil "_l" || {(_l select 2) isNotEqualTo _objId}) then {continue};
        _l params ["_at", "_post"];
        if (_now - _at < AIC_COUNTER_DELAY || {(_jobsAt getOrDefault [_bid, 0]) > 0}) then {continue};
        private _e = [_post, 150] call _fnc_enemyAt;
        // free: not in contact, nobody near it
        private _free = _garrison select {
            _x params ["", "_rec", "_lp", "_pw"];
            _pw > 0 && {!((_x select 0) in _used)} && {(_now - (_rec getOrDefault ["lastEngaged", -1e6])) > 60}
            && {(_now - (_rec getOrDefault ["fallbackTime", -1e6])) > AIC_FALLBACK_PAUSE}
            && {(_rec getOrDefault ["strength", 1]) > 0.6}
            && {(_rec getOrDefault ["brokenUntil", -1]) < _now}
            && {(_rec getOrDefault ["townJob", []]) isEqualTo []}
            && {([_lp, 200] call _fnc_enemyAt) <= 0}
        };
        if (_e <= 0) then {
            // empty: a squad that shares its block with another takes it
            private _back = [];
            private _bestD = 500;
            {
                _x params ["", "_rec", "_lp", "", "_type"];
                private _d = _lp distance2D _post;
                if (_type isEqualTo "INF" && {_d < _bestD} && {(_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"}
                    && {count (_claims getOrDefault [_rec getOrDefault ["defendBlock", ""], []]) > 1}) then {_bestD = _d; _back = _x};
            } forEach _free;
            if (_back isNotEqualTo []) then {
                _lost deleteAt _bid;
                _used pushBack (_back select 0);
                [_back select 0, _back select 1, _objId, _bid] call _fnc_defend;
                _orders = _orders + 1;
                ["%1: group %2 takes the empty block %3 of '%4' again", [_side, groupId (_back select 0), _bid, _objId]] call AIC_fnc_log;
            } else {
                if (_now - _at > AIC_BLOCK_LOST_TIME) then {_lost deleteAt _bid};
            };
            continue;
        };
        private _order = [];
        {
            _x params ["", "_rec", "_lp"];
            private _reserve = (_rec getOrDefault ["townReserve", false]) isEqualTo true || {(_rec getOrDefault ["defendBand", ""]) isEqualTo "core"};
            private _d = _lp distance2D _post;
            if (_d < 1000) then {_order pushBack [_d + ([400, 0] select _reserve), _forEachIndex]};
        } forEach _free;
        _order sort true;
        private _max = AIC_COUNTER_MAX min (1 max floor (0.5 * count _free));
        private _need = AIC_COUNTER_ODDS * _e;
        private _send = [];
        private _sum = 0;
        {
            if (_sum >= _need || {count _send >= _max}) exitWith {};
            private _f = _free select (_x select 1);
            _send pushBack _f;
            _sum = _sum + (_f select 3);
        } forEach _order;
        if (_sum < _need) then {continue};
        {
            _x params ["_g", "_rec"];
            _rec set ["townJob", [_bid, _objId, _now + AIC_COUNTER_TIME]];
            if ([_cmd, _g, "ATTACK", _post, "", true] call AIC_fnc_issueOrder) then {
                _orders = _orders + 1;
            } else {
                _rec deleteAt "townJob";
            };
        } forEach _send;
        _jobsAt set [_bid, count _send];
        ["%1: %2 groups (%3) counter-attack block %4 of '%5' (%6)", [
            _side, count _send, _sum toFixed 1, _bid, _objId, _e toFixed 1
        ]] call AIC_fnc_log;
    } forEach (keys _lost);
} forEach (_cmd getOrDefault ["objectives", []]);

_orders
