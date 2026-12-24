/*
 * Name: AIC_fnc_dropBehind
 * Description:
 *   Where a vehicle sets a squad down that goes to an assembly area (setting
 *   "dropBehind"): behind it, as seen from the place that is attacked. On the
 *   side the vehicle comes from, as long as that is no more than AIC_DROP_SIDE
 *   degrees off straight behind, else at the most AIC_DROP_SIDE degrees to that
 *   side: a vehicle that comes from the far side of the place, or by a way
 *   round it, would else stop at its edge, and the squad would have to walk
 *   along it under fire.
 *   The spot is farther from the place than the assembly area, on dry land,
 *   with no enemy known within AIC_STAGE_CLEAR m, and no nearer to another
 *   place the enemy holds than the assembly area (or AIC_PLACE_KEEP_OFF m from
 *   its edge). On a road within 120 m if one of the directions has one like
 *   that, else on open ground that is flat enough for a vehicle.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - assembly area
 *   2: ARRAY   - place that is attacked
 *   3: ARRAY   - where the vehicle comes from
 *   4: NUMBER  - m from the assembly area
 *   5: STRING  - (optional) objective id of the place, default ""
 *
 * Returns:
 *   ARRAY - [x, y, 0]; the assembly area itself when no direction has such a
 *           spot, [] for positions that are none
 *
 * Example:
 *   private _drop = [_cmd, _stage, _pos, getPosATL _truck, AIC_DROP_OFFSET_GROUND, _id] call AIC_fnc_dropBehind;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_stage", [], [[]]],
    ["_place", [], [[]]],
    ["_from", [], [[]]],
    ["_off", AIC_DROP_OFFSET_GROUND, [0]],
    ["_objective", "", [""]]
];

if (count _stage < 2 || {count _place < 2} || {count _from < 2}) exitWith {[]};
private _far = _stage distance2D _place;
private _behind = _place getDir _stage;
private _turn = ((((_stage getDir _from) - _behind + 540) % 360) - 180) max -AIC_DROP_SIDE min AIC_DROP_SIDE;

private _places = [_cmd, AIC_PLACE_KEEP_OFF, _objective] call AIC_fnc_enemyPlaces;
// m too near to another place he holds
private _fnc_deep = {
    params ["_p"];
    private _in = 0;
    {_in = _in max ((_x select 1) - (_p distance2D (_x select 0)))} forEach _places;
    _in
};
private _deep = [_stage] call _fnc_deep;
private _edge = !([_stage] call AIC_fnc_offMap); // (it lies farther out than the assembly area: not outside of the map)
private _fnc_ok = {
    params ["_p"];
    !surfaceIsWater _p && {!_edge || {!([_p] call AIC_fnc_offMap)}} && {(_p distance2D _place) > _far} && {([_p] call _fnc_deep) <= _deep}
    && {([_cmd, _p, AIC_STAGE_CLEAR] call AIC_fnc_nearestThreat) isEqualTo []}
};

private _tries = [_turn];
{_tries pushBackUnique _x} forEach [0, AIC_DROP_SIDE / 2, -AIC_DROP_SIDE / 2, AIC_DROP_SIDE, -AIC_DROP_SIDE];
_tries = _tries apply {
    private _p = _stage getPos [_off, _behind + _x];
    [_p select 0, _p select 1, 0]
};
private _spot = [];
{
    // (gives the point itself back when there is none)
    private _road = [_x, 120] call AIC_fnc_roadPos;
    if (_road isNotEqualTo _x && {[_road] call _fnc_ok}) exitWith {_spot = _road};
} forEach _tries;
if (_spot isEqualTo []) then {
    {
        private _p = [_x, 60, "1 + meadow - 2*forest - 2*trees - 3*houses - 10*sea", 8] call AIC_fnc_bestPlace;
        if (_p isNotEqualTo [] && {[_p] call _fnc_ok}) exitWith {_spot = _p};
    } forEach _tries;
};
if (_spot isEqualTo []) then {_spot = [_stage select 0, _stage select 1, 0]};
_spot
