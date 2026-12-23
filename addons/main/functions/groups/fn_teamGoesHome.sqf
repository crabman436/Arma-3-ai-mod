/*
 * Name: AIC_fnc_teamGoesHome
 * Description:
 *   A few men sent out from their squad, to an ambush or as lookouts, have
 *   had enough: do they go back to it (setting "teamsGoHome")? Two men lost
 *   of four break a team, though the squad it belongs to is in good order and
 *   a few hundred metres away; it would run a kilometre off on its own
 *   (AIC_fnc_updateGroups). They go back while
 *     - they are a team of that squad and have no other job than that one, or
 *       to defend the place they came from,
 *     - that place is still ours,
 *     - no enemy is known to be on their way: nearer to it than they are, by
 *       more than AIC_AMBUSH_ZONE m (those in the ambush itself do not count).
 *       Inside the place this does not matter, they are with the others,
 *     - no more than AIC_AMBUSH_WALK s have gone by since the first time this
 *       was asked: then they break like any squad.
 *   Record key "sentOut": [team id, objective id, time it was first asked or
 *   -1], set by AIC_fnc_ambushCycle and AIC_fnc_lookoutCycle for men split off
 *   from a squad. It counts as long as the team id is the same: not when they
 *   are one squad again (AIC_fnc_teamCycle).
 *   Asked only when the team would break or be sent to the rear.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _rec] call AIC_fnc_teamGoesHome) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _sent = _rec getOrDefault ["sentOut", []];
if (count _sent < 3 || {(_sent select 0) <= 0} || {(_rec getOrDefault ["teamId", 0]) isNotEqualTo (_sent select 0)}
    || {!(([_cmd, "teamsGoHome"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
_sent params ["", "_id", "_since"];
private _task = _rec getOrDefault ["task", ""];
if (!(_task in ["AMBUSH", "LOOKOUT"]) && {_task isNotEqualTo "DEFEND" || {(_rec getOrDefault ["objective", ""]) isNotEqualTo _id}}) exitWith {false};
if (_since >= 0 && {(time - _since) > AIC_AMBUSH_WALK}) exitWith {false};
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
private _pos = _obj getOrDefault ["pos", []];
private _leader = [_rec getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader;
if (isNull _leader || {count _pos < 2} || {(_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo (_cmd getOrDefault ["side", sideUnknown])}) exitWith {false};
private _far = _leader distance2D _pos;
if (_far > (_obj getOrDefault ["radius", 300]) && {([_cmd, _pos, _far - AIC_AMBUSH_ZONE] call AIC_fnc_nearestThreat) isNotEqualTo []}) exitWith {false};
if (_since < 0) then {_sent set [2, time]};
true
