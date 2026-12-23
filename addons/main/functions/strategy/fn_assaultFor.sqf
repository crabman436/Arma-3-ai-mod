/*
 * Name: AIC_fnc_assaultFor
 * Description:
 *   The assault on an objective, created when the first group is ordered
 *   there (server only, setting "stagedAssaults"). An assault record lives in
 *   the commander's "assaults" HashMap under the objective id:
 *     "id", "pos"   - objective id and position
 *     "was"         - keys it had before its assembly area moved (AIC_fnc_assaultCycle)
 *     "key"         - id plus creation time: lanes handed out by an earlier
 *                     assault on the same objective are not reused
 *     "stage"       - assembly area short of the objective, [] if there is none
 *     "dir"         - bearing from the objective to the assembly area
 *     "axes"        - the three approaches, degrees off "dir": 0, one to each
 *                     side (70, or 50, 110, 35 when that ends in the water, in
 *                     front of another place the enemy holds, or round on the
 *                     far side of the objective; 0 when all do)
 *     "state"       - "STAGE" (groups gather) or "GO" (the assault is on)
 *     "time"        - time it was created
 *     "firstArrive" - time the first group reached the assembly area, or -1
 *     "urban"       - the objective is built up
 *     "hasInf"      - infantry is part of the assault
 *     "slots"       - lanes handed out so far
 *     "blocks"      - the blocks of a large town (AIC_fnc_garrisonLayout),
 *                     [] for any other place or with "blockAssaults" off
 *     "cleared"     - ids of the blocks cleared so far (AIC_fnc_sweepBlocks);
 *                     "blockGroups": block id -> groups on it
 *                     (AIC_fnc_assaultBlock)
 *     "nightHold"   - the assault waits at the assembly area for the night
 *                     (setting "nightAssaults", urban objectives only;
 *                     AIC_fnc_assaultCycle sets it)
 *   AIC_fnc_assaultCycle adds "goTime", "escalated", "roles", "goPower",
 *   "reserveCommitted", "reserveAdvice" (the reserve went in on Jev
 *   advice), "prepTime" (preparatory fire called during STAGE),
 *   "contactTime" (first group going in near the objective: the GO clocks
 *   start) and "stagingReason" (why STAGE still waits).
 *   The assembly area is objective radius / 2 + 600 m out, on the first
 *   group's side (the HQ's side if that group is already close), or up to 90
 *   degrees around if that spot is wet, has an enemy known within 300 m or
 *   lies less than AIC_PLACE_KEEP_OFF m from another place the enemy holds, his
 *   main base too (AIC_fnc_enemyPlaces), moved to the best cover within 200 m
 *   of it (AIC_fnc_bestPlace). Only when each of these spots is so near to
 *   another place, the one farthest from it is taken.
 *   An assault that finds no such spot starts in state "GO" (with "goTime"
 *   set to its creation time). A group whose
 *   leader is already inside the objective radius gets no assault (empty
 *   HashMap, an existing one is not returned either): it fights where it is
 *   and is never sent out to stage (AIC_fnc_issueOrder checks the same).
 *   No new assault is created on an objective whose last assault failed or
 *   was called off (objective "failedUntil" later than now, or the
 *   commander's "adviceAbort" [time, id] younger than
 *   AIC_ADVICE_ABORT_COOLDOWN): the empty HashMap is returned, and a group
 *   that still gets there attacks directly (AIC_fnc_orderAttack).
 *   AIC_fnc_drainOrders and AIC_fnc_allocateForces already keep new attacks
 *   off such an objective; this closes the last way in.
 *   AIC_fnc_orderAssault gives the groups their orders, AIC_fnc_assaultCycle
 *   starts the assault and ends it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group ordered to attack
 *   2: ARRAY   - objective position
 *   3: STRING  - objective id
 *
 * Returns:
 *   HASHMAP - the assault, empty for an objective-less attack, for a group
 *             already inside the objective, during an objective's failure /
 *             abort cooldown, or with "stagedAssaults" off
 *
 * Example:
 *   private _assault = [_cmd, _group, _pos, _objective] call AIC_fnc_assaultFor;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_target", [], [[]]],
    ["_objective", "", [""]]
];

private _leader = [_group] call AIC_fnc_groupLeader;
if (!isServer || { isNull _group } || { isNull _leader } || { _objective isEqualTo "" } || { count _target < 2 }) exitWith { createHashMap };
if !(([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isEqualTo true) exitWith {createHashMap};

private _obj = [_cmd, _objective] call AIC_fnc_getObjective;
// nobody there (AIC_fnc_buildTargets): the squad walks in, no assembly area
if ((_obj getOrDefault ["walkIn", false]) isEqualTo true && {!(_objective in (_cmd getOrDefault ["assaults", createHashMap]))}) exitWith {createHashMap};
private _radius = _obj getOrDefault ["radius", 300];
private _pos = [_target select 0, _target select 1, 0];
private _dist = _leader distance2D _pos;
// already in there: nothing to stage for
if (_dist < _radius) exitWith {createHashMap};

private _assaults = _cmd getOrDefault ["assaults", createHashMap];
if (_objective in _assaults) exitWith {_assaults get _objective};
// the last assault on it failed or was called off: no new one for a while
private _failedUntil = _obj getOrDefault ["failedUntil", -1];
if (_failedUntil isEqualType 0 && {_failedUntil > time}) exitWith {createHashMap};
private _abort = _cmd getOrDefault ["adviceAbort", []];
if (_abort isEqualType [] && {count _abort >= 2} && {(_abort select 1) isEqualTo _objective}
    && {(_abort select 0) isEqualType 0} && {(time - (_abort select 0)) < AIC_ADVICE_ABORT_COOLDOWN}) exitWith {createHashMap};
_cmd set ["assaults", _assaults];

private _stageDist = (_radius * 0.5) + AIC_ASSAULT_STAGE;

private _urban = _obj getOrDefault ["urban", -1];
if !(_urban isEqualType true) then {
    _urban = (count (nearestTerrainObjects [_pos, ["HOUSE", "BUILDING", "CHURCH", "CHAPEL"], (_radius min 300) max 50, false, true])) >= 12;
    // terrain never changes: kept on the objective, as AIC_fnc_allocateForces does
    if (count _obj > 0) then {_obj set ["urban", _urban]};
};

// best concealed, threat-clear assembly area across bearings (400 m clearance, 300 m fallback)
private _stage = [];
private _hq = _cmd getOrDefault ["hq", []];
private _dir = if (_dist > (_stageDist + 200) || { !(_hq isEqualType []) } || { count _hq < 2 }) then {
    _pos getDir _leader
} else {
    _pos getDir _hq
};
private _home = _dir;
private _posEye = (AGLToASL _pos) vectorAdd [0, 0, 2];
private _expr = "forest + trees + 0.5*hills - 2*houses - 10*sea";
private _places = [_cmd, AIC_PLACE_KEEP_OFF, _objective] call AIC_fnc_enemyPlaces;
// m too near to another place he holds, 0: not in front of one
private _fnc_deep = {
    params ["_p"];
    private _in = 0;
    {
        _x params ["_at", "_r"];
        _in = _in max (_r - (_p distance2D _at));
    } forEach _places;
    _in
};
private _leastDeep = 1e9;
private _spare = [];
{
    private _clearR = _x;
    private _bestScore = -1e9;
    {
        private _ang = _x;
        private _p = _pos getPos [_stageDist, _dir + _ang];
        if (surfaceIsWater _p) then { continue };
        _p = [_p select 0, _p select 1, 0];
        private _hadCover = false;
        private _cand = [_p, 200, _expr, 0, [], _pos] call AIC_fnc_bestPlace;
        if (_cand isNotEqualTo []) then {
            _hadCover = true;
        } else {
            _cand = [_p, 200, _expr] call AIC_fnc_bestPlace;
            if (_cand isNotEqualTo []) then {
                _hadCover = true;
            } else {
                _cand = _p;
            };
        };
        if (([_cmd, _cand, _clearR] call AIC_fnc_nearestThreat) isNotEqualTo []) then {
            if (([_cmd, _p, _clearR] call AIC_fnc_nearestThreat) isNotEqualTo []) then { continue };
            _cand = _p;
            _hadCover = false;
        };
        // (cover in front of another place he holds is none; a direction where
        // everything is, only if there is no other)
        private _in = [_cand] call _fnc_deep;
        if (_in > 0 && {([_p] call _fnc_deep) <= 0} && {([_cmd, _p, _clearR] call AIC_fnc_nearestThreat) isEqualTo []}) then {
            _cand = _p;
            _hadCover = false;
            _in = 0;
        };
        if (_in > 0) then {
            if (_in < _leastDeep) then {_leastDeep = _in; _spare = _cand};
            continue;
        };
        private _deadGround = terrainIntersectASL [(AGLToASL _cand) vectorAdd [0, 0, 2], _posEye];
        private _wideClear = ([_cmd, _cand, 900] call AIC_fnc_nearestThreat) isEqualTo [];
        private _score = -(abs _ang) * 0.5
            + ([0, 40] select _wideClear)
            + ([0, 30] select _deadGround)
            + ([0, 20] select _hadCover);
        if (_score > _bestScore) then {
            _bestScore = _score;
            _stage = _cand;
        };
    } forEach [0, 45, -45, 90, -90];
    if (_stage isNotEqualTo []) exitWith {};
} forEach [400, 300];
if (_stage isEqualTo []) then {_stage = _spare};
if (_stage isNotEqualTo []) then {_dir = _pos getDir _stage};

// the approaches to both sides: no nearer to another place he holds than the
// assembly area itself, and not round behind the objective
private _axes = [0, 70, -70];
if (_stage isNotEqualTo []) then {
    private _far = _pos distance2D _stage;
    private _deep = [_stage] call _fnc_deep;
    _axes = [[0], [70, 50, 110, 35], [-70, -50, -110, -35]] apply {
        private _try = _x;
        private _i = _try findIf {
            private _p = _pos getPos [_far, _dir + _x];
            _x == 0 || {
                !surfaceIsWater _p && {([_p] call _fnc_deep) <= _deep}
                && {(abs (((_dir + _x - _home + 540) % 360) - 180)) <= AIC_ASSAULT_SIDE_MAX}
            }
        };
        if (_i < 0) then {0} else {_try select _i}
    };
};

private _assault = createHashMapFromArray [
    ["id", _objective],
    ["key", format ["%1@%2", _objective, round time]],
    ["pos", _pos],
    ["stage", _stage],
    ["dir", _dir],
    ["axes", _axes],
    ["state", ["GO", "STAGE"] select (_stage isNotEqualTo [])],
    ["time", time],
    ["firstArrive", -1],
    ["urban", _urban],
    // (straight in GO: whether the first group is infantry; a staged
    // assault finds out at GO, AIC_fnc_assaultCycle)
    ["hasInf", _stage isNotEqualTo [] || {(((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap]) getOrDefault ["type", "INF"]) isEqualTo "INF"}],
    ["slots", 0],
    // a large town is taken block by block (AIC_fnc_sweepBlocks)
    ["blocks", if (([_cmd, "blockAssaults"] call AIC_fnc_getSetting) isEqualTo true) then {
        ([_obj] call AIC_fnc_garrisonLayout) getOrDefault ["blocks", []]
    } else {[]}],
    ["cleared", []],
    ["nightHold", false]
];
// armour in twos (AIC_fnc_armourPair)
if (([_cmd, "armourPairs"] call AIC_fnc_getSetting) isEqualTo true) then {_assault set ["armour", []]};
// created straight in GO: the GO clocks (AIC_fnc_assaultCycle) run from now
if (_stage isEqualTo []) then {_assault set ["goTime", time]};
_assaults set [_objective, _assault];

["%1: assault on '%2' planned, %3", [
    _cmd getOrDefault ["side", sideUnknown], _objective,
    if (_stage isEqualTo []) then {"going straight in"} else {format ["assembly area %1", _stage apply {round _x}]}
]] call AIC_fnc_log;

_assault
