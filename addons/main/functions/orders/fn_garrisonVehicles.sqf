/*
 * Name: AIC_fnc_garrisonVehicles
 * Description:
 *   Hands every vehicle of a ground vehicle group that defends a place a
 *   post of its own (server; setting "garrisonVehiclePosts"), so the cars,
 *   APCs and tanks of a garrison cover the approaches instead of standing
 *   in one bunch on a road. The posts are the "slots" of the place's
 *   layout (AIC_fnc_garrisonLayout), all of them where the roads reach. A
 *   vehicle takes the best free one, AIC_VEHPOST_APART m or more from every
 *   other post: beside a road coming in, else on an outpost, else in a
 *   street, else in the middle; of these the nearest to it and, with a
 *   threat known, on its side. One beside the road goes before one on it.
 *   With the setting "fieldOfFire" it stands at the clearer place of its
 *   post (layout), a post with more room to shoot goes first, and one with
 *   less than AIC_FIRE_MIN free directions after the next kind of post. When
 *   that happens on the side of a known threat, the posts on the other
 *   sides wait as long: he does not leave that side for a better view.
 *   When all are taken it stands on a road near the centre.
 *     The reserve of a town (one in AIC_RESERVE_EVERY groups, record
 *   "townReserve") and anti-air vehicles take the posts nearest the middle.
 *     A post is taken once (setting "vehiclePostsFixed"): another order to
 *   defend the same place leaves the vehicle where it belongs. Only when
 *   told to change (AIC_fnc_garrisonStandTo, once the threat has stayed on
 *   another side) it goes to its other post on that side, the same one each
 *   time; its first post stays its own meanwhile and is given to somebody
 *   else only when no other is left. With the setting off every order
 *   hands the posts out anew.
 *   A post is claimed in the objective key "vehPosts" (slot id ->
 *   [vehicle, group, left for its other one, position, facing, kind]); a
 *   claim lapses when the vehicle is gone, when its group no longer
 *   DEFENDs this objective (record), or when the vehicle has left the
 *   group. AIC_fnc_orderDefend gives each vehicle its post in
 *   the variables "AIC_vehPost" ([position, facing]) and "AIC_vehPosted"
 *   (false) once it has cleared the old order (AIC_fnc_clearWaypoints wipes
 *   them), sends the vehicles there, and AIC_fnc_monitorVehiclePosts
 *   settles them. Vehicles that cannot move are left out.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - vehicle group (MOTOR / MECH / ARMOR)
 *   2: HASHMAP - objective record it defends
 *   3: ARRAY   - (optional) position of the nearest threat, default [] (none)
 *   4: BOOL    - (optional) change to the other post, on the threat's side,
 *                default false
 *
 * Returns:
 *   ARRAY - [vehicle, post, facing] per vehicle, the leader's vehicle
 *           first; [] when the group has no vehicle that can move
 *
 * Example:
 *   private _posts = [_cmd, _group, _objRec, _threatPos] call AIC_fnc_garrisonVehicles;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_threatPos", [], [[]]],
    ["_change", false, [false]]
];

if (!isServer || {isNull _group} || {count _obj == 0}) exitWith {[]};
private _layout = [_obj] call AIC_fnc_garrisonLayout;
if (count _layout == 0) exitWith {[]};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {[]};

// the vehicles the group crews, the leader's first (none with a player aboard:
// nobody halts or stops the engine of a player's vehicle)
private _vehicles = [];
private _fnc_noPlayer = {params ["_v"]; ((crew _v) findIf {isPlayer _x}) < 0};
private _lv = [_leader] call AIC_fnc_vehicleOf;
if (!isNull _lv && {alive _lv} && {canMove _lv} && {(_lv getCargoIndex _leader) < 0} && {[_lv] call _fnc_noPlayer}) then {_vehicles pushBack _lv};
{
    private _v = objectParent _x;
    if (alive _x && {!isNull _v} && {alive _v} && {canMove _v} && {(_v getCargoIndex _x) < 0} && {!(_v in _vehicles)} && {[_v] call _fnc_noPlayer}) then {
        _vehicles pushBack _v;
    };
} forEach (units _group);
if (_vehicles isEqualTo []) exitWith {[]};

private _c = _obj get "pos";
_c = [_c select 0, _c select 1, 0];
private _id = _obj getOrDefault ["id", ""];
private _ringR = _layout get "ringR";
private _fixed = ([_cmd, "vehiclePostsFixed"] call AIC_fnc_getSetting) isEqualTo true;
private _hasThreat = count _threatPos >= 2;
private _facing = if (_hasThreat) then {_c getDir _threatPos} else {_c getDir _leader};
private _fnc_angDiff = {params ["_a", "_b"]; abs (((_a - _b + 540) % 360) - 180)};

// --- claims: slot id -> [vehicle, group, left, position, facing, kind]; lapsed ones dropped
private _claims = _obj getOrDefault ["vehPosts", createHashMap];
if !(_claims isEqualType createHashMap) then {_claims = createHashMap};
_obj set ["vehPosts", _claims];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then {_groupData = createHashMap};
{
    // (the slot id kept apart: the findIf below sets _x to each man)
    private _slot = _x;
    private _entry = _claims get _slot;
    private _v = if (_entry isEqualType [] && {count _entry >= 2}) then {_entry select 0} else {objNull};
    private _g = if (_entry isEqualType [] && {count _entry >= 2}) then {_entry select 1} else {grpNull};
    private _rec = if (_g isEqualType grpNull && {!isNull _g}) then {_groupData getOrDefault [hashValue _g, createHashMap]} else {createHashMap};
    if (
        !(_v isEqualType objNull) || {isNull _v} || {!alive _v}
        || {if (_g isEqualTo _group) then {!_fixed || {!(_v in _vehicles)}} else {
            count _rec == 0
            || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"}
            || {(_rec getOrDefault ["objective", ""]) isNotEqualTo _id}
            || {(_rec getOrDefault ["inPark", false]) isEqualTo true}
        }}
        || {((crew _v) findIf {alive _x && {(group _x) isEqualTo _g}}) < 0}
    ) then {_claims deleteAt _slot};
} forEach (keys _claims);

// --- the middle for the reserve and anti-air ------------------------------------------
// one in AIC_RESERVE_EVERY vehicle groups of a large town is its reserve: it
// waits in the streets near the middle (AIC_fnc_townDefence)
private _record = _groupData getOrDefault [hashValue _group, createHashMap];
private _antiAir = (_record getOrDefault ["antiAir", false]) isEqualTo true;
private _blocks = _layout getOrDefault ["blocks", []];
private _held = (keys _claims) select {((_claims get _x) select 1) isEqualTo _group};
private _reserve = false;
if (_held isNotEqualTo []) then {
    _reserve = (_record getOrDefault ["townReserve", false]) isEqualTo true;
} else {
    private _holders = [];
    {_holders pushBackUnique ((_claims get _x) select 1)} forEach (keys _claims);
    private _reserves = {((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["townReserve", false]) isEqualTo true} count _holders;
    _reserve = !_antiAir && {_blocks isNotEqualTo []} && {([_cmd, "defenceInDepth"] call AIC_fnc_getSetting) isEqualTo true}
        && {_reserves < floor ((count _holders + 1) / AIC_RESERVE_EVERY)};
};
if (count _record > 0) then {_record set ["townReserve", _reserve]};
private _middle = _reserve || {_antiAir};

// --- the best free slot for a vehicle ---------------------------------------------------
// (posts in use, those of other places too: the HQ in a town shares its streets)
private _taken = [];
{
    {
        _y params [["_v", objNull, [objNull]], "", ["_left", false], ["_at", []]];
        if (!alive _v || {_left}) then {continue};
        _taken pushBack (if (_at isEqualTo []) then {getPosATL _v} else {_at});
    } forEach (_x getOrDefault ["vehPosts", createHashMap]);
} forEach ((_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _c) < 2000}});
private _apart = AIC_VEHPOST_APART min (_ringR * 0.4);
private _slots = _layout getOrDefault ["slots", []];
private _kinds = ["APPROACH", "OUTPOST", "STREET", "CORE"];
private _open = ([_cmd, "fieldOfFire"] call AIC_fnc_getSetting) isEqualTo true;
if (_open) then {[_layout, _c] call AIC_fnc_clearPosts};
private _fnc_pick = {
    params ["_v", ["_side", false]];
    private _best = [];
    private _shut = _open && {_hasThreat} && {!_middle} && {(_slots findIf {
        _x params ["", "", "", "_kind", "_b", "", "", ["_field", AIC_FIRE_LINES], ["_clear", []]];
        if (_clear isNotEqualTo []) then {_b = _c getDir (_clear select 0)};
        _kind isEqualTo "APPROACH" && {(if (_clear isEqualTo []) then {_field} else {_clear select 1}) < AIC_FIRE_MIN}
        && {([_b, _facing] call _fnc_angDiff) <= AIC_VEHPOST_SIDE}
    }) >= 0};
    private _bestCost = 1e9;
    {
        _x params ["_slotId", "_p", "", "_kind", "_b", "_dist", "_onRoad", ["_field", AIC_FIRE_LINES], ["_clear", []]];
        if (_open && {_clear isNotEqualTo []}) then {_p = _clear select 0; _field = _clear select 1; _onRoad = false; _b = _c getDir _p; _dist = _c distance2D _p};
        private _claim = _claims getOrDefault [_slotId, []];
        private _other = _claim isNotEqualTo [] && {!(_claim select 2) || {(_claim select 0) isNotEqualTo _v}};
        if (_other && {_side || {!(_claim select 2)}}) then {continue};
        if (_side && {_kind isEqualTo "CORE" || {([_b, _facing] call _fnc_angDiff) > AIC_VEHPOST_SIDE}}) then {continue};
        if ((_taken findIf {(_x distance2D _p) < _apart}) >= 0) then {continue};
        private _cost = if (_middle) then {
            _dist + ([500, 0] select (_kind in ["STREET", "CORE"]))
        } else {
            1000 * (_kinds find _kind) + (_v distance2D _p) / 10 + (if (_hasThreat) then {[_b, _facing] call _fnc_angDiff} else {0})
        };
        _cost = _cost + ([0, 100] select _onRoad) + ([0, 10000] select _other);
        if (_open && {!_middle}) then {_cost = _cost + 100 * (1 - _field / AIC_FIRE_LINES) + ([0, 1100] select (_field < AIC_FIRE_MIN || {_shut && {([_b, _facing] call _fnc_angDiff) > AIC_VEHPOST_SIDE}}))};
        if (_cost < _bestCost) then {_bestCost = _cost; _best = +_x; _best set [1, _p]};
    } forEach _slots;
    _best
};

// --- hand them out -----------------------------------------------------------------------
private _posts = [];
private _count = createHashMap;
{
    private _v = _x;
    private _own = "";
    private _other = "";
    {
        private _claim = _claims get _x;
        if ((_claim select 0) isEqualTo _v) then {
            if (_claim select 2) then {_other = _x} else {_own = _x};
        };
    } forEach _held;
    // its other post, when the threat is on that side now
    if (_change && {_own isNotEqualTo ""} && {_hasThreat} && {!_middle}) then {
        private _to = [];
        if (_other isNotEqualTo "") then {
            (_claims get _other) params ["", "", "", "_p", "_dir", "_kind"];
            if (([_c getDir _p, _facing] call _fnc_angDiff) <= AIC_VEHPOST_SIDE) then {_to = [_other, _p, _dir, _kind]};
        } else {
            _to = [_v, true] call _fnc_pick;
        };
        if (_to isNotEqualTo []) then {
            (_claims get _own) set [2, true];
            _own = _to select 0;
            _claims set [_own, [_v, _group, false, _to select 1, _to select 2, _to select 3]];
        };
    };
    if (_own isEqualTo "") then {
        private _slot = [_v] call _fnc_pick;
        if (_slot isEqualTo []) then {
            // all taken: on a road near the centre, the vehicles apart
            private _p = [];
            for "_i" from 0 to 11 do {
                private _q = [_c getPos [20 + 12 * _i, _facing + 180 + 137 * _i], 60] call AIC_fnc_roadPos;
                if (!surfaceIsWater _q && {(_taken findIf {(_x distance2D _q) < 15}) < 0}) exitWith {_p = _q};
            };
            if (_p isEqualTo []) then {_p = _c getPos [15 * (1 + count _posts), _facing + 90]};
            if (surfaceIsWater _p) then {_p = _c};
            private _n = 0;
            while {(format ["X%1", _n]) in _claims} do {_n = _n + 1};
            _slot = [format ["X%1", _n], [_p select 0, _p select 1, 0], if (_hasThreat) then {_facing} else {_c getDir _p}, "CORE"];
        };
        _own = _slot select 0;
        _claims set [_own, [_v, _group, false, _slot select 1, _slot select 2, _slot select 3]];
    };
    (_claims get _own) params ["", "", "", "_p", "_dir", "_kind"];
    _taken pushBack _p;
    _count set [_kind, (_count getOrDefault [_kind, 0]) + 1];
    _posts pushBack [_v, _p, _dir];
} forEach _vehicles;

["garrison: group %1 posts %2 vehicle%3 at '%4': %5 at the approaches, %6 on outposts, %9 in the streets, %7 in the core%8", [
    groupId _group, count _posts, ["", "s"] select (count _posts > 1), _obj getOrDefault ["name", _id],
    _count getOrDefault ["APPROACH", 0], _count getOrDefault ["OUTPOST", 0], _count getOrDefault ["CORE", 0],
    ["", " (facing the threat)"] select _hasThreat, _count getOrDefault ["STREET", 0]
]] call AIC_fnc_log;

_posts
