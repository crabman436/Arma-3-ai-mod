/*
 * Name: AIC_fnc_garrisonLayout
 * Description:
 *   The lie of a place its garrison is laid out on, read from the terrain
 *   once per objective (cached in the objective key "layout" together with
 *   the radius it was made for; terrain never changes). Shared by
 *   AIC_fnc_garrisonPost (where each infantry group holds) and
 *   AIC_fnc_garrisonVehicles (where each vehicle stands):
 *     - "builtR": the radius of the built-up area: the distance within
 *       which 90 % of the houses inside the objective radius stand (at
 *       least 60 m). A place with fewer than AIC_LAYOUT_MIN_HOUSES houses
 *       (an airfield, open ground) is built up to its whole radius.
 *     - "large": the built-up area is wider than AIC_POST_LARGE: such a
 *       place is held in posts spread over it instead of one spot in the
 *       middle.
 *     - "ringR": the defensive ring, = "builtR".
 *     - "approaches": the roads coming in, [bearing, road position,
 *       outward direction, road width], at most AIC_APPROACH_MAX, at least
 *       AIC_APPROACH_GAP degrees apart: road segments (main road, road,
 *       track; no footpaths or bridges) crossing the band from 0.7 x ring
 *       to ring + 100 m that run outwards (within ~50 degrees of radial),
 *       the ones nearest ring + 20 m first.
 *     - "outposts": [bearing, position] every 45 degrees at 0.85 x ring:
 *       high open ground off the houses, trees, roads and runways
 *       (AIC_fnc_bestPlace, flat for a vehicle), where a vehicle or an
 *       observation post stands when no road comes in from that side.
 *     - "town": AIC_TOWN_DENSITY houses per square km or more.
 *     - "blocks": a large place divided into blocks (AIC_fnc_garrisonBlock,
 *       AIC_fnc_garrisonVehicles): the cells of one map-wide grid of
 *       AIC_BLOCK_SIZE m with at least two houses, [id "<x>_<y>", post
 *       beside the house nearest the cell's middle, distance and bearing
 *       from the centre, street spot [position, bearing] or []], in fill
 *       order: the middle first, then each time the block farthest from
 *       those before it (the outer fifth later), so the first n blocks cover the place evenly for
 *       any n. Empty with fewer than AIC_BLOCKS_MIN such cells.
 *
 * Parameters:
 *   0: HASHMAP - objective record ("pos", "radius")
 *
 * Returns:
 *   HASHMAP - "radius", "builtR", "ringR", "large", "houses", "approaches",
 *             "outposts", "town", "blocks" (empty map for a record without
 *             position)
 *
 * Example:
 *   private _layout = [_objRec] call AIC_fnc_garrisonLayout;
 *   if (_layout get "large") then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_obj", createHashMap, [createHashMap]]];

private _c = _obj getOrDefault ["pos", []];
if (!(_c isEqualType []) || {count _c < 2}) exitWith {createHashMap};
_c = [_c select 0, _c select 1, 0];
private _r = _obj getOrDefault ["radius", 300];
if (!(_r isEqualType 0) || {_r <= 0}) then {_r = 300};

// made once per objective (and again should the radius change)
private _layout = _obj getOrDefault ["layout", createHashMap];
if (_layout isEqualType createHashMap && {(_layout getOrDefault ["radius", -1]) isEqualTo _r}) exitWith {_layout};

// shared terrain layout cache across commanders (terrain/roads never change)
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _layouts = AIC_ns getOrDefault ["garrisonLayouts", createHashMap];
if !(_layouts isEqualType createHashMap) then { _layouts = createHashMap; };
if !("garrisonLayouts" in AIC_ns) then { AIC_ns set ["garrisonLayouts", _layouts]; };
private _layoutKey = format ["%1_%2_%3", round (_c select 0), round (_c select 1), round _r];
if (_layoutKey in _layouts) exitWith {
    private _cached = _layouts get _layoutKey;
    _obj set ["layout", _cached];
    _cached
};

// --- the built-up area ---------------------------------------------------------
// (map objects, nearest first: cheap even over a city)
private _houses = nearestTerrainObjects [_c, ["HOUSE", "BUILDING", "CHURCH", "CHAPEL", "HOSPITAL", "FUELSTATION"], _r, true, true];
private _n = count _houses;
private _builtR = if (_n < AIC_LAYOUT_MIN_HOUSES) then {
    _r
} else {
    (((_houses select (floor (0.9 * (_n - 1)))) distance2D _c) max 60) min _r
};
private _ringR = _builtR;
private _large = _builtR > AIC_POST_LARGE;

private _fnc_angDiff = {params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180)};

// --- the approaches: roads coming in across the ring ------------------------------
private _candKeys = [];
private _candData = [];
{
    private _d = _x distance2D _c;
    if (_d < (_ringR * 0.7) || {_d > (_ringR + 100)}) then {continue};
    private _info = getRoadInfo _x;
    _info params ["_type", "_w", "_ped", "", "", "", "_beg", "_end", ["_bridge", false]];
    if (!(_type in ["MAIN ROAD", "ROAD", "TRACK"]) || {_ped} || {_bridge}) then {continue};
    private _rp = getPosATL _x;
    _rp = [_rp select 0, _rp select 1, 0];
    private _b = _c getDir _rp;
    private _dir = _beg getDir _end;
    // running outwards: within ~50 degrees of radial, either way along it
    private _off = [_dir, _b] call _fnc_angDiff;
    if (_off > 50 && {_off < 130}) then {continue};
    if (_off >= 130) then {_dir = _dir + 180};
    private _idx = _candData pushBack [_b, _rp, _dir % 360, _w max 4];
    _candKeys pushBack [abs (_d - (_ringR + 20)), _b, _idx];
} forEach (_c nearRoads (_ringR + 100));
_candKeys sort true;
private _approaches = [];
{
    (_candData select (_x select 2)) params ["_b", "_rp", "_dir", "_w"];
    if ((count _approaches) >= AIC_APPROACH_MAX) exitWith {};
    if ((_approaches findIf {([_x select 0, _b] call _fnc_angDiff) < AIC_APPROACH_GAP}) >= 0) then {continue};
    if ([_rp] call AIC_fnc_onRunway) then {continue};
    _approaches pushBack [_b, _rp, _dir, _w];
} forEach _candKeys;

// --- outposts: open high ground on the ring where no road comes in ------------------
private _outposts = [];
for "_b" from 0 to 315 step 45 do {
    private _p = _c getPos [_ringR * 0.85, _b];
    _p = [_p select 0, _p select 1, 0];
    private _q = [_p, (_ringR * 0.25) min 80, "hills + meadow - 2*houses - trees - 10*sea", 7] call AIC_fnc_bestPlace;
    if (_q isNotEqualTo [] && {isOnRoad _q}) then {_q = []};
    if (_q isEqualTo [] && {!surfaceIsWater _p} && {!isOnRoad _p}
        && {(_p isFlatEmpty [4, -1, 0.4, 4, 0, false]) isNotEqualTo []}) then {_q = _p};
    if (_q isNotEqualTo [] && {!([_q] call AIC_fnc_onRunway)}) then {_outposts pushBack [_b, _q]};
};

// --- blocks: the cells of a map-wide grid with houses in them -----------------------
private _blocks = [];
if (_large && {_n >= AIC_LAYOUT_MIN_HOUSES}) then {
    private _dy = AIC_BLOCK_SIZE * 0.87;
    private _cells = [];
    for "_j" from (floor (((_c select 1) - _builtR) / _dy)) to (ceil (((_c select 1) + _builtR) / _dy)) do {
        private _shift = if (_j % 2 == 0) then {0} else {AIC_BLOCK_SIZE / 2};
        for "_i" from (floor (((_c select 0) - _builtR) / AIC_BLOCK_SIZE)) to (ceil (((_c select 0) + _builtR) / AIC_BLOCK_SIZE)) do {
            private _p = [_i * AIC_BLOCK_SIZE + _shift, _j * _dy, 0];
            private _d = _p distance2D _c;
            if (_d > _builtR) then {continue};
            private _near = nearestTerrainObjects [_p, ["HOUSE", "BUILDING", "CHURCH", "CHAPEL", "HOSPITAL"], AIC_BLOCK_SIZE * 0.55, true, true];
            if (count _near < 2) then {continue};
            private _h = getPosATL (_near select 0);
            private _post = _h getPos [6, _h getDir _c];
            if (surfaceIsWater _post) then {continue};
            _post = [_post select 0, _post select 1, 0];
            // a place for a vehicle: at the side of the block's street, looking out along it
            private _street = [];
            {
                private _info = getRoadInfo _x;
                _info params ["_type", "_w", "_ped", "", "", "", "_beg", "_end", ["_bridge", false]];
                if (_type in ["MAIN ROAD", "ROAD", "TRACK"] && {!_ped} && {!_bridge}) exitWith {
                    private _dir = _beg getDir _end;
                    if (([_dir, _c getDir _x] call _fnc_angDiff) > 90) then {_dir = (_dir + 180) % 360};
                    private _s = (getPosATL _x) getPos [((_w / 2) - 1.5) max 1, _dir + 90];
                    _street = [[_s select 0, _s select 1, 0], _dir];
                };
            } forEach (_post nearRoads (AIC_BLOCK_SIZE * 0.45));
            _cells pushBack [format ["%1_%2", _i, _j], _post, _c distance2D _post, _c getDir _post, _street];
        };
    };
    if (count _cells >= AIC_BLOCKS_MIN) then {
        // fill order (greedy: the block farthest from those already chosen;
        // the outermost houses count half, a small garrison does not start there)
        private _gap = _cells apply {1e6 - (_x select 2)};
        private _worth = _cells apply {[1, 0.5] select ((_x select 2) > 0.8 * _builtR)};
        for "_k" from 1 to (count _cells) do {
            private _best = 0;
            {if (_x * (_worth select _forEachIndex) > (_gap select _best) * (_worth select _best)) then {_best = _forEachIndex}} forEach _gap;
            private _b = _cells select _best;
            _blocks pushBack _b;
            private _bp = _b select 1;
            {_gap set [_forEachIndex, (_gap select _forEachIndex) min ((_x select 1) distance2D _bp)]} forEach _cells;
            _gap set [_best, -1e6];
        };
    };
};

_layout = createHashMapFromArray [
    ["radius", _r],
    ["town", _n >= AIC_TOWN_DENSITY * pi * (_builtR / 1000) ^ 2],
    ["blocks", _blocks],
    ["builtR", _builtR],
    ["ringR", _ringR],
    ["large", _large],
    ["houses", _n],
    ["approaches", _approaches],
    ["outposts", _outposts]
];
_layouts set [_layoutKey, _layout];
_obj set ["layout", _layout];

["garrison: layout of '%1': %2 houses, built up to %3 m of %4, %5 approaches, %6 outposts%7, %8 blocks", [
    _obj getOrDefault ["name", _obj getOrDefault ["id", ""]], _n, round _builtR, round _r,
    count _approaches, count _outposts, ["", " (held in posts)"] select _large, count _blocks
]] call AIC_fnc_log;

_layout
