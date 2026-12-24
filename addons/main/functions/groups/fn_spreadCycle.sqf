/*
 * Name: AIC_fnc_spreadCycle
 * Description:
 *   Breaks up crowds of infantry groups (server only, setting "spreadGroups").
 *   The order functions already give groups their own lanes and spots; this
 *   is the safety net for whatever still bunches up, such as groups meeting
 *   on a road or arriving at the same place.
 *   When AIC_CROWD_GROUPS or more infantry groups have their leaders within
 *   AIC_CROWD_RADIUS of each other, all but one of them walk
 *   AIC_CROWD_SPREAD metres apart in different directions (doMove on the
 *   leader; the group follows and its waypoints go on from there).
 *   Left alone: groups on a ride, waiting in an assembly area, parked, in
 *   vehicles, with a player, in contact in the last 60 s, or already taking
 *   up defensive positions. A group is moved at most once in
 *   AIC_CROWD_COOLDOWN seconds.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - number of groups moved
 *
 * Example:
 *   [_cmd] call AIC_fnc_spreadCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {0};
if (count _cmd == 0) exitWith {0};
if !(([_cmd, "spreadGroups"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};

// [record, group, leader position] of everybody who may be moved
private _list = [];
{
    private _rec = _x;
    if !(_rec isEqualType createHashMap) then {continue};
    private _grp = _rec getOrDefault ["group", grpNull];
    if (isNull _grp || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"}) then {continue};
    private _task = _rec getOrDefault ["task", ""];
    if !(_task in ["IDLE", "ATTACK", "REINFORCE", "DEFEND", "PATROL"]) then {continue};
    // overwatch (SBF) and recovering groups at rally spots stay where put
    if ((_rec getOrDefault ["overwatch", false]) isEqualTo true) then {continue};
    private _recover = _rec getOrDefault ["recover", createHashMap];
    if (_recover isEqualType createHashMap && {count _recover > 0}) then {continue};
    private _leader = [_grp, false] call AIC_fnc_groupLeader;
    if (isNull _leader || {!isNull objectParent _leader}) then {continue};
    // a group fighting its way in stays on its lane
    if (_task isEqualTo "ATTACK" && {count (_rec getOrDefault ["taskPos", []]) >= 2}
        && {(_leader distance2D (_rec get "taskPos")) < AIC_CROWD_ATTACK_KEEP}) then {continue};
    // waiting in an assembly area (a group still marching there may be spread)
    if ((_rec getOrDefault ["staged", false]) isEqualTo true
        && {count (_rec getOrDefault ["stagePos", []]) >= 2}
        && {(_leader distance2D (_rec get "stagePos")) < 150}) then {continue};
    if (dynamicSimulationEnabled _grp) then {continue};
    if (((units _grp) findIf {isPlayer _x}) >= 0 || {!([_grp] call AIC_fnc_mayTake)}) then {continue};
    private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
    if (_engaged isEqualType 0 && {(time - _engaged) < 60}) then {continue};
    // building positions are handed out: this order's garrison is under way
    if ((_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"
        && {(_rec getOrDefault ["garrisonToken", -1]) isEqualTo (_grp getVariable ["AIC_orderToken", 0])}) then {continue};
    _list pushBack [_rec, _grp, getPosATL _leader];
} forEach (values _groupData);

if (count _list < AIC_CROWD_GROUPS) exitWith {0};

private _cellSize = AIC_CROWD_RADIUS;
private _grid = createHashMap;
{
    private _p = _x select 2;
    private _k = [floor ((_p select 0) / _cellSize), floor ((_p select 1) / _cellSize)];
    private _cell = _grid getOrDefault [_k, []];
    if (_cell isEqualTo []) then { _grid set [_k, _cell]; };
    _cell pushBack _x;
} forEach _list;

private _moved = 0;
private _seen = createHashMap;
{
    _x params ["", "_grp", "_pos"];
    private _gKey = hashValue _grp;
    if (_gKey in _seen) then {continue};

    private _cx = floor ((_pos select 0) / _cellSize);
    private _cy = floor ((_pos select 1) / _cellSize);
    private _crowd = [];
    for "_i" from -1 to 1 do {
        for "_j" from -1 to 1 do {
            {
                if (!((hashValue (_x select 1)) in _seen) && { ((_x select 2) distance2D _pos) < _cellSize }) then {
                    _crowd pushBack _x;
                };
            } forEach (_grid getOrDefault [[_cx + _i, _cy + _j], []]);
        };
    };
    if (count _crowd < AIC_CROWD_GROUPS) then {continue};

    private _count = count _crowd;
    // the one nearest the middle of the crowd stays, the others fan out around it
    private _mid = [0, 0, 0];
    { _mid = _mid vectorAdd (_x select 2); } forEach _crowd;
    _mid = _mid vectorMultiply (1 / _count);
    private _order = [];
    { _order pushBack [(_x select 2) distance2D _mid, _forEachIndex]; } forEach _crowd;
    _order sort true;
    _crowd = _order apply { _crowd select (_x select 1) };
    _pos = _crowd select 0 select 2;
    private _threat = [_cmd, _pos, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat;
    private _hasThreat = _threat isNotEqualTo [];
    private _threatDir = if (_hasThreat) then { _pos getDir _threat } else { 0 };
    private _start = if (_hasThreat) then { _threatDir + 75 } else { random 360 };
    private _arc = 210;
    private _groupMoved = 0;
    {
        _x params ["_rec", "_member"];
        _seen set [hashValue _member, true];
        if (_forEachIndex > 0 && {(time - (_rec getOrDefault ["lastSpread", -1e6])) > AIC_CROWD_COOLDOWN}) then {
            private _mLdr = [_member, false] call AIC_fnc_groupLeader;
            if (isNull _mLdr) then { continue };
            private _dir = if (_hasThreat) then {
                if (_count == 2) then { _threatDir + 180 } else { _start + ((_forEachIndex - 1) * _arc / ((_count - 2) max 1)) }
            } else {
                _start + _forEachIndex * 360 / (_count - 1)
            };
            private _p = [];
            {
                _x params ["_dist", "_off"];
                private _cand = _pos getPos [_dist, _dir + _off];
                if (!surfaceIsWater _cand) exitWith { _p = _cand; };
            } forEach [[AIC_CROWD_SPREAD, 0], [AIC_CROWD_SPREAD, 30], [AIC_CROWD_SPREAD, -30], [AIC_CROWD_SPREAD * 0.65, 0]];
            if (_p isNotEqualTo []) then {
                private _cov = [_p, 50, "forest + 2*trees + hills + 0.5*houses - 10*sea"] call AIC_fnc_bestPlace;
                if (_cov isNotEqualTo [] && { !surfaceIsWater _cov }) then { _p = _cov; };
                [_mLdr, "doMove", [_p select 0, _p select 1, 0]] call AIC_fnc_do;
                _rec set ["lastSpread", time];
                _moved = _moved + 1;
                _groupMoved = _groupMoved + 1;
            };
        };
    } forEach _crowd;

    if (_groupMoved > 0) then {
        ["%1: %2 infantry groups bunched up at %3, spreading out", [
            _cmd getOrDefault ["side", sideUnknown], _count, _pos apply {round _x}
        ]] call AIC_fnc_log;
    };
} forEach _list;

_moved
