/*
 * Name: AIC_fnc_nearestThreat
 * Description:
 *   Position of the threat cluster or known enemy contact closest to a
 *   position, as far as the commander knows.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position
 *   2: NUMBER  - (optional) search range, default AIC_THREAT_RADIUS
 *
 * Returns:
 *   ARRAY - [x, y, 0], or [] if nothing is known within range
 *
 * Example:
 *   private _threatPos = [_cmd, _objPos] call AIC_fnc_nearestThreat;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_pos", [], [[]]],
    ["_range", AIC_THREAT_RADIUS, [0]]
];

if (
    count _cmd == 0
    || { _range <= 0 }
    || { count _pos < 2 }
    || { !((_pos select 0) isEqualType 0) }
    || { !((_pos select 1) isEqualType 0) }
) exitWith { [] };

private _threats = _cmd getOrDefault ["threats", []];
private _known = _cmd getOrDefault ["knownEnemies", []];
if !(_threats isEqualType []) then { _threats = []; };
if !(_known isEqualType []) then { _known = []; };
if (_threats isEqualTo [] && { _known isEqualTo [] }) exitWith { [] };

private _cellSize = 500;
private _tCount = count _threats;
private _kCount = count _known;
private _fnc_copyPos = {
    params ["_arr", "_idx"];
    if (_idx < 0 || { _idx >= count _arr }) exitWith { [] };
    private _rec = _arr select _idx;
    if !(_rec isEqualType createHashMap) exitWith { [] };
    private _p = _rec getOrDefault ["pos", []];
    if (_p isEqualType []) then { +_p } else { [] }
};
private _tFirst = [_threats, 0] call _fnc_copyPos;
private _tLast = [_threats, _tCount - 1] call _fnc_copyPos;
private _kFirst = [_known, 0] call _fnc_copyPos;
private _kLast = [_known, _kCount - 1] call _fnc_copyPos;
private _sig = [];
{
    {
        if (_x isEqualType createHashMap) then {
            private _p = _x getOrDefault ["pos", []];
            private _pw = _x getOrDefault ["power", 0];
            if !(_pw isEqualType 0) then { _pw = 0; };
            if (_p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 } && { (_p select 1) isEqualType 0 }) then {
                _sig pushBack [_p select 0, _p select 1, _pw];
            } else {
                _sig pushBack ["", _pw];
            };
        } else {
            _sig pushBack [];
        };
    } forEach _x;
} forEach [_threats, _known];
private _stamp = [_tCount, _kCount, _tFirst, _kFirst, _tLast, _kLast, _sig];

private _grid = _cmd getOrDefault ["threatGrid", createHashMap];
if (
    !(_grid isEqualType createHashMap)
    || { (_cmd getOrDefault ["threatGridTime", -1]) isNotEqualTo time }
    || { (_cmd getOrDefault ["threatGridStamp", []]) isNotEqualTo _stamp }
) then {
    _grid = createHashMap;
    {
        {
            if (_x isEqualType createHashMap) then {
                private _p = _x getOrDefault ["pos", []];
                if (_p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 } && { (_p select 1) isEqualType 0 }) then {
                    private _p2 = [_p select 0, _p select 1, 0];
                    private _k = [floor ((_p2 select 0) / _cellSize), floor ((_p2 select 1) / _cellSize)];
                    private _cell = _grid getOrDefault [_k, []];
                    if (_cell isEqualTo []) then { _grid set [_k, _cell]; };
                    _cell pushBack _p2;
                };
            };
        } forEach _x;
    } forEach [_threats, _known];
    _cmd set ["threatGrid", _grid];
    _cmd set ["threatGridTime", time];
    _cmd set ["threatGridStamp", _stamp];
};

private _px = _pos select 0;
private _py = _pos select 1;
private _cx = floor (_px / _cellSize);
private _cy = floor (_py / _cellSize);

private _best = [];
private _bestDist = _range;
for "_i" from -1 to 1 do {
    for "_j" from -1 to 1 do {
        {
            private _d = _x distance2D _pos;
            if (_d < _bestDist) then {
                _bestDist = _d;
                _best = _x;
            };
        } forEach (_grid getOrDefault [[_cx + _i, _cy + _j], []]);
    };
};

// distance to nearest point outside the 3x3 cell block (always >= 500 m)
private _safe3x3 = ((_px - (_cx - 1) * _cellSize) min ((_cx + 2) * _cellSize - _px))
    min ((_py - (_cy - 1) * _cellSize) min ((_cy + 2) * _cellSize - _py));
if (_bestDist <= _safe3x3 || { _range <= _safe3x3 }) exitWith { _best };

// search remaining cells within _bestDist (<= _range), or fall back to direct
// scan if the bounding box is larger than the total number of threat entries
private _searchR = _bestDist min _range;
private _minX = floor ((_px - _searchR) / _cellSize);
private _maxX = floor ((_px + _searchR) / _cellSize);
private _minY = floor ((_py - _searchR) / _cellSize);
private _maxY = floor ((_py + _searchR) / _cellSize);
private _remCells = ((_maxX - _minX + 1) * (_maxY - _minY + 1)) - 9;

if (_remCells <= (_tCount + _kCount)) then {
    for "_gx" from _minX to _maxX do {
        for "_gy" from _minY to _maxY do {
            if (_gx < (_cx - 1) || { _gx > (_cx + 1) } || { _gy < (_cy - 1) } || { _gy > (_cy + 1) }) then {
                {
                    private _d = _x distance2D _pos;
                    if (_d < _bestDist) then {
                        _bestDist = _d;
                        _best = _x;
                    };
                } forEach (_grid getOrDefault [[_gx, _gy], []]);
            };
        };
    };
} else {
    {
        {
            if (_x isEqualType createHashMap) then {
                private _p = _x getOrDefault ["pos", []];
                if (_p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 } && { (_p select 1) isEqualType 0 }) then {
                    private _d = _p distance2D _pos;
                    if (_d < _bestDist) then {
                        _bestDist = _d;
                        _best = [_p select 0, _p select 1, 0];
                    };
                };
            };
        } forEach _x;
    } forEach [_threats, _known];
};

_best
