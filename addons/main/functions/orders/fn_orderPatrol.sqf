/*
 * Name: AIC_fnc_orderPatrol
 * Description:
 *   Orders a group to patrol an area: 5-6 ordered MOVE waypoints on a ring
 *   around the edge plus a CYCLE waypoint, SAFE (infantry / vehicles) or
 *   AWARE (air) behaviour, LIMITED speed. Type-aware:
 *     INF          : points moved to best cover within 60 m (AIC_fnc_bestPlace),
 *                    STAG COLUMN (FILE at night, closer ring), pauses with
 *                    waypoint timeouts at each point
 *     MOTOR/MECH/
 *     ARMOR        : points snapped to nearby roads, COLUMN; optional link
 *                    waypoint to a nearby owned objective
 *     HELI         : radius at least 600, AWARE, NORMAL speed
 *     PLANE        : single LOITER waypoint (radius at least 1500)
 *     NAVAL        : water points only
 *     STATIC/ARTY  : no waypoints, AWARE
 *   Waypoint positions on water are rejected for land groups (and land
 *   positions for naval groups); if no valid point is found the group
 *   holds (at the centre, or on water via AIC_fnc_waterPos for NAVAL).
 *
 * Parameters:
 *   0: GROUP  - group
 *   1: ARRAY  - patrol centre
 *   2: NUMBER - (optional) patrol radius, default 300
 *   3: STRING - (optional) group type from AIC_fnc_classifyGroup; "" = classify now
 *   4: ARRAY  - (optional) a next objective ground vehicles drive to, default []
 *
 * Returns:
 *   BOOL - true if waypoints were created
 *
 * Example:
 *   [_group, getPosATL _town, 400] call AIC_fnc_orderPatrol;
 */

params [
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_radius", 300, [0]],
    ["_type", "", [""]],
    ["_link", [], [[]]]
];

if (isNull _group || {count _pos < 2}) exitWith {false};
private _leader = [_group] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};

if (_type isEqualTo "") then { _type = [_group] call AIC_fnc_classifyGroup; };
_radius = _radius max 50;
private _center = [_pos select 0, _pos select 1, 0];

if (_type in ["STATIC", "ARTY"]) exitWith {
    [_group] call AIC_fnc_clearWaypoints;
    [_group, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    false
};

if (_type == "PLANE") exitWith {
    [_group] call AIC_fnc_clearWaypoints;
    private _wp = _group addWaypoint [_center, 0];
    _wp setWaypointType "LOITER";
    _wp setWaypointLoiterType "CIRCLE_L";
    _wp setWaypointLoiterRadius (_radius max 1500);
    _wp setWaypointBehaviour "AWARE";
    _wp setWaypointCombatMode "YELLOW";
    _wp setWaypointSpeed "NORMAL";
    [_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    true
};

private _isAir = _type == "HELI";
private _isNaval = _type == "NAVAL";
private _isGroundVeh = _type in ["MOTOR", "MECH", "ARMOR"];
if (_isAir) then { _radius = _radius max 600; };

private _behaviour = if (_isAir) then {"AWARE"} else {"SAFE"};
private _speed = if (_isAir) then {"NORMAL"} else {"LIMITED"};
private _formation = switch (true) do {
    case (_isGroundVeh): {"COLUMN"};
    case (_type == "INF"): {"STAG COLUMN"};
    default {"WEDGE"};
};

// at night infantry keeps closer to the place and stops longer to listen
private _night = _type == "INF" && {([] call AIC_fnc_timeToNight) == 0};
if (_night) then { _radius = (_radius * 0.75) max 50; };

// A route around the place, not a random walk through it: 5-6 points on a ring
// at about the edge, in order, starting on the side the group is on. Infantry
// goes from cover to cover: each point moves to the best cover within 60 m
// (woods, trees, the side of a building), not into the middle of a field
private _points = [];
private _wanted = 5 + floor random 2;
private _start = _center getDir _leader;
private _turn = selectRandom [1, -1];
private _edge = !([_center] call AIC_fnc_offMap); // no points outside of the map round a place on it
private _coverCache = createHashMap;
if (_type == "INF") then {
    if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
    private _rawCache = AIC_ns get "patrolCover";
    if (isNil "_rawCache" || { !(_rawCache isEqualType createHashMap) }) then {
        _coverCache = createHashMap;
        AIC_ns set ["patrolCover", _coverCache];
    } else {
        _coverCache = _rawCache;
    };
};
for "_i" from 0 to (_wanted - 1) do {
    private _p = _center getPos [_radius * (0.85 + random 0.3), _start + _turn * _i * 360 / _wanted];
    _p = [_p select 0, _p select 1, 0];
    if (_isGroundVeh) then { _p = [_p, 150] call AIC_fnc_roadPos; };
    if (_type == "INF") then {
        private _cKey = format ["%1_%2", floor ((_p select 0) / 100), floor ((_p select 1) / 100)];
        if (_cKey in _coverCache) then {
            private _cover = _coverCache get _cKey;
            if (_cover isNotEqualTo [] && {(_cover distance2D _p) <= 80} && {!surfaceIsWater _cover}) then { _p = +_cover; };
        } else {
            if ((_i mod 2) == 0) then {
                private _cover = [_p, 60, "forest + trees + 0.5*houses - meadow - 10*sea", 0] call AIC_fnc_bestPlace;
                if (_cover isNotEqualTo [] && {!surfaceIsWater _cover}) then {
                    _coverCache set [_cKey, _cover];
                    _p = _cover;
                };
            } else {
                private _near = nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "HOUSE", "BUILDING"], 50, true, true];
                if (_near isNotEqualTo []) then {
                    private _op = getPosATL (_near select 0);
                    private _q = _op getPos [3, _op getDir _center];
                    if (!surfaceIsWater _q) then { _p = [_q select 0, _q select 1, 0]; };
                };
            };
        };
    };
    private _wet = surfaceIsWater _p;
    private _ok = switch (true) do {
        case (_isAir): {true};
        case (_isNaval): {_wet};
        default {!_wet && {!_edge || {!([_p] call AIC_fnc_offMap)}}};
    };
    if (_ok && {(_points findIf {_x distance2D _p < (_radius * 0.25)}) < 0}) then {
        _points pushBack _p;
    };
};

// an armed car goes on to the next objective and back
if (_isGroundVeh && {count _link >= 2} && {_points isNotEqualTo []}) then {
    private _p = [[_link select 0, _link select 1, 0], 200] call AIC_fnc_roadPos;
    if (!surfaceIsWater _p) then { _points pushBack _p; };
};

if (_points isEqualTo []) exitWith {
    private _holdPos = _center;
    if (_isNaval && {!surfaceIsWater _holdPos}) then {
        private _water = [_holdPos, _leader, (_radius * 2) max 1000] call AIC_fnc_waterPos;
        if (_water isNotEqualTo []) then { _holdPos = _water; };
    };
    if (_isNaval && {!surfaceIsWater _holdPos}) exitWith { false };
    [_group] call AIC_fnc_clearWaypoints;
    private _wp = _group addWaypoint [_holdPos, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointBehaviour "AWARE";
    _wp setWaypointCombatMode "YELLOW";
    _wp setWaypointSpeed "NORMAL";
    _wp setWaypointCompletionRadius 30;
    private _wpH = _group addWaypoint [_holdPos, 0];
    _wpH setWaypointType "HOLD";
    _wpH setWaypointCombatMode "YELLOW";
    [_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    true
};

[_group] call AIC_fnc_clearWaypoints;
private _first = [];
{
    private _wp = _group addWaypoint [_x, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointBehaviour _behaviour;
    _wp setWaypointCombatMode "YELLOW";
    _wp setWaypointSpeed _speed;
    _wp setWaypointFormation _formation;
    _wp setWaypointCompletionRadius (if (_isGroundVeh || _isAir || _isNaval) then {50} else {20});
    // infantry stops and looks around at each point (longer at night, in file)
    if (_type == "INF") then {
        if (_night) then {
            _wp setWaypointTimeout [20, 40, 70];
            _wp setWaypointFormation "FILE";
        } else {
            _wp setWaypointTimeout [10, 20, 40];
        };
    };
    if (_forEachIndex == 0) then { _first = _wp; };
} forEach _points;

private _wpC = _group addWaypoint [_points select 0, 0];
_wpC setWaypointType "CYCLE";
_wpC setWaypointCompletionRadius 50;

[_group, "setCurrentWaypoint", _first] call AIC_fnc_do;
true
