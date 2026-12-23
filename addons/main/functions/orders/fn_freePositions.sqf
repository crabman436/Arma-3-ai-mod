/*
 * Name: AIC_fnc_freePositions
 * Description:
 *   The positions of a building (buildingPos) that nobody has taken
 *   (AIC_fnc_claimPos) and that men can get to (AIC_fnc_postReach).
 *
 * Parameters:
 *   0: OBJECT - building
 *
 * Returns:
 *   ARRAY - positions (ATL)
 *
 * Example:
 *   private _free = [_house] call AIC_fnc_freePositions;
 */

params [["_building", objNull, [objNull]]];

private _all = _building buildingPos -1;
if (_all isEqualTo []) exitWith {[]};
private _taken = ([_building] call AIC_fnc_claimPos) apply {_x select 0};
private _top = ([_building] call AIC_fnc_postReach) + ((getPosASL _building) select 2);
_all select {((_x select 0) != 0 || {(_x select 1) != 0}) && {((AGLToASL _x) select 2) < _top} && {!(_x in _taken)}}
