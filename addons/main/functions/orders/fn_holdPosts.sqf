/*
 * Name: AIC_fnc_holdPosts
 * Description:
 *   Groups told to hold (group variable "AIC_hold", set by the mission maker)
 *   stay where they were placed. Once per commander cycle, before the plan:
 *     - a group seen with the variable for the first time gets its place as
 *       its post: record "holdPost" [x, y, 0], and for the vehicles it crews
 *       "holdVehicles" [vehicle, [x, y, 0], direction] each;
 *     - one that is not at its job there gets DEFEND at its post, without an
 *       objective: so no patrol, no transfer, no stand-to of the garrison
 *       takes it along (AIC_fnc_issueOrder sees to every other order).
 *   It still belongs to the garrison of its "home", and counts there when its
 *   post lies within 1.5 x the radius of that place. Without the variable it is
 *   a group like any other again.
 *   Not for guns, aircraft and boats: they are never sent to hold a place.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups sent to their posts
 *
 * Example:
 *   [_cmd] call AIC_fnc_holdPosts;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _back = [];
{
    private _rec = _y;
    private _group = _rec getOrDefault ["group", grpNull];
    if (isNull _group || {!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"])}) then {continue};
    if !((_group getVariable ["AIC_hold", false]) isEqualTo true) then {
        if ("holdPost" in _rec) then {
            _rec deleteAt "holdPost";
            _rec deleteAt "holdVehicles";
            if ((_rec getOrDefault ["task", ""]) isEqualTo "DEFEND" && {(_rec getOrDefault ["objective", ""]) isEqualTo ""}) then {[_rec, true] call AIC_fnc_setIdle};
        };
        continue;
    };
    // (on a ride or an errand: afterwards, and one not seen before gets its post where that ended)
    if !((_rec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND", "PATROL", "REINFORCE", "ATTACK", "RECON"]) then {continue};
    if !("holdPost" in _rec) then {
        private _leader = [_group, true] call AIC_fnc_groupLeader;
        if (isNull _leader) then {continue};
        private _p = getPosATL ([_leader] call AIC_fnc_vehicleOf);
        _rec set ["holdPost", [_p select 0, _p select 1, 0]];
        private _vehs = [];
        {
            private _v = objectParent _x;
            if (alive _x && {!isNull _v} && {(driver _v) isEqualTo _x}) then {
                private _at = getPosATL _v;
                // (the leader's vehicle first: AIC_fnc_orderDefend)
                private _entry = [_v, [_at select 0, _at select 1, 0], getDir _v];
                if (_v isEqualTo (objectParent _leader)) then {_vehs = [_entry] + _vehs} else {_vehs pushBack _entry};
            };
        } forEach (units _group);
        _rec set ["holdVehicles", _vehs];
        // (no longer the reserve of an operation: it can never be sent)
        _rec deleteAt "opReserve";
        ["%1: group %2 holds its post at %3 (AIC_hold)", [_cmd getOrDefault ["side", sideUnknown], groupId _group, mapGridPosition _p]] call AIC_fnc_log;
    };
    private _post = [_cmd, _group, _rec] call AIC_fnc_holdPost;
    if (_post isEqualTo []) then {continue};
    private _at = _rec getOrDefault ["taskPos", []];
    if ((_rec getOrDefault ["task", ""]) isEqualTo "DEFEND" && {(_rec getOrDefault ["objective", ""]) isEqualTo ""}
        && {count _at >= 2} && {(_at distance2D _post) < 5}) then {continue};
    _back pushBack [_group, _post];
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
// (outside the iteration: AIC_fnc_issueOrder may touch groupData)
{[_cmd, _x select 0, "DEFEND", _x select 1, "", true] call AIC_fnc_issueOrder} count _back
