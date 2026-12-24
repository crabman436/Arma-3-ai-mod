/*
 * Name: AIC_fnc_lifeWatch
 * Description:
 *   One shift off duty of a garrison squad (spawned by AIC_fnc_garrisonLife;
 *   group variable "AIC_life" is its script).
 *     - Resting men walk to a quiet spot next to their buildings, on the side
 *       away from the road, and sit down in a circle. At night, or without
 *       such a spot, they sit down where they are.
 *     - A pair walks round the streets of the place and stops now and then.
 *   They walk, weapons lowered (combat behaviour SAFE of the man, not of the
 *   group). Back to the posts: at the end of the shift, and running at an
 *   alarm: the squad or the place meets the enemy (record "lastEngaged",
 *   objective "alarmTime" / "alertTime"). The men get their positions back as
 *   in AIC_fnc_garrisonBuildings and AIC_fnc_monitorGarrison settles them. A
 *   new order ends it too (AIC_fnc_clearWaypoints calls the men back).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: ARRAY   - men who rest
 *   3: ARRAY   - the pair that walks ([] none)
 *   4: STRING  - objective id
 *   5: NUMBER  - (optional) the group's order token when it was spawned
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, _resting, _pair, "MARKER_Neochori"] spawn AIC_fnc_lifeWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_rest", [], [[]]], ["_pair", [], [[]]], ["_id", "", [""]], ["_token", -1, [0]]];

if (!isServer || {isNull _group}) exitWith {};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
private _center = _obj getOrDefault ["pos", getPosATL (leader _group)];
private _radius = (_obj getOrDefault ["radius", 200]) min 250;
if (_token < 0) then {_token = _group getVariable ["AIC_orderToken", 0]};
private _start = time;
private _all = _rest + _pair;

// his post is kept while he is away
{
    _x setVariable ["AIC_lifePost", [_x getVariable ["AIC_garrisonSpot", []], _x getVariable ["AIC_garrisonStance", "UP"]]];
    _x setVariable ["AIC_garrisonSpot", nil];
    if (_x getVariable ["AIC_pathOff", false]) then {
        _x setVariable ["AIC_pathOff", nil];
        [_x, "enableAI", "PATH"] call AIC_fnc_do;
    };
    [_x, "batch", [["setCombatBehaviour", "SAFE"], ["forceWalk", true], ["setUnitPos", "AUTO"], ["doWatch", objNull]]] call AIC_fnc_do;
} forEach _all;

// where they sit: beside the building nearest to most of them, off the road, open sky
private _spot = [];
if (_rest isNotEqualTo [] && {([] call AIC_fnc_timeToNight) > 0}) then {
    private _from = getPosATL (_rest select 0);
    private _road = [_from, 60] call AIC_fnc_roadPos;
    {
        private _house = _x;
        private _r = ((sizeOf (typeOf _house)) * 0.5 max 6) min 18;
        private _best = -1e9;
        for "_a" from 0 to 330 step 30 do {
            private _p = _house getPos [_r + 2, _a];
            _p set [2, 0];
            private _asl = AGLToASL _p;
            if (isOnRoad _p || {surfaceIsWater _p} || {(nearestTerrainObjects [_p, ["TREE", "ROCK", "WALL", "FENCE", "BUILDING"], 2.2, false, true]) isNotEqualTo []}
                || {((surfaceNormal _p) select 2) < 0.96}
                || {(lineIntersectsSurfaces [_asl vectorAdd [0, 0, 0.5], _asl vectorAdd [0, 0, 15], objNull, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo []}) then {continue};
            private _score = (_p distance2D _road) min 30;
            if (_score > _best) then {_best = _score; _spot = _p};
        };
        if (_spot isNotEqualTo []) exitWith {};
    } forEach ((nearestObjects [_from, ["House"], 40, true]) select [0, 4]);
};
private _going = [];
{
    private _p = if (_spot isEqualTo []) then {[]} else {_spot getPos [1.7, _forEachIndex * (360 / count _rest)]};
    if (_p isNotEqualTo []) then {[_x, "doMove", _p] call AIC_fnc_do};
    _going pushBack [_x, _p, time + 90];
} forEach _rest;

// the streets round the middle of the place, in the order of their bearing
private _way = [];
if (_pair isNotEqualTo []) then {
    private _first = _center getDir (_pair select 0);
    for "_i" from 0 to 5 do {
        private _p = [_center getPos [_radius * (0.35 + random 0.35), _first + _i * 60], 80] call AIC_fnc_roadPos;
        if (!surfaceIsWater _p && {(_way findIf {(_x distance2D _p) < 40}) < 0}) then {_way pushBack [_p select 0, _p select 1, 0]};
    };
};
private _leg = 0;
private _legEnd = -1;
private _pause = -1;

private _alarm = false;
private _fnc_mine = {(_all select {alive _x && {(group _x) isEqualTo _group}})};
private _fnc_on = {
    !isNull _group && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token} && {(_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"}
};
while {(call _fnc_on) && {(time - _start) < AIC_LIFE_SHIFT} && {(call _fnc_mine) isNotEqualTo []}} do {
    sleep 2;
    // (a new order came in meanwhile: nobody sits down or walks on any more)
    if !(call _fnc_on) exitWith {};
    _alarm = ((_rec getOrDefault ["lastEngaged", -1e6]) max (_obj getOrDefault ["alarmTime", -1e6]) max (_obj getOrDefault ["alertTime", -1e6])) > _start;
    if (_alarm) exitWith {};
    // taken away for something else (an ambush team): his pace back at once
    private _gone = _all select {alive _x && {(group _x) isNotEqualTo _group}};
    if (_gone isNotEqualTo []) then {
        {
            _x setVariable ["AIC_lifePost", nil];
            [_x, "batch", [["setCombatBehaviour", "AWARE"], ["forceWalk", false]]] call AIC_fnc_do;
        } forEach _gone;
        _all = _all - _gone;
        _going = _going select {!((_x select 0) in _gone)};
    };
    // called to a wounded man (AIC_fnc_treatMan): he neither sits down nor walks his round
    private _helps = _all select {_x getVariable ["AIC_helping", false]};
    if (_helps isNotEqualTo []) then {
        _pair = _pair - _helps;
        _going = _going select {!((_x select 0) in _helps)};
    };
    // sit down once there
    {
        _x params ["_man", "_p", "_until"];
        if (!alive _man || {_p isNotEqualTo [] && {(_man distance2D _p) > 1.2} && {time < _until}}) then {continue};
        _going set [_forEachIndex, objNull];
        [_man, "doStop"] call AIC_fnc_do;
        if (_p isNotEqualTo []) then {[_man, "setDir", _man getDir _spot] call AIC_fnc_do};
        [_man, "playActionNow", "SitDown"] call AIC_fnc_do;
    } forEach _going;
    _going = _going - [objNull];
    // the next stretch
    private _walkers = _pair select {alive _x && {(group _x) isEqualTo _group}};
    if (_way isNotEqualTo [] && {_walkers isNotEqualTo []} && {time > _pause}) then {
        private _p = _way select (_leg % count _way);
        if (_legEnd < 0) then {
            _legEnd = time + 30 + ((_walkers select 0) distance2D _p);
            {[_x, "doMove", _p getPos [1.5 * _forEachIndex, 90]] call AIC_fnc_do} forEach _walkers;
        } else {
            if (((_walkers select 0) distance2D _p) < 6 || {time > _legEnd}) then {
                _leg = _leg + 1;
                _legEnd = -1;
                _pause = time + 3 + random 6;
            };
        };
    };
};

// --- back to the posts (whoever has left the squad meanwhile only gets his pace back)
isNil {
    private _on = call _fnc_on;
    private _back = [];
    {
        private _man = _x;
        private _post = _man getVariable ["AIC_lifePost", [[], "UP"]];
        _man setVariable ["AIC_lifePost", nil];
        if (!alive _man) then {continue};
        [_man, "batch", [["setCombatBehaviour", "AWARE"], ["forceWalk", false]]] call AIC_fnc_do;
        // (busy with a wounded man: AIC_fnc_monitorGarrison sends him back to it afterwards)
        if (_on && {_man getVariable ["AIC_helping", false]} && {(group _man) isEqualTo _group} && {(_post select 0) isNotEqualTo []}
            && {(_man getVariable ["AIC_garrisonPos", []]) isEqualTo []} && {(_man getVariable ["AIC_garrisonSpot", []]) isEqualTo []}) then {
            _man setVariable ["AIC_garrisonSpot", _post select 0];
            _man setVariable ["AIC_garrisonStance", _post select 1];
        };
        if (!_on || {(group _man) isNotEqualTo _group} || {(_post select 0) isEqualTo []} || {(_man getVariable ["AIC_garrisonPos", []]) isNotEqualTo []}
            || {_man getVariable ["AIC_sentry", false]}
            || {(_man getVariable ["AIC_down", -1]) >= 0} || {_man getVariable ["AIC_helping", false]} || {!isNull objectParent _man}) then {continue};
        {_man setVariable _x} forEach [["AIC_garrisonPos", _post select 0], ["AIC_garrisonStance", _post select 1], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]];
        [_man, "doMove", _post select 0] call AIC_fnc_do;
        _back pushBack _man;
    } forEach (_all select {!isNull _x});
    if (_back isNotEqualTo []) then {
        // (AIC_fnc_monitorOrders, which settles them, passes parked groups by)
        [_cmd, _group, false] call AIC_fnc_setGroupSim;
        {_rec set _x} forEach [["garrisonDone", false], ["garrisonTime", time], ["garrisonWalk", 90 + selectMax (_back apply {_x distance2D (_x getVariable "AIC_garrisonPos")})]];
        [_group] spawn AIC_fnc_postWatch;
    };
    _rec set ["lifeTime", time];
    if (!isNull _group) then {_group setVariable ["AIC_life", nil]};
};
if (_alarm) then {["%1: alarm at '%2', %3 men of %4 run to their posts", [_cmd getOrDefault ["side", sideUnknown], _id, count (call _fnc_mine), groupId _group]] call AIC_fnc_log};
