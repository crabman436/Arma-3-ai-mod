/*
 * Name: AIC_fnc_parkVehicles
 * Description:
 *   Parking places for the vehicles of a group at a place, one for each
 *   (server only, settings "useVehicleParks" and "spreadParking"), out of
 *   the small sites AIC_fnc_parkPlaces reads from the map. The group's
 *   vehicles stand close together; the groups spread over the place: a site
 *   another group uses costs extra, so does a row another kind of vehicle
 *   (armour, trucks, light vehicles) stands in and armour beside a house.
 *   With a threat known the far side of the place is taken. A supply truck
 *   gets the supply spot for what it carries (setting "supplyPoints").
 *   A vehicle keeps its place while its group is at home here or defends
 *   this place, also while it is away (objective key "parkClaims": place
 *   index -> [vehicle, group, kind]). A place a vehicle could not get to
 *   (objective key "parkBad", AIC_fnc_monitorVehiclePosts) is not used again.
 *   The first row in use is also written to "parkSlots" / "parkDir" (the
 *   camouflage net, AIC_fnc_fortifyCycle).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - vehicle group
 *   2: HASHMAP - objective record
 *   3: ARRAY   - (optional) position of the nearest threat, default [] (none)
 *
 * Returns:
 *   ARRAY - [vehicle, position [x, y, 0], bearing] each, the leader's
 *           first; [] when there are not enough free places
 *
 * Example:
 *   private _posts = [_cmd, _group, _objRec] call AIC_fnc_parkVehicles;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_threatPos", [], [[]]]
];

if (!isServer || {isNull _group} || {count _obj == 0}) exitWith {[]};
if !(([_cmd, "useVehicleParks"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "spreadParking"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {[]};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {[]};

// the vehicles the group crews, the leader's first (none with a player aboard)
private _vehicles = [];
{
    private _v = objectParent _x;
    if (alive _x && {!isNull _v} && {alive _v} && {canMove _v} && {_v isKindOf "LandVehicle"} && {(_v getCargoIndex _x) < 0}
        && {!(_v in _vehicles)} && {((crew _v) findIf {isPlayer _x}) < 0}) then {_vehicles pushBack _v};
} forEach ([_leader] + ((units _group) - [_leader]));
if (_vehicles isEqualTo []) exitWith {[]};

private _places = [_obj] call AIC_fnc_parkPlaces;
if (_places isEqualTo []) exitWith {[]};

private _fnc_kind = {
    params ["_v"];
    if (_v isKindOf "Tank" || {_v isKindOf "Wheeled_APC_F"}) exitWith {"ARMOR"};
    ["LIGHT", "TRUCK"] select (_v isKindOf "Truck_F")
};
private _id = _obj getOrDefault ["id", ""];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _claims = _obj getOrDefault ["parkClaims", createHashMap];
_obj set ["parkClaims", _claims];
private _bad = _obj getOrDefault ["parkBad", []];

// --- claims that lapsed: the vehicle or its crew is gone, or the group belongs elsewhere
{
    private _place = _x;
    (_claims get _place) params ["_v", "_g"];
    private _rec = if (isNull _g) then {createHashMap} else {_groupData getOrDefault [hashValue _g, createHashMap]};
    if (!alive _v || {count _rec == 0} || {_g isEqualTo _group && {!(_v in _vehicles)}} || {((units _g) findIf {alive _x}) < 0}
        || {(_rec getOrDefault ["home", ""]) isNotEqualTo _id
            && {!((_rec getOrDefault ["task", ""]) isEqualTo "DEFEND" && {(_rec getOrDefault ["objective", ""]) isEqualTo _id})}
            && {_g isNotEqualTo _group}}) then {_claims deleteAt _place};
} forEach (keys _claims);

// --- how the sites are used: site -> [vehicles of other groups, their kinds] ------------------
private _used = createHashMap;
{
    _y params ["", "_g", "_kind"];
    if (_g isEqualTo _group) then {continue};
    private _u = _used getOrDefault [(_places select _x) select 3, [0, []], true];
    _u set [0, (_u select 0) + 1];
    (_u select 1) pushBackUnique _kind;
} forEach _claims;

private _heli = _obj getOrDefault ["heliSlots", []];
private _c = _obj get "pos";
private _toThreat = if (count _threatPos >= 2) then {_c getDir _threatPos} else {-1};
private _posts = [];
private _first = [];
private _supplyOn = ([_cmd, "supplyPoints"] call AIC_fnc_getSetting) isEqualTo true;
{
    private _v = _x;
    private _kind = [_v] call _fnc_kind;
    // its own place, if it has one
    private _pick = -1;
    {if ((_y select 0) isEqualTo _v) exitWith {_pick = _x}} forEach _claims;
    if (_supplyOn && {_pick < 0 || {((_places select _pick) select 4) isNotEqualTo "SUPPLY"}}) then {
        private _roles = [_v] call AIC_fnc_supplyRoles;
        if (_roles isEqualTo []) exitWith {};
        private _spot = -1;
        {if ((_x select 4) isEqualTo "SUPPLY" && {(_x select 2) in _roles} && {!(_forEachIndex in _claims)} && {!(_forEachIndex in _bad)}) exitWith {_spot = _forEachIndex}} forEach _places;
        if (_spot < 0) exitWith {};
        if (_pick >= 0) then {_claims deleteAt _pick};
        _pick = _spot;
    };
    if (_pick < 0) then {
        private _best = 1e9;
        {
            if (_forEachIndex in _claims || {_forEachIndex in _bad}) then {continue};
            _x params ["_p", "", "_for", "_site", "_type"];
            if (_type isEqualTo "SUPPLY") then {continue};
            (_used getOrDefault [_site, [0, []]]) params ["_n", "_kinds"];
            private _cost = if (_first isEqualTo []) then {
                0.15 * (_p distance2D _v) + 45 * _n
            } else {
                _p distance2D _first
            };
            if (_type isEqualTo "ROW") then {
                if (_kinds isNotEqualTo [] && {!(_kind in _kinds)}) then {_cost = _cost + 120};
                if ((_for isEqualTo "ARMOR") isNotEqualTo (_kind isEqualTo "ARMOR")) then {_cost = _cost + 60};
            } else {
                _cost = _cost + ([20, 80] select (_kind isEqualTo "ARMOR"));
            };
            if (_toThreat >= 0) then {_cost = _cost + 0.8 * (_c distance2D _p) * (cos ((_c getDir _p) - _toThreat))};
            if (_cost >= _best) then {continue};
            // free of helicopter places and of anything that stands there
            if ((_heli findIf {(_x distance2D _p) < 25}) >= 0
                || {(nearestObjects [_p, ["LandVehicle", "Air"], 5] - [_v]) isNotEqualTo []}) then {continue};
            _best = _cost;
            _pick = _forEachIndex;
        } forEach _places;
    };
    if (_pick < 0) exitWith {_posts = []};
    _claims set [_pick, [_v, _group, _kind]];
    (_places select _pick) params ["_p", "_dir", "", "_site", "_type"];
    if (_first isEqualTo []) then {_first = _p};
    _posts pushBack [_v, +_p, _dir];
    if (_type isEqualTo "ROW" && {!("parkDir" in _obj)}) then {
        _obj set ["parkSlots", (_places select {(_x select 3) == _site}) apply {_x select 0}];
        _obj set ["parkDir", _dir];
    };
} forEach _vehicles;

if (_posts isEqualTo []) exitWith {
    {if (((_claims get _x) select 1) isEqualTo _group) then {_claims deleteAt _x}} forEach (keys _claims);
    ["parking: no room for the %1 vehicles of group %2 at '%3'", [count _vehicles, groupId _group, _obj getOrDefault ["name", _id]]] call AIC_fnc_log;
    []
};
["parking: group %1 parks %2 vehicle%3 at '%4', %5 of %6 places taken", [
    groupId _group, count _posts, ["", "s"] select (count _posts > 1), _obj getOrDefault ["name", _id], count _claims, count _places
]] call AIC_fnc_log;
_posts
