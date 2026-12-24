/*
 * Name: AIC_fnc_runSteps
 * Description:
 *   Runs the steps of a commander's cycle in time of its own (setting
 *   "cycleSlice"). All scheduled scripts of a mission together get about 3 ms
 *   a frame; with many of them a cycle waits for seconds. Here the steps run
 *   unscheduled from an "EachFrame" handler, one after the other in the
 *   sequence they are given: as many in a frame as fit into so many s, one at
 *   least. What a step took the time before tells whether it still fits. A step
 *   that can stop half-way (AIC_fnc_updateGroups, AIC_fnc_gatherIntel,
 *   AIC_fnc_drainOrders, AIC_fnc_tradeBlocks, AIC_fnc_monitorOrders, the orders of the plan) does
 *   so at _end, leaves where it was in _state and is called again in the next
 *   frame; every other one runs in one piece, however long it is. The caller waits until all are
 *   done; a commander removed meanwhile stops there. No step may sleep or wait. Nothing runs while the game is paused.
 *   When the handler is gone (another script has removed all of them) the rest
 *   runs in the caller, as without the setting.
 *   (After days of running the clock moves in steps longer than a slice: a step
 *   stops when it is past _end, not at it.)
 *   Commander key "cycleFrames": [frames, longest of them in s (work of the
 *   steps alone), its last step, s from the first step to the last, whether
 *   the caller had to finish it] of the cycle before, "stepTimes": HashMap step -> s of its longest piece then.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - steps, each [name, code]; the code sees _cmd, _end, _state,
 *                _infPlan and _fnc_order
 *   2: NUMBER  - s in a frame
 *   3: ARRAY   - _infPlan, the entries of the plan in the sequence of their
 *                orders (filled by a step)
 *   4: CODE    - _fnc_order, gives the order of one entry
 *
 * Returns:
 *   ARRAY - for each step [name, s it worked]
 *
 * Example:
 *   [_cmd, _steps, 0.005, _infPlan, _fnc_order] call AIC_fnc_runSteps;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_steps", [], [[]]], ["_own", 0.005, [0]], ["_infPlan", [], [[]]], ["_fnc_order", {}, [{}]]];

if (_steps isEqualTo []) exitWith {[]};

private _run = createHashMapFromArray [
    ["next", 0], ["state", []], ["done", false], ["seen", diag_tickTime], ["start", diag_tickTime],
    ["times", _steps apply {[_x select 0, 0]}], ["pieces", createHashMap], ["known", _cmd getOrDefault ["stepTimes", createHashMap]],
    ["frames", 0], ["longest", 0], ["last", ""], ["stopped", -1]
];

// one frame of it, at most until _end (0: all that is left)
private _fnc_frame = {
    params ["_cmd", "_steps", "_own", "_infPlan", "_fnc_order", "_run"];
    private _begin = diag_tickTime;
    private _end = [0, _begin + _own] select (_own > 0);
    private _state = _run get "state";
    private _times = _run get "times";
    private _pieces = _run get "pieces";
    private _known = _run get "known";
    private _step = _run get "next";
    private _name = "";
    private _did = 0;
    while {_step < count _steps} do {
        private _t = diag_tickTime;
        private _next = (_steps select _step) select 0;
        if (_own > 0 && {_did > 0} && {(_t + (_known getOrDefault [_next, 0])) > _end}) then {break};
        _name = _next;
        // (noted first: a step that ends with an error is not called for ever)
        _run set ["next", _step + 1];
        // (what a step left that ended with an error is not for the next one)
        if ((_run get "stopped") != _step) then {_state resize 0};
        call ((_steps select _step) select 1);
        _did = _did + 1;
        private _took = diag_tickTime - _t;
        private _e = _times select _step;
        _e set [1, (_e select 1) + _took];
        _pieces set [_name, (_pieces getOrDefault [_name, 0]) max _took];
        if (_state isNotEqualTo []) then {
            _run set ["next", _step];
            _run set ["stopped", _step];
            break
        };
        _step = _step + 1;
        // (after a piece of the cycle, as in the opening: the scripts its orders started have their turn)
        if (_own > 0 && {_name in ["allocateForces", "queue+drain", "garrisonCycle", "tradeBlocks"]}) then {break};
    };
    private _all = diag_tickTime - _begin;
    _run set ["frames", (_run get "frames") + 1];
    if (_all > (_run get "longest")) then {_run set ["longest", _all]; _run set ["last", _name]};
    if ((_run get "next") >= count _steps) then {
        _cmd set ["stepTimes", _pieces];
        _cmd set ["cycleFrames", [_run get "frames", _run get "longest", _run get "last", diag_tickTime - (_run get "start"), _own <= 0]];
        _run set ["done", true];
    };
};

private _eh = addMissionEventHandler ["EachFrame", {
    _thisArgs params ["_args", "_fnc_frame"];
    private _run = _args select 5;
    _run set ["seen", diag_tickTime];
    if (isGamePaused) exitWith {};
    // (AIC_fnc_removeCommander)
    if (((_args select 0) getOrDefault ["enabled", false]) isNotEqualTo true) then {_run set ["done", true]};
    if (_run get "done") exitWith {removeMissionEventHandler ["EachFrame", _thisEventHandler]};
    _args call _fnc_frame;
}, [[_cmd, _steps, _own, _infPlan, _fnc_order, _run], _fnc_frame]];

waitUntil {
    sleep 0.01;
    (_run get "done") || {(abs (diag_tickTime - (_run get "seen"))) > AIC_STEPS_LOST} // (a loaded game counts from 0 again)
};
if !(_run get "done") then {
    removeMissionEventHandler ["EachFrame", _eh];
    ["runSteps: %1 the handler for each frame is gone, the rest of the cycle runs without it", [_cmd getOrDefault ["side", sideUnknown]]] call AIC_fnc_log;
    [_cmd, _steps, 0, _infPlan, _fnc_order, _run] call _fnc_frame;
};

_run get "times"
