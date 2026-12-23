/*
 * Name: AIC_fnc_carryMan
 * Description:
 *   A soldier carries a man who is down in a straight line towards a
 *   position (server, scheduled; AIC_fnc_treatMan), about 2.7 m a second,
 *   until he is there, something is in the way, one of them is hit or
 *   AIC_WOUND_CARRY_TIME s are over. The game has no AI order for that: the
 *   soldier's own movement is switched off and the carrying move played
 *   while he is turned towards the aim.
 *
 * Parameters:
 *   0: OBJECT - the soldier
 *   1: OBJECT - the man who is down
 *   2: ARRAY  - where to
 *
 * Returns:
 *   NUMBER - m carried
 *
 * Example:
 *   [_helper, _wounded, _roadPos] call AIC_fnc_carryMan;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_h", objNull, [objNull]], ["_u", objNull, [objNull]], ["_to", [], [[]]]];

if (!isServer || {!alive _h} || {!alive _u} || {count _to < 2}) exitWith {0};
private _from = getPosATL _h;
private _off = ["MOVE", "TARGET", "AUTOTARGET", "FSM", "ANIM"];
{[_h, "disableAI", _x] call AIC_fnc_do} forEach _off;
_u attachTo [_h, [0.2, 0.1, 0.1]];
[_h, "switchMove", "AcinPercMstpSrasWrflDnon"] call AIC_fnc_do;
private _t = time;
private _last = getPosATL _h;
waitUntil {
    [_h, "setDir", _h getDir _to] call AIC_fnc_do;
    [_h, "playMoveNow", "AcinPercMrunSrasWrflDf"] call AIC_fnc_do;
    sleep 1.5;
    private _stuck = (_h distance2D _last) < 1 && {(time - _t) > 4};
    _last = getPosATL _h;
    _stuck || {!alive _h} || {!alive _u} || {(_h getVariable ["AIC_down", -1]) >= 0} || {(_h distance2D _to) < 4} || {(time - _t) > AIC_WOUND_CARRY_TIME}
};
detach _u;
if (alive _u) then {
    private _p = getPosATL _u;
    _u setPosATL [_p select 0, _p select 1, (getPosATL _h) select 2];
};
if (alive _h) then {
    if ((_h getVariable ["AIC_down", -1]) < 0) then {[_h, "switchMove", "AmovPknlMstpSrasWrflDnon"] call AIC_fnc_do};
    {[_h, "enableAI", _x] call AIC_fnc_do} forEach _off;
};
_h distance2D _from
