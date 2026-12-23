/*
 * Name: AIC_fnc_waitForRide
 * Description:
 *   Waves by the transport there is (server; called by AIC_fnc_issueOrder for
 *   an infantry ATTACK that found no free vehicle). A squad with a long way
 *   to its objective waits where it is for a vehicle that is out on a ride
 *   now, as long as that is faster than walking, instead of setting off on
 *   foot: its order goes back into the commander's "orderQueue" and asks for
 *   a ride again every AIC_WAVE_RETRY s. (The queue drops it when the plan
 *   changes, AIC_fnc_drainOrders; the assault counts it as on its way,
 *   AIC_fnc_assaultCycle.)
 *   It waits only while:
 *     - setting "transportWaves" and "useTransport" are on, and it is not in
 *       the middle of another job (task IDLE, DEFEND or PATROL);
 *     - the way is longer than AIC_WAVE_DISTANCE m;
 *     - fewer squads wait already than vehicles with room for it are out on
 *       a ride or on the way home (one squad per vehicle, the others walk);
 *     - it has waited less than AIC_WAVE_WAIT_PER_KM s per km of the way.
 *       (On foot a km takes about 330 s, in a vehicle about 130 s: AIC_fnc_travelTime.)
 *   With setting "ridesForAttack" only squads with a longer way are "before"
 *   it, and those that help a place under attack (AIC_fnc_helpWanted). And a squad that has less than half of the way of another one to the
 *   same objective (AIC_RIDES_LONGER) sets out later, not to stand there alone:
 *   as soon as the other one, who rides, will not need longer than it does on
 *   foot, after AIC_RIDES_LATER s at the latest. (With setting "arriveTogether" on
 *   AIC_fnc_setOutLater decides that, for vehicles too.)
 *   Record "rideWait": [time it began to wait, time it last asked, m to go,
 *   objective, true if it only sets out later and wants no vehicle]; an entry
 *   not asked again for a while no longer counts.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: ARRAY   - objective position
 *   3: STRING  - objective id
 *
 * Returns:
 *   BOOL - true if it waits (its order is queued again), false: it walks
 *
 * Example:
 *   if ([_cmd, _group, _pos, _objective] call AIC_fnc_waitForRide) exitWith {true};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]]
];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (!isServer || {count _rec == 0} || {isNull _leader} || {_objective isEqualTo ""} || {count _pos < 2}) exitWith {false};
if !(([_cmd, "transportWaves"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {false};
if !((_rec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND", "PATROL"]) exitWith {false};
private _way = _leader distance2D _pos;
private _longFirst = ([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true;
// would it be there before the one with the longest way, who rides?
private _later = false;
if (_longFirst && {!(([_cmd, "arriveTogether"] call AIC_fnc_getSetting) isEqualTo true)}) then {
    ([_cmd, _group, _objective] call AIC_fnc_longerWay) params ["_far", "_takes"];
    _later = _far >= AIC_RIDES_LONGER * _way && {_takes > ([_way, "FOOT"] call AIC_fnc_travelTime)};
};
if (_way < AIC_WAVE_DISTANCE && {!_later}) exitWith {false};
// (setting "walkFirst": it marches, and AIC_fnc_ridesAhead sends the first vehicle that is free after it,
// with "ridesForAttack" only)
if (!_later && {_longFirst} && {([_cmd, "walkFirst"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {
    _rec set ["rideLack", true];
    ["%1: group %2 sets off on foot to '%3' (%4 m), no vehicle free", [_cmd getOrDefault ["side", sideUnknown], groupId _group, _objective, round _way]] call AIC_fnc_log;
    false
};

private _fnc_waiting = {
    params ["_r"];
    private _w = _r getOrDefault ["rideWait", []];
    _w isEqualType [] && {count _w >= 2} && {(time - (_w select 1)) < (3 * AIC_WAVE_RETRY + 30)}
};
private _since = if ([_rec] call _fnc_waiting) then {(_rec get "rideWait") select 0} else {time};
if ((time - _since) > ([AIC_WAVE_WAIT_PER_KM * _way / 1000, AIC_RIDES_LATER] select _later)) exitWith {
    _rec deleteAt "rideWait";
    false
};

// vehicles that will be free again, and the squads that wait for them already
private _men = {alive _x} count (units _group);
private _useAir = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true && {[true] call AIC_fnc_flyingWeather}
    && {[_cmd, getPosATL _leader] call AIC_fnc_airPickup};
private _vehicles = 0;
// (squads that help a place under attack get theirs first)
private _waiting = if (_longFirst) then {count (([_cmd] call AIC_fnc_helpWanted) select 0)} else {0};
{
    if !(_y isEqualType createHashMap) then {continue};
    private _g = _y getOrDefault ["group", grpNull];
    if (isNull _g || {_g isEqualTo _group}) then {continue};
    private _type = _y getOrDefault ["type", ""];
    if (_type isEqualTo "INF") then {
        if ([_y] call _fnc_waiting) then {
            (_y get "rideWait") params ["_from", "", ["_m", 1e9], "", ["_walks", false]];
            if (_walks) then {continue};
            if (!_longFirst || {_m > _way} || {_m == _way && {_from < _since}}) then {_waiting = _waiting + 1};
        };
        continue;
    };
    if !((_y getOrDefault ["task", ""]) in ["TRANSPORT", "RTB"] && {_type in ["MOTOR", "MECH"] || {_type isEqualTo "HELI" && {_useAir}}}) then {continue};
    // (AIC_fnc_findTransport leaves out one that failed on its last ride)
    if ((time - (_y getOrDefault ["rideFailTime", -1e6])) < AIC_RIDE_ABORT_COOLDOWN) then {continue};
    // (an armed carrier on a ride stays with the squad it carries: AIC_fnc_transportReturn)
    if ((_y get "task") isEqualTo "TRANSPORT" && {_type in ["MOTOR", "MECH"]} && {!((_y getOrDefault ["transportOnly", false]) isEqualTo true)}) then {continue};
    private _v = _y getOrDefault ["transportVeh", objNull];
    if (!(_v isEqualType objNull) || {isNull _v}) then {
        private _l = [_g, false] call AIC_fnc_groupLeader;
        _v = if (isNull _l) then {objNull} else {objectParent _l};
    };
    if (isNull _v || {!alive _v} || {!canMove _v}) then {continue};
    if (({(_x select 1) isEqualTo "cargo" || {(_x select 4) isEqualTo true}} count (fullCrew [_v, "", true])) >= _men) then {_vehicles = _vehicles + 1};
} forEach _groupData;
if (!_later && {_waiting >= _vehicles}) exitWith {
    _rec deleteAt "rideWait";
    false
};

if !([_rec] call _fnc_waiting) then {
    if (_later) exitWith {
        ["%1: group %2 has only %3 m to '%4' and sets out later (%5 s at most), to be there with those who come from far", [
            _cmd getOrDefault ["side", sideUnknown], groupId _group, round _way, _objective, AIC_RIDES_LATER
        ]] call AIC_fnc_log;
    };
    ["%1: group %2 waits for a ride to '%3' (%4 m; %5 vehicles out, %6 squads waiting before it)", [
        _cmd getOrDefault ["side", sideUnknown], groupId _group, _objective, round _way, _vehicles, _waiting
    ]] call AIC_fnc_log;
};
_rec set ["rideWait", [_since, time, _way, _objective, _later]];
[_cmd, _group, _pos, _objective, _since] call AIC_fnc_orderAgain;
true
