/*
 * Name: AIC_fnc_dropShort
 * Description:
 *   A vehicle on its way with a squad does not drive on to a place where shells
 *   have just killed men of ours (setting "dropsApart"; asked for every ride
 *   under way by AIC_fnc_transportCycle, looks only at what the commander has
 *   noted in "shelled"). If its drop lies within AIC_SHELL_OFF m of such a
 *   place, the squad gets off on this side of it, else at another point round
 *   the old drop (AIC_fnc_dropApart), and walks the rest: record "roadWalk", as
 *   where the safe road ends (AIC_fnc_safeRoads), so it gets no new ride there.
 *   One that is already among the shells drives on. Asked again after 20 s at
 *   the earliest (record "shellLook").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the vehicle's group
 *   2: OBJECT  - the vehicle
 *
 * Returns:
 *   BOOL - it has a new drop
 *
 * Example:
 *   if ([_cmd, _tRec, _veh] call AIC_fnc_dropShort) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

private _shelled = _cmd getOrDefault ["shelled", []];
if (_shelled isEqualTo [] || {!alive _veh} || {!(([_cmd, "dropsApart"] call AIC_fnc_getSetting) isEqualTo true)}
    || {(time - (_rec getOrDefault ["shellLook", -1e6])) < 20}) exitWith {false};
private _drop = _rec getOrDefault ["dropPos", []];
private _group = _rec getOrDefault ["group", grpNull];
private _i = _rec getOrDefault ["wpUnload", -1];
if (count _drop < 2 || {isNull _group} || {_i < 0} || {_i >= count (waypoints _group)} || {(currentWaypoint _group) > _i}) exitWith {false};

private _near = (_shelled select {(time - (_x select 1)) < AIC_SHELLED_TIME && {((_x select 0) distance2D _drop) < AIC_SHELL_OFF}}) apply {_x select 0};
if (_near isEqualTo []) exitWith {false};
_rec set ["shellLook", time];
private _here = getPosATL _veh;
_near = _near apply {[_x distance2D _here, _x]};
_near sort true;
(_near select 0) params ["_m", "_at"];
if (_m <= AIC_SHELL_OFF) exitWith {false};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _riders = (([_rec getOrDefault ["transport", grpNull]] + (_rec getOrDefault ["riders", []])) select {_x isEqualType grpNull && {!isNull _x}}) apply {_groupData getOrDefault [hashValue _x, createHashMap]};
_riders = _riders select {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {(_x getOrDefault ["transport", grpNull]) isEqualTo _group}};
private _final = (_riders param [0, createHashMap]) getOrDefault ["final", createHashMap];
private _place = _final getOrDefault ["pos", _drop];
private _id = _final getOrDefault ["objective", ""];
// (no nearer to the place than the drop was: on this side of the shells may be at its edge)
private _least = _drop distance2D _place;
private _stop = [_cmd, _group, _at getPos [(AIC_SHELL_OFF + 30) min _m, _at getDir _here], _place, _least, _id, _here] call AIC_fnc_dropApart;
if (_stop isEqualTo []) then {_stop = [_cmd, _group, _drop, _place, _least, _id] call AIC_fnc_dropApart};
if ((_stop distance2D _drop) < 20) exitWith {false};

[_group, _i] setWaypointPosition [_stop, 0];
// (a point of a way round comes first, unless that lies among the shells itself)
private _via = waypointPosition [_group, currentWaypoint _group];
if ((currentWaypoint _group) == _i || {(_near findIf {((_x select 1) distance2D _via) < AIC_SHELL_OFF}) >= 0}) then {[_group, "setCurrentWaypoint", [_group, _i]] call AIC_fnc_do};
{_rec set [_x, +_stop]} forEach ["dropPos", "taskPos"];
{
    _x set ["dropPos", +_stop];
    _x set ["nearDropTime", -1];
    private _f = _x getOrDefault ["final", createHashMap];
    _x set ["roadWalk", [+_stop, +(_f getOrDefault ["pos", _drop]), _f getOrDefault ["objective", ""], time]];
} forEach _riders;
{
    {if ((_x get "group") isEqualTo _group) then {_x set ["goal", +_stop]}} forEach (_x get "members");
} forEach (_cmd getOrDefault ["columns", []]);
["%1: %2 stops short at %3, shells have killed men of ours at %4, %5 m from its drop: the squad gets off there and walks", [
    _cmd getOrDefault ["side", sideUnknown], groupId _group, _stop apply {round _x}, _at apply {round _x}, round (_at distance2D _drop)
]] call AIC_fnc_log;
true
