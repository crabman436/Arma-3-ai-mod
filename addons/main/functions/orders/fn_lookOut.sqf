/*
 * Name: AIC_fnc_lookOut
 * Description:
 *   Tells men on foot of a garrison where to look. A man in a building looks
 *   out where he can (unit variable "AIC_garrisonWatch", AIC_fnc_bestPost):
 *   towards the threat when he sees that way, within AIC_VIEW_SIDE degrees,
 *   else he keeps watching his own side of the house. Everybody else looks
 *   at the threat, or away from the centre without one.
 *
 * Parameters:
 *   0: ARRAY - men
 *   1: ARRAY - position of the threat, [] for none
 *   2: ARRAY - (optional) centre of the place, default []: without a threat
 *              men without a side of their own are left alone
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [units _group, _threatPos, _center] call AIC_fnc_lookOut;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_men", [], [[]]], ["_threatPos", [], [[]]], ["_center", [], [[]]]];

private _hasThreat = count _threatPos >= 2;
private _toThreat = [];
{
    private _own = _x getVariable ["AIC_garrisonWatch", -1];
    private _spot = _x getVariable ["AIC_buildingPos", []];
    private _building = _x getVariable ["AIC_building", objNull];
    // (nor for one who has stopped short of his window, stands below it or is still on his way)
    if (_own < 0 || {_spot isEqualTo []} || {isNull _building} || {((getPosATL _x) distance2D _spot) > 5} || {(abs (((getPosASL _x) select 2) - ((AGLToASL _spot) select 2))) > 2}) then {
        if (_hasThreat) then {_toThreat pushBack _x} else {
            if (count _center >= 2) then {[_x, "doWatch", _x getPos [200, _center getDir _x]] call AIC_fnc_do};
        };
        continue;
    };
    if (_hasThreat) then {
        private _side = _spot getDir _threatPos;
        private _dir = ([_building, _spot, _side] call AIC_fnc_postView) select 0;
        private _off = if (_dir < 0) then {180} else {abs (((_dir - _side + 540) % 360) - 180)};
        if (_off <= AIC_VIEW_SIDE) then {_own = _dir};
        // (in the open part of his view: at the threat itself)
        if (_off <= 180 / AIC_VIEW_DIRS) then {_own = -1};
    };
    if (_own < 0) then {_toThreat pushBack _x} else {[_x, "doWatch", _spot getPos [200, _own]] call AIC_fnc_do};
} forEach _men;
if (_toThreat isNotEqualTo []) then {[_toThreat, "doWatch", _threatPos] call AIC_fnc_do};
