/*
 * Name: AIC_fnc_heliService
 * Description:
 *   Repairs, refuels and rearms helicopters that stand at a base of ours and
 *   have no supply truck to come to them (server; once per commander cycle,
 *   called by AIC_fnc_rearmCycle): after AIC_TURNAROUND_TIME s, as planes at
 *   an airfield are. With a truck near they wait for it, AIC_TURNAROUND_TRUCK
 *   s at most (AIC_fnc_supplyCycle).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - helicopters served
 *
 * Example:
 *   [_cmd] call AIC_fnc_heliService;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _served = 0;
{
    private _rec = _x;
    if !(_rec isEqualType createHashMap && {(_rec getOrDefault ["type", ""]) isEqualTo "HELI"}) then {continue};
    private _grp = _rec getOrDefault ["group", grpNull];
    private _l = [_grp, false] call AIC_fnc_groupLeader;
    private _v = if (isNull _l) then {objNull} else {objectParent _l};
    if (isNull _v || {!alive _v} || {!(_v isKindOf "Helicopter")} || {!isTouchingGround _v} || {(abs (speed _v)) > 2}
        || {!((_rec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND"])} || {((crew _v) findIf {isPlayer _x}) >= 0}) then {
        _rec deleteAt "serviceSince";
        continue;
    };
    private _needs = [_v] call AIC_fnc_vehicleNeeds;
    private _base = if (_needs isEqualTo []) then {createHashMap} else {[_cmd, [_cmd, getPosATL _v] call AIC_fnc_nearestBase] call AIC_fnc_getObjective};
    // (its park is up to 150 m from the middle of a small base: AIC_fnc_parkSlot)
    if (count _base == 0 || {(_v distance2D (_base get "pos")) > ((1.5 * (_base getOrDefault ["radius", 300])) max 200)}) then {
        _rec deleteAt "serviceSince";
        continue;
    };
    private _since = _rec getOrDefault ["serviceSince", time, true];
    if ((time - _since) < AIC_TURNAROUND_TIME) then {continue};
    if ((time - _since) < AIC_TURNAROUND_TRUCK && {[_cmd, getPosATL _v, _needs] call AIC_fnc_supplyTruckNear}) then {continue};
    [_v, _needs] call AIC_fnc_serviceVehicle;
    _rec deleteAt "serviceSince";
    _served = _served + 1;
    ["%1: %2 (%3) has been seen to at its base (%4)", [_cmd getOrDefault ["side", sideUnknown], groupId _grp, typeOf _v, _needs]] call AIC_fnc_log;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

_served
