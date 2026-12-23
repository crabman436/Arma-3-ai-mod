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
 *   (AIC_fnc_unseen), nor where somebody stands or drives. Every
 *   AIC_READY_AGAIN s what was in sight or taken is looked at again, a place
 *   an enemy has come near to is no longer one of them, and what is left at
 *   the end is built as anywhere else. All places held then, also those with an
 *   enemy near, share the objects (AIC_fnc_fortShares). Commander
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
private _held = ((_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap}) select {
    private _pos = _x getOrDefault ["pos", []];
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {_pos isEqualType []} && {count _pos >= 2}
};
private _places = _held select {!([_side, _x get "pos", AIC_READY_ENEMY] call AIC_fnc_enemyWithin)};
{_x set ["readyUntil", _until]} forEach _places;
private _dig = ([_cmd, "fortifyObjectives"] call AIC_fnc_getSetting) isEqualTo true;
if (_dig) then {[_cmd, _held] call AIC_fnc_fortShares};
if (_places isEqualTo []) exitWith {0};

[_cmd, _side, _places, _until, _dig] spawn {
    params ["_cmd", "_side", "_places", "_until", "_dig"];
    private _stats = [0, 0, 0, 0];
    _cmd set ["readyStats", _stats];
    // (the first plan is out by then: the garrisons know where they belong)
    sleep 1;
    private _start = time;
    private _last = time;
    private _ask = time + AIC_READY_AGAIN;
    while {time < _until && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
        // (nothing more of itself where the enemy has come)
        if (time > _ask) then {
            _ask = time + AIC_READY_AGAIN;
            {if ("readyUntil" in _x && {[_side, _x get "pos", AIC_READY_ENEMY] call AIC_fnc_enemyWithin}) then {_x deleteAt "readyUntil"}} forEach _places;
        };
        if (!_dig) then {sleep AIC_READY_AGAIN; continue};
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
        // (on until the end, also with everything built: teams and mines may still be to come)
        sleep AIC_READY_AGAIN;
        {(_x getOrDefault ["fort", createHashMap]) deleteAt "look"} forEach _places;
    };
    if (!_dig) exitWith {};
    ["%1: %2 places are ready from the start: %3 objects in %4 s, %5 ms a step (%6 at most)", [
        _cmd getOrDefault ["side", sideUnknown], count _places, _stats select 0, round (_last - _start),
        ((_stats select 2) / ((_stats select 1) max 1)) toFixed 1, (_stats select 3) toFixed 1
    ]] call AIC_fnc_log;
};

count _places
