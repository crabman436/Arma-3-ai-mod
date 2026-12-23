/*
 * Name: AIC_fnc_escortWatch
 * Description:
 *   Leads an armed vehicle along with a supply truck (spawned by
 *   AIC_fnc_escortFor, task "ESCORT"). Both have the same destination; every
 *   AIC_ESCORT_PERIOD s the speeds are set so that the escort drives
 *   AIC_ESCORT_GAP m or so ahead: the one that is too far ahead slows down.
 *   When the convoy goes home, so does the escort. When the escort meets the
 *   enemy it stays and fights while the truck turns round
 *   (AIC_fnc_errandState, errand key "ambushed"), and follows once it has
 *   been quiet for AIC_ESCORT_QUIET s, after AIC_ESCORT_FIGHT s at the
 *   latest. A place where a convoy was attacked is remembered
 *   (AIC_fnc_dangerSpot). At the end the escort goes back to its garrison.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the escort
 *   2: OBJECT  - its vehicle
 *   3: OBJECT  - the truck
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, _vehicle, _truck] spawn AIC_fnc_escortWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_veh", objNull, [objNull]], ["_truck", objNull, [objNull]]];

if (!isServer || {isNull _group} || {isNull _truck}) exitWith {};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _truckG = group ([_truck] call AIC_fnc_driverOf);
private _truckRec = _groupData getOrDefault [hashValue _truckG, createHashMap];
private _token = _group getVariable ["AIC_orderToken", 0];
private _start = time;
private _fight = -1;
private _aheadAt = time;
private _to = [];
private _via = [];
private _fnc_limit = {
    params ["_v", "_kmh"];
    if ((_v getVariable ["AIC_escortSpeed", -1]) isNotEqualTo _kmh) then {
        _v setVariable ["AIC_escortSpeed", _kmh];
        [_v, "limitSpeed", _kmh] call AIC_fnc_do;
    };
};
private _fnc_free = {
    if (!isNull _this && {(_this getVariable ["AIC_escortSpeed", -1]) >= 0}) then {
        _this setVariable ["AIC_escortSpeed", nil];
        [_this, "limitSpeed", 2 * ((getNumber (configOf _this >> "maxSpeed")) max 50)] call AIC_fnc_do;
    };
};
// (another order, or nobody left)
private _fnc_on = {
    !isNull _group && {(_rec getOrDefault ["task", ""]) isEqualTo "ESCORT"} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {((units _group) findIf {alive _x}) >= 0}
};

while {call _fnc_on} do {
    private _under = alive _truck && {!isNull _truckG} && {alive ([_truck] call AIC_fnc_driverOf)} && {
        count (_truckRec getOrDefault ["errand", createHashMap]) > 0 || {(_truckRec getOrDefault ["task", ""]) isEqualTo "RTB"}
    };
    // (somebody seen far away is no ambush)
    private _hit = (_rec getOrDefault ["lastHit", -1e6]) max (_truckRec getOrDefault ["lastHit", -1e6]);
    private _seen = (_rec getOrDefault ["lastEngaged", -1e6]) max (_truckRec getOrDefault ["lastEngaged", -1e6]);
    if (_seen > _hit && {_seen > _start} && {([_cmd, getPosATL _veh, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {_hit = _seen};
    if (_fight < 0 && {_hit > _start}) then {
        _fight = time;
        [_cmd, getPosATL ([_truck, _veh] select (alive _veh))] call AIC_fnc_dangerSpot;
        private _e = _truckRec getOrDefault ["errand", createHashMap];
        if (count _e > 0) then {_e set ["ambushed", true]};
        _truck call _fnc_free;
        _veh call _fnc_free;
        // it stops here and fights
        for "_i" from ((count waypoints _group) - 1) to 0 step -1 do {deleteWaypoint [_group, _i]};
        private _wp = _group addWaypoint [getPosATL _veh, 0];
        _wp setWaypointType "MOVE";
        [_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
        _to = [];
        ["%1: %2 fights the enemy on the way of its convoy", [_cmd getOrDefault ["side", sideUnknown], groupId _group]] call AIC_fnc_log;
    };
    if (_fight >= 0) then {
        // the truck gets away, the escort stays between it and the enemy
        if ((time - _hit) > AIC_ESCORT_QUIET || {(time - _fight) > AIC_ESCORT_FIGHT} || {!canMove _veh}) then {
            _fight = -1;
            _start = time;
            _aheadAt = time;
            [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        };
    };
    if (_fight < 0) then {
        if (!_under || {!canMove _veh}) exitWith {_to = []};
        private _goal = _truckRec getOrDefault ["taskPos", []];
        if (count _goal < 2) exitWith {};
        // (the way round that it takes, AIC_fnc_safeRoads)
        private _round = _truckRec getOrDefault ["roadVia", []];
        _round = [[], _round param [1, []]] select ((_round param [0, -1]) isEqualTo (_truckG getVariable ["AIC_orderToken", 0]));
        if (_to isEqualTo [] || {_round isNotEqualTo _via} || {(_to distance2D _goal) > 50} || {(currentWaypoint _group) >= count (waypoints _group) && {(_veh distance2D _goal) > 120}}) then {
            _to = [_goal select 0, _goal select 1, 0];
            for "_i" from ((count waypoints _group) - 1) to 0 step -1 do {deleteWaypoint [_group, _i]};
            {
                private _wp = _group addWaypoint [_x, 0];
                _wp setWaypointType "MOVE";
                _wp setWaypointCompletionRadius 30;
            } forEach (_round + [_to]);
            _via = _round;
            [_group, "setCurrentWaypoint", [_group, 0]] call AIC_fnc_do;
            _rec set ["taskPos", _to];
        };
        private _gap = _veh distance2D _truck;
        private _ahead = (_veh distance2D _to) < (_truck distance2D _to);
        if (_ahead) then {
            _aheadAt = time;
            [_veh, [AIC_ESCORT_SPEED, 15] select (_gap > 2.5 * AIC_ESCORT_GAP)] call _fnc_limit;
            [_truck, [AIC_ESCORT_SPEED, 20] select (_gap < 0.5 * AIC_ESCORT_GAP)] call _fnc_limit;
        } else {
            [_veh, AIC_ESCORT_SPEED * 1.5] call _fnc_limit;
            // (slow until it is past, but not for long, and not for one far behind: that one follows)
            [_truck, [AIC_ESCORT_SPEED, 15] select (_gap < 6 * AIC_ESCORT_GAP && {(time - _aheadAt) < AIC_ESCORT_PASS})] call _fnc_limit;
        };
    };
    if (_fight < 0 && {!_under || {!canMove _veh}}) exitWith {};
    sleep AIC_ESCORT_PERIOD;
};

_truck call _fnc_free;
_veh call _fnc_free;
if !(call _fnc_on) exitWith {};
if (!alive _truck) then {[_cmd, getPosATL _truck] call AIC_fnc_dangerSpot};
// (in one piece: AIC_fnc_issueOrder takes the group's state as it finds it)
isNil {
    private _home = [_cmd, _rec getOrDefault ["home", ""]] call AIC_fnc_getObjective;
    if ((_home getOrDefault ["owner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", sideUnknown])) then {
        [_cmd, _group, "DEFEND", _home get "pos", _home get "id", true] call AIC_fnc_issueOrder;
    } else {
        [_rec, true] call AIC_fnc_setIdle;
    };
};
