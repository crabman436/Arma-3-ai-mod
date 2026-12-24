/*
 * Name: AIC_fnc_gunshipPosition
 * Description:
 *   Where an attack helicopter fights from and where it turns away to
 *   (setting "gunshipsKeepAway"), for AIC_fnc_tasksAir. Of the positions
 *   AIC_CAS_IP_HELI m from the target, up to AIC_CAS_ROUND degrees to either
 *   side of the straight way, the one with the least
 *   danger, there and on the far side of the target, where a pilot who does not stop
 *   in time comes out. Dangerous are air defences (AIC_fnc_airDefences), the
 *   places the enemy holds (AIC_fnc_enemyPlaces), and vehicles and static
 *   weapons seen in the last AIC_CAS_KEEP_AGE s within AIC_CAS_KEEP_OFF m: their cannons
 *   and machine guns bring helicopters down as well. A long way round counts a
 *   little, so does the side the last attack on this target came from; more than 90
 *   degrees count much: what is behind the enemy nobody has seen, it only looks
 *   safe, and from there the fire goes towards our own men. A position with own or
 *   allied men in the line of fire up to AIC_CAS_BEHIND m behind the target is
 *   taken only when all have some; then the one where they are farthest off (the
 *   strike is not called off for it: AIC_CAS_DANGER_CLOSE decides that). It
 *   turns away outwards from there, never across the front of the enemy.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - target position
 *   2: ARRAY   - where the helicopter is
 *   3: NUMBER  - (optional) bearing from the target its last attack came from, -1 (default) for none
 *
 * Returns:
 *   ARRAY - [bearing from the target, position, where it turns away to]
 *
 * Example:
 *   ([_cmd, _target, getPosATL _heli] call AIC_fnc_gunshipPosition) params ["_bearing", "_position", "_away"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_target", [], [[]]], ["_from", [], [[]]], ["_last", -1, [0]]];

// [position, radius, weight]
private _dangers = ([_cmd] call AIC_fnc_airDefences) apply {[_x select 0, [1100, 2200] select ((_x select 1) >= 2), 1000 * (_x select 1)]};
{_dangers pushBack [_x select 0, _x select 1, 300]} forEach ([_cmd, AIC_AIR_PLACE_KEEP] call AIC_fnc_enemyPlaces);
{
    if !(_x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR", "STATIC"]}) then {continue};
    private _p = _x getOrDefault ["pos", []];
    // (what stands at the target is the target)
    if (count _p < 2 || {(time - (_x getOrDefault ["lastSeen", -1e6])) > AIC_CAS_KEEP_AGE} || {(_p distance2D _target) < 300}) then {continue};
    _dangers pushBack [_p, AIC_CAS_KEEP_OFF, 200];
} forEach (_cmd getOrDefault ["knownEnemies", []]);
// (too far off to count at any of the places asked about)
_dangers = _dangers select {((_x select 0) distance2D _target) < (_x select 1) + AIC_CAS_IP_HELI + AIC_CAS_AWAY};
private _fnc_danger = {
    params ["_at"];
    private _sum = 0;
    {
        _x params ["_p", "_r", "_w"];
        _sum = _sum + _w * ((1 - (_at distance2D _p) / (_r max 1)) max 0);
    } forEach _dangers;
    _sum
};

// own men round the target, one point for those within 50 m of each other: [m from it, bearing from it]
private _side = _cmd getOrDefault ["side", sideUnknown];
private _points = [];
{
    private _man = if (_x isKindOf "CAManBase") then {_x} else {effectiveCommander _x};
    if (!alive _man) then {continue};
    private _s = side group _man;
    if (_s isEqualTo _side || {_s in [west, east, independent] && {(_side getFriend _s) >= AIC_HOSTILE_FRIEND}}) then {
        _points pushBackUnique [50 * round ((getPosATL _x select 0) / 50), 50 * round ((getPosATL _x select 1) / 50), 0];
    };
} forEach ([_target select 0, _target select 1, 0] nearEntities [["CAManBase", "LandVehicle"], AIC_CAS_BEHIND]);
private _own = _points apply {[_x distance2D _target, _target getDir _x]};
// m behind the target the first of them stand in the line of fire from a bearing, 1e6: nobody
private _fnc_behind = {
    params ["_bearing"];
    private _least = 1e6;
    {
        _x params ["_m", "_dir"];
        private _off = _dir - _bearing - 180;
        private _along = _m * cos _off;
        if (_along > 0 && {abs (_m * sin _off) < AIC_CAS_BEHIND_WIDE + 0.2 * _along}) then {_least = _least min _m};
    } forEach _own;
    _least
};

private _direct = _target getDir _from;
private _best = _direct;
private _bestCost = 1e9;
for "_i" from 0 to (2 * floor (AIC_CAS_ROUND / 20)) do {
    // (0, 20, -20, 40, -40 ...: the direct way first)
    private _turn = 20 * ceil (_i / 2) * ([1, -1] select (_i % 2 == 0));
    private _bearing = (_direct + _turn + 360) % 360;
    private _cost = ([_target getPos [AIC_CAS_IP_HELI, _bearing]] call _fnc_danger)
        + 0.5 * ([_target getPos [AIC_CAS_PAST, _bearing + 180]] call _fnc_danger)
        + 0.5 * abs _turn + 2.5 * (((abs _turn) - 90) max 0);
    if (_last >= 0 && {(abs (((_bearing - _last + 540) % 360) - 180)) < 40}) then {_cost = _cost + AIC_CAS_SAME_SIDE};
    private _behind = [_bearing] call _fnc_behind;
    if (_behind < 1e6) then {_cost = _cost + 1e5 + 100 * ((AIC_CAS_BEHIND - _behind) max 0)};
    if (_cost < _bestCost) then {_bestCost = _cost; _best = _bearing};
};

private _away = [];
_bestCost = 1e9;
{
    private _p = _target getPos [AIC_CAS_IP_HELI + AIC_CAS_AWAY, _best + _x];
    private _cost = ([_p] call _fnc_danger) + 0.5 * abs _x;
    if (_cost < _bestCost) then {_bestCost = _cost; _away = [_p select 0, _p select 1, 0]};
} forEach [0, 30, -30, 60, -60];

private _position = _target getPos [AIC_CAS_IP_HELI, _best];
[_best, [_position select 0, _position select 1, 0], _away]
