/*
 * Name: AIC_fnc_nearReserve
 * Description:
 *   A reserve close behind the front, for a side that has no operation with a
 *   reserve of its own (setting "nearReserve", needs "manageGarrisons"). Squads
 *   on foot that quiet places can spare (AIC_fnc_canLeaveGarrison), one for every
 *   AIC_NEAR_GROUPS groups of the side and AIC_NEAR_MOST at most, wait
 *   about AIC_NEAR_DIST m behind the place in front: at a held place there, else in
 *   cover near a road. The place in front is the held one nearest to a place of
 *   the enemy; another one has to be that for AIC_NEAR_FRONT s before they move.
 *   They carry the mark of an operation's reserve (record "opReserve"), so
 *   whoever leaves that one alone leaves them alone too, and count nothing at
 *   the place they came from. One squad every AIC_NEAR_EVERY s, the nearest first.
 *   When the place in front will not hold (objective "posture" HOLD or
 *   "helpNeed"), is fought over or has just fallen, all of them go there at once
 *   (REINFORCE) without the mark: from then on they are help like any other,
 *   and AIC_fnc_helpCycle decides whether they go in, gather or turn round. New
 *   ones are taken AIC_NEAR_AGAIN s later.
 *   When an operation with a reserve begins they are its reserve
 *   (AIC_fnc_allocateForces). Whoever still waits without a mark once that is
 *   over gets it back, or goes home when nobody is wanted there any more:
 *   nobody is left behind in the wood.
 *   Commander key "nearReserve": HASHMAP "place" (id in front), "pos" and "at"
 *   (where they wait, id or ""), "other" ([id, since]: another place in front),
 *   "next" (time of the next squad), "used" (time they last went in).
 *   Runs after the garrison homes and before AIC_fnc_allocateForces.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups that got an order
 *
 * Example:
 *   [_cmd] call AIC_fnc_nearReserve;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _st = _cmd getOrDefault ["nearReserve", createHashMap];
private _on = ([_cmd, "nearReserve"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true};
if (!_on && {count _st == 0}) exitWith {0};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _objectives = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}};
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {
    _x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])} && {((units (_x get "group")) findIf {alive _x}) >= 0}
};
private _orders = 0;

// what a group is to do in the end: [task, objective id, position]
private _fnc_job = {
    params ["_rec"];
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED") exitWith {
        [_rec getOrDefault ["task", ""], _rec getOrDefault ["objective", ""], _rec getOrDefault ["taskPos", []]]
    };
    private _final = _rec getOrDefault ["final", createHashMap];
    [_final getOrDefault ["task", ""], _final getOrDefault ["objective", ""], _final getOrDefault ["pos", []]]
};
private _fnc_marked = {
    params ["_rec"];
    (_rec getOrDefault ["opReserve", false]) isEqualTo true
};
private _fnc_order = {
    params ["_rec", "_task", "_to", "_id"];
    _orders = _orders + 1;
    // (on a ride: it stays aboard, the order for afterwards changes)
    if ((_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") exitWith {
        _rec set ["final", createHashMapFromArray [["task", _task], ["pos", +_to], ["objective", _id]]];
        _rec set ["taskPos", +_to];
        _rec set ["objective", _id];
        true
    };
    [_cmd, _rec get "group", _task, _to, _id, true] call AIC_fnc_issueOrder
};
// no reserve any more: back to its garrison
private _fnc_free = {
    params ["_rec"];
    _rec deleteAt "opReserve";
    // (gone back for new men, broken: AIC_fnc_recoverCycle has it)
    if (count (_rec getOrDefault ["recover", createHashMap]) > 0) exitWith {};
    private _home = _rec getOrDefault ["home", ""];
    private _obj = if (_home isEqualTo "") then {createHashMap} else {[_cmd, _home] call AIC_fnc_getObjective};
    if (count _obj > 0 && {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {
        [_rec, "DEFEND", _obj get "pos", _home] call _fnc_order;
    } else {
        _orders = _orders + 1;
        [_rec, true] call AIC_fnc_setIdle;
    };
};

// --- who waits there -------------------------------------------------------------------
private _pos = _st getOrDefault ["pos", []];
private _at = _st getOrDefault ["at", ""];
// ordered to the waiting place, with or without the mark (at a held place the others are its garrison)
private _there = if (count _pos < 2) then {[]} else {
    _records select {
        ([_x] call _fnc_job) params ["_task", "_id", "_p"];
        _task isEqualTo "DEFEND" && {_id isEqualTo _at} && {count _p >= 2} && {(_p distance2D _pos) < AIC_NEAR_SAME} && {_at isEqualTo "" || {[_x] call _fnc_marked}}
    }
};

// --- the place in front will not hold, or is lost: all of them, now ------------------------
private _placeId = _st getOrDefault ["place", ""];
private _front = if (_placeId isEqualTo "") then {createHashMap} else {[_cmd, _placeId] call AIC_fnc_getObjective};
private _owner = _front getOrDefault ["owner", sideUnknown];
private _given = (_front getOrDefault ["givenUntil", -1]) > _now;
private _fought = _owner isEqualTo sideUnknown && {(_front getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side};
private _lost = _owner in [west, east, independent] && {_owner isNotEqualTo _side} && {(_side getFriend _owner) < AIC_HOSTILE_FRIEND};
private _marked = _there select {[_x] call _fnc_marked};
if (_on && {count _front > 0} && {!_given} && {_marked isNotEqualTo []}
    && {_fought || {_lost} || {(_front getOrDefault ["posture", ""]) isEqualTo "HOLD"} || {(_front getOrDefault ["helpNeed", 0]) > 0}}) exitWith {
    private _men = 0;
    private _far = 0;
    {
        private _l = [_x get "group"] call AIC_fnc_groupLeader;
        _men = _men + ([_x] call AIC_fnc_squadSize);
        _far = _far max (_l distance2D (_front get "pos"));
        _x deleteAt "opReserve";
        [_x, "REINFORCE", _front get "pos", _placeId] call _fnc_order;
    } forEach _marked;
    _st set ["used", _now];
    private _why = switch (true) do {
        case (_lost): {"has fallen"};
        case (_fought): {"is fought over"};
        default {"will not hold"};
    };
    ["%1: the reserve behind '%2' goes in, it %3: %4 groups, %5 men, the farthest %6 m away", [_side, _placeId, _why, count _marked, _men, round _far]] call AIC_fnc_log;
    _orders
};

// --- an operation has a reserve of its own, or switched off ------------------------------------
private _op = _cmd getOrDefault ["operation", createHashMap];
private _ofOp = count _op > 0 && {(_op getOrDefault ["place", ""]) isNotEqualTo ""};
// (no operation has a reserve: who has the mark and is not one of these, whatever he does, is in none.
// He would count nothing in his garrison, and the planner would not use him)
if (!_ofOp) then {
    private _groups = _there apply {_x get "group"};
    {if ([_x] call _fnc_marked && {!((_x get "group") in _groups)}) then {_x deleteAt "opReserve"}} forEach _records;
};
if (!_on || {_ofOp}) exitWith {
    private _left = 0;
    {
        // (its reserve now: the planner calls them to the place where that one waits)
        if (_on && {[_x] call _fnc_marked}) then {_left = _left + 1; continue};
        [_x] call _fnc_free;
    } forEach _there;
    if (_left == 0) then {_cmd deleteAt "nearReserve"};
    _orders
};

// --- which place is in front ---------------------------------------------------------------
private _theirs = (_objectives + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
};
private _ground = {(_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"] && {!((_x getOrDefault ["transportOnly", false]) isEqualTo true)}} count _records;
private _most = if (_ground < AIC_NEAR_LEAST) then {0} else {(floor (_ground / AIC_NEAR_GROUPS)) min AIC_NEAR_MOST};
private _by = [];
if (_theirs isNotEqualTo [] && {_most > 0}) then {
    {
        if ((_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side || {(_x getOrDefault ["isBase", false]) isEqualTo true} || {(_x getOrDefault ["givenUntil", -1]) > _now}) then {continue};
        private _p = _x get "pos";
        private _d = selectMin (_theirs apply {(_x get "pos") distance2D _p});
        // (as near as another one, to 100 m: the more important one)
        _by pushBack [round (_d / 100), -(_x getOrDefault ["priority", 1]), _forEachIndex];
    } forEach _objectives;
    _by sort true;
};
// nothing to wait for: they go home
if (_by isEqualTo []) exitWith {
    {[_x] call _fnc_free} forEach _there;
    _cmd deleteAt "nearReserve";
    _orders
};
private _first = _objectives select ((_by select 0) select 2);
private _firstId = _first getOrDefault ["id", ""];

private _new = _placeId isEqualTo "" || {_owner isNotEqualTo _side} || {_given};
if (!_new && {_firstId isNotEqualTo _placeId}) then {
    private _other = _st getOrDefault ["other", ["", 0]];
    if ((_other select 0) isNotEqualTo _firstId) then {_other = [_firstId, _now]; _st set ["other", _other]};
    _new = (_now - (_other select 1)) >= AIC_NEAR_FRONT;
} else {
    _st deleteAt "other";
};

// --- where they wait -------------------------------------------------------------------------
if (_new || {count _pos < 2 && {_now >= (_st getOrDefault ["next", -1])}}) then {
    private _p0 = _first get "pos";
    private _near = _theirs apply {(_x get "pos") distance2D _p0};
    private _keep = selectMin _near;
    private _foe = (_theirs select (_near find _keep)) get "pos";
    private _places = [_cmd, AIC_PLACE_KEEP_OFF] call AIC_fnc_enemyPlaces;
    private _fnc_ok = {
        params ["_p"];
        (_p distance2D _foe) >= _keep && {(_places findIf {(_p distance2D (_x select 0)) < (_x select 1)}) < 0}
    };
    private _wait = [];
    private _waitId = "";
    // a held place there
    private _held = _objectives select {
        private _d = (_x get "pos") distance2D _p0;
        (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {(_x getOrDefault ["id", ""]) isNotEqualTo _firstId} && {(_x getOrDefault ["givenUntil", -1]) <= _now}
            && {_d > 0.5 * AIC_NEAR_DIST} && {_d < 1.25 * AIC_NEAR_DIST} && {[_x get "pos"] call _fnc_ok}
    };
    if (_held isNotEqualTo []) then {
        _wait = (_held select 0) get "pos";
        _waitId = (_held select 0) get "id";
    } else {
        private _away = _foe getDir _p0;
        // (cover first, then ground that cannot be seen from the enemy's place)
        {
            _x params ["_expression", "_hide"];
            {
                private _q = [_p0 getPos [AIC_NEAR_DIST, _away + _x], 200, _expression, 0, [], _hide, [_p0, AIC_NEAR_DIST - 200]] call AIC_fnc_bestPlace;
                if (_q isEqualTo [] || {!([_q] call _fnc_ok)}) then {continue};
                // (it gives the point itself back when there is no road)
                if (([_q, AIC_NEAR_ROAD] call AIC_fnc_roadPos) isEqualTo _q) then {continue};
                _wait = _q;
                break;
            } forEach [0, 30, -30, 60, -60];
            if (_wait isNotEqualTo []) then {break};
        } forEach [["2*forest + trees - 3*houses - 10*sea - 0.5", []], ["1 - 3*houses - 10*sea", _foe]];
    };
    // (those who wait at the old one come along)
    if (_wait isEqualTo []) then {
        {[_x] call _fnc_free} forEach _there;
        _there = [];
        ["%1: no place for a reserve behind '%2'", [_side, _firstId]] call AIC_fnc_log;
    } else {
        {[_x, "DEFEND", _wait, _waitId] call _fnc_order} forEach _there;
        ["%1: '%2' is the place in front, %3 groups at most wait %4 m behind it at %5%6", [
            _side, _firstId, _most, round (_wait distance2D _p0), _wait apply {round _x}, ["", format [" ('%1')", _waitId]] select (_waitId isNotEqualTo "")
        ]] call AIC_fnc_log;
    };
    {_st set _x} forEach [["place", _firstId], ["pos", +_wait], ["at", _waitId], ["next", _now + ([0, AIC_NEAR_FRONT] select (_wait isEqualTo []))]];
    _st deleteAt "other";
    _cmd set ["nearReserve", _st];
    _placeId = _firstId;
    _front = _first;
    _pos = _wait;
    _at = _waitId;
};
if (count _pos < 2) exitWith {_orders};

// --- the mark ----------------------------------------------------------------------------------
_there = _there select {
    private _fit = count (_x getOrDefault ["recover", createHashMap]) == 0 && {(_x getOrDefault ["brokenUntil", -1]) <= _now};
    if (_fit) then {_x set ["opReserve", true]} else {_x deleteAt "opReserve"};
    _fit
};

// --- one more -------------------------------------------------------------------------------------
if (count _there >= _most || {_now < (_st getOrDefault ["next", -1])} || {(_now - (_st getOrDefault ["used", -1e6])) < AIC_NEAR_AGAIN}
    || {(_front getOrDefault ["posture", ""]) isNotEqualTo ""}) exitWith {_orders};
private _queued = [_cmd] call AIC_fnc_queuedGroups;
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
private _cands = [];
{
    private _g = _x get "group";
    private _home = _x getOrDefault ["home", ""];
    if ((_x getOrDefault ["type", ""]) isNotEqualTo "INF" || {!((_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])} || {[_x] call _fnc_marked}
        || {_home in ["", _placeId]} || {(_x getOrDefault ["objective", ""]) isEqualTo _placeId} || {(hashValue _g) in _queued}
        || {((_garrisons getOrDefault [_home, createHashMap]) getOrDefault ["threat", 0]) > 0}
        || {(_x getOrDefault ["role", ""]) isEqualTo "QRF"} || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {(_x getOrDefault ["antiAir", false]) isEqualTo true}
        || {(_x getOrDefault ["transportOnly", false]) isEqualTo true} || {(_x getOrDefault ["teamId", 0]) > 0} || {(_x getOrDefault ["townJob", []]) isNotEqualTo []}
        || {count (_x getOrDefault ["recover", createHashMap]) > 0} || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {"holdOut" in _x} || {"readyFor" in _x} || {"helpFor" in _x}
        || {count (_x getOrDefault ["errand", createHashMap]) > 0} || {(_x getOrDefault ["strength", 1]) < 0.7}
        || {_g getVariable ["AIC_hold", false]} || {_g getVariable ["AIC_exclude", false]}) then {continue};
    private _d = ([_g] call AIC_fnc_groupLeader) distance2D _pos;
    if (_d < AIC_NEAR_DRAW) then {_cands pushBack [_d, _forEachIndex]};
} forEach _records;
_cands sort true;
// (nobody to spare: not again in every cycle)
_st set ["next", _now + 15];
{
    private _rec = _records select (_x select 1);
    // (asked last: it reserves what the garrison can spare)
    if !([_cmd, _rec get "group"] call AIC_fnc_canLeaveGarrison) then {continue};
    if !([_rec, "DEFEND", _pos, _at] call _fnc_order) then {continue};
    _rec set ["opReserve", true];
    _st set ["next", _now + AIC_NEAR_EVERY];
    ["%1: %2 joins the reserve behind '%3', from '%4', %5 m away (%6 of %7)", [
        _side, groupId (_rec get "group"), _placeId, _rec getOrDefault ["home", ""], round (_x select 0), count _there + 1, _most
    ]] call AIC_fnc_log;
    break;
} forEach _cands;

_orders
