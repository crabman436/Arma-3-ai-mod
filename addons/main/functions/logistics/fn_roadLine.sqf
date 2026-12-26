/*
 * Name: AIC_fnc_roadLine
 * Description:
 *   The road that is driven from one place to another (server;
 *   AIC_fnc_convoyCycle, between two bases). Roads bend: what lies on this
 *   one can be more than a kilometre from the straight line. The engine is
 *   asked once (AIC_fnc_enginePath) by a script of its own (commander key
 *   "lineJob", one road at a time; not the one of AIC_fnc_safeRoute, which
 *   is busy for minutes when many vehicles set out), and its answer is kept
 *   (commander key "roadLines": key -> [positions, time]) and used by
 *   AIC_fnc_safeRoute as well. Where the engine knows no way the straight
 *   line has to do, and it is asked again after AIC_ROUTE_KEEP s.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - from
 *   2: ARRAY   - to
 *   3: BOOL    - (optional) ask the engine when the road is not known yet, default true
 *
 * Returns:
 *   ARRAY - positions, 100 m apart at most ([]: not known yet, ask again later)
 *
 * Example:
 *   private _road = [_cmd, _mainPos, _basePos] call AIC_fnc_roadLine;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]], ["_ask", true, [false]]];

if (!isServer || {count _cmd == 0} || {count _from < 2} || {count _to < 2}) exitWith {[]};
private _lines = _cmd getOrDefault ["roadLines", createHashMap, true];
// (the same squares of the map as in AIC_fnc_safeRoute)
private _key = str ([_from, _to] apply {[round ((_x select 0) / 250), round ((_x select 1) / 250)]});
(_lines getOrDefault [_key, [[], -1e6]]) params ["_road", "_at"];
if (_road isNotEqualTo []) exitWith {_road};
if ((time - _at) < AIC_ROUTE_KEEP) exitWith {
    private _d = _from distance2D _to;
    private _dir = _from getDir _to;
    private _n = (ceil (_d / 100)) max 1;
    private _line = [];
    for "_i" from 0 to _n do {_line pushBack (_from getPos [_d * _i / _n, _dir])};
    _line
};
if (_ask && {scriptDone (_cmd getOrDefault ["lineJob", scriptNull])}) then {
    _cmd set ["lineJob", [_lines, _key, +_from, +_to] spawn {
        params ["_lines", "_key", "_from", "_to"];
        private _road = [_from, _to, AIC_ROUTE_TRIES] call AIC_fnc_enginePath;
        _lines set [_key, [_road, time]];
    }];
};
[]
