/*
 * Name: AIC_fnc_mayPatrol
 * Description:
 *   May one more squad of a place go on patrol? Setting "garrisonPatrols" = how many squads
 *   have to hold a place for each one that patrols round it: with 3 a place of three to seven squads
 *   has one patrol, one of eight has two. The first patrol goes out when two squads hold the
 *   place, whatever the number is; fewer than three squads all stay in.
 *   0: a patrol for each squad that holds it, from eight squads on one for three.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - squads that hold the place, without the one that is asked about
 *   2: NUMBER  - squads that patrol round it already
 *
 * Returns:
 *   BOOL - true when it may go
 *
 * Example:
 *   private _go = [_cmd, 3, 0] call AIC_fnc_mayPatrol; // true
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_hold", 0, [0]], ["_out", 0, [0]]];

private _per = [_cmd, "garrisonPatrols"] call AIC_fnc_getSetting;
if (_per <= 0) exitWith {_hold > _out * ([1, 3] select (_hold + _out >= 8))};
_hold >= 2 && {_out == 0 || {_hold >= _per * (_out + 1)}}
