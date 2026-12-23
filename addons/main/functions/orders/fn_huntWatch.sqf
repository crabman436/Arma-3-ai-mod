/*
 * Name: AIC_fnc_huntWatch
 * Description:
 *   Leads the groups that hunt an intruder at a place of ours (spawned by
 *   AIC_fnc_huntCycle, task "PURSUE" with record "hunt", one script for all
 *   of them). Every AIC_HUNT_PERIOD s it takes the newest sighting of him by
 *   the hunters and the sentries of the place. The team on foot goes towards
 *   him up to AIC_HUNT_SHOOT m and lets him come from there, or up to
 *   AIC_HUNT_CLOSE m when it cannot see him; it does not leave the place. The vehicle comes from another side than the team: if
 *   it is on the same side, round him first, then straight at him.
 *   It ends when nobody of them is left ("all clear": with nobody else
 *   around, the alarm of the place is over as well), when he has left the
 *   place by AIC_HUNT_OUT m or has not been seen for AIC_HUNT_LOST s, after
 *   AIC_HUNT_TIME s, when more of them come, or for a group that has lost
 *   too much. Then the hunters defend the place again; the team goes back to
 *   its squad (AIC_fnc_teamCycle). Any other order ends it for that group.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id of the place
 *   2: GROUP   - the intruder
 *   3: ARRAY   - the hunting groups (objective key "hunters": AIC_fnc_huntCycle may add one)
 *   4: ARRAY   - where he was seen
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, "BASE_HQ", _enemyGroup, [_apcGroup, _team], _where] spawn AIC_fnc_huntWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_id", "", [""]], ["_prey", grpNull, [grpNull]], ["_hunters", [], [[]]], ["_at", [], [[]]]];

if (!isServer) exitWith {};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
private _pos = _obj getOrDefault ["pos", _at];
private _radius = _obj getOrDefault ["radius", 300];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _start = time;
private _seen = time;
private _fnc_rec = {_groupData getOrDefault [hashValue _this, createHashMap]};
private _fnc_on = {
    private _r = _this call _fnc_rec;
    !isNull _this && {(_r getOrDefault ["task", ""]) isEqualTo "PURSUE"} && {(_r getOrDefault ["hunt", ""]) isEqualTo _id} && {((units _this) findIf {alive _x}) >= 0}
};
// (in one piece: AIC_fnc_issueOrder takes the group's state as it finds it)
private _fnc_home = {
    params ["_g", "_why"];
    isNil {
        if (_g call _fnc_on) then {
            [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            private _r = _g call _fnc_rec;
            _r deleteAt "hunt";
            if !([_cmd, _g, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder) then {[_r, true] call AIC_fnc_setIdle};
            ["%1: %2 ends the hunt at '%3': %4", [_side, groupId _g, _id, _why]] call AIC_fnc_log;
        };
        true
    };
};

private _why = "";
private _dead = false;
while {_why isEqualTo "" && {(_hunters findIf {_x call _fnc_on}) >= 0} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
    private _on = _hunters select {_x call _fnc_on};
    private _targets = [];
    {if (alive _x && {!captive _x}) then {_targets pushBackUnique (vehicle _x)}} forEach (units _prey);

    // --- the newest sighting: the hunters, the sentries, the commander's picture ------------
    private _watch = +_on;
    {
        if (_x isEqualType createHashMap && {(_x getOrDefault ["objective", ""]) isEqualTo _id} && {(_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL"]}) then {
            _watch pushBackUnique (_x getOrDefault ["group", grpNull]);
        };
    } forEach (values _groupData);
    private _new = false;
    {
        private _g = _x;
        if (isNull _g) then {continue};
        private _rows = [];
        if (local _g) then {
            {
                private _man = _x;
                {
                    private _k = _man targetKnowledge _x;
                    _rows pushBack [_k select 6, _k select 5, _k select 2];
                } forEach _targets;
            } forEach ((units _g) select {alive _x && {_g in _on || {_x isEqualTo leader _g} || {_x getVariable ["AIC_sentry", false]}}});
        } else {
            {if ((_x select 4) in _targets) then {_rows pushBack [_x select 0, _x select 5, _x param [6, -1]]}} forEach ((([] call AIC_fnc_hcKnown) getOrDefault [hashValue _g, [[]]]) select 0);
        };
        {
            _x params ["_p", "_err", "_t"];
            if (_t > _seen && {_err < 100} && {(_p select 0) != 0 || {(_p select 1) != 0}}) then {_seen = _t; _at = [_p select 0, _p select 1, 0]; _new = true};
        } forEach _rows;
    } forEach _watch;
    private _there = 0;
    {
        if !(_x isEqualType createHashMap) then {continue};
        private _p = _x getOrDefault ["pos", []];
        private _t = _x getOrDefault ["lastSeen", -1e6];
        if (count _p < 2 || {(time - _t) > AIC_HUNT_FRESH} || {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"]}) then {continue};
        if ((_p distance2D _pos) < _radius + AIC_HUNT_AROUND && {(_x getOrDefault ["group", grpNull]) isNotEqualTo _prey}) then {
            _there = _there + ((_x getOrDefault ["power", 0]) max ([0, AIC_PURSUE_LEAST] select ((_x getOrDefault ["type", ""]) isEqualTo "INF")));
        };
        if ((_x getOrDefault ["group", grpNull]) isEqualTo _prey && {_t > _seen}) then {_seen = _t; _at = [_p select 0, _p select 1, 0]; _new = true};
    } forEach (_cmd getOrDefault ["knownEnemies", []]);

    _dead = _targets isEqualTo [];
    _why = switch (true) do {
        case (_dead): {"nobody of them is left"};
        case ((_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side): {"needed at the place itself"};
        case (_there > AIC_HUNT_WEAK): {"more of them come"};
        case ((_at distance2D _pos) > _radius + AIC_HUNT_OUT): {"he has left"};
        case ((time - _seen) > AIC_HUNT_LOST): {"he is gone"};
        case ((time - _start) > AIC_HUNT_TIME): {"long enough"};
        default {""};
    };
    if (_why isNotEqualTo "") exitWith {
        // nobody else about: the place stands down
        if (_dead && {_there == 0}) then {
            _obj set ["alarmTime", -1e6];
            ["%1: all clear at '%2', %3 s after the hunt began", [_side, _obj getOrDefault ["name", _id], round (time - _start)]] call AIC_fnc_log;
        };
    };

    // --- from two sides -------------------------------------------------------------------
    private _foot = _on select {isNull objectParent leader _x};
    private _from = if (_foot isEqualTo []) then {-1} else {_at getDir leader (_foot select 0)};
    {
        private _g = _x;
        // (asked and done in one piece: another order may have come just now)
        isNil {
            if (_g call _fnc_on) then {
                private _r = _g call _fnc_rec;
                private _l = [_g, false] call AIC_fnc_groupLeader;
                if (isNull _l) exitWith {};
                private _v = vehicle _l;
                private _walks = _v isEqualTo _l;
                private _d = _v distance2D _at;
                if ((_r getOrDefault ["strength", 1]) < AIC_HUNT_WORN || {!_walks && {!canMove _v}} || {_walks && {(_r getOrDefault ["type", ""]) isNotEqualTo "INF"}}) exitWith {
                    [_g, "lost too much"] call _fnc_home;
                };
                if (_new) then {{[_g, "reveal", [_x, 2.5]] call AIC_fnc_do} forEach _targets};
                private _to = +_at;
                private _how = "SAD";
                private _least = 50;
                if (_walks) then {
                    _how = "MOVE";
                    _least = 90;
                    // near enough for a launcher: they stay where they are and let him come, unless something stands between them
                    _to = switch (true) do {
                        case (_d > AIC_HUNT_SHOOT): {_at getPos [0.7 * AIC_HUNT_SHOOT, _at getDir _l]};
                        case (_d > AIC_HUNT_CLOSE && {([_l, "VIEW", _targets select 0] checkVisibility [eyePos _l, ATLToASL [_at select 0, _at select 1, 1.5]]) < 0.1}): {
                            _least = 0.5 * AIC_HUNT_CLOSE;
                            _at getPos [0.7 * AIC_HUNT_CLOSE, _at getDir _l]
                        };
                        default {getPosATL _l};
                    };
                    if ((_to distance2D _pos) > _radius + 100) then {_to = _pos getPos [_radius + 100, _pos getDir _to]};
                } else {
                    private _off = if (_from < 0) then {180} else {((_at getDir _v) - _from + 540) % 360 - 180};
                    if ((abs _off) < 70 && {_d > 1.3 * AIC_HUNT_SHOOT}) then {
                        private _round = [_at getPos [AIC_HUNT_SHOOT, _from + ([-110, 110] select (_off >= 0))], 80] call AIC_fnc_roadPos;
                        if (!surfaceIsWater _round) then {_to = _round; _how = "MOVE"};
                    };
                };
                private _last = _r getOrDefault ["taskPos", []];
                if (count _last < 2 || {(_last distance2D _to) > _least} || {!_walks && {(currentWaypoint _g) >= count (waypoints _g)}}) then {
                    for "_i" from ((count waypoints _g) - 1) to 0 step -1 do {deleteWaypoint [_g, _i]};
                    private _wp = _g addWaypoint [[_to select 0, _to select 1, 0], 0];
                    _wp setWaypointType _how;
                    _wp setWaypointCompletionRadius ([30, 10] select _walks);
                    [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                    _r set ["taskPos", [_to select 0, _to select 1, 0]];
                };
            };
            true
        };
    } forEach _on;
    sleep AIC_HUNT_PERIOD;
};

if (_why isEqualTo "") then {_why = "other orders"};
{[_x, _why] call _fnc_home; (_x call _fnc_rec) deleteAt "hunt"} forEach (_hunters select {!isNull _x});
{_obj deleteAt _x} forEach ["hunters", "huntPrey", "huntType", "huntStart"];
if (!_dead) then {_obj set ["huntEnd", time]};
