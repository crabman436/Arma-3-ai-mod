/*
 * Name: AIC_fnc_orderAgain
 * Description:
 *   Puts an ATTACK order that a group cannot carry out yet back into the
 *   commander's "orderQueue": it is given again in AIC_WAVE_RETRY s
 *   (AIC_fnc_drainOrders, which drops it when the plan changes), and the group
 *   goes on with what it does until then. The assault counts it as on its way
 *   (AIC_fnc_assaultCycle). For AIC_fnc_waitForRide and AIC_fnc_setOutLater.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *   2: ARRAY   - objective position
 *   3: STRING  - objective id
 *   4: NUMBER  - time it began to wait
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_cmd, _group, _pos, _objective, _since] call AIC_fnc_orderAgain;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]],
    ["_since", 0, [0]]
];

private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _queue = _cmd getOrDefault ["orderQueue", []];
if !(_queue isEqualType []) then {_queue = []};
// (one entry per group)
_queue = _queue select {(_x param [1, grpNull]) isNotEqualTo _group};
private _stamp = _rec getOrDefault ["taskTime", -1];
if !(_stamp isEqualType 0) then {_stamp = -1};
_queue pushBack [time + AIC_WAVE_RETRY, _group, "ATTACK", [_pos select 0, _pos select 1, 0], _objective, false, _stamp, _since];
_cmd set ["orderQueue", _queue];
_cmd deleteAt "orderQueueIndex";
