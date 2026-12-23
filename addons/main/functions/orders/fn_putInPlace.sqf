/*
 * Name: AIC_fnc_putInPlace
 * Description:
 *   Puts the men of a squad where they are to lie in wait or keep watch,
 *   instead of letting them walk there: for what a side has out when its
 *   commander starts (AIC_fnc_readyStart). Not when a player could see them
 *   go or appear (AIC_fnc_unseen), an enemy is within AIC_READY_CLEAR m of
 *   the place, or one of them is in a vehicle, a player or on another
 *   machine: then they walk.
 *
 * Parameters:
 *   0: GROUP - the squad
 *   1: ARRAY - a position for each living man, in the order of the group
 *   2: ARRAY - where they look
 *
 * Returns:
 *   BOOL - they are there
 *
 * Example:
 *   [_team, _places, _road] call AIC_fnc_putInPlace;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_places", [], [[]]], ["_look", [], [[]]]];

private _men = (units _group) select {alive _x};
if (_men isEqualTo [] || {count _places < count _men} || {count _look < 2}) exitWith {false};
if ((_men findIf {!local _x || {isPlayer _x} || {!isNull objectParent _x} || {(_x getVariable ["AIC_down", -1]) >= 0}}) >= 0) exitWith {false};
if ([side _group, _places select 0, AIC_READY_CLEAR] call AIC_fnc_enemyWithin) exitWith {false};
if !([(_men apply {getPosATL _x}) + _places] call AIC_fnc_unseen) exitWith {false};
{
    private _p = _places select _forEachIndex;
    // (not into a tree or a rock)
    private _free = _p findEmptyPosition [0, 6, typeOf _x];
    if (_free isNotEqualTo [] && {!surfaceIsWater _free}) then {_p = _free};
    _x setPosATL [_p select 0, _p select 1, 0];
    _x setDir (_p getDir _look);
} forEach _men;

true
