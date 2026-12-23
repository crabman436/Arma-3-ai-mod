/*
 * Name: AIC_fnc_pursueWatch
 * Description:
 *   Leads the groups of a pursuit (spawned by AIC_fnc_pursuitCycle, task
 *   "PURSUE", one script for all of them). Every AIC_PURSUE_PERIOD s they
 *   get the nearest fleeing enemy as their target (AIC_fnc_fleeingEnemies). It ends
 *   after AIC_PURSUE_TIME s, when nobody fleeing has been seen for
 *   AIC_PURSUE_FRESH s, when what is known there is stronger than they are,
 *   or for a group that has lost too much. Then they come back and defend the
 *   place. Any other order ends it for that group.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - groups
 *   2: STRING  - objective id of the place they start from
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, [_group], "MARKER_Neochori"] spawn AIC_fnc_pursueWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_groups", [], [[]]], ["_id", "", [""]]];

if (!isServer) exitWith {};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
private _pos = _obj getOrDefault ["pos", []];
private _recs = _groups apply {[_x, _groupData getOrDefault [hashValue _x, createHashMap]]};
private _start = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _fnc_on = {
    params ["_g", "_rec"];
    // (an intruder at a place of ours is another script's: AIC_fnc_huntWatch)
    !isNull _g && {(_rec getOrDefault ["task", ""]) isEqualTo "PURSUE"} && {!("hunt" in _rec)} && {((units _g) findIf {alive _x}) >= 0}
};
// (in one piece: AIC_fnc_issueOrder takes the group's state as it finds it)
private _fnc_home = {
    params ["_g", "_rec", "_why"];
    isNil {
        if ([_g, _rec] call _fnc_on) then {
            [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            if (count _pos < 2 || {!([_cmd, _g, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder)}) then {[_rec, true] call AIC_fnc_setIdle};
            ["%1: %2 ends the pursuit from '%3': %4", [_side, groupId _g, _id, _why]] call AIC_fnc_log;
        };
    };
};

while {(_recs findIf {_x call _fnc_on}) >= 0 && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
    private _fleeing = [_cmd, _obj] call AIC_fnc_fleeingEnemies;
    private _why = switch (true) do {
        case ((time - _start) > AIC_PURSUE_TIME): {"far enough"};
        case (_fleeing isEqualTo []): {"nobody left to go after"};
        case ((_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side): {"needed at the place itself"};
        default {""};
    };
    private _on = _recs select {_x call _fnc_on};
    // one target for all of them: it is their strength together that counts
    private _ours = 0;
    {_ours = _ours + ((_x select 1) getOrDefault ["power", 0])} forEach _on;
    private _to = [];
    if (_on isNotEqualTo []) then {
        private _first = vehicle leader ((_on select 0) select 0);
        private _best = 1e9;
        {private _d = _first distance2D (_x get "pos"); if (_d < _best) then {_best = _d; _to = _x get "pos"}} forEach _fleeing;
    };
    if (_why isEqualTo "" && {_to isNotEqualTo []}) then {
        private _there = 0;
        {
            if (((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _to) < 400 && {(time - (_x getOrDefault ["lastSeen", -1e6])) < AIC_PURSUE_FRESH}) then {
                _there = _there + ((_x getOrDefault ["power", 0]) max ([0, AIC_PURSUE_LEAST] select ((_x getOrDefault ["type", ""]) isEqualTo "INF")));
            };
        } forEach (_cmd getOrDefault ["knownEnemies", []]);
        if (_there * AIC_PURSUE_ODDS > _ours) then {_why = "too many of them"};
    };
    {
        _x params ["_g", "_rec"];
        // (asked and done in one piece: another order may have come just now)
        isNil {
            if (_x call _fnc_on) then {
                private _l = [_g, false] call AIC_fnc_groupLeader;
                private _v = if (isNull _l) then {objNull} else {vehicle _l};
                private _end = switch (true) do {
                    case (_why isNotEqualTo ""): {_why};
                    case (isNull _v || {_v isEqualTo _l} || {!canMove _v}): {"cannot drive on"};
                    case ((_rec getOrDefault ["strength", 1]) < AIC_PURSUE_STRENGTH): {"lost too much"};
                    default {""};
                };
                private _last = _rec getOrDefault ["taskPos", []];
                switch (true) do {
                    case (_end isNotEqualTo ""): {[_g, _rec, _end] call _fnc_home};
                    case (count _last < 2 || {(_last distance2D _to) > 60} || {(currentWaypoint _g) >= count (waypoints _g)}): {
                        for "_i" from ((count waypoints _g) - 1) to 0 step -1 do {deleteWaypoint [_g, _i]};
                        private _wp = _g addWaypoint [[_to select 0, _to select 1, 0], 0];
                        _wp setWaypointType "SAD";
                        _wp setWaypointCompletionRadius 40;
                        [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                        _rec set ["taskPos", [_to select 0, _to select 1, 0]];
                    };
                    default {};
                };
            };
            true
        };
    } forEach _on;
    sleep AIC_PURSUE_PERIOD;
};
