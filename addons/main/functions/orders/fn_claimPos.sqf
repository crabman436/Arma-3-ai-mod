/*
 * Name: AIC_fnc_claimPos
 * Description:
 *   The positions of a building that are taken (building variable "AIC_claims",
 *   [[position, man], ...]), and takes one more. A claim holds while the man
 *   lives and still has the position (unit variable "AIC_buildingPos"). While
 *   a squad is stored (AIC_fnc_cacheGroup) its leader holds the positions of
 *   the men who are not there (his variable "AIC_storedPos"). Claims that no
 *   longer hold are dropped when a new one is made. Server only.
 *
 * Parameters:
 *   0: OBJECT - building
 *   1: OBJECT - (optional) the man who takes a position
 *   2: ARRAY  - (optional) the position, one of its buildingPos
 *
 * Returns:
 *   ARRAY - the claims that hold
 *
 * Example:
 *   private _taken = ([_house] call AIC_fnc_claimPos) apply {_x select 0};
 *   [_house, _man, _position] call AIC_fnc_claimPos;
 */

params [["_building", objNull, [objNull]], ["_man", objNull, [objNull]], ["_pos", [], [[]]]];

private _claims = (_building getVariable ["AIC_claims", []]) select {
    _x params ["_p", "_u"];
    alive _u && {(_u getVariable ["AIC_buildingPos", []]) isEqualTo _p || {_p in (_u getVariable ["AIC_storedPos", []])}}
};
if (!isNull _man) then {
    // (from one man to another: AIC_fnc_uncacheGroup)
    _claims = _claims select {(_x select 0) isNotEqualTo _pos};
    _claims pushBack [_pos, _man];
    _building setVariable ["AIC_claims", _claims];
};
_claims
