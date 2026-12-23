/*
 * Name: AIC_fnc_footWay
 * Description:
 *   Does the straight way of a squad on foot lead past a place the commander
 *   knows an enemy holds (AIC_fnc_enemyPlaces), and which point leads round it?
 *   Only what he knows counts. Kept away from is AIC_FOOT_OFF m beyond the edge
 *   of a place, less when the way starts or ends nearer to it than that (an
 *   assembly area in front of it can be reached, by the side away from the
 *   place). The target itself is no danger, nor is a place the way starts or
 *   ends in. The point is beside one of the places in the way, both halves of
 *   the new way keep clear of all of them and of water, and it is the shortest
 *   of those tried (AIC_FOOT_SIDE), AIC_FOOT_LONGER times and AIC_FOOT_MORE m
 *   longer than the straight one at most. Geometry only: nothing is asked of
 *   the engine's path planning, and the answer is there at once.
 *   What the answers mean:
 *     "DIRECT" - nothing he knows of is in the way;
 *     "ROUND"  - go by way of the point;
 *     "NONE"   - a held place is in the way and no such point was found. A
 *                squad that is on its way already goes on as it was: straight,
 *                or by the point it had (AIC_fnc_walkRound); whoever plans
 *                should not send a single squad there.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - from
 *   2: ARRAY   - to
 *   3: STRING  - (optional) objective id of the target, default "" = none
 *   4: ARRAY   - (optional) the places, if somebody has asked for them already:
 *                [AIC_fnc_enemyPlaces with AIC_FOOT_OFF, without the target]
 *
 * Returns:
 *   ARRAY - [answer, point ([] without "ROUND"), length of the way in m (0 with "NONE")]
 *
 * Example:
 *   ([_cmd, getPosATL _leader, _pos, _objective] call AIC_fnc_footWay) params ["_answer", "_point"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]], ["_objective", "", [""]], ["_known", [], [[]]]];

if (count _from < 2 || {count _to < 2}) exitWith {["DIRECT", [], 0]};
private _straight = _from distance2D _to;
private _places = if (_known isEqualTo []) then {[_cmd, AIC_FOOT_OFF, _objective] call AIC_fnc_enemyPlaces} else {_known select 0};

// m between a place and the way from a to b
private _fnc_off = {
    params ["_a", "_b", "_c"];
    private _dx = (_b select 0) - (_a select 0);
    private _dy = (_b select 1) - (_a select 1);
    private _l = _dx * _dx + _dy * _dy;
    private _t = if (_l < 1) then {0} else {(((((_c select 0) - (_a select 0)) * _dx + ((_c select 1) - (_a select 1)) * _dy) / _l) max 0) min 1};
    _c distance2D [(_a select 0) + _t * _dx, (_a select 1) + _t * _dy]
};
private _fnc_clear = {
    params ["_a", "_b"];
    (_held findIf {([_a, _b, _x select 0] call _fnc_off) < (_x select 1)}) < 0
};

private _held = [];
{
    _x params ["_pos", "_keep"];
    private _near = (_pos distance2D _from) min (_pos distance2D _to);
    if (_near < _keep - AIC_FOOT_OFF) then {continue};
    _held pushBack [_pos, _keep min (0.8 * _near)];
} forEach _places;
private _inWay = _held select {([_from, _to, _x select 0] call _fnc_off) < (_x select 1)};
if (_inWay isEqualTo []) exitWith {["DIRECT", [], _straight]};

private _dir = _from getDir _to;
private _most = (AIC_FOOT_LONGER * _straight) min (_straight + AIC_FOOT_MORE);
private _tries = [];
{
    _x params ["_pos", "_keep"];
    {
        private _side = _x;
        {
            private _p = _pos getPos [_keep * _x, _dir + _side];
            private _m = (_from distance2D _p) + (_p distance2D _to);
            if (_m <= _most) then {_tries pushBack [_m, _p select 0, _p select 1]};
        } forEach AIC_FOOT_SIDE;
    } forEach [90, -90];
} forEach _inWay;
_tries sort true;
private _fnc_dry = {
    params ["_a", "_b"];
    private _n = ceil ((_a distance2D _b) / 100);
    private _wet = false;
    for "_i" from 1 to _n do {
        if (surfaceIsWater [(_a select 0) + ((_b select 0) - (_a select 0)) * _i / _n, (_a select 1) + ((_b select 1) - (_a select 1)) * _i / _n]) exitWith {_wet = true};
    };
    !_wet
};
private _i = _tries findIf {
    private _p = [_x select 1, _x select 2, 0];
    [_from, _p] call _fnc_clear && {[_p, _to] call _fnc_clear} && {[_from, _p] call _fnc_dry} && {[_p, _to] call _fnc_dry}
};
if (_i < 0) exitWith {["NONE", [], 0]};
(_tries select _i) params ["_m", "_px", "_py"];
["ROUND", [_px, _py, 0], _m]
