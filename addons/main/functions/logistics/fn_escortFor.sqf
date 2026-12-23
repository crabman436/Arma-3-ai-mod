/*
 * Name: AIC_fnc_escortFor
 * Description:
 *   Gives a supply convoy an armed vehicle of the base it starts from
 *   (setting "convoyEscorts"; called by AIC_fnc_convoyCycle when a convoy
 *   leaves). Taken is a settled MOTOR or MECH group with one armed, wheeled
 *   vehicle, not part of the base's reaction force or an operation's
 *   reserve, light ones first, and only while the base itself is not
 *   threatened. Its task is "ESCORT" until the convoy is back
 *   (AIC_fnc_escortWatch).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the truck's group
 *   2: HASHMAP - objective the convoy leaves from
 *   3: BOOL    - (optional) only look whether there is one, default false
 *
 * Returns:
 *   GROUP - the escort, grpNull without one
 *
 * Example:
 *   [_cmd, _rec, _main] call AIC_fnc_escortFor;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_base", createHashMap, [createHashMap]], ["_look", false, [false]]];

if (!isServer || {!(([_cmd, "convoyEscorts"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {grpNull};
private _basePos = _base getOrDefault ["pos", []];
private _leader = [_rec getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader;
private _truck = if (isNull _leader) then {objNull} else {objectParent _leader};
if (isNull _truck || {count _basePos < 2}) exitWith {grpNull};
if (([_cmd, _basePos] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith {grpNull};

private _reach = 1.5 * (_base getOrDefault ["radius", 300]);
private _queued = [_cmd] call AIC_fnc_queuedGroups;
private _order = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _g = _x getOrDefault ["group", grpNull];
    if (isNull _g || {!((_x getOrDefault ["type", ""]) in ["MOTOR", "MECH"])} || {(_x getOrDefault ["transportOnly", false]) isEqualTo true}
        || {!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"])} || {(_x getOrDefault ["role", ""]) isNotEqualTo ""}
        || {(_x getOrDefault ["opReserve", false]) isEqualTo true} || {(_x getOrDefault ["antiAir", false]) isEqualTo true}
        || {count (_x getOrDefault ["recover", createHashMap]) > 0} || {(_x getOrDefault ["strength", 1]) < AIC_ESCORT_STRENGTH}
        || {_g getVariable ["AIC_hold", false]} || {(hashValue _g) in _queued}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {(_l distance2D _basePos) > _reach} || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
    private _vehs = [];
    {private _v = objectParent _x; if (!isNull _v) then {_vehs pushBackUnique _v}} forEach ((units _g) select {alive _x});
    if (count _vehs != 1) then {continue};
    private _v = _vehs select 0;
    if (!(_v isKindOf "Car") || {!canMove _v} || {(fuel _v) < 0.3} || {!alive (driver _v)} || {(group (driver _v)) isNotEqualTo _g}
        || {([_v, true] call AIC_fnc_vehicleWeapons) isEqualTo []}) then {continue};
    _order pushBack [parseNumber ((_x get "type") isNotEqualTo "MOTOR"), _v distance2D _truck, _forEachIndex, _g, _v];
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
if (_order isEqualTo []) exitWith {grpNull};
_order sort true;
(_order select 0) params ["", "", "", "_g", "_v"];
if (_look) exitWith {_g};

private _r = (_cmd get "groupData") get (hashValue _g);
[_cmd, _g, false] call AIC_fnc_setGroupSim;
[_g] call AIC_fnc_clearWaypoints;
[_g, false] call AIC_fnc_setMarch;
[_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_g, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
{_r set _x} forEach [
    ["task", "ESCORT"], ["taskPos", getPosATL _v], ["taskTime", time], ["objective", ""], ["lastPos", getPosATL _v], ["lastMoveTime", time],
    ["garrisonToken", -1], ["garrisonDone", false], ["defendPost", []], ["defendPostR", 0], ["vehPosts", false], ["inPark", false]
];
[_cmd, _g, _v, _truck] spawn AIC_fnc_escortWatch;
_g
