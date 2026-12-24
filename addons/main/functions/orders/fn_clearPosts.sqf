/*
 * Name: AIC_fnc_clearPosts
 * Description:
 *   Room to shoot for the vehicle posts of a place (setting "fieldOfFire"):
 *   counts the free directions at each post (AIC_fnc_fieldOfFire) and looks
 *   for a clearer place near those at the approaches and on the outposts.
 *   Worked out once for a place, the first time a side with the setting on
 *   hands out its posts (AIC_fnc_garrisonVehicles).
 *     Where it looks: for an approach beside the roads within AIC_FIRE_REACH
 *   m of it, as they run, inwards and outwards; for an outpost on the ring.
 *   Always on the same side of the place (45 degrees), for an approach 90 m
 *   from the post at most, and AIC_VEHPOST_APART + 3 m from every other post
 *   (which side it is on goes by the clearer place itself). The nearest with
 *   the most free directions, AIC_FIRE_WORTH more than the post has; it stops
 *   at one with AIC_FIRE_GOOD of them.
 *
 * Parameters:
 *   0: HASHMAP - layout of the place (AIC_fnc_garrisonLayout); its "slots"
 *                get fields 7 (free directions) and 8 ([place, free
 *                directions there] or [])
 *   1: ARRAY   - middle of the place
 *
 * Returns:
 *   NUMBER - posts with a clearer place
 *
 * Example:
 *   [_layout, _objective get "pos"] call AIC_fnc_clearPosts;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_layout", createHashMap, [createHashMap]], ["_c", [], [[]]]];

if (count _c < 2 || {"cleared" in _layout}) exitWith {_layout getOrDefault ["cleared", 0]};
private _slots = _layout getOrDefault ["slots", []];
private _roads = _layout getOrDefault ["roads", []];
private _ringR = _layout getOrDefault ["ringR", 0];
private _large = _layout getOrDefault ["large", false];
private _fnc_angDiff = {params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180)};

{
    _x set [7, [_x select 1, _x select 2] call AIC_fnc_fieldOfFire];
    _x set [8, []];
} forEach _slots;
private _moved = 0;
{
    _x params ["_slotId", "_p", "_dir", "_kind", "_bearing", "", "", "_field"];
    if !(_kind in ["APPROACH", "OUTPOST"]) then {continue};
    private _most = _field + AIC_FIRE_WORTH - 1;
    if (_most >= AIC_FIRE_LINES) then {continue};
    // [place, where it leaves the road, far from the road]
    private _others = [];
    if (_kind isEqualTo "APPROACH") then {
        private _along = [];
        {
            _x params ["", "_from", "_rd", "_rw"];
            if ((_from distance2D _p) > AIC_FIRE_REACH + 20 || {(_along findIf {(_x distance2D _from) < 12}) >= 0}) then {continue};
            _along pushBack _from;
            {
                private _side = _x;
                {_others pushBack [_from getPos [(_rw / 2) + _x, _rd + _side], _from, _x > 10]} forEach [4, 9, 16, 26];
            } forEach [90, -90];
        } forEach _roads;
    } else {
        {
            _x params ["_f", "_a"];
            _others pushBack [_c getPos [_ringR * _f, _bearing + _a], [], false];
        } forEach [[0.7, 0], [0.7, 15], [0.7, -15], [0.85, 0], [0.85, 10], [0.85, -10], [0.85, 20], [0.85, -20], [1, 0], [1, 10], [1, -10], [1, 20], [1, -20], [1.15, 0], [1.15, 12], [1.15, -12]];
    };
    private _order = [];
    {
        private _q = _x select 0;
        private _d = _q distance2D _p;
        if ((_kind isEqualTo "OUTPOST" || {_d <= 90}) && {([_c getDir _q, _bearing] call _fnc_angDiff) <= 45}) then {_order pushBack [_d, _forEachIndex]};
    } forEach _others;
    _order sort true;
    private _clear = [];
    {
        if (_most >= AIC_FIRE_GOOD) exitWith {};
        (_others select (_x select 1)) params ["_q", "_from", "_wide"];
        _q = [_q select 0, _q select 1, 0];
        // (all posts are known by now: also those that keep their place)
        if ((_slots findIf {(_x select 0) isNotEqualTo _slotId && {((if ((_x select 8) isEqualTo []) then {_x select 1} else {(_x select 8) select 0}) distance2D _q) < AIC_VEHPOST_APART + 3}}) >= 0) then {continue};
        private _ok = if (_from isNotEqualTo []) then {[_q, _from, _wide] call AIC_fnc_vehicleSpot} else {
            !surfaceIsWater _q && {!isOnRoad _q} && {!([_q] call AIC_fnc_onRunway)} && {(_q isFlatEmpty [4, -1, 0.4, 4, 0, false]) isNotEqualTo []}
            && {!_large || {_roads isEqualTo []} || {(_roads findIf {((_x select 1) distance2D _q) < AIC_VEHPOST_ROAD}) >= 0}}
        };
        if (!_ok) then {continue};
        private _f = [_q, _dir] call AIC_fnc_fieldOfFire;
        if (_f > _most) then {_most = _f; _clear = [_q, _f]};
    } forEach _order;
    if (_clear isNotEqualTo []) then {_x set [8, _clear]; _moved = _moved + 1};
} forEach _slots;
_layout set ["cleared", _moved];
_moved
