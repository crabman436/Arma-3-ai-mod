/*
 * Name: AIC_fnc_helpWanted
 * Description:
 *   Who needs a vehicle to help a place of ours under attack (setting
 *   "ridesForAttack"; AIC_fnc_placeAttacked)? Help comes before everything else:
 *   AIC_fnc_ridesAhead sends the vehicles to these squads first, an attack leaves
 *   them the vehicle it was about to take (AIC_fnc_issueOrder), and no truck goes on
 *   an errand meanwhile (AIC_fnc_spareTruck), from the alarm on.
 *   A squad counts when it goes there on foot (DEFEND, REINFORCE, or gathers
 *   to go in together: record "helpFor") with more than "transportMinDistance"
 *   to go, is not in a fight and can be picked up, and if there is a vehicle at all
 *   (it may be out now) with room for it that would bring it there sooner than its feet.
 *   The commander key "helpRides" keeps [since when, last time] for that.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: OBJECT  - (optional) only squads that would be there sooner with this
 *                vehicle, and fit into it
 *
 * Returns:
 *   ARRAY - [squads, places]: [[m to go, key in "groupData"], ...], the one with the
 *   shortest way first, and the ids of the places fought over or in alarm
 *
 * Example:
 *   ([_cmd] call AIC_fnc_helpWanted) params ["_squads", "_places"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

if !(([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {[[], []]};
private _places = [];
private _attacked = createHashMap;
{
    if !(_x isEqualType createHashMap) then {continue};
    private _id = _x getOrDefault ["id", ""];
    if ([_cmd, _id, true] call AIC_fnc_placeAttacked) then {_places pushBack _id; _attacked set [_id, true]};
} forEach (_cmd getOrDefault ["objectives", []]);

private _min = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;
private _seats = if (isNull _veh) then {1e9} else {[_veh, group (driver _veh)] call AIC_fnc_freeSeats};
private _radius = [_cmd, "transportSearchRadius"] call AIC_fnc_getSetting;
// all vehicles that carry somebody, with their seats for others, taken or not (looked up for the first squad)
private _carriers = [];
private _looked = false;
private _fnc_carriers = {
    _looked = true;
    private _types = ["MOTOR", "MECH"] + (if (([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true) then {["HELI"]} else {[]});
    {
        if (!(_y isEqualType createHashMap) || {!((_y getOrDefault ["type", ""]) in _types)} || {(_y getOrDefault ["role", ""]) isEqualTo "QRF"}) then {continue};
        private _own = _y getOrDefault ["group", grpNull];
        private _v = [[_own, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
        if (isNull _v || {!alive _v} || {!canMove _v}) then {continue};
        _carriers pushBack [_v, ([_v, _own] call AIC_fnc_freeSeats) + ({alive _x && {(group _x) isNotEqualTo _own}} count (crew _v))];
    } forEach (_cmd getOrDefault ["groupData", createHashMap]);
};
private _squads = [];
{
    if (!(_y isEqualType createHashMap) || {(_y getOrDefault ["type", ""]) isNotEqualTo "INF"}) then {continue};
    private _task = _y getOrDefault ["task", ""];
    if (!(_task in ["DEFEND", "REINFORCE"]) && {_task isNotEqualTo "ATTACK" || {(_y getOrDefault ["helpFor", ""]) isEqualTo ""}}) then {continue};
    private _g = _y getOrDefault ["group", grpNull];
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _pos = _y getOrDefault ["taskPos", []];
    if (isNull _l || {!isNull objectParent _l} || {count _pos < 2} || {(_y getOrDefault ["cache", []]) isNotEqualTo []}) then {continue};
    private _left = _l distance2D _pos;
    if (_left <= _min) then {continue};
    // (nobody calls a vehicle into a fight; a ride that failed or was refused is not tried again at once)
    if ((time - (_y getOrDefault ["lastEngaged", -1e6])) < 60 || {"roadWalk" in _y} || {"rideMeet" in _y}
        || {(time - ((_y getOrDefault ["rideAbortTime", -1e6]) max (_y getOrDefault ["aheadTried", -1e6]))) < AIC_RIDE_ABORT_COOLDOWN}) then {continue};
    private _id = _y getOrDefault ["objective", ""];
    if !(_id in _attacked) then {_attacked set [_id, [_cmd, _id] call AIC_fnc_placeAttacked]};
    if !(_attacked get _id) then {continue};
    private _men = {alive _x} count (units _g);
    if (isNull _veh) then {
        if (!_looked) then {call _fnc_carriers};
        if ((_carriers findIf {(_x select 1) >= _men && {[_x select 0, _l, _left] call AIC_fnc_rideFaster}}) < 0) then {continue};
    } else {
        if (_men > _seats || {(_l distance2D _veh) > _radius} || {!([_veh, _l, _left] call AIC_fnc_rideFaster)}) then {continue};
    };
    _squads pushBack [round _left, _x];
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
_squads sort true;

if (isNull _veh && {_squads isNotEqualTo [] || {_places isNotEqualTo []}}) then {
    (_cmd getOrDefault ["helpRides", [time, -1e6]]) params ["_since", "_last"];
    if ((time - _last) > AIC_NEXT_RIDES) then {
        _since = time;
        ["%1: the vehicles are for the help now: %2 under attack, %3 squads on their way on foot", [_cmd getOrDefault ["side", sideUnknown], _places, count _squads]] call AIC_fnc_log;
    };
    _cmd set ["helpRides", [_since, time]];
};
[_squads, _places]
