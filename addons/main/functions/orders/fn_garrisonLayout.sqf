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
 *       observation post stands when no road comes in from that side. In a
 *       large place only with a road that leads on within AIC_VEHPOST_ROAD m.
 *     - "town": AIC_TOWN_DENSITY houses per square km or more.
 *     - "blocks": a large place divided into blocks (AIC_fnc_garrisonBlock,
 *       AIC_fnc_garrisonVehicles): the cells of one map-wide grid of
 *       AIC_BLOCK_SIZE m with at least two houses, [id "<x>_<y>", post
 *       beside the house nearest the cell's middle, distance and bearing
 *       from the centre, street spot [position, bearing] or []], in fill
 *       order: the middle first, then each time the block farthest from
 *       those before it (the outer fifth later), so the first n blocks cover the place evenly for
 *       any n. Empty with fewer than AIC_BLOCKS_MIN such cells.
 *     - "slots": the posts for vehicles (AIC_fnc_garrisonVehicles), each
 *       where the roads reach: [id, position, facing, kind, bearing and
 *       distance from the centre, whether it is on a road, free directions
 *       (AIC_fnc_fieldOfFire), the clearer place near by [position, free
 *       directions] or [] (setting "fieldOfFire")]. The clearer place: beside
 *       the same road up to AIC_FIRE_REACH m along it, outwards too, or on the
 *       same side of the ring; AIC_FIRE_WORTH directions better or more. Only roads that
 *       lead on count (joined to at least a tenth of the roads in and round
 *       the place). Beside a road means a dry, flat spot off every road with
 *       nothing within 2.5 m and no wall, fence or house between it and the
 *       road.
 *         "APPROACH" A<n>: beside each road coming in, 5-35 m inside the
 *           ring, looking out along it; the side of the road itself when
 *           there is no room beside it,
 *         "OUTPOST" O<n>: the outposts, looking outwards,
 *         "STREET" S<block>: beside a street in each block, looking out
 *           along it; its edge when there is no room,
 *         "CORE" C<n>: beside the roads nearest the middle, at most
 *           AIC_CORE_POSTS_MAX, AIC_VEHPOST_APART m apart.
 *
 * Parameters:
 *   0: HASHMAP - objective record ("pos", "radius")
 *
 * Returns:
 *   HASHMAP - "radius", "builtR", "ringR", "large", "houses", "approaches",
 *             "outposts", "town", "blocks", "slots" (empty map for a record
 *             without position)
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

// --- the roads a vehicle can come and go by: those joined to a tenth of all the
// roads in and round the place (a yard's own bit of road leads nowhere) -------------
private _roads = [];
private _byKey = createHashMap;
{
    private _info = getRoadInfo _x;
    _info params ["_type", "_w", "_ped", "", "", "", "_beg", "_end", ["_bridge", false]];
    if (!(_type in ["MAIN ROAD", "ROAD", "TRACK"]) || {_ped}) then {continue};
    private _rp = getPosATL _x;
    private _road = [_x, [_rp select 0, _rp select 1, 0], _beg getDir _end, _w max 4, _bridge];
    _roads pushBack _road;
    _byKey set [str _x, _road];
} forEach (_c nearRoads (_ringR + 100));
private _joined = createHashMap;
private _done = createHashMap;
{
    if (_x in _done) then {continue};
    _done set [_x, true];
    private _part = [_x];
    private _i = 0;
    while {_i < count _part} do {
        {
            private _k = str _x;
            if (_k in _byKey && {!(_k in _done)}) then {_done set [_k, true]; _part pushBack _k};
        } forEach (roadsConnectedTo [(_byKey get (_part select _i)) select 0, true]);
        _i = _i + 1;
    };
    if (count _part >= 0.1 * count _roads) then {{_joined set [_x, true]} forEach _part};
} forEach (keys _byKey);
// (a bridge joins two roads, but nobody stands on it)
_roads = _roads select {!(_x select 4) && {(str (_x select 0)) in _joined}};

// --- the approaches: roads coming in across the ring ------------------------------
private _candKeys = [];
private _candData = [];
{
    _x params ["", "_rp", "_dir", "_w"];
    private _d = _rp distance2D _c;
    if (_d < (_ringR * 0.7)) then {continue};
    private _b = _c getDir _rp;
    // running outwards: within ~50 degrees of radial, either way along it
    private _off = [_dir, _b] call _fnc_angDiff;
    if (_off > 50 && {_off < 130}) then {continue};
    if (_off >= 130) then {_dir = _dir + 180};
    private _idx = _candData pushBack [_b, _rp, _dir % 360, _w];
    _candKeys pushBack [abs (_d - (_ringR + 20)), _b, _idx];
} forEach _roads;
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
    if (_q isNotEqualTo [] && {_large} && {_roads isNotEqualTo []} && {(_roads findIf {((_x select 1) distance2D _q) < AIC_VEHPOST_ROAD}) < 0}) then {_q = []};
    if (_q isNotEqualTo [] && {!([_q] call AIC_fnc_onRunway)}) then {_outposts pushBack [_b, _q]};
};

// --- a spot for a vehicle beside a road -----------------------------------------------
private _fnc_spotOk = {
    params ["_p", "_from"];
    !surfaceIsWater _p && {!isOnRoad _p} && {!([_p] call AIC_fnc_onRunway)}
    && {(_p isFlatEmpty [3, -1, 0.4, 3, 0, false]) isNotEqualTo []}
    && {(nearestTerrainObjects [_p, ["BUILDING", "HOUSE", "WALL", "FENCE", "TREE", "ROCK", "ROCKS"], 2.5, false, true]) isEqualTo []}
    // no wall, fence or house on the way from the road
    && {((lineIntersectsSurfaces [(AGLToASL _from) vectorAdd [0, 0, 0.6], (AGLToASL _p) vectorAdd [0, 0, 0.6], objNull, objNull, true, 5, "GEOM", "NONE"]) findIf {!isNull (_x select 2)}) < 0}
};
// the nearest one with room on either side of a point of the road, from the verge
// outwards; one with 150 m of open ground ahead goes first ([] = none)
private _fnc_verge = {
    params ["_from", "_dir", "_w", "_offs", ["_look", true]];
    private _best = [];
    private _spare = [];
    {
        private _off = _x;
        {
            private _q = _from getPos [(_w / 2) + _off, _dir + _x];
            _q = [_q select 0, _q select 1, 0];
            if !([_q, _from] call _fnc_spotOk) then {continue};
            if (_spare isEqualTo []) then {_spare = _q};
            private _ahead = _q getPos [150, _dir];
            if (!_look || {!terrainIntersectASL [(AGLToASL _q) vectorAdd [0, 0, 2], (AGLToASL [_ahead select 0, _ahead select 1, 0]) vectorAdd [0, 0, 2]]}) exitWith {_best = _q};
        } forEach [90, -90];
        if (_best isNotEqualTo []) exitWith {};
    } forEach _offs;
    if (_best isEqualTo []) then {_spare} else {_best}
};
private _slots = [];
private _fnc_slot = {
    params ["_slotId", "_p", "_dir", "_kind", ["_others", []]];
    private _field = [_p, _dir] call AIC_fnc_fieldOfFire;
    // the clearest of the other places it could stand at, the nearest of these; not beside another post
    private _clear = [];
    private _most = _field + AIC_FIRE_WORTH - 1;
    private _order = [];
    {_order pushBack [_x distance2D _p, _forEachIndex]} forEach _others;
    _order sort true;
    {
        if (_most >= AIC_FIRE_LINES) exitWith {};
        private _q = _others select (_x select 1);
        if ((_slots findIf {((if ((_x select 8) isEqualTo []) then {_x select 1} else {(_x select 8) select 0}) distance2D _q) < AIC_VEHPOST_APART + 3}) >= 0) then {continue};
        private _f = [_q, _dir] call AIC_fnc_fieldOfFire;
        if (_f > _most) then {_most = _f; _clear = [_q, _f]};
    } forEach _order;
    _slots pushBack [_slotId, _p, _dir, _kind, _c getDir _p, _c distance2D _p, isOnRoad _p, _field, _clear];
};
{
    _x params ["", "_rp", "_dir", "_w"];
    private _p = [];
    {
        private _q = [_rp getPos [_x, _dir + 180], _dir, _w, [4, 7, 10, 14]] call _fnc_verge;
        if (_q isNotEqualTo []) exitWith {_p = _q};
    } forEach [20, 35, 5];
    if (_p isEqualTo []) then {_p = (_rp getPos [20, _dir + 180]) getPos [((_w / 2) - 1.5) max 1, _dir + 90]};
    // the places with room on both sides of the road, along it as it runs, inwards and outwards
    private _others = [];
    private _along = [];
    {
        _x params ["", "_from", "_rd", "_rw"];
        if ((_from distance2D _rp) > AIC_FIRE_REACH || {(_along findIf {(_x distance2D _from) < 12}) >= 0}) then {continue};
        _along pushBack _from;
        {
            private _side = _x;
            {
                private _q = _from getPos [(_rw / 2) + _x, _rd + _side];
                _q = [_q select 0, _q select 1, 0];
                if ([_q, _from] call _fnc_spotOk) then {_others pushBack _q};
            } forEach [4, 9, 16, 26];
        } forEach [90, -90];
    } forEach _roads;
    [format ["A%1", _forEachIndex], [_p select 0, _p select 1, 0], _dir, "APPROACH", _others] call _fnc_slot;
} forEach _approaches;
{
    _x params ["_b", "_q"];
    private _others = [];
    {
        _x params ["_f", "_a"];
        private _p = _c getPos [_ringR * _f, _b + _a];
        _p = [_p select 0, _p select 1, 0];
        if (surfaceIsWater _p || {isOnRoad _p} || {[_p] call AIC_fnc_onRunway} || {(_p isFlatEmpty [4, -1, 0.4, 4, 0, false]) isEqualTo []}) then {continue};
        if (_large && {_roads isNotEqualTo []} && {(_roads findIf {((_x select 1) distance2D _p) < AIC_VEHPOST_ROAD}) < 0}) then {continue};
        _others pushBack _p;
    } forEach [[0.7, 0], [0.7, 15], [0.7, -15], [0.85, 0], [0.85, 10], [0.85, -10], [0.85, 20], [0.85, -20], [1, 0], [1, 10], [1, -10], [1, 20], [1, -20], [1.15, 0], [1.15, 12], [1.15, -12]];
    [format ["O%1", _forEachIndex], _q, _b, "OUTPOST", _others] call _fnc_slot;
} forEach _outposts;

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
            // a place for a vehicle: beside a street of the block, looking out along it
            // (at its edge where there is no room: the others have to get past)
            private _street = [];
            private _beside = false;
            private _tried = 0;
            {
                private _k = str _x;
                if !(_k in _joined) then {continue};
                (_byKey get _k) params ["", "_rp", "_dir", "_w", "_bridge"];
                if (_bridge) then {continue};
                if (([_dir, _c getDir _rp] call _fnc_angDiff) > 90) then {_dir = (_dir + 180) % 360};
                private _s = [_rp, _dir, _w, [2.5, 5, 8], false] call _fnc_verge;
                _beside = _s isNotEqualTo [];
                if (!_beside && {_street isEqualTo []}) then {
                    _s = _rp getPos [((_w / 2) - 1.5) max 1, _dir + 90];
                    _s = [_s select 0, _s select 1, 0];
                };
                if (_s isNotEqualTo []) then {_street = [_s, _dir]};
                _tried = _tried + 1;
                if (_beside || {_tried >= 4}) exitWith {};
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

{
    private _street = _x select 4;
    if (_street isNotEqualTo []) then {[format ["S%1", _x select 0], _street select 0, _street select 1, "STREET"] call _fnc_slot};
} forEach _blocks;

// --- the middle: beside the roads nearest the centre -----------------------------------
private _near = [];
{
    private _d = (_x select 1) distance2D _c;
    if (_d < ((_ringR * 0.4) max 100) min 250) then {_near pushBack [_d, _forEachIndex]};
} forEach _roads;
_near sort true;
private _core = [];
{
    if (count _core >= AIC_CORE_POSTS_MAX || {_forEachIndex > 80}) exitWith {};
    (_roads select (_x select 1)) params ["", "_rp", "_dir", "_w"];
    if ((_core findIf {(_x distance2D _rp) < AIC_VEHPOST_APART}) >= 0) then {continue};
    if (([_dir, _c getDir _rp] call _fnc_angDiff) > 90) then {_dir = (_dir + 180) % 360};
    private _p = [_rp, _dir, _w, [2.5, 5, 8, 12], false] call _fnc_verge;
    if (_p isEqualTo []) then {continue};
    _core pushBack _p;
    [format ["C%1", count _core], _p, _dir, "CORE"] call _fnc_slot;
} forEach _near;

_layout = createHashMapFromArray [
    ["radius", _r],
    ["slots", _slots],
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

["garrison: layout of '%1': %2 houses, built up to %3 m of %4, %5 approaches, %6 outposts%7, %8 blocks, %9 vehicle posts (%10 on a road)", [
    _obj getOrDefault ["name", _obj getOrDefault ["id", ""]], _n, round _builtR, round _r,
    count _approaches, count _outposts, ["", " (held in posts)"] select _large, count _blocks, count _slots, {_x select 6} count _slots
]] call AIC_fnc_log;

_layout
