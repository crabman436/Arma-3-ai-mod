/*
 * Name: AIC_fnc_nearestOwn
 * Description:
 *   How near own or allied troops are to a place that is to be struck from
 *   the air: men, crewed vehicles and boats, and crewed aircraft at most 50 m
 *   up. Everybody counts, also men who are under nobody's command here (a
 *   player's squad).
 *
 * Parameters:
 *   0: SIDE   - side
 *   1: ARRAY  - the place
 *   2: NUMBER - m looked at
 *   3: GROUP  - (optional) this group and what it sits in do not count: the
 *               aircraft that attack there
 *
 * Returns:
 *   NUMBER - m to the nearest of them, 1e6 when nobody is that near
 *
 * Example:
 *   if (([west, _target, 200] call AIC_fnc_nearestOwn) < 1e6) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_side", sideUnknown, [sideUnknown]], ["_pos", [], [[]]], ["_m", 200, [0]], ["_but", grpNull, [grpNull]]];

if (count _pos < 2) exitWith {1e6};
private _fnc_friendly = {
    params ["_s"];
    _s isEqualTo _side || {_s in [west, east, independent] && {(_side getFriend _s) >= AIC_HOSTILE_FRIEND}}
};
private _least = 1e6;
{
    private _own = if (_x isKindOf "CAManBase") then {
        alive _x && {isNull _but || {(group _x) isNotEqualTo _but}} && {[side group _x] call _fnc_friendly}
    } else {
        !(_x isKindOf "Air" && {
            private _p = getPosASL _x;
            (if (surfaceIsWater _p) then {_p select 2} else {(getPosATL _x) select 2}) > 50
        })
        && {isNull _but || {((crew _x) findIf {(group _x) isEqualTo _but}) < 0}}
        && {((crew _x) findIf {alive _x && {[side group _x] call _fnc_friendly}}) >= 0}
    };
    if (_own) then {_least = _least min (_x distance2D _pos)};
} forEach ([_pos select 0, _pos select 1, 0] nearEntities [["CAManBase", "LandVehicle", "Ship", "StaticWeapon", "Air"], _m]);
_least
