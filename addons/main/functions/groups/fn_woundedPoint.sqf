/*
 * Name: AIC_fnc_woundedPoint
 * Description:
 *   The collecting point for the wounded lying near a position (server;
 *   setting "woundedPoint", AIC_fnc_woundedCycle): the nearest one there is
 *   within AIC_POINT_RANGE m, else a new one, in this order:
 *     - AIC_POINT_BACK m behind the assembly area of an assault that is
 *       fought near by (AIC_fnc_assaultFor);
 *     - away from the nearest known enemy, as far as a truck needs it
 *       (AIC_CONVOY_DANGER m);
 *     - with no enemy known near him, right there;
 *     - out of a place the enemy holds, the shortest way.
 *   It lies beside a road if there is one within 120 m, in cover, where the
 *   enemy does not see it if possible. No enemy may be known within
 *   AIC_CONVOY_DANGER m of it, it lies in no place he holds nor within
 *   AIC_ROAD_OFF m of its edge, and there is no water on the straight line
 *   there: that is the way the man is carried (AIC_fnc_carryMan).
 *   The points are the commander's "woundedPoints", a list of HashMaps:
 *   "pos", "used" (time somebody last needed it), "first" (time since when
 *   somebody lies there).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position of the wounded man
 *
 * Returns:
 *   ARRAY - [x, y, 0], or [] when there is no safe place within reach
 *
 * Example:
 *   private _point = [_cmd, getPosATL _unit] call AIC_fnc_woundedPoint;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

if (!isServer || {count _cmd == 0} || {count _pos < 2}) exitWith {[]};
_pos = [_pos select 0, _pos select 1, 0];
private _points = _cmd getOrDefault ["woundedPoints", [], true];
private _fnc_safe = {([_cmd, _this, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isEqualTo [] && {!([_cmd, _this, AIC_ROAD_OFF] call AIC_fnc_inEnemyPlace)}};
private _fnc_dry = {
    private _dir = _pos getDir _this;
    private _dry = true;
    for "_m" from 10 to (_pos distance2D _this) step 15 do {
        if (surfaceIsWater (_pos getPos [_m, _dir])) exitWith {_dry = false};
    };
    _dry
};

private _best = [];
private _near = AIC_POINT_RANGE;
{
    private _p = _x get "pos";
    private _d = _p distance2D _pos;
    if (_d < _near && {_p call _fnc_safe} && {_p call _fnc_dry}) then {_near = _d; _best = _p};
} forEach _points;
if (_best isNotEqualTo []) exitWith {_best};

// where about, and whom it is to be hidden from
private _tries = [];
private _threat = [_cmd, _pos, 1500] call AIC_fnc_nearestThreat;
{
    private _stage = _y getOrDefault ["stage", []];
    private _target = _y getOrDefault ["pos", []];
    if (count _stage < 2 || {count _target < 2}) then {continue};
    private _back = _stage getPos [AIC_POINT_BACK, _target getDir _stage];
    if ((_back distance2D _pos) < AIC_POINT_RANGE) then {_tries pushBack [_back, _target]};
} forEach (_cmd getOrDefault ["assaults", createHashMap]);
_tries pushBack (if (_threat isEqualTo []) then {[_pos, []]} else {
    [_pos getPos [(AIC_CONVOY_DANGER + 80 - (_threat distance2D _pos)) max 0, _threat getDir _pos], _threat]
});
// (he lies within AIC_ROAD_OFF m of a place the enemy holds and nobody attacks: a squad that came past, an attack
// that was called off. A little farther than that, the search for cover moves it by up to 35 m)
{
    _x params ["_town", "_off"];
    private _d = _town distance2D _pos;
    if (_d < _off) then {_tries pushBack [_pos getPos [_off + 50 - _d, _town getDir _pos], _town]};
} forEach ([_cmd, AIC_ROAD_OFF] call AIC_fnc_enemyPlaces);
{
    _x params ["_at", "_from"];
    private _road = [_at, 120] call AIC_fnc_roadPos;
    // (a road nearer to the enemy is no use)
    if !(_road call _fnc_safe) then {_road = [_at select 0, _at select 1, 0]};
    private _spot = [];
    {
        _spot = [_road, 35, "forest + trees + 0.5*houses - 10*sea", 0, [], _x] call AIC_fnc_bestPlace;
        if (_spot isNotEqualTo []) then {break};
    } forEach ([[_from, []], [[]]] select (_from isEqualTo []));
    if (_spot isEqualTo []) then {_spot = _road};
    // (beside the road, not on it)
    if ((_spot nearRoads 7) isNotEqualTo []) then {_spot = _spot getPos [10, if (_from isEqualTo []) then {random 360} else {_from getDir _spot}]};
    _spot = [_spot select 0, _spot select 1, 0];
    if (surfaceIsWater _spot || {(_spot distance2D _pos) > AIC_POINT_RANGE} || {!(_spot call _fnc_safe)} || {!(_spot call _fnc_dry)}) then {continue};
    _best = _spot;
    break;
} forEach _tries;
if (_best isEqualTo []) exitWith {[]};

_points pushBack createHashMapFromArray [["pos", _best], ["used", time]];
["%1: collecting point for the wounded at %2", [_cmd getOrDefault ["side", sideUnknown], mapGridPosition _best]] call AIC_fnc_log;
_best
