/*
 * Name: AIC_fnc_lacksRide
 * Description:
 *   Does a squad march to its attack because no vehicle was free for it or its truck was
 *   lost, with none on its way to it yet (setting "walkFirst", AIC_fnc_waitForRide, record
 *   "rideLack")? Vehicles that become free are for such squads before they are for errands
 *   (AIC_fnc_ridesWanted) and for squads with a short way (AIC_fnc_longerWay). Not while
 *   AIC_fnc_ridesAhead would send none to it.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *
 * Returns:
 *   NUMBER - m it still has to go, 0 for one that lacks none
 *
 * Example:
 *   if ([_rec] call AIC_fnc_lacksRide > 0) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]]];

if (!("rideLack" in _rec) || {"rideMeet" in _rec} || {(_rec getOrDefault ["task", ""]) isNotEqualTo "ATTACK"}
    || {(["aheadTried", "rideAbortTime"] findIf {(time - (_rec getOrDefault [_x, -1e6])) < AIC_RIDE_ABORT_COOLDOWN}) >= 0}) exitWith {0};
private _group = _rec getOrDefault ["group", grpNull];
private _leader = [_group, false] call AIC_fnc_groupLeader;
private _to = _rec getOrDefault [["taskPos", "stagePos"] select ((_rec getOrDefault ["staged", false]) isEqualTo true), []];
if (isNull _leader || {!isNull objectParent _leader} || {!(_group getVariable ["AIC_marching", false])} || {count _to < 2}) exitWith {0};
private _left = _leader distance2D _to;
[0, _left] select (_left > AIC_AHEAD_LEFT)
