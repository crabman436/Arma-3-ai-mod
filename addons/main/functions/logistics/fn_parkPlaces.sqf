/*
 * Name: AIC_fnc_parkPlaces
 * Description:
 *   Where vehicles park at a place, read from the map once (cached in the
 *   objective key "parkPlaces" and per location in AIC_ns "parkPlaces";
 *   setting "spreadParking"). Small sites spread over the place instead of
 *   one big park:
 *     - ROW: up to four places side by side on open flat ground near a
 *       building or a road, facing the road. Bases and airfields have most
 *       of them; the rows farthest out have room for armour ("ARMOR").
 *     - HOUSE: beside the wall of a building, along it, with a clear way in
 *       from a road near by (no garden wall or fence between).
 *     - STREET: on the verge of a street, along it.
 *     - SUPPLY: at a base with room, three spots for supply trucks, each
 *       with a stop for the vehicle being served about 20 m from it:
 *       ammunition far out and 80 m or more from anything parked, fuel (at a
 *       fuel station, if there is one) and repairs.
 *   A town has HOUSE and STREET sites, as many as it has houses for; a
 *   village one to a few. The sites are taken so that each is as far as
 *   possible from those before it. Nothing on a road, a runway or taxiway,
 *   steep or wet ground, in a wall or a tree, within 20 m of a helipad, or
 *   in front of a door or the gate of a hangar (AIC_fnc_blocksDoor).
 *
 * Parameters:
 *   0: HASHMAP - objective record ("pos", "radius", "isBase")
 *
 * Returns:
 *   ARRAY - [position [x, y, 0], bearing, "LIGHT" / "ARMOR", site number,
 *           "ROW" / "HOUSE" / "STREET"] per place, and [position, bearing,
 *           "ammo" / "fuel" / "repair", site number, "SUPPLY", stop] per
 *           supply spot; [] when there is no room
 *
 * Example:
 *   private _places = [_objRec] call AIC_fnc_parkPlaces;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_obj", createHashMap, [createHashMap]]];

private _c = _obj getOrDefault ["pos", []];
if (!(_c isEqualType []) || {count _c < 2}) exitWith {[]};
if ("parkPlaces" in _obj) exitWith {_obj get "parkPlaces"};
_c = [_c select 0, _c select 1, 0];
private _r = _obj getOrDefault ["radius", 300];
if (!(_r isEqualType 0) || {_r <= 0}) then {_r = 300};
private _isBase = (_obj getOrDefault ["isBase", false]) isEqualTo true;

if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _cache = AIC_ns getOrDefault ["parkPlaces", createHashMap];
AIC_ns set ["parkPlaces", _cache];
private _key = format ["%1_%2_%3_%4", round (_c select 0), round (_c select 1), round _r, _isBase];
if (_key in _cache) exitWith {
    _obj set ["parkPlaces", _cache get _key];
    _cache get _key
};
private _tick = diag_tickTime;

private _layout = [_obj] call AIC_fnc_garrisonLayout;
private _reach = (if (_isBase) then {_r max 150} else {(_layout getOrDefault ["builtR", _r]) max 60}) min AIC_PARK_REACH;
private _houses = nearestTerrainObjects [_c, ["HOUSE", "BUILDING", "HOSPITAL", "FUELSTATION", "CHURCH"], _reach, false, true];
_houses append ([_c, _reach] call AIC_fnc_placedHouses);
private _roads = (_c nearRoads _reach) select {
    private _i = getRoadInfo _x;
    (_i select 0) in ["MAIN ROAD", "ROAD", "TRACK"] && {!(_i select 8)}
};
// (the invisible pads of rides come and go: only pads that can be seen)
private _pads = ((nearestObjects [_c, ["HeliH"], _reach + 30]) select {!(_x isKindOf "Land_HelipadEmpty_F")}) apply {getPosATL _x};
// how many: a base has room for its motor pool, a town by its size
private _max = if (_isBase) then {AIC_PARK_MAX} else {(2 + floor ((count _houses) / 12)) min AIC_PARK_MAX};

private _fnc_groundOk = {
    params ["_p"];
    !surfaceIsWater _p && {!isOnRoad _p} && {!([_p] call AIC_fnc_onRunway)}
    && {(_pads findIf {(_x distance2D _p) < 20}) < 0}
    && {(_p isFlatEmpty [-1, -1, 0.3, 4, 0, false]) isNotEqualTo []}
    && {(nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "ROCK", "ROCKS", "POWER LINES"], 3.5, false, true]) isEqualTo []}
};
// a vehicle's outline (3.4 x 8 m) free of walls, fences, objects
private _fnc_clear = {
    params ["_p", "_dir"];
    private _z = (getTerrainHeightASL _p) + 0.7;
    private _corners = [[-1.7, 4], [1.7, 4], [1.7, -4], [-1.7, -4]] apply {
        private _q = (_p getPos [_x select 1, _dir]) getPos [_x select 0, _dir + 90];
        [_q select 0, _q select 1, (getTerrainHeightASL _q) + 0.7]
    };
    private _lines = [[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]];
    (_lines findIf {
        (lineIntersectsSurfaces [_corners select (_x select 0), _corners select (_x select 1), objNull, objNull, true, 1, "GEOM", "FIRE"]) isNotEqualTo []
    }) < 0
    && {(lineIntersectsSurfaces [[_p select 0, _p select 1, _z + 6], [_p select 0, _p select 1, _z - 0.5], objNull, objNull, true, 1, "GEOM", "FIRE"]) isEqualTo []}
};

// the way in: from a piece of road near by, as wide as a vehicle, nothing in
// it at bumper height (garden walls, fences, the building itself)
private _fnc_wayIn = {
    params ["_p"];
    ((_p nearRoads AIC_PARK_ROAD) findIf {
        private _q = getPosATL _x;
        private _dir = _p getDir _q;
        ([-1.6, 0, 1.6] findIf {
            private _a = _p getPos [_x, _dir + 90];
            private _b = _q getPos [_x, _dir + 90];
            ((lineIntersectsSurfaces [
                [_a select 0, _a select 1, (getTerrainHeightASL _a) + 0.6], [_b select 0, _b select 1, (getTerrainHeightASL _b) + 0.6],
                objNull, objNull, true, 3, "GEOM", "FIRE"
            ]) findIf {!isNull (_x select 2)}) >= 0
        }) < 0
    }) >= 0
};

// --- the sites: [middle, places, type, merit] ---------------------------------------
private _sites = [];
// beside a building (evenly over the whole place)
private _step = 1 max floor ((count _houses) / AIC_PARK_TRY);
for "_i" from 0 to ((count _houses) - 1) step _step do {
    private _h = _houses select _i;
    (boundingBoxReal [_h, "Geometry"]) params ["_lo", "_hi"];
    private _hx = ((_hi select 0) - (_lo select 0)) / 2;
    private _hy = ((_hi select 1) - (_lo select 1)) / 2;
    if (_hx < 2.5 || {_hy < 2.5} || {_hx > 40} || {_hy > 40} || {((_hi select 2) - (_lo select 2)) < 2.5}) then {continue};
    private _hc = getPosWorld _h;
    private _hd = getDir _h;
    private _best = [];
    {
        _x params ["_ang", "_off", "_along"];
        private _p = _hc getPos [_off + 2.6, _hd + _ang];
        _p = [_p select 0, _p select 1, 0];
        private _near = _p nearRoads AIC_PARK_ROAD;
        if (_near isEqualTo []) then {continue};
        if ([_p] call _fnc_groundOk && {[_p, _hd + _along] call _fnc_clear} && {[_p] call _fnc_wayIn} && {!([_p, _hd + _along] call AIC_fnc_blocksDoor)}) exitWith {
            // nose towards the road, as far as the wall lets it
            private _rd = _p getDir (_near select 0);
            private _dir = _hd + _along;
            if ((abs (((_dir - _rd + 540) % 360) - 180)) > 90) then {_dir = _dir + 180};
            _best = [_p, (_dir + 360) % 360];
        };
    } forEach [[90, _hx, 0], [270, _hx, 0], [0, _hy, 90], [180, _hy, 90]];
    if (_best isNotEqualTo []) then {_sites pushBack [_best select 0, [_best], "HOUSE", 10]};
};
// along the streets
_step = 1 max floor ((count _roads) / AIC_PARK_TRY);
if (!_isBase) then {
    for "_i" from 0 to ((count _roads) - 1) step _step do {
        private _info = getRoadInfo (_roads select _i);
        _info params ["", "_w", "", "", "", "", "_beg", "_end"];
        private _dir = _beg getDir _end;
        private _m = (_beg vectorAdd _end) vectorMultiply 0.5;
        {
            private _p = _m getPos [_w / 2 + 2, _dir + _x];
            _p = [_p select 0, _p select 1, 0];
            if ([_p] call _fnc_groundOk && {[_p, _dir] call _fnc_clear} && {[_p] call _fnc_wayIn} && {!([_p, _dir] call AIC_fnc_blocksDoor)}) exitWith {
                _sites pushBack [_p, [[_p, [_dir, _dir + 180] select (_x < 0)]], "STREET", 0];
            };
        } forEach [90, -90];
    };
};
// rows on open ground (a base; elsewhere only where the houses leave no room)
if (_isBase || {_sites isEqualTo []}) then {
    private _n = floor (_reach / AIC_PARK_GRID);
    for "_gx" from -_n to _n do {
        for "_gy" from -_n to _n do {
            private _m = [(_c select 0) + _gx * AIC_PARK_GRID, (_c select 1) + _gy * AIC_PARK_GRID, 0];
            if ((_m distance2D _c) > _reach || {(_m distance2D _c) < 25}) then {continue};
            if ((_m isFlatEmpty [6, -1, 0.2, 12, 0, false]) isEqualTo [] || {!([_m] call _fnc_groundOk)}) then {continue};
            private _near = _m nearRoads 80;
            private _face = if (_near isEqualTo []) then {_c getDir _m} else {_m getDir (_near select 0)};
            private _places = [];
            {
                private _p = _m getPos [_x, _face + 90];
                _p = [_p select 0, _p select 1, 0];
                if ([_p] call _fnc_groundOk && {(_p isFlatEmpty [3, -1, 0.3, 4, 0, false]) isNotEqualTo []} && {[_p, _face] call _fnc_clear} && {!([_p, _face] call AIC_fnc_blocksDoor)}) then {_places pushBack [_p, (_face + 360) % 360]};
            } forEach [-4.25, 4.25, -12.75, 12.75];
            if (count _places < 3) then {continue};
            // a park belongs to something: a building or a road near by
            private _by = parseNumber (_near isNotEqualTo []) + parseNumber ((_houses findIf {(_x distance2D _m) < 60}) >= 0 || {(nearestTerrainObjects [_m, ["HOUSE", "BUILDING"], 60, false, true]) isNotEqualTo []});
            _sites pushBack [_m, _places, "ROW", 20 * _by];
        };
    };
    // out in the open only when there is nothing else
    if (({(_x select 2) isEqualTo "ROW" && {(_x select 3) > 0}} count _sites) >= 2) then {
        _sites = _sites select {(_x select 3) > 0};
    };
};

private _places = [];
private _site = 0;
private _gapOf = _sites apply {1e6};

// --- the supply spots of a base, before anything is parked --------------------------
private _supply = 0;
if (_isBase && {count _sites >= 6}) then {
    private _station = (nearestTerrainObjects [_c, ["FUELSTATION"], _reach, true, true]) param [0, objNull];
    private _spots = [];
    {
        private _role = _x;
        private _pick = -1;
        private _pickV = -1e9;
        {
            _x params ["_m", "", "_type", "_merit"];
            private _other = 1e6;
            {_other = _other min (_m distance2D _x)} forEach _spots;
            if (_other < ([AIC_PARK_SITE_GAP, 80] select (count _spots == 1))) then {continue};
            private _d = _m distance2D _c;
            private _v = ([0, 60] select (_type isEqualTo "ROW")) + (_merit min 20) + (switch (_role) do {
                case "ammo": {0.4 * _d};
                case "fuel": {0.3 * (_other min 200) + (if (isNull _station) then {-0.1 * _d} else {150 - (_m distance2D _station)})};
                default {0.2 * (_other min 100) - 0.2 * _d};
            });
            if (_v > _pickV) then {_pickV = _v; _pick = _forEachIndex};
        } forEach _sites;
        if (_pick < 0) then {continue};
        (_sites select _pick) params ["_m", "_pl"];
        _spots pushBack _m;
        // the truck at one end of the row, the customer at the other; beside a
        // building the customer stops on the road
        private _at = _pl select 0;
        private _stop = [];
        private _far = 0;
        {
            private _a = _x;
            {
                private _d = (_a select 0) distance2D (_x select 0);
                if (_d > _far) then {_far = _d; _at = _a; _stop = _x select 0};
            } forEach _pl;
        } forEach _pl;
        if (_stop isEqualTo []) then {
            private _near = (_at select 0) nearRoads 30;
            _stop = if (_near isEqualTo []) then {(_at select 0) getPos [15, _at select 1]} else {getPosATL (_near select 0)};
            _stop = [_stop select 0, _stop select 1, 0];
        };
        _places pushBack [_at select 0, _at select 1, _role, _site, "SUPPLY", _stop];
        _site = _site + 1;
        _supply = _supply + 1;
        // (45 m more to the ammunition than to the other two)
        private _extra = [0, 45] select (_role isEqualTo "ammo");
        {_gapOf set [_forEachIndex, (_gapOf select _forEachIndex) min (((_x select 0) distance2D _m) - _extra)]} forEach _sites;
    } forEach ["ammo", "fuel", "repair"];
};

// --- take them, each as far as it gets from those before ----------------------------
private _rowsLeft = [0, AIC_PARK_ROWS] select (_isBase || {(_sites findIf {(_x select 2) isEqualTo "ROW"}) >= 0});
private _rows = [];
while {(count _places) - _supply < _max} do {
    private _pick = -1;
    private _pickV = -1e9;
    {
        private _gap = _gapOf select _forEachIndex;
        if (_gap < AIC_PARK_SITE_GAP || {_rowsLeft <= 0 && {(_x select 2) isEqualTo "ROW"}}) then {continue};
        // (the first one near the middle; far enough is far enough)
        private _v = (_x select 3) + (if (_site == _supply) then {-0.2 * ((_x select 0) distance2D _c)} else {(_gap min 150) * 0.4});
        if (_v > _pickV) then {_pickV = _v; _pick = _forEachIndex};
    } forEach _sites;
    if (_pick < 0) exitWith {};
    (_sites select _pick) params ["_m", "_pl", "_type"];
    if (_type isEqualTo "ROW") then {_rowsLeft = _rowsLeft - 1; _rows pushBack [_m distance2D _c, _site]};
    {_places pushBack [_x select 0, _x select 1, "LIGHT", _site, _type]} forEach _pl;
    _site = _site + 1;
    {_gapOf set [_forEachIndex, (_gapOf select _forEachIndex) min ((_x select 0) distance2D _m)]} forEach _sites;
};
// the outer third of the rows is for armour
_rows sort false;
private _armour = (_rows select [0, ceil ((count _rows) / 3)]) apply {_x select 1};
{if ((_x select 3) in _armour) then {_x set [2, "ARMOR"]}} forEach _places;

// (in one piece: whoever asked for the same place meanwhile has the same list)
isNil {
    if (_key in _cache) then {_places = _cache get _key} else {_cache set [_key, _places]};
    _obj set ["parkPlaces", _places];
};
["parking at '%1': %2 places on %3 sites (%4 rows, %5 by buildings, %6 in streets), %8 supply spots, worked out in %7 ms", [
    _obj getOrDefault ["name", ""], (count _places) - _supply, _site - _supply, count _rows,
    {(_x select 4) isEqualTo "HOUSE"} count _places, {(_x select 4) isEqualTo "STREET"} count _places, round ((diag_tickTime - _tick) * 1000), _supply
]] call AIC_fnc_log;
_places
