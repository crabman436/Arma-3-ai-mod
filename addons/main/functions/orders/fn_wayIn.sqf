/*
 * Name: AIC_fnc_wayIn
 * Description:
 *   A likely way into a place for somebody coming from a direction: the
 *   road outside it that leads in best (its line points at the place, a big
 *   road before a track, near the straight line). Bridges and footpaths are
 *   left out. A little chance decides between equals, so the answer is not
 *   the same every time.
 *
 * Parameters:
 *   0: ARRAY  - centre of the place
 *   1: NUMBER - its radius
 *   2: ARRAY  - where they would come from
 *
 * Returns:
 *   ARRAY - [road position, direction of the road towards the place, width], or []
 *
 * Example:
 *   ([_pos, 300, _enemyPos] call AIC_fnc_wayIn) params [["_road", []], ["_dir", 0], ["_width", 6]];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_radius", 300, [0]], ["_from", [], [[]]]];

if (count _pos < 2 || {count _from < 2}) exitWith {[]};
private _dir = _pos getDir _from;
private _best = [];
private _bestScore = -1e9;
{
    private _d = _radius + _x;
    {
        private _off = _x;
        private _p = _pos getPos [_d, _dir + _off];
        {
            (getRoadInfo _x) params ["_type", "_width", "_foot", "", "", "", "_a", "_b", "_bridge"];
            if (_foot || {_bridge}) then {continue};
            private _r = getPosATL _x;
            private _in = _r getDir _pos;
            private _line = _a getDir _b;
            private _align = abs cos (_line - _in);
            if (_align < 0.7) then {continue};
            private _score = 2 * _align - 0.012 * (abs _off) + random 0.3
                + (switch (toUpperANSI _type) do {case "MAIN ROAD": {1}; case "ROAD": {0.8}; case "TRACK": {0.4}; default {0}});
            if (_score > _bestScore) then {
                _bestScore = _score;
                if (cos (_line - _in) < 0) then {_line = _line + 180};
                _best = [[_r select 0, _r select 1, 0], _line % 360, _width];
            };
        } forEach ((_p nearRoads 60) select [0, 8]);
    } forEach [0, 20, -20, 40, -40, 60, -60];
} forEach AIC_AMBUSH_OUT;

_best
