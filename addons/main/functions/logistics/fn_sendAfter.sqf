/*
 * Name: AIC_fnc_sendAfter
 * Description:
 *   Who has an order sets off at once, on foot; the truck comes after him (server;
 *   setting "walkFirst"). Asked by AIC_fnc_issueOrder and AIC_fnc_ridesAhead when
 *   a vehicle for the squad is found: a transport truck more than AIC_MEET_HALT m away
 *   does not make the squad stand and wait. It drives to where it meets the squad
 *   on its way (AIC_fnc_meetDrive, errand "MEET"), and the squad halts for it when it is
 *   that near (AIC_fnc_meetCycle). No truck comes when the squad is there sooner on
 *   foot, or has less than "transportMinDistance" to go when they meet.
 *   Not for aircraft, and not for vehicles of a garrison: those are ordered at once.
 *   Squad record "rideMeet": [crew of the truck, time, task, position, objective id,
 *   where it marches to].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - crew of the vehicle (AIC_fnc_findTransport, AIC_fnc_meetTruck)
 *   2: GROUP   - squad
 *   3: STRING  - its task
 *   4: ARRAY   - its target
 *   5: STRING  - objective id, "" for none
 *   6: ARRAY   - (optional) where it marches to (the assembly area of an attack), default
 *                its target
 *   7: BOOL    - (optional) it is on the march already, default false
 *
 * Returns:
 *   BOOL - true: the squad walks. False: the ride is to be ordered now
 *
 * Example:
 *   if !([_cmd, _tGrp, _group, _task, _pos, _objective, _stage] call AIC_fnc_sendAfter) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_tGroup", grpNull, [grpNull]],
    ["_group", grpNull, [grpNull]],
    ["_task", "", [""]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]],
    ["_dest", [], [[]]],
    ["_marches", false, [false]]
];

if !(([_cmd, "walkFirst"] call AIC_fnc_getSetting) isEqualTo true) exitWith {false};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _tRec = _groupData getOrDefault [hashValue _tGroup, createHashMap];
private _leader = [_group, false] call AIC_fnc_groupLeader;
private _v = _tGroup getVariable ["AIC_transportVehicle", objNull];
if (isNull _v) then {_v = [[_tGroup, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf};
if (count _rec == 0 || {isNull _leader} || {isNull _v} || {count _pos < 2}) exitWith {false};
if (_v isKindOf "Air" || {!((_tRec getOrDefault ["transportOnly", false]) isEqualTo true)}) exitWith {false};
private _way = _v distance2D _leader;
if (_way <= AIC_MEET_HALT) exitWith {false};

private _side = _cmd getOrDefault ["side", sideUnknown];
if (count _dest < 2) then {_dest = _pos};
private _left = _leader distance2D _dest;
private _errand = _tRec getOrDefault ["errand", createHashMap];
private _squads = if ((_errand getOrDefault ["kind", ""]) isEqualTo "MEET") then {_errand getOrDefault ["squads", []]} else {[]};
_dest = [_dest select 0, _dest select 1, 0];
private _meet = [_tGroup, time, _task, [_pos select 0, _pos select 1, 0], _objective, _dest];
_tGroup setVariable ["AIC_transportVehicle", nil];
// (the same order once more: it is on its way)
if (_group in _squads && {(_rec getOrDefault ["rideMeet", []]) isNotEqualTo []}) exitWith {
    _rec set ["rideMeet", [_tGroup, (_rec get "rideMeet") select 1, _task, _meet select 3, _objective, _dest]];
    if ((_squads select 0) isEqualTo _group) then {_errand set ["to", _dest]};
    true
};
private _min = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;
if (!([_v, _leader, _left] call AIC_fnc_rideFaster) || {_squads isEqualTo [] && {(([_v, _leader, _dest] call AIC_fnc_meetPlace) distance2D _dest) < _min}}) exitWith {
    // (perhaps one that is nearer is free in a while)
    _rec set ["aheadTried", time - AIC_RIDE_ABORT_COOLDOWN + AIC_MEET_HOLD];
    _rec set ["rideLack", true];
    if (!_marches) then {["%1: group %2 sets off on foot to '%3' (%4 m), the vehicle (%5 m away) would come too late", [_side, groupId _group, _objective, round _left, round _way]] call AIC_fnc_log};
    true
};
if (_squads isNotEqualTo []) then {
    _squads pushBackUnique _group;
} else {
    if !([_cmd, _tRec, [_group], _dest] call AIC_fnc_meetDrive) then {_meet = []};
};
if (_meet isEqualTo []) exitWith {_tGroup setVariable ["AIC_transportVehicle", _v]; false};
_rec set ["rideMeet", _meet];
[
    ["%1: group %2 sets off on foot to '%3' (%4 m), a vehicle comes after it from %5 m away", "%1: group %2 marches to '%3' (%4 m to go), a vehicle comes after it from %5 m away"] select _marches,
    [_side, groupId _group, _objective, round _left, round _way]
] call AIC_fnc_log;
true
