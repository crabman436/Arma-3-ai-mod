/*
 * Name: AIC_fnc_safeRoute
 * Description:
 *   A way for vehicles round dangerous places (server; AIC_fnc_convoyCycle,
 *   AIC_fnc_safeRoads). The engine is
 *   asked for its way (calculatePath) by a script of its own, one at a time,
 *   because that takes seconds: first the direct one, then ways past a point
 *   to the left and to the right of the first danger on it, farther out each
 *   time (AIC_ROUTE_OUT). The shortest of a pair that keeps its distance
 *   from every danger and is not more than AIC_ROUTE_LONGER times as
 *   long as the direct one is taken. The answer is kept for AIC_ROUTE_KEEP s
 *   (commander key "routes"); other dangers are another question.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - from
 *   2: ARRAY   - to
 *   3: ARRAY   - dangers: positions to keep AIC_CONVOY_DANGER m away from,
 *                or [position, distance]
 *
 * Returns:
 *   ARRAY - [state, via, length]:
 *     ["WAIT", [], 0]     - ask again later,
 *     ["DIRECT", [], m]   - the direct way does not pass any of them,
 *     ["VIA", [pos], m]   - drive past that position,
 *     ["NONE", [pos, ...], m] - there is no such way; the direct one (m long)
 *                           is safe as far as the first position (none: []);
 *                           the others are the road back from there, for
 *                           AIC_ROAD_BACK m
 *
 * Example:
 *   ([_cmd, _from, _to, _dangers] call AIC_fnc_safeRoute) params ["_state", "_via", "_length"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]], ["_dangers", [], [[]]]];

if (!isServer || {count _cmd == 0} || {count _from < 2} || {count _to < 2}) exitWith {["NONE", [], 0]};
private _fnc_cell = {params ["_px", "_py"]; [round (_px / 250), round (_py / 250)]};
_dangers = _dangers apply {if ((_x select 0) isEqualType []) then {_x} else {[_x, AIC_CONVOY_DANGER]}};
private _cells = [];
{_cells pushBackUnique (((_x select 0) call _fnc_cell) + [round ((_x select 1) / 250)])} forEach _dangers;
_cells sort true;
private _key = str [_from call _fnc_cell, _to call _fnc_cell, _cells];
private _routes = _cmd getOrDefault ["routes", createHashMap, true];
private _known = _routes getOrDefault [_key, []];
if (_known isNotEqualTo [] && {(time - (_known select 3)) < AIC_ROUTE_KEEP}) exitWith {_known select [0, 3]};
// (one question at a time; a script that ended with an error is not waited for)
if !(scriptDone (_cmd getOrDefault ["routeJob", scriptNull])) exitWith {["WAIT", [], 0]};
{if ((time - ((_routes get _x) select 3)) > AIC_ROUTE_KEEP) then {_routes deleteAt _x}} forEach (keys _routes);

_cmd set ["routeJob", [_cmd, _from, _to, +_dangers, _routes, _key] spawn {
    params ["_cmd", "_from", "_to", "_dangers", "_routes", "_key"];
    // the engine's way, [] without one
    private _fnc_path = {
        params ["_a", "_b"];
        private _box = [[]];
        private _agent = calculatePath ["wheeled_APC", "SAFE", _a, _b];
        if (isNull _agent) exitWith {[]};
        _agent setVariable ["AIC_path", _box];
        // (it is told twice, the second time with little more than the end)
        _agent addEventHandler ["PathCalculated", {
            params ["_agent", "_path"];
            private _box = _agent getVariable ["AIC_path", [[]]];
            if (count _path > count (_box select 0)) then {_box set [0, _path]};
        }];
        private _until = time + AIC_ROUTE_WAIT;
        waitUntil {sleep 0.25; (_box select 0) isNotEqualTo [] || {time > _until}};
        private _path = _box select 0;
        // (a way that ends somewhere else is none)
        if (count _path < 2 || {((_path select -1) distance2D _b) > 150}) exitWith {[]};
        // (a straight stretch has few points: one every 100 m at least)
        private _all = [];
        {
            if (_all isNotEqualTo []) then {
                private _last = _all select -1;
                private _n = floor ((_last distance2D _x) / 100);
                for "_k" from 1 to _n do {_all pushBack (_last vectorAdd ((_x vectorDiff _last) vectorMultiply (_k / (_n + 1))))};
            };
            _all pushBack _x;
        } forEach _path;
        _all
    };
    private _fnc_length = {
        private _m = 0;
        private _last = [];
        {
            if (_last isNotEqualTo []) then {_m = _m + (_x distance2D _last)};
            _last = _x;
        } forEach _this;
        _m
    };
    // the first danger on it, -1 none (and the last point before it)
    private _before = [];
    private _fnc_danger = {
        private _hit = -1;
        _before = [];
        {
            private _p = _x;
            _hit = _dangers findIf {((_x select 0) distance2D _p) < (_x select 1)};
            if (_hit >= 0) exitWith {};
            _before = [_p select 0, _p select 1, 0];
        } forEach _this;
        _hit
    };
    private _answer = ["NONE", [], 0];
    private _direct = [_from, _to] call _fnc_path;
    if (_direct isNotEqualTo []) then {
        private _m = _direct call _fnc_length;
        private _hit = _direct call _fnc_danger;
        if (_hit < 0) exitWith {_answer = ["DIRECT", [], _m]};
        private _back = [];
        if (_before isNotEqualTo []) then {
            private _far = 0;
            private _last = _before;
            for "_i" from (_direct findIf {[_x select 0, _x select 1, 0] isEqualTo _before}) to 0 step -1 do {
                private _p = [(_direct select _i) select 0, (_direct select _i) select 1, 0];
                _far = _far + (_p distance2D _last);
                if (_far > AIC_ROAD_BACK) exitWith {};
                _back pushBack _p;
                _last = _p;
            };
        };
        _answer = ["NONE", _back, _m];
        (_dangers select _hit) params ["_spot", "_keep"];
        private _dir = _from getDir _to;
        {
            private _out = _x + ((_keep - AIC_CONVOY_DANGER) max 0);
            private _best = AIC_ROUTE_LONGER * _m;
            {
                private _via = [_spot getPos [_out, _dir + _x], 400] call AIC_fnc_roadPos;
                if ((_via nearRoads 20) isEqualTo [] || {surfaceIsWater _via} || {([_via] call _fnc_danger) >= 0}) then {continue};
                private _way = [_from, _via] call _fnc_path;
                if (_way isEqualTo [] || {(_way call _fnc_danger) >= 0}) then {continue};
                private _on = [_via, _to] call _fnc_path;
                if (_on isEqualTo [] || {(_on call _fnc_danger) >= 0}) then {continue};
                private _all = (_way call _fnc_length) + (_on call _fnc_length);
                if (_all < _best) then {_best = _all; _answer = ["VIA", [_via], _all]};
            } forEach [90, -90];
            if ((_answer select 0) isEqualTo "VIA") exitWith {};
        } forEach AIC_ROUTE_OUT;
    };
    _routes set [_key, _answer + [time]];
    ["%1: road from %2 to %3: %4 %5", [_cmd getOrDefault ["side", sideUnknown], mapGridPosition _from, mapGridPosition _to,
        _answer select 0, ((_answer select 1) select [0, 1]) apply {mapGridPosition _x}]] call AIC_fnc_log;
}];
["WAIT", [], 0]
