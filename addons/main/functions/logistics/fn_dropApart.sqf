/*
 * Name: AIC_fnc_dropApart
 * Description:
 *   Keeps the points where vehicles set squads down apart (setting
 *   "dropsApart"; off: the position comes back as it is). A point is good when
 *   it is AIC_DROP_APART m or more from the drops of other rides (under way, or
 *   ordered in the last AIC_DROP_MEMORY s) and from vehicles that stand there,
 *   and AIC_SHELL_OFF m from places where shells have killed men of ours in the
 *   last AIC_SHELLED_TIME s (commander key "shelled", AIC_fnc_groupEvent).
 *   Better still when no place the enemy is known to hold looks at a truck there
 *   from less than AIC_PICKUP_SEEN m from its edge (AIC_fnc_placeEyes, terrain
 *   only; not asked inside a place of ours).
 *   If the position asked for is not both, the nearest point within
 *   AIC_DROP_SEARCH m of it that is, else the nearest good one: on a road, else
 *   on open ground. On dry land, no
 *   nearer to _place than _least, no nearer to another place the enemy holds
 *   than it was, with no enemy known within AIC_STAGE_CLEAR m (unless there is
 *   one at the position itself). If there is no good one, the best of these: a
 *   ride is never given up for this.
 *   With _from (a vehicle on its way that is to stop short, AIC_fnc_dropShort)
 *   the point is also nearer to _from than the shells are, never the position
 *   itself, and [] when there is no good one.
 *   The drop is noted in the commander's "drops" ([[position, time, group], ...]).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group of the vehicle
 *   2: ARRAY   - position where it would stop
 *   3: ARRAY   - (optional) place the squad goes for, default [] = none
 *   4: NUMBER  - (optional) m from that place at least, default -1 = as far as the position
 *   5: STRING  - (optional) objective id of the place, default ""
 *   6: ARRAY   - (optional) where the vehicle is, default [] = not on its way yet
 *
 * Returns:
 *   ARRAY - [x, y, 0]
 *
 * Example:
 *   _dropPos = [_cmd, _tGroup, _dropPos, _finalPos, _dest distance2D _finalPos, _objective] call AIC_fnc_dropApart;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_place", [], [[]]],
    ["_least", -1, [0]],
    ["_objective", "", [""]],
    ["_from", [], [[]]]
];

if (count _cmd == 0 || {count _pos < 2} || {!(([_cmd, "dropsApart"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {_pos};
_pos = [_pos select 0, _pos select 1, 0];
private _short = _from isNotEqualTo [];
private _veh = [leader _group] call AIC_fnc_vehicleOf;

// ------------------------------------------------------------ what to keep away from
private _given = (_cmd getOrDefault ["drops", []]) select {(time - (_x select 1)) < AIC_DROP_MEMORY && {(_x select 2) isNotEqualTo _group}};
private _taken = _given apply {_x select 0};
{
    private _d = _y getOrDefault ["dropPos", []];
    if ((_y getOrDefault ["task", ""]) isEqualTo "TRANSPORT" && {(_y getOrDefault ["group", grpNull]) isNotEqualTo _group}
        && {_d isEqualType []} && {count _d >= 2}) then {_taken pushBack _d};
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
{
    if (alive _x && {_x isNotEqualTo _veh} && {!(_x isKindOf "StaticWeapon")} && {abs (speed _x) < 3}) then {_taken pushBack (getPosATL _x)};
} forEach (_pos nearEntities ["LandVehicle", AIC_DROP_SEARCH + AIC_DROP_APART]);
private _shelled = ((_cmd getOrDefault ["shelled", []]) select {(time - (_x select 1)) < AIC_SHELLED_TIME}) apply {_x select 0};

// from where he looks at it (the same for the points round it)
private _side = _cmd getOrDefault ["side", sideUnknown];
private _ours = ((_cmd getOrDefault ["objectives", []]) findIf {
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {((_x getOrDefault ["pos", [-1e6, -1e6, 0]]) distance2D _pos) < (_x getOrDefault ["radius", 300])}
}) >= 0;
private _eyes = if (_ours) then {[]} else {[_cmd, _pos, AIC_PICKUP_SEEN] call AIC_fnc_placeEyes};
// (the roof of a truck)
private _fnc_seen = {
    params ["_p"];
    private _top = AGLToASL [_p select 0, _p select 1, 2.5];
    (_eyes findIf {!terrainIntersectASL [_top, _x]}) >= 0
};

// 1 = far enough from all of them, less = the share of the distance that is there; 2 = far enough and out of his view
private _full = [2, 1] select (_eyes isEqualTo []);
private _fnc_room = {
    params ["_p"];
    private _r = 1;
    {_r = _r min ((_x distance2D _p) / AIC_DROP_APART)} forEach _taken;
    {_r = _r min ((_x distance2D _p) / AIC_SHELL_OFF)} forEach _shelled;
    if (_r >= 1 && {_full > 1} && {!([_p] call _fnc_seen)}) then {_r = _full};
    _r
};
private _was = [_pos] call _fnc_room;
private _best = [_pos, []] select _short;
private _room = [_was, 0] select _short;
// (of the shelled places those behind the stop, not one behind the vehicle or somewhere else)
private _ahead = if (_short) then {_shelled select {(_x distance2D _pos) < AIC_DROP_SEARCH + AIC_SHELL_OFF && {(_x distance2D _from) > (_pos distance2D _from)}}} else {[]};

if (_room < _full) then {
    if (_least < 0 && {_place isNotEqualTo []}) then {_least = _pos distance2D _place};
    private _places = [_cmd, AIC_PLACE_KEEP_OFF, _objective] call AIC_fnc_enemyPlaces;
    // m too near to another place he holds
    private _fnc_deep = {
        params ["_p"];
        private _in = 0;
        {_in = _in max ((_x select 1) - (_p distance2D (_x select 0)))} forEach _places;
        _in
    };
    private _deep = [_pos] call _fnc_deep;
    private _edge = !([_pos] call AIC_fnc_offMap); // (nothing outside of the map for a spot on it)
    private _hot = ([_cmd, _pos, AIC_STAGE_CLEAR] call AIC_fnc_nearestThreat) isNotEqualTo [];
    private _fnc_try = {
        params ["_p"];
        private _r = [_p] call _fnc_room;
        if (_r <= _room || {surfaceIsWater _p} || {_edge && {[_p] call AIC_fnc_offMap}} || {_place isNotEqualTo [] && {(_p distance2D _place) < _least}}
            || {(_ahead findIf {(_from distance2D _p) >= (_from distance2D _x)}) >= 0}
            || {([_p] call _fnc_deep) > _deep}
            || {!_hot && {([_cmd, _p, AIC_STAGE_CLEAR] call AIC_fnc_nearestThreat) isNotEqualTo []}}) exitWith {};
        _best = _p;
        _room = _r;
    };
    // along the roads (no footpaths, no bridges), the nearest first
    private _roads = (_pos nearRoads AIC_DROP_SEARCH) select {private _i = getRoadInfo _x; !(_i param [2, false]) && {!(_i param [8, false])}};
    _roads = _roads apply {private _p = getPosATL _x; [_p distance2D _pos, _p select 0, _p select 1]};
    _roads sort true;
    {
        [[_x select 1, _x select 2, 0]] call _fnc_try;
        if (_room >= _full) exitWith {};
    } forEach _roads;
    // else beside them
    if (_room < _full) then {
        {
            private _d = _x;
            {
                private _p = [_pos getPos [_d, _x], 30, "1 + meadow - 2*forest - 2*trees - 3*houses - 10*sea", 8] call AIC_fnc_bestPlace;
                if (_p isNotEqualTo []) then {[[_p select 0, _p select 1, 0]] call _fnc_try};
                if (_room >= _full) exitWith {};
            } forEach [0, 90, 180, 270, 45, 135, 225, 315];
            if (_room >= _full) exitWith {};
        } forEach [AIC_DROP_APART + 30, AIC_DROP_SEARCH * 0.6, AIC_DROP_SEARCH - 30];
    };
    if (_short && {_room < 1}) then {_best = []};
    if (!_short) then {
        ["%1: %2 sets its squad down at %3, %4 m from the usual spot at %5 (%6 other drops and vehicles, %7 shelled places near, room %8 %%, %9)", [
            _cmd getOrDefault ["side", sideUnknown], groupId _group, _best apply {round _x}, round (_best distance2D _pos), _pos apply {round _x},
            {(_x distance2D _pos) < AIC_DROP_APART} count _taken, {(_x distance2D _pos) < AIC_SHELL_OFF} count _shelled, round (100 * (_room min 1)),
            if (_eyes isEqualTo []) then {"no enemy place near"} else {format ["in view of the enemy: %1, the usual spot %2", [_best] call _fnc_seen, [_pos] call _fnc_seen]}
        ]] call AIC_fnc_log;
    };
};
if (_best isNotEqualTo []) then {_cmd set ["drops", _given + [[+_best, time, _group]]]};
_best
