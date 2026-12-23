/*
 * Name: AIC_fnc_arrivalTime
 * Description:
 *   In how many seconds a group can be at a place, from where it is and with
 *   what it has now: on foot, in its own vehicle, or with the ride it is on
 *   (the vehicle comes to the pickup, the squad gets in, the ride to the drop,
 *   the rest on foot). The speeds are those of AIC_fnc_travelTime.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *   1: ARRAY   - position
 *
 * Returns:
 *   NUMBER - s, 1e6 for a group without a leader
 *
 * Example:
 *   private _s = [_rec, _stage] call AIC_fnc_arrivalTime;
 */

params [["_rec", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

private _leader = [_rec getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader;
if (isNull _leader || {count _pos < 2}) exitWith {1e6};
private _veh = _rec getOrDefault ["transportVeh", objNull];
private _drop = _rec getOrDefault ["dropPos", []];
if ((_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" || {isNull _veh} || {count _drop < 2}) exitWith {
    [_leader distance2D _pos, ["DRIVE", "FOOT"] select (isNull ([_leader] call AIC_fnc_vehicleOf))] call AIC_fnc_travelTime
};
private _how = ["DRIVE", "AIR"] select (_veh isKindOf "Air");
private _from = getPosATL _veh;
private _fetch = -1;
if ((_rec getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP") then {
    private _at = _rec getOrDefault ["pickupPos", _from];
    _fetch = _from distance2D _at;
    _from = _at;
};
([_from distance2D _drop, _how, _fetch] call AIC_fnc_travelTime) + ([_drop distance2D _pos, "FOOT"] call AIC_fnc_travelTime)
