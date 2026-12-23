/*
 * Name: AIC_fnc_huntWatch
 * Description:
 *   Leads the groups that hunt an intruder at a place of ours (spawned by
 *   AIC_fnc_huntCycle, task "PURSUE" with record "hunt", one script for all
 *   of them). Every AIC_HUNT_PERIOD s it takes the newest sighting of him by
 *   the hunters and the sentries of the place. Only those of his group count
 *   who have been seen, and those inside the place first: the hunters are told
 *   of nobody else, and whoever stands outside does not end the hunt. The
 *   vehicle fires at will, the team keeps together. The team on foot goes towards
 *   him up to AIC_HUNT_SHOOT m and lets him come from there, or up to
 *   AIC_HUNT_CLOSE m when it cannot see him; it does not leave the place. The vehicle comes from another side than the team: if
 *   it is on the same side, round him first, then straight at him.
 *   It ends when nobody of those seen is left ("all clear": with nobody else
 *   around, the alarm of the place is over as well), when he has left the
 *   place by AIC_HUNT_OUT m or has not been seen for AIC_HUNT_LOST s, after
 *   AIC_HUNT_TIME s, when more of them come, or for a group that has lost
 *   too much (objective "huntLost": nobody goes for a while, AIC_fnc_huntCycle).
 *   Then the hunters defend the place again; the team goes back to
 *   its squad (AIC_fnc_teamCycle). Any other order ends it for that group.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id of the place
 *   2: GROUP   - the intruder
 *   3: ARRAY   - the hunting groups (objective key "hunters": AIC_fnc_huntCycle may add one)
 *   4: ARRAY   - where he was seen
 *   5: NUMBER  - his strength (default 0)
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, "BASE_HQ", _enemyGroup, [_apcGroup, _team], _where, 3] spawn AIC_fnc_huntWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_id", "", [""]], ["_prey", grpNull, [grpNull]], ["_hunters", [], [[]]], ["_at", [], [[]]], ["_weight", 0, [0]]];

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
// (it may be on another hunt by now)
private _fnc_forget = {
    private _r = _this call _fnc_rec;
    if ((_r getOrDefault ["hunt", ""]) isEqualTo _id) then {_r deleteAt "hunt"};
};
// who of them has been seen: [man, when, where]
private _met = [];
// this vehicle, with those aboard, or this man was seen there: is that news?
private _fnc_meet = {
    params ["_o", "_when", "_where"];
    private _news = false;
    {
        if (_x isNotEqualTo _o && {(vehicle _x) isNotEqualTo _o}) then {continue};
        private _man = _x;
        private _i = _met findIf {(_x select 0) isEqualTo _man};
        if (_i < 0) then {_met pushBack [_man, _when, _where]; _news = true; continue};
        if (_when > ((_met select _i) select 1)) then {_met set [_i, [_man, _when, _where]]; _news = true};
    } forEach (units _prey);
    _news
};
{[_x, _start, _at] call _fnc_meet} forEach (_obj getOrDefault ["alarmTargets", []]);
{
    if (_x isEqualType createHashMap && {(_x getOrDefault ["group", grpNull]) isEqualTo _prey}) then {
        {[_x, _start, _at] call _fnc_meet} forEach (_x getOrDefault ["known", []]);
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_met isEqualTo [] && {!isNull leader _prey}) then {[vehicle leader _prey, _start, _at] call _fnc_meet};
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
private _lost = false;
private _was = []; // those on the hunt at the last look
private _fnc_gone = {isNull _x || {((units _x) findIf {alive _x}) < 0}};
while {_why isEqualTo "" && {(_hunters findIf {_x call _fnc_on}) >= 0} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
    private _on = _hunters select {_x call _fnc_on};
    if ((_was findIf _fnc_gone) >= 0) then {_lost = true};
    _was = _on;
    // (another order has come for the others)
    {
        private _g = _x;
        isNil {if (!isNull _g && {!(_g call _fnc_on)}) then {_g call _fnc_forget}; true};
    } forEach (_hunters - _on);
    private _targets = [];
    {if (alive _x && {!captive _x}) then {_targets pushBackUnique (vehicle _x)}} forEach (units _prey);

    // --- the newest sighting: the hunters, the sentries, the commander's picture ------------
    private _watch = +_on;
    {
        if (_x isEqualType createHashMap && {(_x getOrDefault ["objective", ""]) isEqualTo _id} && {(_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL"]}) then {
            _watch pushBackUnique (_x getOrDefault ["group", grpNull]);
        };
    } forEach (values _groupData);
    private _best = _targets apply {[-1, []]}; // the newest of each: [when, where]
    private _fnc_row = {
        params ["_i", "_p", "_err", "_t"];
        if (_i >= 0 && {_t > ((_best select _i) select 0)} && {_err < 100} && {(_p select 0) != 0 || {(_p select 1) != 0}}) then {_best set [_i, [_t, [_p select 0, _p select 1, 0]]]};
    };
    {
        private _g = _x;
        if (isNull _g) then {continue};
        if (local _g) then {
            {
                private _man = _x;
                {
                    private _k = _man targetKnowledge _x;
                    [_forEachIndex, _k select 6, _k select 5, _k select 2] call _fnc_row;
                } forEach _targets;
            } forEach ((units _g) select {alive _x && {_g in _on || {_x isEqualTo leader _g} || {_x getVariable ["AIC_sentry", false]}}});
        } else {
            {[_targets find (_x select 4), _x select 0, _x select 5, _x param [6, -1]] call _fnc_row} forEach ((([] call AIC_fnc_hcKnown) getOrDefault [hashValue _g, [[]]]) select 0);
        };
    } forEach _watch;
    private _fresh = []; // the hunters are told of these
    {
        _x params ["_t", "_p"];
        if (_t > 0 && {(time - _t) < AIC_HUNT_FRESH} && {[_targets select _forEachIndex, _t, _p] call _fnc_meet}) then {_fresh pushBack (_targets select _forEachIndex)};
    } forEach _best;
    private _there = 0;
    {
        if !(_x isEqualType createHashMap) then {continue};
        private _p = _x getOrDefault ["pos", []];
        private _t = _x getOrDefault ["lastSeen", -1e6];
        if (count _p < 2 || {(time - _t) > AIC_HUNT_FRESH} || {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"]}) then {continue};
        if ((_p distance2D _pos) < _radius + AIC_HUNT_AROUND && {(_x getOrDefault ["group", grpNull]) isNotEqualTo _prey}) then {
            _there = _there + ((_x getOrDefault ["power", 0]) max ([0, AIC_PURSUE_LEAST] select ((_x getOrDefault ["type", ""]) isEqualTo "INF")));
        };
        if ((_x getOrDefault ["group", grpNull]) isNotEqualTo _prey) then {continue};
        _weight = (_x getOrDefault ["power", 0]) max ([0, AIC_PURSUE_LEAST] select ((_x getOrDefault ["type", ""]) isEqualTo "INF"));
        // (one place for all of them: it is that of the one who was nearest to it)
        if (_t > _seen) then {
            private _known = (_x getOrDefault ["known", []]) select {_x in _targets || {(vehicle _x) in _targets}};
            private _near = _known apply {
                private _o = vehicle _x;
                private _i = _met findIf {alive (_x select 0) && {(vehicle (_x select 0)) isEqualTo _o}};
                [if (_i < 0) then {1e6} else {((_met select _i) select 2) distance2D _p}, _known find _x]
            };
            _near sort true;
            if (_near isNotEqualTo []) then {[vehicle (_known select ((_near select 0) select 1)), _t, [_p select 0, _p select 1, 0]] call _fnc_meet};
        };
    } forEach (_cmd getOrDefault ["knownEnemies", []]);

    // where he is: the newest sighting of one who is in here, or of any of them
    private _left = _met select {alive (_x select 0) && {!captive (_x select 0)}};
    _dead = _left isEqualTo [];
    private _in = _left select {((_x select 2) distance2D _pos) <= _radius + AIC_HUNT_OUT};
    private _him = objNull;
    private _newest = -1;
    {
        _x params ["_man", "_when", "_where"];
        if (_when > _newest) then {_newest = _when; _him = vehicle _man; _seen = _when; _at = _where};
    } forEach ([_in, _left] select (_in isEqualTo []));
    _why = switch (true) do {
        case (_dead): {"nobody of them is left"};
        case ((_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side): {"needed at the place itself"};
        case (_there + _weight > AIC_HUNT_WEAK): {"more of them come"};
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
    private _foot = _on select {isNull ([leader _x] call AIC_fnc_vehicleOf)};
    private _from = if (_foot isEqualTo []) then {-1} else {_at getDir leader (_foot select 0)};
    {
        private _g = _x;
        // (asked and done in one piece: another order may have come just now)
        isNil {
            if (_g call _fnc_on) then {
                private _r = _g call _fnc_rec;
                private _l = [_g, false] call AIC_fnc_groupLeader;
                if (isNull _l) exitWith {};
                // (a crew on its way back to its vehicle does not walk)
                private _v = [_l] call AIC_fnc_vehicleOf;
                private _walks = isNull _v;
                if (_walks) then {_v = _l};
                private _d = _v distance2D _at;
                if ((_r getOrDefault ["strength", 1]) < AIC_HUNT_WORN || {!_walks && {!canMove _v}} || {_walks && {(_r getOrDefault ["type", ""]) isNotEqualTo "INF"}}) exitWith {
                    _lost = true;
                    [_g, "lost too much"] call _fnc_home;
                };
                {[_g, "reveal", [_x, 2.5]] call AIC_fnc_do} forEach _fresh;
                private _to = +_at;
                private _how = "SAD";
                private _least = 50;
                if (_walks) then {
                    _how = "MOVE";
                    _least = 90;
                    // near enough for a launcher: they stay where they are and let him come, unless something stands between them
                    _to = switch (true) do {
                        case (_d > AIC_HUNT_SHOOT): {_at getPos [0.7 * AIC_HUNT_SHOOT, _at getDir _l]};
                        case (_d > AIC_HUNT_CLOSE && {([_l, "VIEW", _him] checkVisibility [eyePos _l, ATLToASL [_at select 0, _at select 1, 1.5]]) < 0.1}): {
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
// (in one piece: AIC_fnc_huntCycle may be adding a team)
isNil {
    if ((_was findIf _fnc_gone) >= 0) then {_lost = true};
    {[_x, _why] call _fnc_home; _x call _fnc_forget} forEach (_hunters select {!isNull _x});
    {_obj deleteAt _x} forEach ["hunters", "huntPrey", "huntType", "huntStart", "huntAsked"];
    if (!_dead) then {_obj set ["huntEnd", time]};
    if (_lost) then {_obj set ["huntLost", time]};
    true
};
