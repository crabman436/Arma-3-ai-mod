/*
 * Name: AIC_fnc_clearLz
 * Description:
 *   A landing spot with room for the helicopter's rotors and tail: no trees,
 *   buildings, masts or power lines within its radius plus AIC_LZ_CLEARANCE m
 *   (it comes down several metres beside its pad), no walls, fences, rocks and
 *   bushes within its radius, dry and level (a rotor touches the ground on a
 *   slope of 8 degrees). The spot itself, else the nearest one on rings 12 m
 *   apart; level ground first (5, then 8 degrees all over the rotor circle),
 *   then with bushes on it, then up to 13 degrees. The searches by terrain type
 *   before it (selectBestPlaces, findSafePos) only say that there are few trees
 *   about, and isFlatEmpty lets slopes of 14 degrees through at a limit of 8.
 *
 * Parameters:
 *   0: ARRAY  - position
 *   1: OBJECT - helicopter
 *   2: NUMBER - (optional) farthest shift in m, 0 = only test the spot, default 120
 *
 * Returns:
 *   ARRAY - [x, y, 0], [] when there is none
 *
 * Example:
 *   private _p = [_lz, _heli, 120] call AIC_fnc_clearLz;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_veh", objNull, [objNull]], ["_shift", 120, [0]]];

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
    // (cheapest test first)
    params ["_p", "_flat", "_low"];
    !surfaceIsWater _p
    && {((surfaceNormal _p) select 2) >= _flat}
    && {([0, 45, 90, 135, 180, 225, 270, 315] findIf {((surfaceNormal (_p getPos [_r * 0.8, _x])) select 2) < _flat}) < 0}
    && {(nearestTerrainObjects [_p, _tall, _r + AIC_LZ_CLEARANCE, false]) isEqualTo []}
    && {(nearestTerrainObjects [_p, _low, _r, false]) isEqualTo []}
    // what the mission or the fortifications put there
    && {((_p nearObjects ["Building", _r + AIC_LZ_CLEARANCE]) findIf {!(_x isKindOf "HeliH") && {!isObjectHidden _x} && {(((boundingBoxReal _x) select 1) select 2) > 0.7}}) < 0}
};
private _hard = ["WALL", "FENCE", "ROCK", "ROCKS"];
private _all = _hard + ["BUSH", "HIDE"];
private _c = [_pos select 0, _pos select 1, 0];
if (_shift <= 0) exitWith {[[], _c] select ([_c, cos 13, _hard] call _fnc_ok)};
private _found = [];
{
    _x params ["_flat", "_low"];
    if ([_c, _flat, _low] call _fnc_ok) exitWith {_found = _c};
    for "_d" from 12 to _shift step 12 do {
        private _step = 360 / ((round (6.28 * _d / 14)) max 6);
        for "_a" from 0 to 359 step _step do {
            private _q = _c getPos [_d, _a];
            _q = [_q select 0, _q select 1, 0];
            if ([_q, _flat, _low] call _fnc_ok) exitWith {_found = _q};
        };
        if (_found isNotEqualTo []) exitWith {};
    };
    if (_found isNotEqualTo []) exitWith {};
} forEach [[cos 5, _all], [cos 8, _all], [cos 8, _hard], [cos 13, _hard]];
_found
