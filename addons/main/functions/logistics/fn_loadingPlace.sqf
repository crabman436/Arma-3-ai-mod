/*
 * Name: AIC_fnc_loadingPlace
 * Description:
 *   Where a squad gets on for an attack (server; setting "orderOfMarch"): the
 *   squads of a place and the vehicles that take them meet along one road at
 *   the side of it that faces the target, one vehicle per spot, instead of
 *   each squad being picked up where it happens to stand. The spots are beside
 *   the road, AIC_LOAD_GAP m apart, so that nobody blocks the way out. They
 *   are looked for once per place and direction (commander key
 *   "loadingPlaces").
 *   No spot ([]) when the squad is not at a place of ours, has more than
 *   AIC_LOAD_WALK m to walk, all are taken, there is no room for at least
 *   AIC_LOAD_LEAST vehicles, or the enemy is near: it is picked up where it is.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - where the squad is
 *   2: ARRAY   - where it is going
 *   3: OBJECT  - (optional) its vehicle, does not count as standing in the way
 *
 * Returns:
 *   ARRAY - [x, y, 0], [] without a spot
 *
 * Example:
 *   private _spot = [_cmd, getPosATL _leader, _target, _truck] call AIC_fnc_loadingPlace;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_to", [], [[]]], ["_veh", objNull, [objNull]]];

if (!isServer || {count _cmd == 0} || {count _from < 2} || {count _to < 2}) exitWith {[]};
private _side = _cmd getOrDefault ["side", sideUnknown];

// the place of ours it stands in
private _place = createHashMap;
private _near = 1e9;
{
    if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side}) then {continue};
    private _d = (_x get "pos") distance2D _from;
    if (_d < _near && {_d < ((_x getOrDefault ["radius", 300]) max 150) + 100}) then {_near = _d; _place = _x};
} forEach (_cmd getOrDefault ["objectives", []]);
if (count _place == 0) exitWith {[]};
private _middle = _place get "pos";
private _dir = _middle getDir _to;

private _known = _cmd getOrDefault ["loadingPlaces", createHashMap, true];
private _key = format ["%1|%2", _place get "id", (round (_dir / 45)) % 8];
private _spots = _known get _key;
if (isNil "_spots") then {
    private _tick = diag_tickTime;
    _spots = [];
    private _out = _middle getPos [(0.5 * (_place getOrDefault ["radius", 300])) min 200, _dir];
    // beside the roads there, nearest first
    private _free = [];
    {
        (getRoadInfo _x) params ["_type", "_width", "", "", "", "", "_beg", "_end", "_bridge"];
        if (_bridge || {!(_type in ["MAIN ROAD", "ROAD", "TRACK"])}) then {continue};
        private _along = _beg getDir _end;
        private _m = (_beg vectorAdd _end) vectorMultiply 0.5;
        {
            private _p = _m getPos [_width / 2 + 5, _along + _x];
            _p = [_p select 0, _p select 1, 0];
            if (!surfaceIsWater _p && {!isOnRoad _p} && {!([_p] call AIC_fnc_onRunway)} && {(_p isFlatEmpty [5, -1, 0.3, 5, 0, false]) isNotEqualTo []}
                && {(nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "ROCK", "ROCKS", "WALL", "FENCE", "POWER LINES"], 6, false, true]) isEqualTo []}) then {
                _free pushBack [_p distance2D _out, _p];
            };
        } forEach [90, -90];
    } forEach (_out nearRoads AIC_LOAD_SEARCH);
    _free sort true;
    _free = _free apply {_x select 1};
    // the first stretch with room for all of them, else the one with the most
    {
        private _start = _x;
        private _row = [];
        {
            private _p = _x;
            if ((_p distance2D _start) < AIC_LOAD_GAP * AIC_COLUMN_MAX * 0.6 && {(_row findIf {(_x distance2D _p) < AIC_LOAD_GAP}) < 0}) then {_row pushBack _p};
            if (count _row >= AIC_COLUMN_MAX) exitWith {};
        } forEach ([_start] + _free);
        if (count _row > count _spots) then {_spots = _row};
        if (count _spots >= AIC_COLUMN_MAX) exitWith {};
    } forEach (_free select [0, 15]);
    if (count _spots < AIC_LOAD_LEAST) then {_spots = []};
    _known set [_key, _spots];
    ["%1: loading place of '%2' towards %3: %4 spots%5 (%6 ms)", [_side, _place get "id", mapGridPosition _to, count _spots,
        if (_spots isEqualTo []) then {""} else {format [" at %1", mapGridPosition (_spots select 0)]}, round (1000 * (diag_tickTime - _tick))]] call AIC_fnc_log;
};
if (_spots isEqualTo [] || {([_cmd, _spots select 0, AIC_LOAD_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) exitWith {[]};

// spots other rides are on their way to
private _taken = [];
{
    if (_y isEqualType createHashMap && {(_y getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"} && {(_y getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP"}) then {
        private _p = _y getOrDefault ["pickupPos", []];
        if (count _p >= 2) then {_taken pushBack _p};
    };
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
private _best = [];
private _bestD = AIC_LOAD_WALK;
{
    private _p = _x;
    private _d = _p distance2D _from;
    if (_d < _bestD && {(_taken findIf {(_x distance2D _p) < AIC_LOAD_GAP * 0.7}) < 0}
        && {((_p nearEntities [["LandVehicle", "Air"], AIC_LOAD_GAP * 0.5]) - [_veh]) isEqualTo []}) then {_bestD = _d; _best = +_p};
} forEach _spots;
_best
