/*
 * Name: AIC_fnc_postsHeld
 * Description:
 *   How much a place would lose with this squad (setting "keepPosts"): the men who
 *   have a post there (AIC_fnc_garrisonBuildings: they stand at it, are on their way
 *   to it, or are off duty for a while), one at a static weapon counts AIC_POSTS_GUN
 *   times. 0 for a squad that is not on DEFEND: a patrol, one without a task.
 *   Of two squads of a place the one with less goes away first (AIC_fnc_allocateForces,
 *   AIC_fnc_garrisonCycle).
 *
 * Parameters:
 *   0: HASHMAP - group record
 *
 * Returns:
 *   NUMBER - men with a post, gunners counted more than once
 *
 * Example:
 *   private _held = [_rec] call AIC_fnc_postsHeld;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]]];

if ((_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND") exitWith {0};
// (stored as data, AIC_fnc_cacheGroup: every man in it but the leader)
private _cache = _rec getOrDefault ["cache", []];
if (_cache isNotEqualTo []) exitWith {[0, count _cache] select ((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)};
private _held = 0;
{
    if (!alive _x) then {continue};
    if (alive (_x getVariable ["AIC_gunnerOf", objNull])) then {_held = _held + AIC_POSTS_GUN; continue};
    if ((_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] || {(_x getVariable ["AIC_garrisonPos", []]) isNotEqualTo []} || {!isNil {_x getVariable "AIC_lifePost"}}) then {_held = _held + 1};
} forEach (units (_rec getOrDefault ["group", grpNull]));
_held
