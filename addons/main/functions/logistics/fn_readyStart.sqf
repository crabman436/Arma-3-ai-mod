/*
 * Name: AIC_fnc_readyStart
 * Description:
 *   What a side holds when its commander starts is ready for a fight
 *   (setting "readyFromStart"; from the first cycle, the "opening"). Each
 *   such place without a living enemy within AIC_READY_ENEMY m gets the
 *   objective key "readyUntil", AIC_READY_TIME s from now. Until then
 *     - it is dug in at once, AIC_READY_STEP objects at a time with
 *       AIC_READY_PAUSE s between them (AIC_fnc_fortifyCycle), and the
 *       gunners are put into their guns;
 *     - its first ambush team, the mines and the lookouts are put where they
 *       belong (AIC_fnc_ambushCycle, AIC_fnc_lookoutCycle).
 *   Nothing appears or disappears where a player could see it
 *   (AIC_fnc_unseen). Every AIC_READY_AGAIN s what was in sight is looked at
 *   again, and what is left at the end is built as anywhere else. Commander
 *   key "readyStats": [objects, steps measured, ms in all, ms of the longest].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - places made ready
 *
 * Example:
 *   [_cmd] call AIC_fnc_readyStart;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "readyFromStart"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _until = time + AIC_READY_TIME;
private _places = ((_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap}) select {
    private _pos = _x getOrDefault ["pos", []];
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {_pos isEqualType []} && {count _pos >= 2} && {!([_side, _pos, AIC_READY_ENEMY] call AIC_fnc_enemyWithin)}
};
{_x set ["readyUntil", _until]} forEach _places;
if (_places isEqualTo [] || {!(([_cmd, "fortifyObjectives"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {count _places};

[_cmd, _places, _until] spawn {
    params ["_cmd", "_places", "_until"];
    private _stats = [0, 0, 0, 0];
    _cmd set ["readyStats", _stats];
    // (the first plan is out by then: the garrisons know where they belong)
    sleep 1;
    private _start = time;
    private _last = time;
    while {time < _until && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
        private _frame = diag_frameNo;
        private _t = diag_tickTime;
        private _made = [_cmd, true] call AIC_fnc_fortifyCycle;
        // (a step that ran on into the next frame, such as the plan of a place, tells nothing about its cost)
        if (_made > 0 && {diag_frameNo == _frame}) then {
            private _ms = (diag_tickTime - _t) * 1000;
            _stats set [1, (_stats select 1) + 1];
            _stats set [2, (_stats select 2) + _ms];
            _stats set [3, (_stats select 3) max _ms];
        };
        _stats set [0, (_stats select 0) + _made];
        if (_made > 0) then {_last = time; sleep AIC_READY_PAUSE; continue};
        if ((_places findIf {!((_x getOrDefault ["fort", createHashMap]) getOrDefault ["done", false])}) < 0) exitWith {};
        sleep AIC_READY_AGAIN;
        {(_x getOrDefault ["fort", createHashMap]) deleteAt "look"} forEach _places;
    };
    ["%1: %2 places are ready from the start: %3 objects in %4 s, %5 ms a step (%6 at most)", [
        _cmd getOrDefault ["side", sideUnknown], count _places, _stats select 0, round (_last - _start),
        ((_stats select 2) / ((_stats select 1) max 1)) toFixed 1, (_stats select 3) toFixed 1
    ]] call AIC_fnc_log;
};

count _places
