/*
 * Name: AIC_fnc_repairStart
 * Description:
 *   The work on a vehicle begins (server; AIC_fnc_supplyCycle,
 *   AIC_fnc_resupplyCycle). With setting "baseLife" and a player near
 *   enough (AIC_fnc_lifeSeen) a repair is done by men: the crew of the
 *   repair truck and the vehicle's own, all but the gunners, kneel beside it
 *   (AIC_fnc_crewWatch), and it takes longer the worse the damage is
 *   (AIC_REPAIR_SLOW). Nobody gets out for fuel and ammunition, or while
 *   the men are busy; then it takes AIC_SUPPLY_WORK_TIME as before.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: OBJECT  - vehicle
 *   2: ARRAY   - what it gets: any of "repair", "fuel", "ammo"
 *   3: OBJECT  - (optional) the truck, default objNull (a service point)
 *
 * Returns:
 *   NUMBER - s the work takes
 *
 * Example:
 *   _rec set ["supplyWork", [_cmd, _veh, ["repair"], _truck] call AIC_fnc_repairStart];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]], ["_todo", [], [[]]], ["_truck", objNull, [objNull]]];

if (!isServer || {isNull _veh} || {!("repair" in _todo)} || {!([_cmd, getPosATL _veh] call AIC_fnc_lifeSeen)}) exitWith {AIC_SUPPLY_WORK_TIME};
private _bad = damage _veh;
if (!canMove _veh) then {_bad = _bad max AIC_REPAIR_LAME};
private _time = AIC_SUPPLY_WORK_TIME * (1 + AIC_REPAIR_SLOW * _bad);
private _crews = [];
if (_veh isKindOf "LandVehicle") then {_crews pushBack _veh};
if (alive _truck && {"repair" in ([_truck] call AIC_fnc_supplyRoles)} && {(_truck distance2D _veh) < 60}) then {_crews pushBack _truck};
private _hands = 0;
{
    private _v = _x;
    private _g = group (effectiveCommander _v);
    if (isNull _g || {!isNull (_g getVariable ["AIC_life", scriptNull])} || {((crew _v) findIf {isPlayer _x}) >= 0} || {(behaviour (leader _g)) isEqualTo "COMBAT"}
        || {((crew _v) findIf {alive _x && {_x isNotEqualTo (gunner _v)} && {(_v getCargoIndex _x) < 0}}) < 0}) then {continue};
    // (until the vehicle is whole: the cycle that repairs it may come a little later)
    _g setVariable ["AIC_life", [_cmd, _g, [_v], _time + AIC_CREW_WAIT, _g getVariable ["AIC_orderToken", 0], _veh] spawn AIC_fnc_crewWatch];
    _hands = _hands + 1;
} forEach _crews;
if (_hands == 0) then {AIC_SUPPLY_WORK_TIME} else {_time}
