/*
 * Name: AIC_fnc_queueOrder
 * Description:
 *   Tempo (CONTRACT.md realism part D): a planned order reaches a group
 *   only after a delay, the time it takes the staff to write it and the
 *   messenger to bring it. The order is stored in the commander's
 *   "orderQueue" and given by AIC_fnc_drainOrders once due; the group goes
 *   on with its current task until then.
 *   Delay = setting "orderDelay" x (base + AIC_DELAY_PER_KM s per km between
 *   the HQ and the group's leader):
 *     - forced orders, IDLE, RETREAT, RTB, DEFEND / PATROL of the group's
 *       own "home": 0 (no per-km part either)
 *     - every order of the opening plan (commander key "opening", set by
 *       AIC_fnc_commanderLoop during its first cycle): 0
 *     - ATTACK, RECON: AIC_DELAY_ATTACK
 *     - SUPPORT: AIC_DELAY_SUPPORT (no per-km part: fire support is radioed)
 *     - REINFORCE by a quick-reaction force (record "role" "QRF"):
 *       AIC_DELAY_SUPPORT, no per-km part (a force on standby is radioed)
 *     - DEFEND / PATROL elsewhere, REINFORCE, anything else: AIC_DELAY_MOVE
 *   times AIC_POST_SLOW_ORDERS while the command post is out of action
 *   (AIC_fnc_commandPost).
 *   A group of the reserve that was told beforehand which attack it is kept
 *   for (record "readyFor" = [objective id, time], AIC_fnc_operationCycle) has
 *   made ready since: the delay of its ATTACK order on that objective counts
 *   from that time. When it has passed the order is due now (it still goes
 *   through the queue, which AIC_fnc_commanderCycle drains right after).
 *   The same for a squad that was told of the operation while it held the
 *   last place (record "briefed" = [number of the operation, time, place],
 *   AIC_fnc_briefHolders): every attack of that operation counts from then.
 *   An order with no delay (also every order with "orderDelay" 0, the old
 *   behaviour) and an order the group already has (same task and
 *   objective, or same task and position within the AIC_fnc_issueOrder
 *   tolerances) go straight to AIC_fnc_issueOrder now, and any order
 *   still queued for the group is dropped: the plan changed its mind.
 *   Otherwise a queued order for the same group is replaced, except by the
 *   same order: then the queued one keeps its due time, so a plan that
 *   repeats itself every cycle does not push its own order back forever.
 *   Queue entry: [dueTime, group, task, pos, objectiveId, force,
 *   taskTimeAtQueue, queueTime]; the last two let AIC_fnc_drainOrders see
 *   whether the group got another order meanwhile.
 *   Cost: the plan loop calls this for every plan entry, so the queue is
 *   changed in place (one commander's queue is only touched by its own
 *   cycle) and found through the commander key "orderQueueIndex"
 *   (HashMap hashValue group -> index in "orderQueue"), rebuilt in one pass
 *   when it is missing; every other writer of "orderQueue" (drainOrders,
 *   assaultCycle) replaces the array and deletes the index. A dropped entry
 *   becomes an empty array until the next AIC_fnc_drainOrders (every reader
 *   skips entries with fewer than 5 elements).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group to order
 *   2: STRING  - task (as AIC_fnc_issueOrder)
 *   3: ARRAY   - target position ([] allowed)
 *   4: STRING  - (optional) objective id, default ""
 *   5: BOOL    - (optional) force, default false (a forced order is never delayed)
 *
 * Returns:
 *   BOOL - true if the order was queued, or issued now and AIC_fnc_issueOrder
 *          returned true
 *
 * Example:
 *   [_cmd, _grp, "ATTACK", _obj get "pos", _obj get "id"] call AIC_fnc_queueOrder;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_task", "", [""]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]],
    ["_force", false, [false]]
];

if (!isServer) exitWith {false};
if (count _cmd == 0 || {isNull _group} || {_task isEqualTo ""}) exitWith {false};
if (({alive _x} count (units _group)) == 0) exitWith {false};

_task = toUpperANSI _task;
if !(_task in ["IDLE", "ATTACK", "DEFEND", "PATROL", "RETREAT", "REINFORCE", "SUPPORT", "RTB", "TRANSPORT", "TRANSPORTED", "RECON"]) exitWith {
    ["queueOrder: unknown task '%1' for group %2", [_task, groupId _group]] call AIC_fnc_log;
    false
};
private _queue = _cmd getOrDefault ["orderQueue", -1];
if !(_queue isEqualType []) then {
    _queue = [];
    _cmd set ["orderQueue", _queue];
    _cmd deleteAt "orderQueueIndex";
};
private _hv = hashValue _group;

// the queue position of a group: the index, rebuilt in one pass when missing
// or stale (a writer replaced the queue)
private _fnc_index = {
    private _index = _cmd getOrDefault ["orderQueueIndex", createHashMap];
    if !(_index isEqualType createHashMap) then {_index = createHashMap};
    private _i = _index getOrDefault [_hv, -1];
    if (_i >= 0 && {_i < count _queue} && {((_queue select _i) param [1, grpNull]) isEqualTo _group}) exitWith {_i};
    if (!("orderQueueIndex" in _cmd) || {_i >= 0}) then {
        _index = createHashMap;
        {
            if (_x isEqualType [] && {count _x >= 5} && {(_x select 1) isEqualType grpNull} && {!isNull (_x select 1)}) then {
                _index set [hashValue (_x select 1), _forEachIndex];
            };
        } forEach _queue;
        _cmd set ["orderQueueIndex", _index];
    };
    _index getOrDefault [_hv, -1]
};
private _fnc_dropQueued = {
    private _i = call _fnc_index;
    if (_i >= 0) then {
        _queue set [_i, []];
        (_cmd get "orderQueueIndex") deleteAt _hv;
    };
};
private _fnc_issueNow = {
    call _fnc_dropQueued;
    [_cmd, _group, _task, _pos, _objective, _force] call AIC_fnc_issueOrder
};

private _mult = [_cmd, "orderDelay"] call AIC_fnc_getSetting;
if (_mult <= 0 || {_force} || {(_cmd getOrDefault ["opening", false]) isEqualTo true}) exitWith {call _fnc_issueNow};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then {_groupData = createHashMap};
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
if (count _rec == 0) exitWith {call _fnc_issueNow};

// --- resolve [] position locally (matching issueOrder) for same-order checks;
// keep raw _pos in the queue entry so drainOrders matches the plan entry
private _fnc_validPos = {
    params [["_p", []]];
    _p isEqualType [] && {count _p >= 2} && {(_p select 0) isEqualType 0} && {(_p select 1) isEqualType 0}
};
private _home = _rec getOrDefault ["home", ""];
if !(_home isEqualType "") then {_home = ""};
private _hq = _cmd getOrDefault ["hq", []];
if (!(_hq isEqualType []) || {count _hq < 2}) then {_hq = []};
private _fnc_resolvePos = {
    params ["_raw", "_t", "_objId", "_homeId"];
    if ([_raw] call _fnc_validPos) exitWith {[_raw select 0, _raw select 1, 0]};
    private _objPos = if (_objId isNotEqualTo "") then {([_cmd, _objId] call AIC_fnc_getObjective) getOrDefault ["pos", []]} else {[]};
    private _homePos = if (_t == "RTB" && {_homeId isNotEqualTo ""}) then {([_cmd, _homeId] call AIC_fnc_getObjective) getOrDefault ["pos", []]} else {[]};
    private _ldr = [_group, false] call AIC_fnc_groupLeader;
    private _p = switch (true) do {
        case ([_objPos] call _fnc_validPos): {_objPos};
        case ([_homePos] call _fnc_validPos): {_homePos};
        case (_t in ["RETREAT", "DEFEND", "RTB"] && {[_hq] call _fnc_validPos}): {_hq};
        case (!isNull _ldr): {getPosATL _ldr};
        default {[]};
    };
    if ([_p] call _fnc_validPos) then {[_p select 0, _p select 1, 0]} else {[]}
};
private _resolvedPos = [_pos, _task, _objective, _home] call _fnc_resolvePos;

// --- the order the group already has: nothing to write, nothing to wait for
private _curTask = _rec getOrDefault ["task", "IDLE"];
private _curObj = _rec getOrDefault ["objective", ""];
private _curPos = _rec getOrDefault ["taskPos", []];
private _hasIt = _curTask isEqualTo _task && {
    if (_objective isNotEqualTo "") then {_curObj isEqualTo _objective} else {
        private _tol = [AIC_REISSUE_TOL_FIXED, AIC_REISSUE_TOL_MOVING] select (_task in ["ATTACK", "REINFORCE"]);
        _curObj isEqualTo "" && {[_curPos] call _fnc_validPos} && {[_resolvedPos] call _fnc_validPos} && {(_curPos distance2D _resolvedPos) < _tol}
    }
};
if (_hasIt) exitWith {call _fnc_issueNow};

// --- delay
// a quick-reaction force or emergency defense of a threatened/contested own objective is called by radio
private _qrf = _task isEqualTo "REINFORCE" && {(_rec getOrDefault ["role", ""]) isEqualTo "QRF"};
private _urgentDef = false;
if (!_qrf && { _task in ["DEFEND", "REINFORCE"] } && { _objective isNotEqualTo "" }) then {
    private _oRec = [_cmd, _objective] call AIC_fnc_getObjective;
    if (count _oRec > 0) then {
        private _side = _cmd getOrDefault ["side", sideUnknown];
        private _oOwner = _oRec getOrDefault ["owner", sideUnknown];
        private _oContested = _oOwner isEqualTo sideUnknown && { (_oRec getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side };
        if (_oContested) then {
            _urgentDef = true;
        } else {
            if (_oOwner isEqualTo _side) then {
                private _oPos = _oRec getOrDefault ["pos", []];
                private _oR = _oRec getOrDefault ["radius", 300];
                if (!(_oR isEqualType 0) || { _oR <= 0 }) then { _oR = 300; };
                _urgentDef = (([_cmd, _objective] call AIC_fnc_alarmPos) isNotEqualTo [])
                    || { [_oPos] call _fnc_validPos && { ([_cmd, _oPos, _oR + AIC_OBJ_THREAT_RANGE] call AIC_fnc_nearestThreat) isNotEqualTo [] } };
            };
        };
    };
};
private _radioPrio = _qrf || { _urgentDef };
private _base = switch (true) do {
    case (_task in ["IDLE", "RETREAT", "RTB"]): {0};
    case (_task in ["DEFEND", "PATROL"] && {_home isNotEqualTo ""} && {_objective isEqualTo _home}): {0};
    case (_task in ["ATTACK", "RECON"]): {AIC_DELAY_ATTACK};
    case (_task isEqualTo "SUPPORT" || {_radioPrio}): {AIC_DELAY_SUPPORT};
    default {AIC_DELAY_MOVE};
};
if (_base <= 0) exitWith {call _fnc_issueNow};

private _km = 0;
if (_task isNotEqualTo "SUPPORT" && {!_radioPrio} && {[_hq] call _fnc_validPos}) then {
    private _ldr = [_group, false] call AIC_fnc_groupLeader;
    if (!isNull _ldr) then {
        _km = ((getPosATL _ldr) distance2D _hq) / 1000;
    };
};
// (without a command post, AIC_fnc_commandPost, everything takes longer)
private _delay = _mult * (_base + AIC_DELAY_PER_KM * _km) * ([1, AIC_POST_SLOW_ORDERS] select ((_cmd getOrDefault ["postDown", false]) isEqualTo true));
if (_delay <= 0) exitWith {call _fnc_issueNow};
// an attack it has known of: the rest of the time that began when it was told
if (_task isEqualTo "ATTACK" && {_objective isNotEqualTo ""}) then {
    private _known = time;
    private _ready = _rec getOrDefault ["readyFor", []];
    if (count _ready >= 2 && {(_ready select 0) isEqualTo _objective}) then {_known = _known min (_ready select 1)};
    private _briefed = _rec getOrDefault ["briefed", []];
    private _op = _cmd getOrDefault ["operation", createHashMap];
    if (count _briefed >= 2 && {(_op getOrDefault ["n", -1]) isEqualTo (_briefed select 0)}
        && {_objective isEqualTo (_op getOrDefault ["main", ""]) || {_objective in (_op getOrDefault ["supports", []])}}) then {_known = _known min (_briefed select 1)};
    _delay = (_delay - (time - _known)) max 0;
};

// --- the same order already on its way keeps its due time
private _idx = call _fnc_index;
if (_idx >= 0) then {
    private _old = _queue select _idx;
    private _oldPos = [_old select 3, _old select 2, _old select 4, _home] call _fnc_resolvePos;
    private _same = (_old select 2) isEqualTo _task && {(_old select 4) isEqualTo _objective} && {
        _objective isNotEqualTo ""
        || {(_old select 3) isEqualTo _pos}
        || {[_oldPos] call _fnc_validPos && {[_resolvedPos] call _fnc_validPos}
            && {(_oldPos distance2D _resolvedPos) < ([AIC_REISSUE_TOL_FIXED, AIC_REISSUE_TOL_MOVING] select (_task in ["ATTACK", "REINFORCE"]))}}
    };
    if (_same) exitWith {};
    // an attack on an enemy who moves is the same order still: the target is
    // brought up to date, the due time stays (or an order that takes longer than
    // he needs for AIC_REISSUE_TOL_MOVING m would never be given)
    if (_objective isEqualTo "" && {(_old select 4) isEqualTo ""} && {(_old select 2) isEqualTo _task} && {_task in ["ATTACK", "REINFORCE"]}
        && {[_oldPos] call _fnc_validPos} && {[_resolvedPos] call _fnc_validPos}
        && {(_oldPos distance2D _resolvedPos) < 4 * AIC_REISSUE_TOL_MOVING}) exitWith {_old set [3, +_pos]};
    _idx = -1;
    call _fnc_dropQueued;
};
if (_idx >= 0) exitWith {true};

private _taskTime = _rec getOrDefault ["taskTime", -1];
if !(_taskTime isEqualType 0) then {_taskTime = -1};
// in place (see the header): the index points at the new entry
private _at = _queue pushBack [time + _delay, _group, _task, +_pos, _objective, _force, _taskTime, time];
private _index = _cmd getOrDefault ["orderQueueIndex", createHashMap];
if !(_index isEqualType createHashMap) then {_index = createHashMap};
_index set [_hv, _at];
_cmd set ["orderQueueIndex", _index];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["queueOrder: %1 group %2 %3 obj '%4' due in %5 s", [
        _cmd getOrDefault ["side", sideUnknown], groupId _group, _task, _objective, round _delay
    ]] call AIC_fnc_log;
};

true
