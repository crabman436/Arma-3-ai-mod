/*
    Function: AIC_fnc_nearestEnemy

    Description:
        findNearestEnemy that also works for a leader on a headless client:
        for a local unit the engine's answer, for a remote one the nearest
        enemy its client last reported (AIC_fnc_hcReport), else the nearest
        living target of that report (objNull when the report is missing or
        stale, or nothing in it is alive).

    Parameters:
        0: OBJECT - unit (normally a group leader)
        1: OBJECT or ARRAY - position or object to measure from

    Returns:
        OBJECT - nearest known enemy, or objNull

    Example:
        private _enemy = [_leader, _leader] call AIC_fnc_nearestEnemy;
*/

params [["_unit", objNull, [objNull]], ["_from", objNull, [objNull, []]]];

if (isNull _unit) exitWith { objNull };
if ((_from isEqualType objNull && { isNull _from }) || { _from isEqualType [] && { count _from < 2 } }) then {
    _from = _unit;
};
if (local _unit) exitWith { _unit findNearestEnemy _from };
private _entry = ([] call AIC_fnc_hcKnown) getOrDefault [hashValue group _unit, [[], objNull]];
private _e = _entry select 1;
private _eValid = !isNull _e && { alive _e } && { !captive _e };
if (_eValid && { _from isEqualTo _unit }) exitWith { _e };
// the client's findNearestEnemy is relative to the leader and can lag
// behind its target list: pick the nearest living non-captive target to _from
private _best = if (_eValid) then { _e } else { objNull };
private _bestD = if (_eValid) then { _e distance2D _from } else { 1e9 };
{
    private _o = _x select 4;
    if (!isNull _o && { alive _o } && { !captive _o }) then {
        private _p = _x select 0;
        private _d = if (_p isEqualType [] && { count _p >= 2 }) then { _p distance2D _from } else { _o distance2D _from };
        if (_d < _bestD) then { _bestD = _d; _best = _o; };
    };
} forEach (_entry select 0);
_best
