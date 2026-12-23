/*
 * Name: AIC_fnc_lookoutWatch
 * Description:
 *   Lookouts from their way out to their way home (spawned by
 *   AIC_fnc_lookoutCycle, task "LOOKOUT", one script per team). On their
 *   high ground they lie down, hold their fire and watch the side the enemy
 *   would come from through their field glasses (AIC_fnc_scanGround). Enemies on the ground that move towards the place, or
 *   are nearer to it than the lookouts, raise its alarm (AIC_fnc_raiseAlarm)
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
private _radius = _obj getOrDefault ["radius", 300];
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
    private _told = [];
    while {_why isEqualTo "" && {call _fnc_on}} do {
        sleep 4;
        private _leader = leader _group;
        // (as in AIC_fnc_sentryWatch: a team on a headless client reports through its leader)
        private _rows = if (local _group) then {
            private _list = [];
            {_list append ([_x, _side, AIC_LOOKOUT_SEES] call AIC_fnc_hostileTargets)} forEach ((units _group) select {alive _x});
            _list
        } else {
            (([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0
        };
        // (not known to the men yet in this moment)
        _rows = _rows + (([_group, _side, _from, 4] call AIC_fnc_scanGround) apply {[getPosATL _x, "", side group effectiveCommander _x, 0, _x, 0]});
        private _found = [];
        private _close = false;
        {
            _x params ["_p", "", "_s", "", "_t", ["_err", 0]];
            if (isNull _t || {!alive _t} || {captive _t} || {_err > 150} || {_t isKindOf "Air"} || {!(_s in [west, east, independent])}) then {continue};
            if ((_p distance2D _leader) < AIC_LOOKOUT_CLOSE) then {_close = true};
            if ((_p distance2D _pos) > _radius + AIC_LOOKOUT_SEES + 300) then {continue};
            // on his way to the place, or already nearer to it than we are
            private _v = velocity (vehicle _t);
            private _off = abs ((((_v select 0) atan2 (_v select 1)) - (_p getDir _pos) + 540) % 360 - 180);
            private _coming = (vectorMagnitude _v) > 1 && {_off < 60};
            if (_coming || {(_p distance2D _pos) < _reach}) then {_found pushBackUnique [_t, _p]};
        } forEach _rows;
        if (_found isNotEqualTo [] && {(time - (_obj getOrDefault ["alarmTime", -1e6])) > AIC_ALARM_REPEAT} && {(_found findIf {!((_x select 0) in _told)}) >= 0}) then {
            (_found select 0) params ["_t", "_p"];
            [_cmd, _group, _obj, _p, (_found select [0, 3]) apply {_x select 0}, format ["lookouts of group %1 see %2", groupId _group, typeOf _t]] call AIC_fnc_raiseAlarm;
            {_told pushBackUnique (_x select 0)} forEach _found;
        };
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
