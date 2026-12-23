/*
 * Name: AIC_fnc_postReach
 * Description:
 *   How high men get in a building. Many roofs and upper floors have
 *   positions, but no way up the AI can walk; whoever is sent there stands
 *   below or goes back to his squad. With a second parameter a man has just
 *   failed to get to that position: from a metre below it on nobody is sent
 *   there any more, except up to where somebody has got in the same building.
 *   Two buildings of one kind (typeOf) speak for all of that kind, except up
 *   to where somebody has got in one of them. Heights are above the foot of
 *   the building: on a slope its ground floor may be 3 m above the ground
 *   beside it. AIC_ns key "postReach": building hash -> height, building class
 *   -> [[building hash, height], ...], either with a "+" -> how high men got.
 *
 * Parameters:
 *   0: OBJECT - building
 *   1: ARRAY  - (optional) the position (ATL) nobody got to, default [] (only
 *               ask). Less than AIC_POST_REACH_MIN up it says nothing (a
 *               locked door, somebody in the way)
 *   2: BOOL   - (optional) true: somebody has got to it, default false
 *
 * Returns:
 *   NUMBER - positions from this height on are out of reach (1e6: none known)
 *
 * Example:
 *   private _top = [_house] call AIC_fnc_postReach;
 *   [_house, _position] call AIC_fnc_postReach;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_building", objNull, [objNull]], ["_pos", [], [[]]], ["_reached", false, [false]]];

if (isNull _building || {isNil "AIC_ns"}) exitWith {1e6};
private _known = AIC_ns getOrDefault ["postReach", createHashMap, true];
private _key = hashValue _building;
private _class = typeOf _building;
private _height = if (_pos isEqualTo []) then {-1} else {((AGLToASL _pos) select 2) - ((getPosASL _building) select 2)};
if (_height >= AIC_POST_REACH_MIN) then {
    if (_reached) exitWith {
        {_known set [_x + "+", _height max (_known getOrDefault [_x + "+", -1])]} forEach [_key, _class];
    };
    private _limit = (_height - 1) min (_known getOrDefault [_key, 1e6]);
    _known set [_key, _limit];
    if (_class isNotEqualTo "") then {
        private _same = (_known getOrDefault [_class, []]) select {(_x select 0) isNotEqualTo _key};
        _same pushBack [_key, _limit];
        _known set [_class, _same];
    };
};
private _same = _known getOrDefault [_class, []];
((_known getOrDefault [_key, 1e6]) max ((_known getOrDefault [_key + "+", -1]) + 0.5))
min (if (count _same >= 2) then {(selectMax (_same apply {_x select 1})) max ((_known getOrDefault [_class + "+", -1]) + 0.5)} else {1e6})
