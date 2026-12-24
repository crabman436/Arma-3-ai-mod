/*
 * Name: AIC_fnc_hullRoom
 * Description:
 *   Whether something can be put down at a place without its hull standing in
 *   another one: vehicles (also wrecks, and aircraft on the ground), and for a
 *   vehicle the containers and heavy crates as well. The engine throws two
 *   hulls that are put into each other apart: the crews die at once, at no
 *   damage to the vehicle, and it may land far away or blow up. Two trucks nose
 *   to tail do so with their middles 9 m apart, so how far the middles are from
 *   each other says too little. Tripod guns, sandbags and barriers do nothing.
 *
 * Parameters:
 *   0: OBJECT or ARRAY - the vehicle; for a thing that is still to be made
 *      [half its width, half its length] in m
 *   1: ARRAY  - where its middle is to be (2D or 3D)
 *   2: NUMBER - bearing it is to have
 *   3: ARRAY  - (optional) objects that do not count, default []
 *
 * Returns:
 *   BOOL - true = every other hull is AIC_HULL_ROOM m away or more
 *
 * Example:
 *   if ([_vehicle, _slot, _dir] call AIC_fnc_hullRoom) then {_vehicle setPosATL _slot};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_what", objNull, [objNull, []]], ["_pos", [], [[]]], ["_dir", 0, [0]], ["_but", [], [[]]]];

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
private _kinds = ["LandVehicle", "Air"] + (if (_isVehicle) then {["ReammoBox_F"] + AIC_DEPOT_FUEL + AIC_DEPOT_REPAIR + AIC_FORT_FUEL + AIC_FORT_REPAIR} else {[]});
private _near = (nearestObjects [_pos, _kinds, _w + _l + 14, true]) - _but;
if (_isVehicle) then {_near = _near - [_what]};
(_near findIf {
    !(_x isKindOf "StaticWeapon") && {!(_x isKindOf "Air") || {isTouchingGround _x}} && {isNull (attachedTo _x)} && {
        ([_x, getPosATL _x, getDir _x] call _fnc_box) params ["_m2", "_d2", "_w2", "_l2"];
        private _dx = (_m2 select 0) - (_m select 0);
        private _dy = (_m2 select 1) - (_m select 1);
        // (two rectangles are clear of each other when they are so seen along a side of one of them)
        ([_dir, _dir + 90, _d2, _d2 + 90] findIf {
            (abs (_dx * sin _x + _dy * cos _x)) >= AIC_HULL_ROOM
                + _l * abs (cos (_x - _dir)) + _w * abs (sin (_x - _dir)) + _l2 * abs (cos (_x - _d2)) + _w2 * abs (sin (_x - _d2))
        }) < 0
    }
}) < 0
