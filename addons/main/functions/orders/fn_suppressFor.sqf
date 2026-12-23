/*
 * Name: AIC_fnc_suppressFor
 * Description:
 *   Support by fire that fires: while an assault is in GO, the groups on
 *   overwatch (role "SBF", or vehicles watching over a town, record
 *   "overwatch") put suppressive fire on the defenders instead of waiting
 *   for a target to show itself (server only, setting "suppressiveFire").
 *   Called by AIC_fnc_assaultCycle every cycle for every assault in GO.
 *
 *   Targets, in this order:
 *     - the commander's known enemy contacts ("knownEnemies") seen within
 *       AIC_SUPPRESS_FRESH s and inside the objective radius + 50 m: the
 *       contact's position and the positions of its known men and vehicles
 *       (no more than 3 a contact); the suppressing units are given
 *       positions, never the objects, so the gunners fire at where the
 *       enemy was last seen, not at what the commander happens to know;
 *     - with no fresh contact, during the first AIC_SUPPRESS_OPENING s of GO
 *       only: the edge of the objective facing the assault (the buildings
 *       there if any), so the overwatch opens up as the infantry steps off
 *       and does not sit silent while the town is quiet.
 *   Safety: a target with a friendly man, land vehicle, or low-flying
 *   aircraft (< 35 m AGL, or ASL over water; own side or an allied one,
 *   players included) within AIC_SUPPRESS_SAFE m is dropped; a
 *   shooter does not fire on a target when a friendly stands within
 *   AIC_SUPPRESS_LINE m of the line between them. A friendly within
 *   AIC_SUPPRESS_NEAR m of the shooter counts only in front of it and within
 *   AIC_SUPPRESS_NEAR_LINE m of the line, so vehicles side by side and
 *   dismounts behind their vehicle do not silence each other (for foot
 *   shooters, friendlies of its own group that close do not count at all).
 *   Shooters: every armed vehicle of the group itself (AIC_fnc_vehicleWeapons;
 *   measured: the order given to a vehicle's gunner fires nothing, given to
 *   the vehicle it fires), and on foot every man of the group (an infantry
 *   SBF team is the machine-gun team). Targets go round the
 *   shooters in turn, so a team spreads its fire over the known positions.
 *   The jobs are written to the group variable "AIC_suppress" =
 *   [[[unit, positionASL], ...], untilTime]; AIC_fnc_suppressWatch (spawned
 *   once per group, flag "AIC_suppressWatch") re-issues doSuppressiveFire
 *   every AIC_SUPPRESS_PERIOD s until the time is up (AIC_SUPPRESS_HOLD s
 *   after the last refresh here, so the fire stops within a cycle of the
 *   assault ending) or a new order clears the variable
 *   (AIC_fnc_clearWaypoints, so a group sent in stops suppressing at once).
 *   A group without a target here goes on covering a squad that falls back
 *   (AIC_fnc_coverRetreat).
 *   Groups with a player and groups that are not on their overwatch spot
 *   yet (leader farther than 60 m from the HOLD waypoint, still driving up)
 *   are left alone.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - assault record (AIC_fnc_assaultFor)
 *   2: ARRAY   - group records of the assault's members on ATTACK
 *   3: HASHMAP - the objective record
 *
 * Returns:
 *   NUMBER - groups given suppression jobs this call
 *
 * Example:
 *   [_cmd, _assault, _attacking, _obj] call AIC_fnc_suppressFor;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_assault", createHashMap, [createHashMap]],
    ["_attacking", [], [[]]],
    ["_obj", createHashMap, [createHashMap]]
];

if (!isServer || {count _cmd == 0} || {count _assault == 0}) exitWith {0};
if !(([_cmd, "suppressiveFire"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _tPos = _assault getOrDefault ["pos", []];
if (!(_tPos isEqualType []) || {count _tPos < 2}) exitWith {0};
_tPos = [_tPos select 0, _tPos select 1, 0];
private _radius = _obj getOrDefault ["radius", 150];
if (!(_radius isEqualType 0) || {_radius <= 0}) then {_radius = 150};
private _roles = _assault getOrDefault ["roles", createHashMap];
if !(_roles isEqualType createHashMap) then {_roles = createHashMap};

// the groups on overwatch, in place, without players
private _sbf = _attacking select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["overwatch", false]) isEqualTo true}
    && {
        private _g = _x getOrDefault ["group", grpNull];
        !isNull _g && {alive leader _g} && {((units _g) findIf {isPlayer _x}) < 0}
        && {
            // on its spot: at the HOLD waypoint (the last one), not still on the way
            private _wps = waypoints _g;
            _wps isEqualTo [] || {((leader _g) distance2D (waypointPosition (_wps select -1))) < 60}
        }
    }
};
if (_sbf isEqualTo []) exitWith {0};
// nothing to fire at here (covering fire for a squad beside it goes on: AIC_fnc_coverRetreat)
private _fnc_stop = {
    params ["_g"];
    if ((_g getVariable ["AIC_suppress", []]) param [2, ""] isNotEqualTo "COVER") then {_g setVariable ["AIC_suppress", nil]};
};

// --- friendlies near the objective: the assault, players, allies -------------
private _fnc_friendlySide = {
    params ["_s"];
    (_side getFriend _s) >= AIC_HOSTILE_FRIEND && {_s != sideLogic} && {_s != civilian || {_side == civilian}}
};
private _scanR = _radius + 450;
{
    private _g = _x get "group";
    {
        if (alive _x) then {
            _scanR = _scanR max ((_x distance2D _tPos) + AIC_SUPPRESS_SAFE);
        };
    } forEach (units _g);
} forEach _sbf;
private _friendlies = (_tPos nearEntities [["CAManBase", "LandVehicle", "Air"], _scanR]) select {
    alive _x && {
        if (_x isKindOf "CAManBase") then {
            [side group _x] call _fnc_friendlySide
        } else {
            private _isLow = true;
            if (_x isKindOf "Air") then {
                private _p = getPosASL _x;
                _isLow = if (surfaceIsWater _p) then { (_p select 2) < 35 } else { ((getPosATL _x) select 2) < 35 };
            };
            _isLow && { ((crew _x) findIf { alive _x && { [side group _x] call _fnc_friendlySide } }) >= 0 }
        }
    }
};
private _friendlyData = _friendlies apply {
    [getPosATL _x, _x, if (_x isKindOf "CAManBase") then { group _x } else { grpNull }]
};

// --- targets: fresh contacts inside the place (priority sorted) ------------------
private _targets = [];
private _contacts = _cmd getOrDefault ["knownEnemies", []];
if !(_contacts isEqualType []) then {_contacts = []};
private _eligible = [];
private _prioOrder = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    if ((time - (_x getOrDefault ["lastSeen", -1e6])) > AIC_SUPPRESS_FRESH) then {continue};
    private _cPos = _x getOrDefault ["pos", []];
    if (!(_cPos isEqualType []) || {count _cPos < 2}) then {continue};
    if ((_cPos distance2D _tPos) > (_radius + 50)) then {continue};
    private _cType = _x getOrDefault ["type", ""];
    if !(_cType isEqualType "") then {_cType = ""};
    private _cPow = _x getOrDefault ["power", 0];
    if !(_cPow isEqualType 0) then {_cPow = 0};
    private _prio = _cPow + (switch (_cType) do {
        case "STATIC": {100};
        case "ARMOR";
        case "MECH": {50};
        default {0};
    });
    _prioOrder pushBack [_prio, count _eligible];
    _eligible pushBack [_x, _cPos];
} forEach _contacts;
_prioOrder sort false;
{
    (_eligible select (_x select 1)) params ["_c", "_cPos"];
    _targets pushBack (AGLToASL [_cPos select 0, _cPos select 1, 1.2]);
    private _n = 0;
    {
        if (_n >= 3) exitWith {};
        if (!isNull _x && {alive _x} && {(_x distance2D _tPos) <= (_radius + 50)}) then {
            // (a man in a vehicle: the vehicle)
            private _o = [_x, vehicle _x] select (_x isKindOf "CAManBase");
            _targets pushBack ((getPosASL _o) vectorAdd [0, 0, 0.8]);
            _n = _n + 1;
        };
    } forEach (_c getOrDefault ["known", []]);
} forEach _prioOrder;

// --- nothing seen yet: the near edge of the place as the assault steps off --------
private _goTime = _assault getOrDefault ["goTime", _assault getOrDefault ["time", time]];
if !(_goTime isEqualType 0) then {_goTime = time};
if (_targets isEqualTo [] && {(time - _goTime) <= AIC_SUPPRESS_OPENING}) then {
    private _dir = _assault getOrDefault ["dir", 0];
    if !(_dir isEqualType 0) then {_dir = 0};
    {
        private _edge = _tPos getPos [_radius * 0.8, _dir + _x];
        if (surfaceIsWater _edge) then {continue};
        private _houses = nearestObjects [_edge, ["House", "Building"], 60];
        private _p = if (_houses isEqualTo []) then {[_edge select 0, _edge select 1, 1.2]}
            else {private _h = getPosATL (_houses select 0); [_h select 0, _h select 1, 1.5]};
        _targets pushBack (AGLToASL _p);
    } forEach [0, -25, 25];
};
if (_targets isEqualTo []) exitWith {
    { [_x get "group"] call _fnc_stop; } forEach _sbf;
    0
};

// no fire where our own men are; lift-and-shift to far edge if all masked
private _hadTargets = true;
_targets = _targets select {
    private _t = ASLToAGL _x;
    (_friendlyData findIf { ((_x select 0) distance2D _t) < AIC_SUPPRESS_SAFE }) < 0
};
if (_targets isEqualTo [] && {_hadTargets}) then {
    private _dir = _assault getOrDefault ["dir", 0];
    if !(_dir isEqualType 0) then {_dir = 0};
    private _farTargets = [];
    {
        private _far = _tPos getPos [_radius * 0.65, _dir + 180 + _x];
        if (surfaceIsWater _far) then {continue};
        private _houses = nearestObjects [_far, ["House", "Building"], 60];
        private _p = if (_houses isEqualTo []) then {[_far select 0, _far select 1, 1.2]}
            else {private _h = getPosATL (_houses select 0); [_h select 0, _h select 1, 1.5]};
        _farTargets pushBack (AGLToASL _p);
    } forEach [0, -25, 25];
    _targets = _farTargets select {
        private _t = ASLToAGL _x;
        (_friendlyData findIf { ((_x select 0) distance2D _t) < AIC_SUPPRESS_SAFE }) < 0
    };
};
if (_targets isEqualTo []) exitWith {
    { [_x get "group"] call _fnc_stop; } forEach _sbf;
    0
};

// a friendly on the line of fire (2D distance from the segment shooter -> target)
private _targetsAGL = _targets apply {ASLToAGL _x};
private _tMinX = 1e9;
private _tMaxX = -1e9;
private _tMinY = 1e9;
private _tMaxY = -1e9;
{
    _tMinX = _tMinX min (_x select 0);
    _tMaxX = _tMaxX max (_x select 0);
    _tMinY = _tMinY min (_x select 1);
    _tMaxY = _tMaxY max (_x select 1);
} forEach _targetsAGL;

private _line2 = AIC_SUPPRESS_LINE * AIC_SUPPRESS_LINE;
private _near2 = AIC_SUPPRESS_NEAR * AIC_SUPPRESS_NEAR;
private _nearLine2 = AIC_SUPPRESS_NEAR_LINE * AIC_SUPPRESS_NEAR_LINE;
private _fnc_lineClear = {
    params ["_sObj", "_s", "_t", "_cands", "_shooterGrp"];
    private _sx = _s select 0;
    private _sy = _s select 1;
    private _tx = _t select 0;
    private _ty = _t select 1;
    private _vx = _tx - _sx;
    private _vy = _ty - _sy;
    private _len2 = _vx * _vx + _vy * _vy;
    if (_len2 < 1) exitWith {true};
    private _isMan = _sObj isKindOf "CAManBase";
    private _vCrew = if (_isMan) then { [] } else { crew _sObj };
    private _minX = (_sx min _tx) - AIC_SUPPRESS_LINE;
    private _maxX = (_sx max _tx) + AIC_SUPPRESS_LINE;
    private _minY = (_sy min _ty) - AIC_SUPPRESS_LINE;
    private _maxY = (_sy max _ty) + AIC_SUPPRESS_LINE;
    (_cands findIf {
        _x params ["_fp", "_fo", "_fGrp"];
        _fo isNotEqualTo _sObj
        && { _isMan || { !(_fo in _vCrew) } }
        && {
            private _fx = _fp select 0;
            private _fy = _fp select 1;
            _fx >= _minX && { _fx <= _maxX } && { _fy >= _minY } && { _fy <= _maxY } && {
                private _wx = _fx - _sx;
                private _wy = _fy - _sy;
                private _isNear = (_wx * _wx + _wy * _wy) < _near2;
                private _dot = _wx * _vx + _wy * _vy;
                // close to the shooter: only somebody in front of it counts
                (!_isNear || { _dot > 0 && { !_isMan || { !(_fGrp isEqualTo _shooterGrp) } } }) && {
                    private _k = (_dot / _len2) max 0 min 1;
                    private _cx = (_sx + _k * _vx) - _fx;
                    private _cy = (_sy + _k * _vy) - _fy;
                    (_cx * _cx + _cy * _cy) < ([_line2, _nearLine2] select _isNear)
                }
            }
        }
    }) < 0
};

private _given = 0;
{
    private _rec = _x;
    private _g = _rec get "group";
    // the shooters: the armed vehicles themselves, every man on foot
    private _shooters = [];
    private _vehsSeen = [];
    {
        private _u = _x;
        if (!alive _u) then {continue};
        private _v = objectParent _u;
        if (isNull _v) then {_shooters pushBack _u; continue};
        if (_v in _vehsSeen) then {continue};
        _vehsSeen pushBack _v;
        if (([_v] call AIC_fnc_vehicleWeapons) isEqualTo []) then {continue};
        if (((crew _v) findIf {isPlayer _x}) >= 0) then {continue};
        _shooters pushBack _v;
    } forEach (units _g);
    if (_shooters isEqualTo []) then {
        _g setVariable ["AIC_suppress", nil];
        continue;
    };

    // filter friendlies to the shooter-group -> targets corridor AABB once per group
    private _gMinX = _tMinX;
    private _gMaxX = _tMaxX;
    private _gMinY = _tMinY;
    private _gMaxY = _tMaxY;
    private _shooterPos = [];
    {
        private _sp = getPosATL _x;
        _shooterPos pushBack _sp;
        _gMinX = _gMinX min (_sp select 0);
        _gMaxX = _gMaxX max (_sp select 0);
        _gMinY = _gMinY min (_sp select 1);
        _gMaxY = _gMaxY max (_sp select 1);
    } forEach _shooters;
    _gMinX = _gMinX - AIC_SUPPRESS_LINE;
    _gMaxX = _gMaxX + AIC_SUPPRESS_LINE;
    _gMinY = _gMinY - AIC_SUPPRESS_LINE;
    _gMaxY = _gMaxY + AIC_SUPPRESS_LINE;
    private _grpFriendlies = _friendlyData select {
        private _fp = _x select 0;
        private _fx = _fp select 0;
        private _fy = _fp select 1;
        _fx >= _gMinX && { _fx <= _gMaxX } && { _fy >= _gMinY } && { _fy <= _gMaxY }
    };

    private _jobs = [];
    private _i = 0;
    private _nTgt = count _targets;
    {
        private _u = _x;
        private _sPos = _shooterPos select _forEachIndex;
        // the next target this shooter may fire on, round robin
        private _picked = [];
        for "_k" from 0 to (_nTgt - 1) do {
            private _tIdx = (_i + _k) mod _nTgt;
            if ([_u, _sPos, _targetsAGL select _tIdx, _grpFriendlies, _g] call _fnc_lineClear) exitWith {
                _picked = _targets select _tIdx;
            };
        };
        _i = _i + 1;
        if (_picked isNotEqualTo []) then {_jobs pushBack [_u, _picked]};
    } forEach _shooters;
    if (_jobs isEqualTo []) then {
        [_g] call _fnc_stop;
        continue;
    };

    _g setVariable ["AIC_suppress", [_jobs, time + AIC_SUPPRESS_HOLD]];
    if !(_g getVariable ["AIC_suppressWatch", false]) then {
        _g setVariable ["AIC_suppressWatch", true];
        [_g] spawn AIC_fnc_suppressWatch;
        ["%1: %2 (%3) suppresses '%4' from overwatch: %5 shooters, %6 targets", [
            _side, groupId _g, _roles getOrDefault [hashValue _g, "overwatch"], _assault getOrDefault ["id", ""], count _jobs, count _targets
        ]] call AIC_fnc_log;
    };
    _given = _given + 1;
} forEach _sbf;

_given
