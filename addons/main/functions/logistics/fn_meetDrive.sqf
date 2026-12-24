/*
 * Name: AIC_fnc_meetDrive
 * Description:
 *   Drives a truck to where it meets a squad on the march (server; errand "MEET"): the
 *   place on its way where the squad will be when the truck gets there
 *   (AIC_fnc_meetPlace), on a road near by. A squad that goes round a place the enemy holds
 *   (AIC_fnc_walkRound) is met on its way to the point beside it. With enemies known near the place where
 *   they would meet, or in or beside a place the enemy holds (AIC_ROAD_OFF m): where the squad is now.
 *   A road so near to such a place is left alone: then it is the place itself, or a road very near to it
 *   (AIC_fnc_errandStart).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the truck
 *   2: ARRAY   - squads it drives after, the first one is met
 *   3: ARRAY   - where they go
 *   4: BOOL    - (optional) enemies are near: stop where it is instead, or with one known
 *                within AIC_CONVOY_DANGER m of it go that far away from him, default false
 *
 * Returns:
 *   BOOL - true when it is on its way
 *
 * Example:
 *   [_cmd, _tRec, [_group], _pos] call AIC_fnc_meetDrive;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_squads", [], [[]]], ["_to", [], [[]]], ["_stop", false, [false]]];

private _tGroup = _tRec getOrDefault ["group", grpNull];
private _v = [[_tGroup, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
private _leader = [_squads param [0, grpNull], false] call AIC_fnc_groupLeader;
if (isNull _v || {isNull _leader} || {count _to < 2}) exitWith {false};
private _at = getPosATL _leader;
private _p = _at;
private _waits = false;
if (_stop) then {
    private _enemy = [_cmd, getPosATL _v, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat;
    _p = if (_enemy isEqualTo []) then {_v getPos [40, getDir _v]} else {[_v getPos [AIC_CONVOY_DANGER, _enemy getDir _v], AIC_MEET_REACH * 2] call AIC_fnc_roadPos};
} else {
    // (it goes round a place he holds: the straight line to its target would lead the truck into that)
    private _group = _squads select 0;
    private _via = (((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap]) getOrDefault ["walkRound", []]) param [2, []];
    private _round = _via isNotEqualTo [] && {((waypointPosition [_group, currentWaypoint _group]) distance2D _via) < 5};
    // (not in front of the assembly area: with less than that to go nobody is picked up)
    _p = if (_round) then {[_v, _leader, _via] call AIC_fnc_meetPlace} else {[_v, _leader, _to, [_cmd, "transportMinDistance"] call AIC_fnc_getSetting] call AIC_fnc_meetPlace};
    private _places = [_cmd, AIC_ROAD_OFF] call AIC_fnc_enemyPlaces;
    private _fnc_beside = {params ["_q"]; (_places findIf {(_q distance2D (_x select 0)) < (_x select 1)}) >= 0};
    private _fnc_bad = {params ["_q"]; surfaceIsWater _q || {([_cmd, _q, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []} || {[_q] call _fnc_beside}};
    private _seen = [_cmd, _p] call AIC_fnc_placeSees;
    if (_seen || {[_p] call _fnc_bad}) then {
        // (setting "hiddenPickup": in view of such a place, but not beside it: the next point on its way that is not)
        private _next = [];
        if (_seen) then {
            private _goal = [_to, _via] select _round;
            private _most = (_p distance2D _goal) - ([[_cmd, "transportMinDistance"] call AIC_fnc_getSetting, 0] select _round);
            private _dir = _p getDir _goal;
            for "_m" from 0 to (_most min AIC_PICKUP_ON) step 50 do {
                private _q = _p getPos [_m, _dir];
                if ([_q] call _fnc_bad) exitWith {};
                if !([_cmd, _q] call AIC_fnc_placeSees) exitWith {_next = _q};
            };
        };
        if (_next isEqualTo []) then {
            _next = _at;
            if ([_cmd, _at] call AIC_fnc_placeSees) then {
                // (the squad is in view itself: the truck waits until it is out of it, AIC_fnc_meetCycle asks
                // again each time. Where it is now or, if they see that too, farther away from the squad)
                _waits = true;
                _next = getPosATL _v;
                for "_m" from 0 to AIC_PICKUP_ON step 50 do {
                    private _q = _v getPos [_m, _at getDir _v];
                    if (!([_q] call _fnc_bad) && {!([_cmd, _q] call AIC_fnc_placeSees)}) exitWith {_next = _q};
                };
            };
        };
        _p = _next;
    };
    // (the nearest road may lead right along such a place)
    private _road = [_p, AIC_MEET_REACH * 2] call AIC_fnc_roadPos;
    if (!([_road] call _fnc_beside) && {!([_cmd, _road] call AIC_fnc_placeSees)}) then {_p = _road};
};
private _more = [["squads", _squads], ["to", +_to], ["steered", time], ["lastD", _v distance2D _leader], ["began", (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["began", time]]];
if (_waits) then {_more pushBack ["waits", true]};
if !([_cmd, _tRec, "MEET", _p, AIC_MEET_REACH, _more] call AIC_fnc_errandStart) exitWith {false};
// (as on a ride)
[_tGroup, "setBehaviour", "AWARE"] call AIC_fnc_do;
[_tGroup, "setSpeedMode", "FULL"] call AIC_fnc_do;
true
