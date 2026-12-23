/*
 * Name: AIC_fnc_clearMines
 * Description:
 *   A team clears a mined spot (spawned by AIC_fnc_mineCycle, task "CLEAR").
 *   It walks up to AIC_CLEAR_STAND m short of it, the others cover, the
 *   engineer takes up one mine after the other (AIC_CLEAR_TIME s each, a man
 *   who is none AIC_CLEAR_SLOW times that) and finds those near him that
 *   nobody had seen. It ends when none is left, when he cannot go on or when
 *   they are shot at; then they do again what the squad was told to do
 *   (AIC_fnc_teamCycle puts a team and its squad together again).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the team
 *   2: HASHMAP - mined spot (commander key "mineSpots")
 *   3: OBJECT  - the man who does it
 *   4: ARRAY   - the squad's order: [task, position, objective id]
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _team, _spot, _man, ["DEFEND", _pos, "MARKER_Neochori"]] spawn AIC_fnc_clearMines;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_spot", createHashMap, [createHashMap]], ["_man", objNull, [objNull]], ["_order", ["IDLE", [], ""], [[]]]];

if (!isServer || {isNull _group}) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _pos = _spot get "pos";
private _from = getPosATL leader _group;
private _start = time;
private _work = AIC_CLEAR_TIME * ([AIC_CLEAR_SLOW, 1] select (_man getUnitTrait "explosiveSpecialist" || {_man getUnitTrait "engineer"}));
private _fnc_on = {
    !isNull _group && {(_rec getOrDefault ["task", ""]) isEqualTo "CLEAR"} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}
    && {((units _group) findIf {alive _x}) >= 0} && {(_rec getOrDefault ["lastHit", -1e6]) < _start}
};

private _stand = _pos getPos [AIC_CLEAR_STAND min (_from distance2D _pos), _pos getDir _from];
[_group, false] call AIC_fnc_setMarch;
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setSpeedMode", "FULL"] call AIC_fnc_do;
private _wp = _group addWaypoint [_stand, 0];
_wp setWaypointType "MOVE";
_wp setWaypointCompletionRadius 8;
[_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
private _limit = time + 90 + (_from distance2D _stand) * 0.8;
waitUntil {
    sleep 2;
    !(call _fnc_on) || {(_man distance2D _stand) < 20} || {time > _limit}
};

private _cleared = 0;
if (call _fnc_on && {alive _man} && {(_man distance2D _stand) < 60}) then {
    // (not one who is on his way to a wounded man: AIC_fnc_treatMan sends him only once)
    {
        [_x, "batch", [["doStop"], ["setUnitPos", "MIDDLE"], ["doWatch", _x getPos [100, (_pos getDir _stand) + 120 * _forEachIndex + 60]]]] call AIC_fnc_do;
    } forEach (((units _group) - [_man]) select {!(_x getVariable ["AIC_helping", false])});
    private _skip = [];
    while {call _fnc_on && {alive _man} && {(_man getVariable ["AIC_down", -1]) < 0}} do {
        private _list = _spot get "mines";
        {
            _side revealMine _x;
            _list pushBackUnique _x;
        } forEach ([_cmd, nearestMines [_man, [], AIC_CLEAR_SEE]] call AIC_fnc_foreignMines);
        private _todo = (_list select {!isNull _x && {mineActive _x} && {!(_x in _skip)}}) apply {[_x distance _man, random 1, _x]};
        if (_todo isEqualTo []) exitWith {};
        _todo sort true;
        private _mine = (_todo select 0) select 2;
        // (a few metres short: some of them go off when a man comes near)
        private _p = _mine getPos [3.5 min (_man distance2D _mine), _mine getDir _man];
        [_man, "batch", [["setUnitPos", "MIDDLE"], ["doMove", _p]]] call AIC_fnc_do;
        private _until = time + 30 + (_man distance2D _p) * 1.5;
        waitUntil {
            sleep 1;
            !(call _fnc_on) || {!alive _man} || {(_man distance2D _mine) < 6} || {time > _until}
        };
        if (!(call _fnc_on) || {!alive _man}) exitWith {};
        if ((_man distance2D _mine) > 9) then {_skip pushBack _mine; continue};
        [_man, "batch", [["doStop"], ["doWatch", getPosATL _mine]]] call AIC_fnc_do;
        [_man, "playActionNow", "PutDown"] call AIC_fnc_do;
        _rec set ["lastMoveTime", time];
        sleep _work;
        if (!(call _fnc_on) || {!alive _man}) exitWith {};
        if (!isNull _mine) then {deleteVehicle _mine; _cleared = _cleared + 1};
    };
};

private _left = {!isNull _x && {mineActive _x}} count (_spot get "mines");
if ((_spot get "team") isEqualTo _group || {isNull _group}) then {_spot set ["team", grpNull]};
_spot set ["again", time + AIC_CLEAR_AGAIN];
_spot set ["tried", time];
["%1: %2 mines cleared at %3, %4 left", [_side, _cleared, mapGridPosition _pos, _left]] call AIC_fnc_log;
if (isNull _group) exitWith {};
{[_x, "setUnitPos", "AUTO"] call AIC_fnc_do} forEach ((units _group) select {alive _x});
// back to the squad
isNil {
    if ((_rec getOrDefault ["task", ""]) isEqualTo "CLEAR") then {
        _order params ["_task", "_to", "_id"];
        {[_x, "doFollow", leader _group] call AIC_fnc_do} forEach ((units _group) select {alive _x});
        if (_task isEqualTo "IDLE" || {count _to < 2} || {!([_cmd, _group, _task, _to, _id, true] call AIC_fnc_issueOrder)}) then {[_rec, true] call AIC_fnc_setIdle};
    };
};
