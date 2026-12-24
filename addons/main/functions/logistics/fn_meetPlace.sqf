/*
 * Name: AIC_fnc_meetPlace
 * Description:
 *   Where a truck meets a squad on the march (setting "walkFirst", AIC_fnc_sendAfter):
 *   the place on the straight line to its target where the squad is when the truck gets
 *   there, with the speeds of AIC_fnc_travelTime. No road is looked for.
 *
 * Parameters:
 *   0: OBJECT - the truck
 *   1: OBJECT - leader of the squad
 *   2: ARRAY  - where the squad goes
 *   3: NUMBER - (optional) not nearer to that than this many m (nor farther back than
 *               the squad is now), default 0
 *
 * Returns:
 *   ARRAY - position
 *
 * Example:
 *   private _p = [_truck, leader _group, _pos] call AIC_fnc_meetPlace;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_v", objNull, [objNull]], ["_leader", objNull, [objNull]], ["_to", [], [[]]], ["_keep", 0, [0]]];

private _at = getPosATL _leader;
if (isNull _v || {count _to < 2}) exitWith {_at};
private _dir = _at getDir _to;
private _most = ((_at distance2D _to) - _keep) max 0;
private _p = _at;
// (each round brings it nearer to the right place by more than half)
for "_i" from 1 to 5 do {
    _p = _at getPos [(AIC_TRAVEL_WALK * ([_v distance2D _p, "DRIVE"] call AIC_fnc_travelTime)) min _most, _dir];
};
_p
