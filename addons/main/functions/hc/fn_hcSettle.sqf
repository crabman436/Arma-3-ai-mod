/*
 * Name: AIC_fnc_hcSettle
 * Description:
 *   Finishes the hand-over of a group to a headless client. What was switched
 *   off or ordered man by man counts only on the machine it was given on, and
 *   the engine takes some seconds for the change: whatever is ordered
 *   meanwhile is lost too. As soon as the new owner has the group its march is
 *   switched on there again (AIC_fnc_setMarch: one taken off for the hand-over,
 *   group variable "AIC_marchResume", or one ordered on the way) and its
 *   garrison is settled (AIC_fnc_resettle). Once per hand-over (group variable
 *   "AIC_resettle", set by AIC_fnc_hcBalance; while it is set
 *   AIC_fnc_garrisonPath and AIC_fnc_holdVehicle hold nobody). Spawned with
 *   the new owner it waits for him, at most AIC_HC_ARRIVE s; the next call of
 *   AIC_fnc_hcBalance does what is then still open.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *   2: NUMBER  - (optional) the new owner to wait for (spawn), default -1: at
 *                once
 *
 * Returns:
 *   BOOL - true when it was done by this call
 *
 * Example:
 *   [_cmd, _group, _owner] spawn AIC_fnc_hcSettle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_owner", -1, [0]]];

if (!isServer || {isNull _group}) exitWith {false};
private _arrived = true;
if (_owner >= 0 && {canSuspend}) then {
    private _until = time + AIC_HC_ARRIVE;
    waitUntil {
        sleep 0.25;
        _arrived = !isNull _group && {groupOwner _group == _owner} && {((units _group) findIf {alive _x && {owner _x != _owner}}) < 0};
        _arrived || {isNull _group} || {time > _until}
    };
};
if (!_arrived) exitWith {false};
private _done = false;
isNil {
    if !(_group getVariable ["AIC_resettle", false]) exitWith {};
    _group setVariable ["AIC_resettle", nil];
    _done = true;
    if (_group getVariable ["AIC_marchResume", false]) then {
        [_group, true] call AIC_fnc_setMarch;
    } else {
        if (_group getVariable ["AIC_marching", false]) then {
            [_group, false] call AIC_fnc_setMarch;
            [_group, true] call AIC_fnc_setMarch;
        };
    };
    [_cmd, _group] call AIC_fnc_resettle;
};
_done
