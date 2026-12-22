/*
    Function: AIC_fnc_flightPath

    Description:
        Finds a detour for a transport helicopter or plane around what the
        commander knows to be hostile: threat clusters, known contacts and
        objectives held by an enemy side. Fresh (<= 180 s) anti-air threats
        widen the avoidance radius (helicopters: 1100 m for aaLevel 1, 2200 m
        for aaLevel >= 2; planes: 1400 m for aaLevel >= 2; otherwise
        AIC_AIR_AVOID_RADIUS). Candidate detours on both sides of the worst
        intruder and the intruding corridor midpoint are scored by exact
        2D point-to-segment clearance against both legs (_from -> _via and
        _via -> _to), preferring the side away from the worst threat and
        shorter extra flight distance. Spots close to the start or end are
        ignored: the pickup and the LZ are chosen separately.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - start position
        2: ARRAY   - end position
        3: BOOL    - (optional) true for fixed-wing plane avoidance radii, default false

    Returns:
        ARRAY - detour position [x, y, 0], or [] if the straight line is clear
                (or no candidate improves clearance)

    Example:
        private _via = [_cmd, _pickupPos, _dropPos] call AIC_fnc_flightPath;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_from", [], [[]]],
    ["_to", [], [[]]],
    ["_isPlane", false, [false]]
];

if (count _cmd == 0 || { count _from < 2 } || { count _to < 2 }) exitWith { [] };

private _length = _from distance2D _to;
if (_length < 2 * AIC_AIR_AVOID_RADIUS) exitWith { [] };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _spots = [];
{
    if (_x isEqualType createHashMap) then {
        private _p = _x getOrDefault ["pos", []];
        if (_p isEqualType [] && { count _p >= 2 }) then {
            private _aa = _x getOrDefault ["aaLevel", 0];
            private _stamp = _x getOrDefault ["lastSeen", _x getOrDefault ["newestSeen", -1e6]];
            private _freshAA = _stamp isEqualType 0 && { (time - _stamp) <= 180 };
            private _r = AIC_AIR_AVOID_RADIUS;
            if (_freshAA && { _aa isEqualType 0 }) then {
                if (_isPlane) then {
                    if (_aa >= 2) then { _r = 1400; };
                } else {
                    if (_aa >= 2) then {
                        _r = 2200;
                    } else {
                        if (_aa >= 1) then { _r = 1100; };
                    };
                };
            };
            _spots pushBack [_p, _r];
        };
    };
} forEach ((_cmd getOrDefault ["threats", []]) + (_cmd getOrDefault ["knownEnemies", []]));
{
    if (_x isEqualType createHashMap) then {
        private _owner = _x getOrDefault ["owner", sideUnknown];
        private _p = _x getOrDefault ["pos", []];
        if (
            _owner in [west, east, independent, civilian]
            && { _owner isNotEqualTo _side }
            && { (_side getFriend _owner) < AIC_HOSTILE_FRIEND }
            && { _p isEqualType [] && { count _p >= 2 } }
        ) then { _spots pushBack [_p, AIC_AIR_AVOID_RADIUS]; };
    };
} forEach (_cmd getOrDefault ["objectives", []]);
if (_spots isEqualTo []) exitWith { [] };

// exact 2D point-to-segment distance from _p to segment _a -> _b
private _fnc_segDist = {
    params ["_p", "_a", "_b"];
    private _vx = (_b select 0) - (_a select 0);
    private _vy = (_b select 1) - (_a select 1);
    private _lenSq = _vx * _vx + _vy * _vy;
    if (_lenSq < 1e-4) exitWith { _p distance2D _a };
    private _wx = (_p select 0) - (_a select 0);
    private _wy = (_p select 1) - (_a select 1);
    private _t = ((_wx * _vx + _wy * _vy) / _lenSq) max 0 min 1;
    _p distance2D [(_a select 0) + _t * _vx, (_a select 1) + _t * _vy, 0]
};

private _dir = _from getDir _to;
private _ax = sin _dir;
private _ay = cos _dir;
private _checkSpots = [];
private _intruders = [];
private _worstPos = [];
private _worstR = AIC_AIR_AVOID_RADIUS;
private _worstSigned = 0;
private _worstPen = -1e9;
private _minAlong = 1e9;
private _maxAlong = -1e9;
private _maxR = AIC_AIR_AVOID_RADIUS;
private _straightMargin = 1e9;

{
    _x params ["_p", "_r"];
    private _dEnd = (_p distance2D _from) min (_p distance2D _to);
    if (_dEnd <= AIC_AIR_AVOID_RADIUS) then { continue };
    private _effR = _r min _dEnd;
    _checkSpots pushBack [_p, _effR];
    private _dx = (_p select 0) - (_from select 0);
    private _dy = (_p select 1) - (_from select 1);
    private _along = _dx * _ax + _dy * _ay;
    // > 0 is RIGHT (_dir + 90), < 0 is LEFT (_dir - 90)
    private _signedAcross = _dx * _ay - _dy * _ax;
    private _pen = _effR - (abs _signedAcross);
    _straightMargin = _straightMargin min (([_p, _from, _to] call _fnc_segDist) - _effR);
    if (
        (abs _signedAcross) < _effR
        && { _along > AIC_AIR_AVOID_RADIUS }
        && { _along < (_length - AIC_AIR_AVOID_RADIUS) }
    ) then {
        _intruders pushBack [_p, _effR];
        _minAlong = _minAlong min _along;
        _maxAlong = _maxAlong max _along;
        _maxR = _maxR max _r;
        if (_pen > _worstPen) then {
            _worstPen = _pen;
            _worstPos = _p;
            _worstR = _r;
            _worstSigned = _signedAcross;
        };
    };
} forEach _spots;
if (_intruders isEqualTo []) exitWith { [] };

// candidate detours on both sides of the worst intruder and corridor midpoint
private _mid = _from getPos [0.5 * (_minAlong + _maxAlong), _dir];
private _cands = [];
{
    private _sideSign = _x;
    private _brg = _dir + 90 * _sideSign;
    _cands pushBack [_worstPos getPos [1.35 * _worstR, _brg], _sideSign];
    _cands pushBack [_worstPos getPos [2.0 * _worstR, _brg], _sideSign];
    _cands pushBack [_mid getPos [1.5 * _maxR, _brg], _sideSign];
    _cands pushBack [_mid getPos [2.2 * _maxR, _brg], _sideSign];
} forEach [-1, 1];

private _bestCand = [];
private _bestClear = false;
private _bestScore = -1e12;
private _bestMargin = _straightMargin;
{
    _x params ["_cand", "_sideSign"];
    private _minMargin = 1e9;
    {
        _x params ["_sp", "_sr"];
        private _dSeg = ([_sp, _from, _cand] call _fnc_segDist) min ([_sp, _cand, _to] call _fnc_segDist);
        _minMargin = _minMargin min (_dSeg - _sr);
    } forEach _checkSpots;
    private _extraLen = ((_from distance2D _cand) + (_cand distance2D _to)) - _length;
    private _awayBonus = if (_worstSigned != 0 && { (_sideSign * _worstSigned) < 0 }) then { 200 } else { 0 };
    private _isClear = _minMargin >= 0;
    private _score = if (_isClear) then {
        (_minMargin min 800) - 0.15 * _extraLen + _awayBonus
    } else {
        _minMargin + _awayBonus - 0.05 * _extraLen
    };
    private _better = if (_bestCand isEqualTo []) then {
        true
    } else {
        if (_isClear isNotEqualTo _bestClear) then {
            _isClear
        } else {
            _score > _bestScore
        }
    };
    if (_better) then {
        _bestCand = _cand;
        _bestClear = _isClear;
        _bestScore = _score;
        _bestMargin = _minMargin;
    };
} forEach _cands;

if (_bestCand isEqualTo [] || { _bestMargin <= _straightMargin }) exitWith { [] };
[_bestCand select 0, _bestCand select 1, 0]
