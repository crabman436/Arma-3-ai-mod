/*
 * Name: AIC_fnc_hullRoom
 * Description:
 *   Whether something can be put down at a place without its hull standing in
 *   another one: vehicles (also wrecks, and aircraft on the ground), and for a
 *   vehicle the containers and heavy crates as well. The engine throws two
 *   hulls that are put into each other apart: the crews die at once, at no
 *   damage to the vehicle, and it may land far away or blow up. Two trucks nose
 *   to tail do so with their middles 9 m apart, so how far the middles are from
 *   each other says too little.
 *   What is put down by the mod itself (argument 4) is held to more: a gun is a
 *   hull too (a sandbag set into one threw it 140 m), and a gun or a container
 *   may not stand in a house, a wall, a rock or a sandbag either (a gun set up
 *   inside a house blew up and killed its gunner).
 *
 * Parameters:
 *   0: OBJECT or ARRAY - the vehicle; for a thing that is still to be made
 *      [half its width, half its length] in m
 *   1: ARRAY  - where its middle is to be (2D or 3D)
 *   2: NUMBER - bearing it is to have
 *   3: ARRAY  - (optional) objects that do not count, default []
 *   4: STRING - (optional) "" (default): as above, guns do not count.
 *      "GUNS" (for what does not move, such as sandbags): guns, boxes and
 *      containers count as well, and only hulls that overlap.
 *      "SOLID" (for guns and containers): guns, boxes and containers count, and
 *      nothing with a geometry may be inside the rectangle or above it.
 *
 * Returns:
 *   BOOL - true = every other hull is AIC_HULL_ROOM m away or more ("GUNS": none
 *          overlaps), and with "SOLID" the place is empty
 *
 * Example:
 *   if ([_vehicle, _slot, _dir] call AIC_fnc_hullRoom) then {_vehicle setPosATL _slot};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_what", objNull, [objNull, []]], ["_pos", [], [[]]], ["_dir", 0, [0]], ["_but", [], [[]]], ["_also", "", [""]]];

if (count _pos < 2 || {_what isEqualType objNull && {isNull _what}}) exitWith {false};
_pos = [_pos select 0, _pos select 1, 0];
// [middle, bearing, half the width, half the length]
private _fnc_box = {
    params ["_o", "_p", "_d"];
    if (_o isEqualType []) exitWith {[_p, _d, _o select 0, _o select 1]};
    (boundingBoxReal [_o, "Geometry"]) params ["_lo", "_hi"];
    _lo params ["_x0", "_y0"];
    _hi params ["_x1", "_y1"];
    [(_p getPos [(_y0 + _y1) / 2, _d]) getPos [(_x0 + _x1) / 2, _d + 90], _d, (_x1 - _x0) / 2, (_y1 - _y0) / 2]
};
([_what, _pos, _dir] call _fnc_box) params ["_m", "", "_w", "_l"];
private _isVehicle = _what isEqualType objNull;
// (what a base and its depot put up, by name: not all of it is an ammunition box to the engine)
private _kinds = ["LandVehicle", "Air"] + (if (_isVehicle || {_also isNotEqualTo ""}) then {["ReammoBox_F"] + AIC_DEPOT_FUEL + AIC_DEPOT_REPAIR + AIC_FORT_FUEL + AIC_FORT_REPAIR} else {[]});
private _room = [AIC_HULL_ROOM, 0] select (_also isEqualTo "GUNS");
private _near = (nearestObjects [_pos, _kinds, _w + _l + 14, true]) - _but;
if (_isVehicle) then {_near = _near - [_what]};
private _clear = (_near findIf {
    (_also isNotEqualTo "" || {!(_x isKindOf "StaticWeapon")}) && {!(_x isKindOf "Air") || {isTouchingGround _x}} && {isNull (attachedTo _x)} && {
        ([_x, getPosATL _x, getDir _x] call _fnc_box) params ["_m2", "_d2", "_w2", "_l2"];
        private _dx = (_m2 select 0) - (_m select 0);
        private _dy = (_m2 select 1) - (_m select 1);
        // (two rectangles are clear of each other when they are so seen along a side of one of them)
        ([_dir, _dir + 90, _d2, _d2 + 90] findIf {
            (abs (_dx * sin _x + _dy * cos _x)) >= _room
                + _l * abs (cos (_x - _dir)) + _w * abs (sin (_x - _dir)) + _l2 * abs (cos (_x - _d2)) + _w2 * abs (sin (_x - _d2))
        }) < 0
    }
}) < 0;
if (!_clear || {_also isNotEqualTo "SOLID"}) exitWith {_clear};

// lines through the rectangle, near the ground and at a man's hip, and from above (a roof; inside a
// house no wall may be within reach)
private _skip = if (_isVehicle) then {_what} else {objNull};
// a point of the rectangle (across, along), so high above the ground under it
private _fnc_at = {
    params ["_a", "_b", "_up"];
    private _px = (_m select 0) + _a * cos _dir + _b * sin _dir;
    private _py = (_m select 1) - _a * sin _dir + _b * cos _dir;
    [_px, _py, (getTerrainHeightASL [_px, _py]) + _up]
};
private _fnc_hit = {
    params ["_from", "_to"];
    ((lineIntersectsSurfaces [_from, _to, _skip, objNull, true, 8, "GEOM", "NONE"]) findIf {
        private _o = _x select 2;
        !isNull _o && {!(_o isKindOf "CAManBase")} && {!(_o in _but)}
    }) >= 0
};
// (no two lines more than 0.6 m apart: a sandbag is no wider)
private _fnc_steps = {
    private _n = ceil (_this / 0.3);
    private _list = [];
    for "_i" from 0 to _n do {_list pushBack (_this * (2 * _i / (_n max 1) - 1))};
    _list
};
private _lines = [];
{
    private _up = _x;
    {_lines pushBack [[_x, -_l, _up], [_x, _l, _up]]} forEach (_w call _fnc_steps);
    {_lines pushBack [[-_w, _x, _up], [_w, _x, _up]]} forEach (_l call _fnc_steps);
} forEach [0.3, 0.9];
{
    private _a = _x;
    {_lines pushBack [[_a, _x, 12], [_a, _x, 0.2]]} forEach [-_l, 0, _l];
} forEach [-_w, 0, _w];
(_lines findIf {[(_x select 0) call _fnc_at, (_x select 1) call _fnc_at] call _fnc_hit}) < 0
