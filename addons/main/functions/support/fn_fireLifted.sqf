/*
 * Name: AIC_fnc_fireLifted
 * Description:
 *   Has the guns' fire on a point been lifted for our own infantry (setting
 *   "firePlan")? It has within the radius of a place we assault, once the
 *   assault is in GO and the guns have prepared it (assault "prepShot",
 *   AIC_fnc_supportCycle) or its first squad is near ("contactTime").
 *   Fire called for at GO or later ("prepTarget": the assault went in
 *   without preparation, or is stalling) opens the place again for
 *   AIC_PREP_FIRE_TIME s. Danger close is checked besides, not here.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - the point
 *
 * Returns:
 *   BOOL - true: no high explosive there now
 *
 * Example:
 *   if ([_cmd, _target] call AIC_fnc_fireLifted) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

if (count _cmd == 0 || {count _pos < 2} || {!(([_cmd, "firePlan"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
private _call = _cmd getOrDefault ["prepTarget", []];
private _open = count _call >= 2 && {(time - (_call select 1)) <= AIC_PREP_FIRE_TIME};
((values (_cmd getOrDefault ["assaults", createHashMap])) findIf {
    _x isEqualType createHashMap && {(_x getOrDefault ["state", ""]) isEqualTo "GO"}
    && {"prepShot" in _x || {(_x getOrDefault ["contactTime", -1]) >= 0}}
    && {
        private _at = _x getOrDefault ["pos", []];
        count _at >= 2
        && {(_at distance2D _pos) <= (([_cmd, _x getOrDefault ["id", ""]] call AIC_fnc_getObjective) getOrDefault ["radius", 300])}
        && {!(_open && {(_call select 1) >= (_x getOrDefault ["goTime", 0])} && {((_call select 0) distance2D _at) <= 50})}
    }
}) >= 0
