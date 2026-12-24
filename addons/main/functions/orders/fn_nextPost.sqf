/*
 * Name: AIC_fnc_nextPost
 * Description:
 *   A man of a garrison who cannot get to his position gets another one: the
 *   highest free one in the same building that can be reached
 *   (AIC_fnc_postReach learns from him; a man with a side to watch gets the
 *   best one for that, AIC_fnc_bestPost), else in one of the buildings around
 *   it, AIC_POST_MOVES times at most. After that, or when there is none, he
 *   stays where he is when that is near the building, else he goes to its
 *   wall. A man without a building (perimeter, a sentry in the open) keeps
 *   his position. Called by AIC_fnc_postWatch.
 *
 * Parameters:
 *   0: OBJECT - the man
 *
 * Returns:
 *   BOOL - true when he has another position
 *
 * Example:
 *   if !([_man] call AIC_fnc_nextPost) then {[[_man], "doStop"] call AIC_fnc_do};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_man", objNull, [objNull]]];

private _old = _man getVariable ["AIC_buildingPos", []];
private _building = _man getVariable ["AIC_building", objNull];
if (isNull _building || {_old isEqualTo []} || {(_man getVariable ["AIC_garrisonPos", []]) isNotEqualTo _old}) exitWith {false};
[_building, _old] call AIC_fnc_postReach;
private _moves = (_man getVariable ["AIC_garrisonMoves", 0]) + 1;
_man setVariable ["AIC_garrisonMoves", _moves];

private _found = false;
if (_moves <= AIC_POST_MOVES) then {
    private _houses = [_building] + (((nearestObjects [_building, ["House", "Building"], AIC_POST_NEXT, true]) - [_building]) select [0, 12]);
    {
        if (!alive _x) then {continue};
        private _free = ([_x] call AIC_fnc_freePositions) - [_old];
        if (_free isEqualTo []) then {continue};
        private _best = _free select 0;
        private _watch = _man getVariable ["AIC_garrisonWatch", -1];
        if (_watch >= 0) then {
            ([_x, _free, _watch] call AIC_fnc_bestPost) params ["_pos", "_dir"];
            _best = _pos;
            _watch = _dir;
        } else {
            {if ((_x select 2) > (_best select 2)) then {_best = _x}} forEach _free;
        };
        [_man, _x, _best, "UP", _watch] call AIC_fnc_takePost;
        _found = true;
        break;
    } forEach _houses;
};
if (!_found) then {
    private _pos = ASLToAGL getPosASL _man;
    if ((_man distance2D _building) > 25) then {
        private _box = boundingBoxReal _building;
        private _half = (((_box select 1) select 0) max ((_box select 1) select 1)) min 25;
        _pos = _building getPos [_half + 2, _building getDir _man];
        _pos = [_pos select 0, _pos select 1, 0];
        [_man, "doMove", _pos] call AIC_fnc_do;
    };
    {_man setVariable _x} forEach [
        ["AIC_garrisonPos", _pos], ["AIC_buildingPos", nil], ["AIC_building", nil], ["AIC_garrisonStance", "MIDDLE"],
        ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]
    ];
};
true
