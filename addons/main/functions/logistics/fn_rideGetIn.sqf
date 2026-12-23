/*
 * Name: AIC_fnc_rideGetIn
 * Description:
 *   The squads of a ride that wait beside its pickup get in. A driver or
 *   pilot stops where he is (a helicopter lands, on the nearest pad if there
 *   is one) as soon as men are ordered into his vehicle: AIC_fnc_orderTransport
 *   and AIC_fnc_joinRide therefore only send them to the pickup (record
 *   "getInWait"), and this is called once the vehicle is there. With a
 *   position it moves their waiting place instead (the pickup was moved).
 *
 * Parameters:
 *   0: HASHMAP - commander groupData
 *   1: HASHMAP - transport record
 *   2: OBJECT  - vehicle
 *   3: ARRAY   - (optional) new pickup position, default [] = get in
 *
 * Returns:
 *   NUMBER - squads that were waiting
 *
 * Example:
 *   [_groupData, _tRec, _veh] call AIC_fnc_rideGetIn;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_groupData", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]], ["_newPos", [], [[]]]];

if (!isServer || {isNull _veh} || {count _tRec == 0}) exitWith {0};
private _tGroup = _tRec getOrDefault ["group", grpNull];
private _n = 0;
{
    if (!(_x isEqualType grpNull) || {isNull _x}) then {continue};
    private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
    if (!((_rec getOrDefault ["getInWait", false]) isEqualTo true) || {(_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED"}
        || {(_rec getOrDefault ["transport", grpNull]) isNotEqualTo _tGroup}) then {continue};
    _n = _n + 1;
    private _i = _rec getOrDefault ["wpGetIn", -1];
    private _hasWp = _i >= 0 && {_i < count (waypoints _x)};
    if (_newPos isEqualTo []) then {
        _rec set ["getInWait", false];
        // (TR UNLOAD only unloads groups the vehicle was added to)
        [_x, "addVehicle", _veh] call AIC_fnc_do;
        if (_hasWp) then {
            [_x, _i] setWaypointType "GETIN";
            [_x, _i] setWaypointStatements ["true", ""];
            [_x, _i] waypointAttachVehicle _veh;
        };
    } else {
        if (_hasWp) then {
            [_x, _i] setWaypointPosition [_newPos getPos [[AIC_PICKUP_WAIT_ROAD, AIC_PICKUP_WAIT] select (_veh isKindOf "Air"), _newPos getDir (leader _x)], 0];
        };
    };
    if (_hasWp) then {[_x, "setCurrentWaypoint", [_x, _i]] call AIC_fnc_do};
} forEach ([_tRec getOrDefault ["transport", grpNull]] + (_tRec getOrDefault ["riders", []]));
_n
