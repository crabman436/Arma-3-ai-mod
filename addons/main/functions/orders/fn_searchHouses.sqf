/*
 * Name: AIC_fnc_searchHouses
 * Description:
 *   A squad goes through the buildings of a place its side has just taken
 *   (spawned by AIC_fnc_secureCycle, task "SEARCH"). For each building the
 *   squad moves up to it, AIC_SEARCH_TEAM men go in, each to several of its
 *   positions from the bottom to the top, the others keep watch around it.
 *   It breaks off when the squad is in contact, at an alarm in the place or
 *   with another order, and holds the place again when it is done (DEFEND
 *   through AIC_fnc_issueOrder). Broken off by the enemy, the search is taken
 *   up again once it is calm (objective key "searched" is taken away).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: ARRAY   - buildings (objects), nearest first
 *   3: STRING  - objective id
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, [_house], "MARKER_Neochori"] spawn AIC_fnc_searchHouses;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_houses", [], [[]]], ["_id", "", [""]]];

if (!isServer || {isNull _group}) exitWith {};

private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _start = time;
private _token = _group getVariable ["AIC_orderToken", 0];
private _place = [_cmd, _id] call AIC_fnc_getObjective;
private _fnc_contact = {((_rec getOrDefault ["lastEngaged", -1e6]) max (_place getOrDefault ["alarmTime", -1e6])) >= _start};
// (unitReady only answers for men of this machine)
private _fnc_ready = {if (local _this) then {unitReady _this} else {(abs (speed _this)) < 0.5}};
private _fnc_on = {
    !isNull _group && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {(_rec getOrDefault ["task", ""]) isEqualTo "SEARCH"}
    && {!(call _fnc_contact)}
    && {((units _group) findIf {alive _x}) >= 0}
};
private _searched = 0;

[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
{
    if !(call _fnc_on) exitWith {};
    private _house = _x;
    if (isNull _house || {!alive _house}) then {continue};
    private _rooms = _house buildingPos -1;
    if (_rooms isEqualTo []) then {continue};
    // (bottom first; of a big one every second or third position)
    private _order = _rooms apply {[_x select 2, _x]};
    _order sort true;
    private _step = ceil ((count _order) / (AIC_SEARCH_TEAM * 3));
    _rooms = [];
    {if (_forEachIndex % _step == 0) then {_rooms pushBack (_x select 1)}} forEach _order;

    private _men = (units _group) select {alive _x && {isNull objectParent _x} && {!captive _x} && {(_x getVariable ["AIC_down", -1]) < 0} && {(lifeState _x) isNotEqualTo "INCAPACITATED"} && {!(_x getVariable ["AIC_helping", false])}};
    if (count _men < 2) exitWith {};
    private _leader = leader _group;
    private _team = (_men - [_leader]) select [0, AIC_SEARCH_TEAM min ceil ((count _men) / 2)];
    private _cover = _men - _team;

    // up to it: the others spread around it and look outwards
    private _out = ((sizeOf (typeOf _house)) * 0.5 max 8) min 22;
    {
        private _p = _house getPos [_out + 4, (_house getDir _leader) + _forEachIndex * (360 / (count _cover max 1))];
        [_x, "doMove", _p] call AIC_fnc_do;
        _x setVariable ["AIC_searchDir", _house getDir _p];
    } forEach _cover;
    private _queue = +_rooms;
    {
        private _p = _queue deleteAt 0;
        if (!isNil "_p") then {
            _x setVariable ["AIC_searchTo", [_p, time]];
            [_x, "doMove", _p] call AIC_fnc_do;
        };
    } forEach _team;

    private _t = time;
    private _limit = AIC_SEARCH_WALK + ((_leader distance2D _house) * 0.6) + 8 * count _rooms;
    waitUntil {
        sleep 1.5;
        // (a new order came in meanwhile: its men are not stopped or sent on any more)
        if !(call _fnc_on) exitWith {true};
        {
            private _d = _x getVariable ["AIC_searchDir", -1];
            if (_d >= 0 && {alive _x} && {(time - _t) > 5} && {_x call _fnc_ready}) then {
                _x setVariable ["AIC_searchDir", nil];
                // (or he goes back to his leader)
                [_x, "batch", [["doStop"], ["doWatch", _x getPos [80, _d]]]] call AIC_fnc_do;
            };
        } forEach _cover;
        // the men inside go from room to room
        private _busy = false;
        {
            if (!alive _x) then {continue};
            private _to = _x getVariable ["AIC_searchTo", []];
            if (_to isEqualTo []) then {continue};
            _to params ["_p", "_since"];
            private _near = (_x distance _p) < 2.5;
            if (_near || {(time - _since) > AIC_SEARCH_WALK && {_x call _fnc_ready || {(time - _since) > 2 * AIC_SEARCH_WALK}}}) then {
                private _next = _queue deleteAt 0;
                if (isNil "_next") then {
                    _x setVariable ["AIC_searchTo", nil];
                } else {
                    _x setVariable ["AIC_searchTo", [_next, time]];
                    [_x, "doMove", _next] call AIC_fnc_do;
                    _busy = true;
                };
            } else {
                _busy = true;
            };
        } forEach _team;
        !_busy || {(time - _t) > _limit} || {!(call _fnc_on)}
    };
    {_x setVariable ["AIC_searchTo", nil]} forEach _team;
    {_x setVariable ["AIC_searchDir", nil]; if (alive _x) then {[_x, "doWatch", objNull] call AIC_fnc_do}} forEach _cover;
    if (call _fnc_on) then {_searched = _searched + 1};
} forEach _houses;

if (isNull _group || {!((_rec getOrDefault ["task", ""]) isEqualTo "SEARCH")} || {!((_group getVariable ["AIC_orderToken", 0]) isEqualTo _token)}) exitWith {};
private _contact = call _fnc_contact;
if (_contact && {_searched < count _houses}) then {_place deleteAt "searched"};
["%1: %2 has searched %3 of %4 buildings of '%5'%6", [
    _cmd getOrDefault ["side", sideUnknown], groupId _group, _searched, count _houses, _id, ["", " and found the enemy"] select _contact
]] call AIC_fnc_log;
// (in one piece: AIC_fnc_issueOrder takes the squad's state as it finds it)
isNil {
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    private _men = (units _group) select {alive _x};
    if (_men isNotEqualTo []) then {[_men, "doFollow", leader _group] call AIC_fnc_do};
    _rec set ["task", "DEFEND"];
    [_cmd, _group, "DEFEND", _obj getOrDefault ["pos", getPosATL (leader _group)], _id, true] call AIC_fnc_issueOrder;
};
