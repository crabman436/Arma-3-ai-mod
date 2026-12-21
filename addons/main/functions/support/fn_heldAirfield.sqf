/*
    Function: AIC_fnc_heldAirfield

    Description:
        The nearest airfield the commander holds: one within an owned
        objective's radius plus AIC_AIRFIELD_HOLD_RANGE (bases and towns
        alike; "BASE_HQ" only while the side still holds it). Planes land
        there to rearm (AIC_fnc_rearmCycle).

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - position to measure from
        2: ARRAY   - (optional) precomputed already-filtered held airfields list (each [id, pos], not raw AIC_fnc_airfields output)

    Returns:
        ARRAY - [id, [x, y, 0]] of the airfield, [] if the side holds none

    Example:
        private _field = [_cmd, getPosATL _plane] call AIC_fnc_heldAirfield;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_pos", [], [[]]],
    ["_heldAirfields", -1, [0, []]]
];

if (count _cmd == 0 || { count _pos < 2 }) exitWith { [] };

private _best = [];
private _bestDist = 1e9;

if (_heldAirfields isEqualType []) then {
    {
        private _d = (_x select 1) distance2D _pos;
        if (_d < _bestDist) then {
            _bestDist = _d;
            _best = _x;
        };
    } forEach _heldAirfields;
    _best
} else {
    private _airfields = call AIC_fnc_airfields;
    if (_airfields isEqualTo []) exitWith { [] };

    private _side = _cmd getOrDefault ["side", sideUnknown];
    private _owned = (_cmd getOrDefault ["objectives", []]) select {
        _x isEqualType createHashMap
        && { count (_x getOrDefault ["pos", []]) >= 2 }
        && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side }
    };
    if (_owned isEqualTo []) exitWith { [] };

    {
        _x params ["", "_fPos"];
        private _d = _fPos distance2D _pos;
        if (_d < _bestDist && {
            (_owned findIf {
                (_fPos distance2D (_x get "pos")) <= ((_x getOrDefault ["radius", 300]) + AIC_AIRFIELD_HOLD_RANGE)
            }) >= 0
        }) then {
            _bestDist = _d;
            _best = _x;
        };
    } forEach _airfields;

    _best
};
