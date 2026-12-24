/*
 * Name: AIC_fnc_letGo
 * Description:
 *   A group leaves command ("AIC_exclude", a player takes the lead, the
 *   commander is removed) while a script of its own leads it: an ambush, a
 *   lookout, a pursuit, an escort, the search of houses, mines being cleared,
 *   or armour that follows a squad. Those scripts hold on to the group's record, so its task
 *   is set to IDLE and "AIC_follow" is taken away, which ends them; and
 *   as no order follows, the men get up and are free to fire again.
 *   With the third argument (it does leave command) the men's posts and the watch over its vehicles are
 *   forgotten too and its task ends: the scripts that bring men to their posts
 *   (AIC_fnc_postWatch), give them their hours off (AIC_fnc_lifeWatch) or see
 *   to vehicles (AIC_fnc_vehiclePostWatch) went on for minutes and took a
 *   player's men away from him. Called by AIC_fnc_registerGroups and
 *   AIC_fnc_removeCommander.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *   1: GROUP   - group
 *   2: BOOL    - (optional) it leaves command, default false
 *
 * Returns:
 *   BOOL - true when such a script led it
 *
 * Example:
 *   [_rec, _group, true] call AIC_fnc_letGo;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_leaves", false, [false]]];

private _follows = !isNull _group && {(_group getVariable ["AIC_follow", []]) isNotEqualTo []};
if (_follows) then {_group setVariable ["AIC_follow", nil]};
if (_leaves && {!isNull _group} && {((units _group) findIf {alive _x}) >= 0}) then {
    _group setVariable ["AIC_vehWatch", nil];
    // (a player gets men who stand as they like and come with him; without one they stay at their windows. On another
    // machine a halt is forgotten with the change of owner, and he may have sent them somewhere already)
    private _his = ((units _group) findIf {isPlayer _x}) >= 0;
    private _leads = isPlayer (leader _group);
    {
        private _man = _x;
        if (_his && {alive _man} && {!isPlayer _man} && {isNull objectParent _man}) then {
            if ((_man getVariable ["AIC_garrisonStance", ""]) isNotEqualTo "") then {[_man, "setUnitPos", "AUTO"] call AIC_fnc_do};
            if (_leads && {local _man} && {(_man getVariable ["AIC_garrisonPos", _man getVariable ["AIC_garrisonSpot", []]]) isNotEqualTo []}) then {
                [[_man], "doFollow", leader _group] call AIC_fnc_do;
            };
        };
        {_man setVariable [_x, nil]} forEach ["AIC_garrisonPos", "AIC_buildingPos", "AIC_garrisonStance", "AIC_garrisonRetry", "AIC_garrisonHalt", "AIC_garrisonMoves", "AIC_garrisonSpot", "AIC_sentry"];
    } forEach (units _group);
    if (!((_rec getOrDefault ["task", ""]) in ["AMBUSH", "LOOKOUT", "STAFF", "PURSUE", "ESCORT", "SEARCH", "CLEAR"])) then {_rec set ["task", "IDLE"]};
};
if !((_rec getOrDefault ["task", ""]) in ["AMBUSH", "LOOKOUT", "STAFF", "PURSUE", "ESCORT", "SEARCH", "CLEAR"]) exitWith {_follows};
_rec set ["task", "IDLE"];
if (isNull _group) exitWith {true};
// (nor a man a Zeus controls himself)
private _zeus = call AIC_fnc_zeusMen;
private _men = (units _group) select {alive _x && {!isPlayer _x} && {!(_x in _zeus)}};
if (_men isEqualTo []) exitWith {true};
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
{
    // (and the engineer of an ambush lays no more mines: AIC_fnc_layMines)
    _x setVariable ["AIC_laying", nil];
    _x setVariable ["AIC_ambushPos", nil];
    if (isNull objectParent _x) then {[_x, "batch", [["setUnitPos", "AUTO"], ["doWatch", objNull], ["doFollow", leader _group]]] call AIC_fnc_do};
} forEach _men;
true
