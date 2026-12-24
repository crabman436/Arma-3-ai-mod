/*
 * Name: AIC_fnc_watchReport
 * Description:
 *   One look over the ground by a group that watches for a place of ours, and
 *   the alarm of that place (AIC_fnc_raiseAlarm) when the enemy comes:
 *   lookouts (AIC_fnc_lookoutWatch) and, with setting "earlyAlarm", a team in
 *   ambush (AIC_fnc_ambushWatch), a patrol in the place and, with setting
 *   "postsLookFar", the men at their posts there (AIC_fnc_monitorOrders). Nobody shoots because of it.
 *     What is worth an alarm ("earlyAlarm"): a force, that is a vehicle with
 *   a crew or AIC_WATCH_FORCE men of one group together, which moves towards the
 *   place, or stands within AIC_WATCH_NEAR m of its edge (it unloads or
 *   gathers there) and not in a place that is the enemy's. Fewer men are left to the sentries
 *   (AIC_fnc_sentryWatch). Lookouts also report anybody who comes towards
 *   the place or is nearer to it than they are, a single man too.
 *     Only that one place is alarmed. For AIC_WATCH_AGAIN s after an alarm,
 *   whoever gave it, an enemy within AIC_WATCH_SIDE m of the one it was about
 *   is no news; one on another side is, AIC_ALARM_REPEAT s after the last
 *   alarm from here (objective key "watchAlarm") at the earliest.
 *   For the same enemy group they give it again only after
 *   AIC_WATCH_SAME s or when it has come AIC_WATCH_CLOSER m nearer (objective
 *   key "watchTold": enemy group -> [time, distance to the place]). The
 *   commander gets this report at once (record "reports",
 *   AIC_fnc_gatherIntel), it is the one on the radio.
 *     With the setting off lookouts report as before: every AIC_ALARM_REPEAT s,
 *   each man or vehicle once.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the group that watches
 *   2: HASHMAP - objective record of the place
 *   3: ARRAY   - (optional) the way they look (a position), [] = all round
 *   4: NUMBER  - (optional) s since their last look with field glasses
 *                (AIC_fnc_scanGround), 0 = no such look, default 4
 *   5: STRING  - (optional) who it is, for the log ("%1" = the group)
 *   6: NUMBER  - (optional) lookouts: how far (m) from the middle of the place
 *                they are; 0 (default) = no lookouts
 *   7: ARRAY   - (optional) which men of the group look through field
 *                glasses, [] (default) = the one who has them
 *
 * Returns:
 *   ARRAY - [alarm raised (BOOL), distance (m) to the nearest enemy on the
 *           ground they know of, 1e6 = none (NUMBER)]
 *
 * Example:
 *   ([_cmd, _team, _obj, _enemyPos, 4, "ambush team %1"] call AIC_fnc_watchReport) params ["_alarm", "_nearest"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_towards", [], [[]]],
    ["_for", 4, [0]],
    ["_who", "group %1", [""]],
    ["_out", 0, [0]],
    ["_eyes", [], [[]]]
];

private _pos = _obj getOrDefault ["pos", []];
if (!isServer || {isNull _group} || {count _pos < 2}) exitWith {[false, 1e6]};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _early = ([_cmd, "earlyAlarm"] call AIC_fnc_getSetting) isEqualTo true;
private _radius = _obj getOrDefault ["radius", 300];
private _leader = leader _group;

// what they know. A group on a headless client reports through its leader (as in AIC_fnc_sentryWatch)
private _rows = if (local _group) then {
    private _list = [];
    {_list append ([_x, _side, AIC_LOOKOUT_SEES] call AIC_fnc_hostileTargets)} forEach (((units _group) select {alive _x}) select [0, AIC_LOOKOUT_MEN + 1]);
    _list
} else {
    +((([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0)
};
if (_for > 0) then {
    // (not known to the men yet in this moment)
    _rows append (([_group, _side, _towards, _for, _eyes] call AIC_fnc_scanGround) apply {[getPosATL _x, "", side group effectiveCommander _x, 0, _x, 0]});
};
if (_rows isEqualTo []) exitWith {[false, 1e6]};

// a vehicle, or enough men together: more than a scout
private _fnc_force = {
    params ["_t"];
    private _v = vehicle _t;
    if !(_v isKindOf "CAManBase") exitWith {!(_v isKindOf "StaticWeapon") && {((crew _v) findIf {alive _x}) >= 0}};
    ({alive _x && {(_x distance2D _t) < 100}} count units group _t) >= AIC_WATCH_FORCE
};
// (who stands in a place of his own is at home there, not on his way to us)
private _theirs = if (_early) then {[_cmd, 50, _obj getOrDefault ["id", ""]] call AIC_fnc_enemyPlaces} else {[]};
private _nearest = 1e6;
private _seen = [];
private _found = []; // [distance to the place, index]
private _data = [];  // [target, position, key]
{
    _x params ["_p", "", "_s", "", "_t", ["_err", 0]];
    if (isNull _t || {!alive _t} || {captive _t} || {_err > 150} || {_t isKindOf "Air"} || {!(_s in [west, east, independent])}
        || {(_side getFriend _s) >= AIC_HOSTILE_FRIEND} || {_t in _seen}) then {continue};
    _seen pushBack _t;
    _nearest = _nearest min (_p distance2D _leader);
    private _d = _p distance2D _pos;
    if (_d > _radius + AIC_LOOKOUT_SEES + 300) then {continue};
    private _v = velocity (vehicle _t);
    private _off = abs ((((_v select 0) atan2 (_v select 1)) - (_p getDir _pos) + 540) % 360 - 180);
    private _coming = (vectorMagnitude _v) > 1 && {_off < 60};
    private _tell = (_out > 0 && {_coming || {_d < _out}})
        || {_early && {_coming || {_d < _radius + AIC_WATCH_NEAR && {(_theirs findIf {(_p distance2D (_x select 0)) < (_x select 1)}) < 0}}} && {[_t] call _fnc_force}};
    if (_tell) then {
        private _i = _data pushBack [_t, [_p select 0, _p select 1, 0], hashValue ([_t, group effectiveCommander _t] select _early)];
        _found pushBack [_d, _i];
    };
} forEach _rows;
if ((time - (_obj getOrDefault ["alarmTime", -1e6])) <= ([AIC_ALARM_REPEAT, AIC_WATCH_AGAIN] select _early)) then {
    // (a man seen in the north is no reason to keep quiet about a force in the south)
    private _at = _obj getOrDefault ["alarmPos", []];
    _found = if (!_early || {count _at < 2} || {(time - (_obj getOrDefault ["watchAlarm", -1e6])) <= AIC_ALARM_REPEAT}) then {[]} else {
        _found select {(((_data select (_x select 1)) select 1) distance2D _at) > AIC_WATCH_SIDE}
    };
};
if (_found isEqualTo []) exitWith {[false, _nearest]};

private _told = _obj getOrDefault ["watchTold", createHashMap, true];
private _new = _found select {
    _x params ["_d", "_i"];
    (_told getOrDefault [(_data select _i) select 2, [-1e6, 1e6]]) params ["_at", "_was"];
    (time - _at) > AIC_WATCH_SAME || {_early && {_d < _was - AIC_WATCH_CLOSER}}
};
if (_new isEqualTo []) exitWith {[false, _nearest]};

{
    if ((time - ((_told get _x) select 0)) > AIC_WATCH_SAME) then {_told deleteAt _x};
} forEach (keys _told);
// (the alarm is for the nearest of those who are news)
_new sort true;
private _reports = ((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap]) getOrDefault ["reports", createHashMap, true];
{
    _x params ["_d", "_i"];
    (_data select _i) params ["_t", "", "_key"];
    _told set [_key, [time, _d min ((_told getOrDefault [_key, [0, 1e6]]) select 1)]];
    if (_early) then {_reports set [hashValue group effectiveCommander _t, [time, time]]};
} forEach _found;
(_data select ((_new select 0) select 1)) params ["_first", "_where"];
_obj set ["watchAlarm", time];
[
    _cmd, _group, _obj, _where, (_new select [0, 3]) apply {(_data select (_x select 1)) select 0},
    format ["%1 see %2 %3 m out", format [_who, groupId _group], typeOf _first, round ((_new select 0) select 0)]
] call AIC_fnc_raiseAlarm;
[true, _nearest]
