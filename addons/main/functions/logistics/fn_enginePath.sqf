/*
 * Name: AIC_fnc_enginePath
 * Description:
 *   The way the engine takes for a vehicle from one place to another
 *   (calculatePath). Takes seconds, AIC_ROUTE_WAIT at most: only from a
 *   script that can wait (AIC_fnc_safeRoute, AIC_fnc_roadLine). Now and then
 *   it gives no answer, or a way that ends somewhere else, to a question it
 *   answers the next time (the first one after the start of a mission): with
 *   more than one try it is asked again.
 *
 * Parameters:
 *   0: ARRAY - from
 *   1: ARRAY - to
 *   2: NUMBER - (optional) how many times it is asked at most, default 1
 *
 * Returns:
 *   ARRAY - positions, 100 m apart at most ([]: no way, or none that ends there)
 *
 * Example:
 *   private _path = [_from, _to] call AIC_fnc_enginePath;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_from", [], [[]]], ["_to", [], [[]]], ["_tries", 1, [0]]];

if (!canSuspend || {count _from < 2} || {count _to < 2}) exitWith {[]};
private _path = [];
for "_try" from 1 to (_tries max 1) do {
    if (_try > 1) then {sleep 1};
    private _box = [[]];
    private _agent = calculatePath ["wheeled_APC", "SAFE", _from, _to];
    if (isNull _agent) then {continue};
    _agent setVariable ["AIC_path", _box];
    // (it is told twice, the second time with little more than the end)
    _agent addEventHandler ["PathCalculated", {
        params ["_agent", "_path"];
        private _box = _agent getVariable ["AIC_path", [[]]];
        if (count _path > count (_box select 0)) then {_box set [0, _path]};
    }];
    private _until = time + AIC_ROUTE_WAIT;
    waitUntil {sleep 0.25; (_box select 0) isNotEqualTo [] || {time > _until}};
    _path = _box select 0;
    // (a way that ends somewhere else is none)
    if (count _path >= 2 && {((_path select -1) distance2D _to) <= 150}) then {break};
    _path = [];
};
if (_path isEqualTo []) exitWith {[]};
// (a straight stretch has few points)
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
