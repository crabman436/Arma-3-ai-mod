/*
 * Name: AIC_fnc_resettle
 * Description:
 *   After a change of owner: the men of a finished infantry garrison go back
 *   to their spots and are stopped, turned and held there again
 *   (AIC_fnc_monitorGarrison). Whoever still stands there does not move.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *
 * Returns:
 *   BOOL - true when there was somebody to settle
 *
 * Example:
 *   [_cmd, _group] call AIC_fnc_resettle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (!isServer || {isNull _group}) exitWith {false};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
if ((_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND" || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"}
    || {!((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)} || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}) exitWith {false};
private _men = (units _group) select {
    alive _x && {!isPlayer _x} && {isNull objectParent _x} && {!(_x getVariable ["AIC_helping", false])}
    && {(_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo []} && {(_x getVariable ["AIC_garrisonPos", []]) isEqualTo []}
};
if (_men isEqualTo []) exitWith {false};
[_cmd, _group, false] call AIC_fnc_setGroupSim;
private _far = 0;
{
    private _man = _x;
    private _spot = _man getVariable "AIC_garrisonSpot";
    {_man setVariable _x} forEach [["AIC_garrisonPos", _spot], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]];
    private _d = (ASLToAGL getPosASL _man) distance _spot;
    if (_d > 2) then {[_man, "doMove", _spot] call AIC_fnc_do};
    _far = _far max _d;
} forEach _men;
{_rec set _x} forEach [["garrisonDone", false], ["garrisonTime", time], ["garrisonWalk", 90 + _far]];
true
