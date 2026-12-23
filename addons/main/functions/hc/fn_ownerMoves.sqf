/*
 * Name: AIC_fnc_ownerMoves
 * Description:
 *   Is this group on its way to a headless client (AIC_fnc_hcBalance, until
 *   AIC_fnc_hcSettle has put it right there) or called home from one
 *   (AIC_fnc_callHome)? The engine takes seconds for it, and what is ordered
 *   in that time can be lost, men who join or leave can stay behind on the
 *   old machine. Whoever asks only once, or puts squads together, waits for the
 *   next cycle while this returns true.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *
 * Returns:
 *   BOOL - true while it changes its machine
 *
 * Example:
 *   if ([_rec] call AIC_fnc_ownerMoves) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]]];

private _group = _rec getOrDefault ["group", grpNull];
if (isNull _group) exitWith {false};
_group getVariable ["AIC_resettle", false] || {!local _group && {(_rec getOrDefault ["serverUntil", -1]) > time}}
