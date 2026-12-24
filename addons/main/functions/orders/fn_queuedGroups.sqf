/*
 * Name: AIC_fnc_queuedGroups
 * Description:
 *   The groups whose planned order still waits in the commander's
 *   "orderQueue" (AIC_fnc_queueOrder, realism D), in one pass over the
 *   queue. A group in it is already promised to a job: the planner counts
 *   it as on that job (AIC_fnc_allocateForces), and the garrison and
 *   transport code leave it alone (AIC_fnc_garrisonCycle donors,
 *   AIC_fnc_findTransport candidates). Dropped entries (empty arrays left by
 *   AIC_fnc_queueOrder until the next AIC_fnc_drainOrders), dead and null
 *   groups are skipped. The queue holds at most one entry per group.
 *   A group that only waits until it is time to set out (AIC_fnc_setOutLater) can
 *   be left out: it is still at its post, for the garrison there, and a
 *   vehicle can take along a squad that attacks the same place.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: BOOL or ARRAY - (optional) leave out groups that wait to set out: true all
 *      of them, a position those that attack it; default false, none
 *
 * Returns:
 *   HASHMAP - hashValue group -> queue entry [dueTime, group, task, pos,
 *             objectiveId, force, taskTimeAtQueue, queueTime] (the entry
 *             itself, not a copy: read only)
 *
 * Example:
 *   private _queued = [_cmd] call AIC_fnc_queuedGroups;
 *   if ((hashValue _grp) in _queued) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_without", false, [false, []]]];

private _out = createHashMap;
if (count _cmd == 0) exitWith {_out};
private _queue = _cmd getOrDefault ["orderQueue", []];
if !(_queue isEqualType []) exitWith {_out};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
{
    if (_x isEqualType [] && {count _x >= 5}) then {
        private _g = _x select 1;
        if (_g isEqualType grpNull && {!isNull _g} && {({alive _x} count (units _g)) > 0}) then {
            private _wait = (_groupData getOrDefault [hashValue _g, createHashMap]) getOrDefault ["rideWait", []];
            // (its last element: AIC_fnc_setOutLater)
            private _later = count _wait > 5 && {(time - (_wait select 1)) < (3 * AIC_WAVE_RETRY + 30)};
            if (_later && {_without isEqualTo true || {_without isEqualType [] && {count _without >= 2} && {count (_x select 3) >= 2} && {((_x select 3) distance2D _without) < AIC_REISSUE_TOL_FIXED}}}) then {continue};
            _out set [hashValue _g, _x];
        };
    };
} forEach _queue;
_out
