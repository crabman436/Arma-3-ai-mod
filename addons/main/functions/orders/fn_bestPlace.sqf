/*
 * Name: AIC_fnc_bestPlace
 * Description:
 *   A spot near a position chosen by the engine's terrain scoring
 *   (selectBestPlaces): an expression over forest, trees, meadow, hills,
 *   houses and sea, each 0..1 at the sample point. Samples are spaced about
 *   a twelfth of the radius apart (8 m at least, 40 m at most), so the call
 *   stays cheap. The best dry spot on the map with a positive score wins; with a flat
 *   size the spot must also be flat and empty for that size (isFlatEmpty),
 *   so a vehicle or helicopter fits. With a position to look at, the spot
 *   must also have a terrain line of sight to it (eye 2 m above the spot,
 *   2 m above the position; trees and buildings are not counted), as an
 *   overwatch or observation post needs (AIC_fnc_orderRecon).
 *   The one place every position search goes through (landing zones,
 *   assembly areas, overwatch, flanking points, motor pools), so they all
 *   read the terrain the same way.
 *
 * Parameters:
 *   0: ARRAY  - centre position
 *   1: NUMBER - search radius
 *   2: STRING - expression, e.g. "meadow - forest - 3*houses - 10*sea"
 *   3: NUMBER - (optional) flat / empty size the spot must have, 0 = any,
 *               default 0
 *   4: ARRAY  - (optional) position the spot must see, [] = any, default []
 *   5: ARRAY  - (optional) position the spot must be hidden from (terrain
 *               dead ground), [] = any, default []
 *   6: ARRAY  - (optional) [position, m] the spot must be at least that far
 *               from, [] = any, default []
 *
 * Returns:
 *   ARRAY - [x, y, 0], or [] when nothing scores above zero
 *
 * Example:
 *   private _lz = [_pos, 150, "meadow - forest - 2*trees - 3*houses - 10*sea", 12] call AIC_fnc_bestPlace;
 *   private _op = [_pos, 150, "2*hills + forest - 2*houses - 10*sea", 0, _objPos] call AIC_fnc_bestPlace;
 */

params [
    ["_center", [], [[]]],
    ["_radius", 150, [0]],
    ["_expression", "", [""]],
    ["_flat", 0, [0]],
    ["_lookAt", [], [[]]],
    ["_hideFrom", [], [[]]],
    ["_keep", [], [[]]]
];

if (count _center < 2 || {_radius <= 0} || {_expression isEqualTo ""}) exitWith {[]};
private _c = [_center select 0, _center select 1, 0];
private _precision = ((_radius / 12) max 8) min 40;
private _eyeTarget = if (count _lookAt >= 2) then {(AGLToASL [_lookAt select 0, _lookAt select 1, 0]) vectorAdd [0, 0, 2]} else {[]};
private _hideEye = if (count _hideFrom >= 2) then {(AGLToASL [_hideFrom select 0, _hideFrom select 1, 0]) vectorAdd [0, 0, 2]} else {[]};

private _edge = !([_c] call AIC_fnc_offMap); // (round a place that lies outside itself: anywhere)
private _found = [];
{
    _x params ["_p", "_score"];
    if (_score <= 0) exitWith {};
    private _q = [_p select 0, _p select 1, 0];
    if (surfaceIsWater _q || {_edge && {[_q] call AIC_fnc_offMap}}) then {continue};
    if (_keep isNotEqualTo [] && {(_q distance2D (_keep select 0)) < (_keep select 1)}) then {continue};
    if (_flat > 0 && {(_q isFlatEmpty [_flat, -1, 0.35, _flat, 0, false]) isEqualTo []}) then {continue};
    if (_eyeTarget isNotEqualTo [] && {terrainIntersectASL [(AGLToASL _q) vectorAdd [0, 0, 2], _eyeTarget]}) then {continue};
    if (_hideEye isNotEqualTo [] && {!terrainIntersectASL [(AGLToASL _q) vectorAdd [0, 0, 2], _hideEye]}) then {continue};
    _found = _q;
    break;
} forEach (selectBestPlaces [_c, _radius, _expression, _precision, [8, 24] select (_keep isNotEqualTo [] || {_edge && {
    // (a circle over the edge: the best eight may all lie outside)
    (selectMin [_c select 0, _c select 1, worldSize - (_c select 0), worldSize - (_c select 1)]) < _radius
}})]);

_found
