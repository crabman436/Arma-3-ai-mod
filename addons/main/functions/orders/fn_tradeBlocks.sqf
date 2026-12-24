/*
 * Name: AIC_fnc_tradeBlocks
 * Description:
 *   Squads that have just been sent to their blocks of a large town
 *   (AIC_fnc_garrisonBlock) trade them when that saves way: the blocks are
 *   handed out squad by squad in an order that spreads the garrison over the
 *   town, whoever asks first, so squads would walk past each other to the far
 *   end of it. The blocks that are held stay the same, only who holds which
 *   changes: any two squads swap when their ways together get at least
 *   AIC_TRADE_GAIN m shorter, until no swap helps (AIC_TRADE_ROUNDS times
 *   round at most). Whoever has another block then gets the DEFEND order once
 *   more, with it (record "takeBlock").
 *   Takes part: infantry on DEFEND, on foot, near the place (within its radius
 *   + AIC_TRADE_NEAR m), whose men have not been given their positions yet
 *   (AIC_fnc_monitorGarrison), not in contact in the last 60 s, not led by a
 *   player. Called by AIC_fnc_commanderCycle after all orders of the cycle and
 *   before AIC_fnc_monitorOrders, so nobody has walked the wrong way yet.
 *   Setting "tradeBlocks".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - (optional) stop at this diag_tickTime (one order at least)
 *                and go on in the next call, default 0: all in one go. Who
 *                gets which block is settled in the first call; a squad that
 *                has another order by the time its turn comes is left alone
 *                (the other one of the swap still moves: one block may stay
 *                empty until the garrisons are looked at in the next cycle)
 *   2: ARRAY   - (optional) the orders still to give then, filled and emptied
 *                by this function: hand over the same array until it is empty
 *
 * Returns:
 *   NUMBER - squads that got another block (in this call)
 *
 * Example:
 *   [_cmd] call AIC_fnc_tradeBlocks;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_end", 0, [0]], ["_state", [], [[]]]];

// (what the call before left)
private _todo = _state select [0, count _state];
_state resize 0;
if (!isServer || {count _cmd == 0}) exitWith {0};

// sends squads to their new blocks: [group, record, block, position and id of the place, order it had]
private _fnc_send = {
    private _list = _this;
    private _sent = 0;
    {
        if (_end > 0 && {_forEachIndex > 0} && {diag_tickTime >= _end}) then {
            _state append (_list select [_forEachIndex, count _list]);
            break
        };
        _x params ["_group", "_rec", "_block", "_pos", "_id", "_token"];
        if (isNull _group || {(_group getVariable ["AIC_orderToken", 0]) isNotEqualTo _token}) then {continue};
        _rec set ["takeBlock", _block];
        [_cmd, _group, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder;
        // (used by the order; not left behind for a later one)
        _rec deleteAt "takeBlock";
        _sent = _sent + 1;
    } forEach _list;
    _sent
};
if (_todo isNotEqualTo []) exitWith {_todo call _fnc_send};

if !(([_cmd, "tradeBlocks"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

// objective id -> squads on their way: [group, record, where it is, block id, post]
private _byObj = createHashMap;
{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then {continue};
    private _block = _rec getOrDefault ["defendBlock", ""];
    private _id = _rec getOrDefault ["objective", ""];
    private _post = _rec getOrDefault ["defendPost", []];
    if (_block isEqualTo "" || {_id isEqualTo ""} || {_post isEqualTo []}
        || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"} || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"}
        || {(_rec getOrDefault ["defendSectorObj", ""]) isNotEqualTo _id}
        || {(time - (_rec getOrDefault ["lastEngaged", -1e6])) < 60}) then {continue};
    private _group = _rec getOrDefault ["group", grpNull];
    if (isNull _group || {(_rec getOrDefault ["garrisonToken", -1]) isEqualTo (_group getVariable ["AIC_orderToken", 0])}) then {continue};
    private _leader = [_group, false] call AIC_fnc_groupLeader;
    if (isNull _leader || {isPlayer _leader} || {!isNull objectParent _leader}) then {continue};
    (_byObj getOrDefault [_id, [], true]) pushBack [_group, _rec, getPosATL _leader, _block, _post];
} forEach (_cmd getOrDefault ["groupData", createHashMap]);

{
    private _obj = [_cmd, _x] call AIC_fnc_getObjective;
    private _pos = _obj getOrDefault ["pos", []];
    if (count _pos < 2) then {continue};
    private _reach = (_obj getOrDefault ["radius", 0]) + AIC_TRADE_NEAR;
    private _squads = _y select {((_x select 2) distance2D _pos) < _reach};
    private _n = count _squads;
    if (_n < 2) then {continue};

    // the way of every squad to every block, and who has which (by index)
    private _way = _squads apply {private _from = _x select 2; _squads apply {_from distance2D (_x select 4)}};
    private _has = [];
    {_has pushBack _forEachIndex} forEach _squads;
    for "_round" from 1 to AIC_TRADE_ROUNDS do {
        private _swaps = 0;
        for "_i" from 1 to (_n - 1) do {
            private _wayI = _way select _i;
            for "_j" from 0 to (_i - 1) do {
                private _a = _has select _i;
                private _b = _has select _j;
                private _wayJ = _way select _j;
                if ((_wayI select _a) + (_wayJ select _b) - (_wayI select _b) - (_wayJ select _a) >= AIC_TRADE_GAIN) then {
                    _has set [_i, _b];
                    _has set [_j, _a];
                    _swaps = _swaps + 1;
                };
            };
        };
        if (_swaps == 0) exitWith {};
    };

    private _before = 0;
    private _after = 0;
    private _moved = 0;
    {
        private _i = _forEachIndex;
        private _k = _has select _i;
        _before = _before + (_way select _i select _i);
        _after = _after + (_way select _i select _k);
        if (_k == _i) then {continue};
        _x params ["_group", "_rec"];
        _todo pushBack [_group, _rec, _squads select _k select 3, _pos, _obj get "id", _group getVariable ["AIC_orderToken", 0]];
        _moved = _moved + 1;
    } forEach _squads;
    if (_moved > 0) then {
        ["%1: %2 of %3 squads on their way in '%4' trade blocks, %5 m to walk on average instead of %6", [
            _cmd getOrDefault ["side", sideUnknown], _moved, _n, _obj get "id", round (_after / _n), round (_before / _n)
        ]] call AIC_fnc_log;
    };
} forEach _byObj;

_todo call _fnc_send
