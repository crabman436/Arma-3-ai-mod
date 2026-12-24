/*
 * Name: AIC_fnc_leaveBehind
 * Description:
 *   A vehicle goes without those of a squad who are not aboard (server;
 *   AIC_fnc_transportCycle). They become a group of their own with a record
 *   at once, so that they follow their squad's order on foot instead of
 *   idling home-less. The two share the squad's "initialSize" and "power"
 *   and are teams of one squad ("teamId", "rejoin") until AIC_fnc_teamCycle
 *   puts them together again (setting "dynamicSquads"): those left behind
 *   are not dead.
 *   The men aboard are not touched. A squad on a headless client stays there:
 *   called over to the server at this moment its men got out one after the
 *   other (a change of owner alone does not do that: t_hc_steps, 7). Only the
 *   men left behind come over to the server, which takes a moment; their
 *   record and order follow then (at most AIC_HC_ARRIVE s, squad's record
 *   "leftAt"). Whoever has not come by then is still in the squad, and the
 *   next call takes him.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - squad
 *   2: ARRAY   - its men who are not aboard
 *   3: GROUP   - group of the vehicle
 *
 * Returns:
 *   BOOL - false when no group could be made for them
 *
 * Example:
 *   [_cmd, _squad, _left, _truckGroup] call AIC_fnc_leaveBehind;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_left", [], [[]]], ["_carrier", grpNull, [grpNull]]];

private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
if (!isServer || {isNull _group} || {_left isEqualTo []} || {count _rec == 0}) exitWith {false};
// (on their way to the server already)
if ((time - (_rec getOrDefault ["leftAt", -1e6])) < AIC_HC_ARRIVE) exitWith {true};

private _all = {alive _x} count (units _group);
private _numbers = [_all, (_rec getOrDefault ["initialSize", _all]) max _all, _rec getOrDefault ["power", 0]];
private _here = (_left findIf {!local _x}) < 0;
{[_x, "unassignVehicle"] call AIC_fnc_do} forEach _left;
[_left, "orderGetIn", false] call AIC_fnc_do;
private _new = createGroup [_cmd getOrDefault ["side", side _group], false];
if (isNull _new) exitWith {false};
[_left, "joinSilent", _new] call AIC_fnc_do;

private _fnc_team = {
    params ["_cmd", "_group", "_rec", "_new", "_carrier", "_numbers"];
    _numbers params ["_all", "_initial", "_power"];
    private _n = {alive _x} count (units _new);
    _new deleteGroupWhenEmpty true;
    {_new setVariable [_x, _group getVariable [_x, false]]} forEach ["AIC_noDynSim", "AIC_noCache", "AIC_keep", "AIC_noHC", "AIC_hold"];
    private _holdPos = _group getVariable ["AIC_holdPos", []];
    if (_holdPos isNotEqualTo []) then {_new setVariable ["AIC_holdPos", +_holdPos]};
    private _r = [_new, _cmd] call AIC_fnc_newGroupRecord;
    _r set ["home", _rec getOrDefault ["home", ""]];
    _r set ["rideAbortTime", time];
    {if (_x in _rec) then {_r set [_x, _rec get _x]}} forEach ["morale", "leaderLost", "leaderLostTime", "brokenUntil", "brokenPos"];
    // each has its share of the numbers (as AIC_fnc_splitGroup)
    private _team = _rec getOrDefault ["teamId", 0];
    if (_team < 1 && {([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true}) then {
        _team = (_cmd getOrDefault ["teamCounter", 0]) + 1;
        _cmd set ["teamCounter", _team];
    };
    {
        _x params ["_one", "_size"];
        _one set ["initialSize", (round (_initial * _size / _all)) max _size];
        _one set ["power", _power * _size / _all];
        _one set ["strength", _rec getOrDefault ["strength", 1]];
        _one set ["teamId", _team];
        _one set ["teamTime", time];
        if (_team > 0) then {_one set ["rejoin", true]};
    } forEach [[_r, _n], [_rec, _all - _n]];
    (_cmd get "groupData") set [hashValue _new, _r];
    [_cmd, _new] call AIC_fnc_attachGroupEHs;
    private _groups = _cmd getOrDefault ["groups", []];
    if !(_new in _groups) then {_cmd set ["groups", _groups + [_new]]};

    private _final = _rec getOrDefault ["final", createHashMap];
    if !(_final isEqualType createHashMap) then {_final = createHashMap};
    private _task = _final getOrDefault ["task", "DEFEND"];
    if (!(_task isEqualType "") || {_task in ["", "TRANSPORT", "TRANSPORTED", "IDLE"]}) then {_task = "DEFEND"};
    private _pos = _final getOrDefault ["pos", []];
    if (!(_pos isEqualType []) || {count _pos < 2} || {!((_pos select 0) isEqualType 0)}) then {_pos = []};
    private _objective = _final getOrDefault ["objective", ""];
    if !(_objective isEqualType "") then {_objective = ""};
    [_cmd, _new, _task, _pos, _objective, true] call AIC_fnc_issueOrder;
    ["%1: %2 leaves without %3 of group %4 (%5 aboard)", [
        _cmd getOrDefault ["side", sideUnknown], groupId _carrier, _n, groupId _group, _all - _n
    ]] call AIC_fnc_log;
};

private _args = [_cmd, _group, _rec, _new, _carrier, _numbers];
if (_here) exitWith {
    private _some = ((units _new) findIf {alive _x}) >= 0;
    if (_some) then {_args call _fnc_team} else {deleteGroup _new};
    _some
};
_rec set ["leftAt", time];
[_args, _left, _fnc_team] spawn {
    params ["_args", "_left", "_fnc_team"];
    _args params ["", "_group", "", "_new"];
    private _until = time + AIC_HC_ARRIVE - 2;
    private _asked = -1e6;
    waitUntil {
        sleep 0.25;
        if (isNull _new || {time > _until}) exitWith {true};
        private _men = _left select {alive _x};
        private _in = (_men findIf {(group _x) isNotEqualTo _new}) < 0;
        private _come = (_men findIf {!local _x}) < 0;
        // (a group without men goes to the machine of the first one who joins it)
        if (_in && {!_come} && {(time - _asked) > 5}) then {
            _asked = time;
            _new setGroupOwner 2;
        };
        _in && {_come}
    };
    isNil {
        if (isNull _new) exitWith {};
        if (isNull _group || {((units _new) findIf {alive _x}) < 0}) exitWith {if ((units _new) isEqualTo []) then {deleteGroup _new}};
        _args call _fnc_team;
    };
};
true
