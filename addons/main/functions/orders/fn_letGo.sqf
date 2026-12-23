/*
 * Name: AIC_fnc_letGo
 * Description:
 *   A group leaves command ("AIC_exclude", a player takes the lead, the
 *   commander is removed) while a script of its own leads it: an ambush, a
 *   lookout, a pursuit, an escort, the search of houses, mines being cleared,
 *   or armour that follows a squad. Those scripts hold on to the group's record, so its task
 *   is set to IDLE and "AIC_follow" is taken away, which ends them; and
 *   as no order follows, the men get up and are free to fire again.
 *   Called by AIC_fnc_registerGroups and AIC_fnc_removeCommander.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *   1: GROUP   - group
 *
 * Returns:
 *   BOOL - true when such a script led it
 *
 * Example:
 *   [_rec, _group] call AIC_fnc_letGo;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

private _follows = !isNull _group && {(_group getVariable ["AIC_follow", []]) isNotEqualTo []};
if (_follows) then {_group setVariable ["AIC_follow", nil]};
if !((_rec getOrDefault ["task", ""]) in ["AMBUSH", "LOOKOUT", "STAFF", "PURSUE", "ESCORT", "SEARCH", "CLEAR"]) exitWith {_follows};
_rec set ["task", "IDLE"];
if (isNull _group) exitWith {true};
private _men = (units _group) select {alive _x && {!isPlayer _x}};
if (_men isEqualTo []) exitWith {true};
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
{
    if (isNull objectParent _x) then {[_x, "batch", [["setUnitPos", "AUTO"], ["doWatch", objNull], ["doFollow", leader _group]]] call AIC_fnc_do};
} forEach _men;
true
