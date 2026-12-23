/*
 * Name: AIC_fnc_postsHeld
 * Description:
 *   What a place would lose with this squad (setting "keepPosts"): 0 nothing (it is not
 *   on DEFEND: a patrol, one without a task; or nobody in it has a post), 1 posts
 *   (AIC_fnc_garrisonBuildings: men who stand at theirs, are on their way to it, or are
 *   off duty for a while), 2 a man at a static weapon. Of two squads of a place the
 *   one with less goes away first (AIC_fnc_allocateForces, AIC_fnc_garrisonCycle). No
 *   count of men: a squad with three men left would go before a full one.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *   1: BOOL    - (optional) the share of its living men who have a post instead, default false
 *
 * Returns:
 *   NUMBER - 0, 1 or 2; with parameter 1 a share from 0 to 1
 *
 * Example:
 *   private _held = [_rec] call AIC_fnc_postsHeld;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]], ["_share", false, [false]]];

if ((_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND") exitWith {0};
// (stored as data, AIC_fnc_cacheGroup: nobody of it is at a static weapon)
private _cache = _rec getOrDefault ["cache", []];
if (_cache isNotEqualTo []) exitWith {parseNumber ((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)};
private _held = 0;
private _gun = false;
private _men = (units (_rec getOrDefault ["group", grpNull])) select {alive _x};
{
    if (alive (_x getVariable ["AIC_gunnerOf", objNull])) then {_gun = true; _held = _held + 1; continue};
    if ((_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] || {(_x getVariable ["AIC_garrisonPos", []]) isNotEqualTo []} || {!isNil {_x getVariable "AIC_lifePost"}}) then {_held = _held + 1};
} forEach _men;
if (_share) exitWith {_held / ((count _men) max 1)};
if (_gun) exitWith {2};
_held min 1
