/*
 * Name: AIC_fnc_gunshipPosition
 * Description:
 *   Where an attack helicopter fights from and where it turns away to
 *   (setting "gunshipsKeepAway"), for AIC_fnc_tasksAir. Of the positions all
 *   round the target, AIC_CAS_IP_HELI m from it, the one with the least
 *   danger, there and on the far side of the target, where a pilot who does not stop
 *   in time comes out. Dangerous are air defences (AIC_fnc_airDefences), the
 *   places the enemy holds (AIC_fnc_enemyPlaces), and vehicles and static
 *   weapons seen in the last AIC_CAS_KEEP_AGE s within AIC_CAS_KEEP_OFF m: their cannons
 *   and machine guns bring helicopters down as well. A long way round counts a
 *   little, so does the side the last attack on this target came from. It turns away
 *   outwards from there, never across the front of the enemy.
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
private _fnc_danger = {
    params ["_at"];
    private _sum = 0;
    {
        _x params ["_p", "_r", "_w"];
        _sum = _sum + _w * ((1 - (_at distance2D _p) / (_r max 1)) max 0);
    } forEach _dangers;
    _sum
};

private _direct = _target getDir _from;
private _best = _direct;
private _bestCost = 1e9;
for "_i" from 0 to 17 do {
    // (0, 20, -20, 40, -40 ...: the direct way first)
    private _turn = 20 * ceil (_i / 2) * ([1, -1] select (_i % 2 == 0));
    private _bearing = (_direct + _turn + 360) % 360;
    private _cost = ([_target getPos [AIC_CAS_IP_HELI, _bearing]] call _fnc_danger)
        + 0.5 * ([_target getPos [AIC_CAS_PAST, _bearing + 180]] call _fnc_danger)
        + 0.5 * abs _turn;
    if (_last >= 0 && {(abs (((_bearing - _last + 540) % 360) - 180)) < 40}) then {_cost = _cost + AIC_CAS_SAME_SIDE};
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
