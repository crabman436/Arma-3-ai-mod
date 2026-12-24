/*
 * Name: AIC_fnc_splitGroup
 * Description:
 *   Splits an infantry group into teams (server only, setting "dynamicSquads").
 *   The original group keeps its leader and the first team; every other team
 *   becomes a new group with a complete record, commanded at once. Units are
 *   dealt out in squad order, so machine gunners and AT specialists spread
 *   over the teams instead of ending up in one. All teams share a "teamId"
 *   (AIC_fnc_teamCycle merges them again), and "initialSize" and "power" are
 *   shared out too, so a team does not look like a shot-up squad and retreat.
 *   Refused for groups that are not infantry, not local, have a player, have
 *   anybody in a vehicle, are flagged "AIC_exclude" / "AIC_noSplit", already
 *   are teams, or would leave a team below AIC_TEAM_MIN_SIZE.
 *   Every team has its waypoints cleared and holds until it gets an order:
 *   the caller orders the original group and the new ones.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group to split
 *   2: NUMBER  - (optional) number of teams, default 2
 *   3: ARRAY   - (optional) exactly these men become the one new team (2 or
 *                more, not the leader; a small team such as lookouts)
 *   4: BOOL    - (optional, with 3) the others keep their waypoints and
 *                positions, only the chosen men get up, default false. Some
 *                of them may man static guns
 *
 * Returns:
 *   ARRAY - the new groups, [] if the group was not split
 *
 * Example:
 *   private _new = [_cmd, _squad, 2] call AIC_fnc_splitGroup;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_teams", 2, [0]],
    ["_chosen", [], [[]]],
    ["_keep", false, [false]]
];

if (!isServer) exitWith {[]};
if (count _cmd == 0 || {isNull _group} || {!local _group}) exitWith {[]};
if !(([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true) exitWith {[]};
if (_group getVariable ["AIC_exclude", false] || {_group getVariable ["AIC_noSplit", false]}) exitWith {[]};
// (on its way to a headless client it still counts as local: half of it would go, half would stay)
if (_group getVariable ["AIC_resettle", false]) exitWith {[]};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
if (count _rec == 0 || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"}) exitWith {[]};
if ((_rec getOrDefault ["teamId", 0]) > 0) exitWith {[]};

private _leader = leader _group;
private _alive = (units _group) select {alive _x};
private _total = count _alive;
_teams = round _teams;
private _pick = _chosen isNotEqualTo [];
if (_pick) then {
    _teams = 2;
    _chosen = _chosen select {_x in _alive && {_x isNotEqualTo _leader}};
};
if (_pick && {count _chosen < 2 || {(_total - count _chosen) < AIC_TEAM_MIN_SIZE}}) exitWith {[]};
if (!_pick && {_teams < 2 || {_total < (_teams * AIC_TEAM_MIN_SIZE)}}) exitWith {[]};
// (those who stay may man a static gun if they keep what they do)
if ((_alive findIf {
    isPlayer _x || {!isNull objectParent _x && {!_pick || {!_keep} || {_x in _chosen} || {!((objectParent _x) isKindOf "StaticWeapon")}}}
}) >= 0) exitWith {[]};

private _side = _cmd getOrDefault ["side", sideUnknown];
if ((count (groups _side)) + _teams - 1 > AIC_MAX_SIDE_GROUPS) exitWith {[]};

private _newGroups = [];
for "_t" from 1 to (_teams - 1) do {
    private _grp = createGroup [_side, true];
    if (!isNull _grp) then { _newGroups pushBack [_t, _grp]; };
};
if (_newGroups isEqualTo []) exitWith {[]};

// releases building positions, static guns and doStop before anybody leaves
[_cmd, _group, false] call AIC_fnc_setGroupSim;
if (_pick && _keep) then {
    // (as AIC_fnc_clearWaypoints does it, for these men alone)
    {
        private _man = _x;
        [_man, false] call AIC_fnc_postRun;
        {_man setVariable [_x, nil]} forEach ["AIC_garrisonPos", "AIC_buildingPos", "AIC_garrisonWatch", "AIC_garrisonStance", "AIC_garrisonRetry", "AIC_garrisonHalt", "AIC_garrisonMoves", "AIC_garrisonSpot", "AIC_sentry"];
        if (_man getVariable ["AIC_pathOff", false]) then {
            _man setVariable ["AIC_pathOff", nil];
            [_man, "enableAI", "PATH"] call AIC_fnc_do;
        };
    } forEach _chosen;
    // (their new group is not on the march, so nobody would switch it on for them again: AIC_fnc_setMarch)
    [_chosen, "batch", [["marchAutoCombat", false]]] call AIC_fnc_do;
} else {
    [_group] call AIC_fnc_clearWaypoints;
    [_group, false] call AIC_fnc_setMarch;
};

// deal the units out, the leader first so he stays with the original group
private _dealt = (_alive select {_x isEqualTo _leader}) + (_alive - [_leader]);
private _buckets = [];
for "_t" from 1 to _teams do {_buckets pushBack []};
if (_pick) then {_buckets = [_alive - _chosen, _chosen]} else {
    {(_buckets select (_forEachIndex % _teams)) pushBack _x} forEach _dealt;
};

private _teamId = -1;
private _oldInitial = (_rec getOrDefault ["initialSize", _total]) max _total;
private _oldPower = _rec getOrDefault ["power", 0];
private _oldStrength = _rec getOrDefault ["strength", 1];

private _fnc_stamp = {
    params ["_r", "_size"];
    _r set ["teamId", _teamId];
    _r set ["teamTime", time];
    _r deleteAt "rejoin";
    _r set ["lastSplit", time];
    _r set ["initialSize", (round (_oldInitial * _size / _total)) max _size];
    _r set ["power", _oldPower * _size / _total];
    _r set ["strength", _oldStrength];
};

private _new = [];
{
    _x params ["_t", "_grp"];
    private _team = (_buckets select _t) select {alive _x};
    if (_team isEqualTo []) then {
        deleteGroup _grp;
        continue;
    };
    private _allLocal = (_team findIf { !local _x }) < 0;
    [_team, "joinSilent", _grp] call AIC_fnc_do;
    if (_pick && _keep) then {[_team, "batch", [["doFollow", leader _grp], ["doWatch", objNull], ["setUnitPos", "AUTO"]]] call AIC_fnc_do};
    private _grpAlive = {alive _x} count (units _grp);
    if (_grpAlive == 0) then {
        // Leave remote-pending groups alive for async joinSilent, and do not
        // register them while empty: AIC_fnc_registerGroups drops zero-unit
        // records on the next sweep and AIC_fnc_newGroupRecord expects live units.
        if (_allLocal) then { deleteGroup _grp; };
        continue;
    };
    {_grp setVariable [_x, _group getVariable [_x, false]]} forEach ["AIC_noDynSim", "AIC_noCache", "AIC_keep", "AIC_noHC", "AIC_hold"];
    private _holdPos = _group getVariable ["AIC_holdPos", []];
    if (_holdPos isNotEqualTo []) then {_grp setVariable ["AIC_holdPos", +_holdPos]};

    if (_teamId < 0) then {
        _teamId = (_cmd getOrDefault ["teamCounter", 0]) + 1;
        _cmd set ["teamCounter", _teamId];
    };
    private _r = [_grp, _cmd] call AIC_fnc_newGroupRecord;
    _r set ["crewMen", false]; // (part of a squad)
    _r set ["home", _rec getOrDefault ["home", ""]];
    _r set ["rideAbortTime", _rec getOrDefault ["rideAbortTime", -1e6]];
    {
        if (_x in _rec) then { _r set [_x, _rec get _x]; };
    } forEach ["morale", "leaderLost", "leaderLostTime", "brokenUntil"];
    private _bPos = _rec getOrDefault ["brokenPos", []];
    if (_bPos isEqualType [] && { _bPos isNotEqualTo [] }) then {
        _r set ["brokenPos", +_bPos];
    };
    [_r, _grpAlive] call _fnc_stamp;
    _groupData set [hashValue _grp, _r];
    [_cmd, _grp] call AIC_fnc_attachGroupEHs;
    _cmd set ["groups", (_cmd getOrDefault ["groups", []]) + [_grp]];
    _new pushBack _grp;
} forEach _newGroups;

if (_new isEqualTo []) exitWith {[]};
[_rec, {alive _x} count (units _group)] call _fnc_stamp;

["%1: group %2 split into %3 teams (%4 units): %5", [
    _side, groupId _group, 1 + count _new, _total, _new apply {groupId _x}
]] call AIC_fnc_log;

_new
