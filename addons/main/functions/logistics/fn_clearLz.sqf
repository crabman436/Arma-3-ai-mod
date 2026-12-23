/*
 * Name: AIC_fnc_clearLz
 * Description:
 *   A landing spot with room for the helicopter's rotors and tail: no trees,
 *   buildings, masts or power lines within its radius plus AIC_LZ_CLEARANCE m
 *   (it comes down several metres beside its pad), no walls, fences or rocks
 *   within its radius, dry and level (up to 8 degrees, else up to 14). The spot
 *   itself, else the nearest one on rings 12 m apart. The searches by terrain type before it (selectBestPlaces,
 *   findSafePos) only say that there are few trees about.
 *
 * Parameters:
 *   0: ARRAY  - position
 *   1: OBJECT - helicopter
 *   2: NUMBER - (optional) farthest shift in m, 0 = only test the spot, default 120
 *   3: ARRAY  - (optional) positions to keep AIC_LZ_SEPARATION m from, default []
 *
 * Returns:
 *   ARRAY - [x, y, 0], [] when there is none
 *
 * Example:
 *   private _p = [_lz, _heli, 120] call AIC_fnc_clearLz;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_veh", objNull, [objNull]], ["_shift", 120, [0]], ["_busy", [], [[]]]];

if (count _pos < 2) exitWith {[]};
private _r = 9;
if (!isNull _veh) then {
    (boundingBoxReal _veh) params ["_lo", "_hi"];
    _r = ((((_hi select 1) max (_hi select 0)) max (-((_lo select 1) min (_lo select 0)))) max 7) min 16;
};
private _tall = [
    "TREE", "SMALL TREE", "BUILDING", "HOUSE", "CHURCH", "CHAPEL", "RUIN", "BUNKER", "FORTRESS", "FUELSTATION", "HOSPITAL",
    "LIGHTHOUSE", "STACK", "TRANSMITTER", "WATERTOWER", "VIEW-TOWER", "POWER LINES", "POWERSOLAR", "POWERWIND", "POWERWAVE"
];
private _fnc_ok = {
    params ["_p", "_grad"];
    !surfaceIsWater _p
    && {(_p isFlatEmpty [-1, -1, _grad, 10, 0, false, objNull]) isNotEqualTo []}
    && {(_busy findIf {(_x distance2D _p) < AIC_LZ_SEPARATION}) < 0}
    && {(nearestTerrainObjects [_p, _tall, _r + AIC_LZ_CLEARANCE, false]) isEqualTo []}
    && {(nearestTerrainObjects [_p, ["WALL", "FENCE", "ROCK", "ROCKS"], _r, false]) isEqualTo []}
    // what the mission or the fortifications put there
    && {((_p nearObjects ["Building", _r + AIC_LZ_CLEARANCE]) findIf {!(_x isKindOf "HeliH") && {!isObjectHidden _x} && {(((boundingBoxReal _x) select 1) select 2) > 0.7}}) < 0}
};
private _c = [_pos select 0, _pos select 1, 0];
if (_shift <= 0) exitWith {[[], _c] select ([_c, 0.25] call _fnc_ok)};
// level ground first (up to 8 degrees), a slope of up to 14 rather than nothing
private _found = [];
{
    private _grad = _x;
    if ([_c, _grad] call _fnc_ok) exitWith {_found = _c};
    for "_d" from 12 to _shift step 12 do {
        private _step = 360 / ((round (6.28 * _d / 14)) max 6);
        for "_a" from 0 to 359 step _step do {
            private _q = _c getPos [_d, _a];
            _q = [_q select 0, _q select 1, 0];
            if ([_q, _grad] call _fnc_ok) exitWith {_found = _q};
        };
        if (_found isNotEqualTo []) exitWith {};
    };
    if (_found isNotEqualTo []) exitWith {};
} forEach [0.14, 0.25];
_found
