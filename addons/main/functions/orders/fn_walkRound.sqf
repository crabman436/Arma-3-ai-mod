/*
 * Name: AIC_fnc_walkRound
 * Description:
 *   A squad on foot on a long march keeps clear of the places the enemy is
 *   known to hold (setting "walkRound"; vehicles: AIC_fnc_safeRoads). Its next
 *   waypoint gets another one before it, beside the place in the way
 *   (AIC_fnc_footWay). Asked once for every leg of an order (the way to the
 *   assembly area, the way on from there), and again when the places known have
 *   changed since; if there is no way round, it goes on as it was.
 *   Called by AIC_fnc_monitorOrders for squads on the march (ATTACK, REINFORCE,
 *   DEFEND, RTB) that are not in contact: feints, patrols, scouts, lookouts and
 *   ambushes belong near the enemy, and a retreat finds its own way
 *   (AIC_fnc_orderRetreat). A squad on its way to a headless client or back
 *   is asked about when it is there (AIC_fnc_ownerMoves).
 *   Record key "walkRound": [order token, the places asked about, the point or [],
 *   the goal asked about, the places the point leads past]. The last one is older
 *   than the second when there was no way round the new places and the squad keeps
 *   the point it had: only when both are the same is its way good for all of them.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - infantry squad on foot
 *   2: HASHMAP - its record
 *   3: ARRAY   - AIC_fnc_enemyPlaces with AIC_FOOT_OFF
 *   4: ARRAY   - (optional) position of the target, default []. It is no danger, but on
 *                the way to the assembly area (record "staged") nobody is led through it
 *                either (setting "safeAssembly")
 *
 * Returns:
 *   BOOL - it goes another way now
 *
 * Example:
 *   [_cmd, _group, _rec, [_cmd, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces, _pos] call AIC_fnc_walkRound;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_rec", createHashMap, [createHashMap]], ["_places", [], [[]]], ["_target", [], [[]]]];

if (!isServer || {isNull _group}) exitWith {false};
// (asked once for a leg: on its way to another machine it would never get to know the answer)
if ([_rec] call AIC_fnc_ownerMoves) exitWith {false};
private _token = _group getVariable ["AIC_orderToken", 0];
private _entry = _rec getOrDefault ["walkRound", []];
// (with nobody left to go round, only a point it still has matters)
if (_places isEqualTo [] && {(_entry param [2, []]) isEqualTo []}) exitWith {false};
if (_entry isEqualTo [] || {(_entry select 0) isNotEqualTo _token}) then {_entry = [_token, [], [], [], []]};
_entry params ["", "_asked", "_point", "_goal", "_past"];

private _leader = [_group, false] call AIC_fnc_groupLeader;
private _i = currentWaypoint _group;
if (isNull _leader || {_i >= count waypoints _group}) exitWith {false};
// (the point of the last answer is no goal: the way is looked at anew from here)
private _old = _point isNotEqualTo [] && {((waypointPosition [_group, _i]) distance2D _point) < 5} && {_i + 1 < count waypoints _group};
private _to = waypointPosition [_group, _i + parseNumber _old];
private _known = _places apply {_x select 0};
if (_asked isEqualTo _known && {_goal isEqualTo (_to select [0, 2])}) exitWith {false};
private _from = getPosATL _leader;
// (a point behind it says nothing about the way from here)
_entry = [_token, _known, [[], _point] select _old, _to select [0, 2], [[], _past] select _old];
_rec set ["walkRound", _entry];

// (on the way to the assembly area the target is a place in the way like the others: AIC_fnc_assaultFor chose it so)
private _all = count _target < 2 || {(_rec getOrDefault ["staged", false]) isEqualTo true && {([_cmd, "safeAssembly"] call AIC_fnc_getSetting) isEqualTo true}};
private _others = if (_all) then {_places} else {_places select {((_x select 0) distance2D _target) > 1}};
([_cmd, _from, _to, "", [_others]] call AIC_fnc_footWay) params ["_answer", "_via", "_m"];
private _side = _cmd getOrDefault ["side", sideUnknown];
if (_answer isEqualTo "NONE") exitWith {
    ["%1: group %2 finds no way round the enemy between %3 and %4, it goes %5", [_side, groupId _group, mapGridPosition _from, mapGridPosition _to, ["straight on", "on by way of the point it had"] select _old]] call AIC_fnc_log;
    false
};
if (_answer isEqualTo "DIRECT") exitWith {
    // nothing in the way any more: the old point has had its day
    if (_old) then {
        deleteWaypoint [_group, _i];
        [_group, "setCurrentWaypoint", [_group, _i]] call AIC_fnc_do;
        _entry set [2, []];
        _entry set [4, []];
        ["%1: group %2 has nobody in its way any more, it goes straight to %3", [_side, groupId _group, mapGridPosition _to]] call AIC_fnc_log;
    };
    _old
};

private _next = [_group, _i + parseNumber _old];
private _like = [waypointBehaviour _next, waypointCombatMode _next, waypointSpeed _next, waypointFormation _next];
if (_old) then {deleteWaypoint [_group, _i]};
private _wp = _group addWaypoint [_via, 0, _i];
_wp setWaypointType "MOVE";
_wp setWaypointBehaviour (_like select 0);
_wp setWaypointCombatMode (_like select 1);
_wp setWaypointSpeed (_like select 2);
_wp setWaypointFormation (_like select 3);
_wp setWaypointCompletionRadius 50;
[_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
// (where the waypoint really is, it is known again by that)
_entry set [2, waypointPosition _wp];
_entry set [4, _known];
["%1: group %2 goes round the enemy by way of %3, %4 m instead of %5", [_side, groupId _group, mapGridPosition _via, round _m, round (_from distance2D _to)]] call AIC_fnc_log;
true
