/*
 * Name: AIC_fnc_lookoutWatch
 * Description:
 *   Lookouts from their way out to their way home (spawned by
 *   AIC_fnc_lookoutCycle, task "LOOKOUT", one script per team). On their
 *   high ground they lie down, hold their fire and watch the side the enemy
 *   would come from through their field glasses. Enemies on the ground that move towards the place,
 *   are nearer to it than the lookouts, or gather near it, raise its alarm (AIC_fnc_watchReport)
 *   well before the sentries see them. Being shot at, or an enemy within
 *   AIC_LOOKOUT_CLOSE m, sends them home at a run; else they are relieved
 *   after AIC_LOOKOUT_TIME s. Any other order ends it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the team
 *   2: STRING  - objective id of the place
 *   3: ARRAY   - where they lie
 *   4: ARRAY   - where the enemy is expected
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, "MARKER_Neochori", _spot, _enemyPos] spawn AIC_fnc_lookoutWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_id", "", [""]], ["_spot", [], [[]]], ["_from", [], [[]]]];

if (!isServer || {isNull _group}) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
private _pos = _obj getOrDefault ["pos", _spot];
private _reach = _spot distance2D _pos;
private _fnc_on = {
    !isNull _group && {(_rec getOrDefault ["task", ""]) isEqualTo "LOOKOUT"} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}
    && {((units _group) findIf {alive _x}) >= 0} && {(_obj getOrDefault ["owner", sideUnknown]) in [_side, sideUnknown]}
};

private _start = time;
waitUntil {
    sleep 3;
    !(call _fnc_on) || {((leader _group) distance2D _spot) < 15} || {(time - _start) > AIC_AMBUSH_WALK} || {(_rec getOrDefault ["lastHit", -1e6]) > _start}
};
private _why = "";
if (call _fnc_on && {((leader _group) distance2D _spot) < 40}) then {
    private _look = _spot getDir _from;
    private _men = (units _group) select {alive _x};
    {
        [_x, "batch", [["doMove", _spot getPos [4 * _forEachIndex, _look + 90]], ["doWatch", _spot getPos [800, _look + ([0, 40, -40, 70, -70] select (_forEachIndex min 4))]]]] call AIC_fnc_do;
    } forEach _men;
    // each one lies down when he has reached his place (the last ones may be
    // well behind the first)
    private _since = time;
    private _places = _men apply {[_x, _spot getPos [4 * (_men find _x), _look + 90]]};
    while {_places isNotEqualTo [] && {call _fnc_on}} do {
        sleep 1;
        private _late = (time - _since) > 90;
        private _in = _places select {
            _x params ["_man", "_at"];
            _late || {!alive _man} || {(_man distance2D _at) < 2.5} || {(_man distance2D _at) < 8 && {local _man} && {unitReady _man}}
        };
        if (call _fnc_on) then {
            {[_x select 0, "batch", [["doStop"], ["setUnitPos", "DOWN"]]] call AIC_fnc_do} forEach (_in select {alive (_x select 0)});
        };
        _places = _places - _in;
    };
    if (call _fnc_on) then {[_group, "setBehaviourStrong", "STEALTH"] call AIC_fnc_do};
    private _there = time;
    while {_why isEqualTo "" && {call _fnc_on}} do {
        sleep 4;
        // on his way to the place, or already nearer to it than we are: the alarm
        ([_cmd, _group, _obj, _from, 4, "lookouts of group %1", _reach max 1] call AIC_fnc_watchReport) params ["", "_nearest"];
        private _close = _nearest < AIC_LOOKOUT_CLOSE;
        _why = switch (true) do {
            case ((_rec getOrDefault ["lastHit", -1e6]) > _start): {"shot at"};
            case (_close): {"the enemy is close"};
            case ((time - _there) > AIC_LOOKOUT_TIME): {"relieved"};
            default {""};
        };
    };
};

private _out = _cmd getOrDefault ["lookouts", createHashMap];
if ((_out getOrDefault [_id, grpNull]) isEqualTo _group) then {_out deleteAt _id};
if (count _obj > 0) then {_obj set ["lookoutAt", time]};
if (isNull _group || {(_rec getOrDefault ["task", ""]) isNotEqualTo "LOOKOUT"} || {((units _group) findIf {alive _x}) < 0}) exitWith {};
["%1: the lookouts at '%2' come home: %3", [_side, _id, [_why, "not there"] select (_why isEqualTo "")]] call AIC_fnc_log;
// (in one piece: AIC_fnc_issueOrder takes the group's state as it finds it)
isNil {
    if ((_rec getOrDefault ["task", ""]) isEqualTo "LOOKOUT") then {
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        [_cmd, _group, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder;
    };
};
if (_why in ["shot at", "the enemy is close"]) then {[_group, "setSpeedMode", "FULL"] call AIC_fnc_do};
