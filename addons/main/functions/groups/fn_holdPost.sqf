/*
 * Name: AIC_fnc_holdPost
 * Description:
 *   Where a group belongs that the mission maker told to stay (group
 *   variable "AIC_hold"). The place it stands on when the commander first
 *   asks is kept in the group variable "AIC_holdPos" (server); without
 *   "AIC_hold" that is forgotten again. AIC_fnc_issueOrder lets it defend
 *   there whatever place it is sent to defend, AIC_fnc_garrisonCycle sends it
 *   back when it is somewhere else: a group that broke or was shot to pieces
 *   falls back like any other and returns when
 *     - it has been taken home (record "recover" is gone), is not broken or
 *       shaken any more and stronger than "retreatThreshold";
 *     - its losses are replaced, or AIC_HOLD_REFIT s have passed;
 *     - no enemy is known within AIC_HOLD_CLEAR m of the post, and the place
 *       it lies in is not held by an enemy.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *   2: HASHMAP - its record
 *
 * Returns:
 *   ARRAY - [x, y, 0] of its post; [] if it was not told to stay, or is
 *           away from its post and cannot go back yet
 *
 * Example:
 *   private _post = [_cmd, _group, _rec] call AIC_fnc_holdPost;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_rec", createHashMap, [createHashMap]]];

if (isNull _group) exitWith {[]};
if !((_group getVariable ["AIC_hold", false]) isEqualTo true) exitWith {
    if !(isNil {_group getVariable "AIC_holdPos"}) then {_group setVariable ["AIC_holdPos", nil]};
    []
};
if ((_rec getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"] || {count (_rec getOrDefault ["recover", createHashMap]) > 0}) exitWith {[]};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {[]};

private _post = _group getVariable ["AIC_holdPos", []];
if (_post isEqualTo []) exitWith {
    // (told to stay while it does something else: the post is where it is when that is over)
    if !((_rec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND", "PATROL"]) exitWith {[]};
    private _p = getPosATL _leader;
    _post = [_p select 0, _p select 1, 0];
    _group setVariable ["AIC_holdPos", _post];
    +_post
};
if ((_leader distance2D _post) <= AIC_OUTPOST_RANGE) exitWith {+_post};

// away from it: fit again?
private _now = time;
private _due = _rec getOrDefault ["refillDue", []];
if ((_rec getOrDefault ["brokenUntil", -1]) > _now
    || {(_rec getOrDefault ["strength", 1]) <= ([_cmd, "retreatThreshold"] call AIC_fnc_getSetting)}
    || {([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true && {(_rec getOrDefault ["morale", 1]) < AIC_MORALE_SHAKY}}
    || {count _due >= 2 && {(_now - (_due select 1)) < AIC_HOLD_REFIT}}) exitWith {[]};
// and is the enemy gone?
if (([_cmd, _post, AIC_HOLD_CLEAR] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith {[]};
private _side = _cmd getOrDefault ["side", sideUnknown];
if (((_cmd getOrDefault ["objectives", []]) findIf {
    private _owner = _x getOrDefault ["owner", sideUnknown];
    _owner isNotEqualTo _side && {_owner isNotEqualTo sideUnknown} && {(_side getFriend _owner) < AIC_HOSTILE_FRIEND}
    && {((_x get "pos") distance2D _post) < (_x getOrDefault ["radius", 300])}
}) >= 0) exitWith {[]};
+_post
