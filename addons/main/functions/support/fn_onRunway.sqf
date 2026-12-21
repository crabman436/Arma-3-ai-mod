/*
    Function: AIC_fnc_onRunway

    Description:
        Whether a position is on (or too close to) a runway or taxiway of the
        map's airfields, so nothing is built or parked where planes roll.
        From the world config, read once per mission (AIC_ns "runways"):
        every airport ("ilsPosition" of the world and of each
        "SecondaryAirports" entry) gives a line AIC_FORT_RUNWAY_LEN m both
        ways along its "ilsDirection" (the approach line is kept clear too),
        and its "ilsTaxiIn" / "ilsTaxiOff" paths. A position closer than
        the given clearance (default AIC_FORT_RUNWAY_CLEAR m, 2D) to any of
        these segments counts.

    Parameters:
        0: ARRAY  - position
        1: NUMBER - (optional) clearance in m, default AIC_FORT_RUNWAY_CLEAR

    Returns:
        BOOL

    Example:
        if !([_pos] call AIC_fnc_onRunway) then { ... };
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_clear", AIC_FORT_RUNWAY_CLEAR, [0]]];
if (count _pos < 2 || { _clear <= 0 }) exitWith { false };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };

private _airports = AIC_ns getOrDefault ["runways", -1];
if (_airports isEqualTo -1) then {
    _airports = [];
    private _fnc_airport = {
        params ["_cfg"];
        private _segs = [];
        private _p = getArray (_cfg >> "ilsPosition");
        private _d = getArray (_cfg >> "ilsDirection");
        private _aPos = [];
        if (count _p >= 2 && { count _d >= 3 } && { (_p select 0) != 0 || { (_p select 1) != 0 } }) then {
            private _v = vectorNormalized [_d select 0, _d select 2, 0];
            _aPos = [_p select 0, _p select 1, 0];
            _segs pushBack [_aPos vectorAdd (_v vectorMultiply AIC_FORT_RUNWAY_LEN), _aPos vectorAdd (_v vectorMultiply -AIC_FORT_RUNWAY_LEN)];
        };
        {
            private _t = getArray (_cfg >> _x);
            for "_i" from 0 to ((count _t) - 4) step 2 do {
                private _sa = [_t select _i, _t select (_i + 1), 0];
                private _sb = [_t select (_i + 2), _t select (_i + 3), 0];
                if (_aPos isEqualTo []) then { _aPos = _sa; };
                _segs pushBack [_sa, _sb];
            };
        } forEach ["ilsTaxiIn", "ilsTaxiOff"];
        if (_segs isNotEqualTo []) then {
            private _maxRadius = 0;
            {
                _x params ["_sa", "_sb"];
                _maxRadius = _maxRadius max (_aPos distance2D _sa) max (_aPos distance2D _sb);
            } forEach _segs;
            _airports pushBack [_aPos, _maxRadius, _segs];
        };
    };
    private _world = configFile >> "CfgWorlds" >> worldName;
    [_world] call _fnc_airport;
    private _sec = _world >> "SecondaryAirports";
    if (isClass _sec) then {
        for "_i" from 0 to ((count _sec) - 1) do {
            if (isClass (_sec select _i)) then { [_sec select _i] call _fnc_airport; };
        };
    };
    AIC_ns set ["runways", _airports];
};
if (_airports isEqualTo []) exitWith { false };

private _p = [_pos select 0, _pos select 1, 0];
(_airports findIf {
    _x params ["_aPos", "_maxRadius", "_segs"];
    (_p distance2D _aPos) <= (_maxRadius + _clear) && {
        (_segs findIf {
            _x params ["_a", "_b"];
            private _ab = _b vectorDiff _a;
            private _len2 = _ab vectorDotProduct _ab;
            private _t = if (_len2 <= 0) then { 0 } else { ((((_p vectorDiff _a) vectorDotProduct _ab) / _len2) max 0) min 1 };
            (_p distance2D (_a vectorAdd (_ab vectorMultiply _t))) < _clear
        }) >= 0
    }
}) >= 0
