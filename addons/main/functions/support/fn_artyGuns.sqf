/*
    Function: AIC_fnc_artyGuns

    Description:
        Collects usable artillery vehicles crewed by a group (server only).
        A vehicle qualifies when it is alive, has artilleryScanner == 1,
        an alive gunner, canFire is true, and (when _skipBusy is true) its
        "AIC_gunBusy" timestamp has passed. When _kind or _targetPos is
        supplied, getArtilleryAmmo is filtered by AIC_fnc_artilleryMagScore
        (score >= 0) and/or inRangeOfArtillery at _targetPos, and vehicles
        with no matching magazines are excluded. A battery about to change
        position ("AIC_gunsMoving", AIC_fnc_moveGuns) counts as busy, except
        for smoke: it lays the rest of a screen before it goes.

    Parameters:
        0: GROUP  - artillery group
        1: BOOL   - (optional) skip guns whose AIC_gunBusy > time, default true
        2: STRING - (optional) magazine kind ("HE", "SMOKE", "ILLUM"), or "" for no ammo filter
        3: ARRAY  - (optional) target position (2D or 3D) to check inRangeOfArtillery, default []

    Returns:
        ARRAY - [[vehicle, matchingMags], ...]; matchingMags is [] when neither _kind nor _targetPos is given

    Example:
        private _guns = [_grp, true, "HE"] call AIC_fnc_artyGuns;
*/

params [
    ["_group", grpNull, [grpNull]],
    ["_skipBusy", true, [true]],
    ["_kind", "", [""]],
    ["_targetPos", [], [[]]]
];

if (!isServer) exitWith { [] };
if (isNull _group) exitWith { [] };
if (_skipBusy && { _kind isNotEqualTo "SMOKE" } && { _group getVariable ["AIC_gunsMoving", false] }) exitWith { [] };

private _filterKind = _kind isNotEqualTo "";
private _filterRange = count _targetPos >= 2 && { (_targetPos select 0) isEqualType 0 } && { (_targetPos select 1) isEqualType 0 };
private _target = if (_filterRange) then { [_targetPos select 0, _targetPos select 1, 0] } else { [] };
private _now = time;

private _guns = [];
private _seen = [];
{
    private _veh = objectParent _x;
    if (isNull _veh || { !alive _veh } || { _veh in _seen }) then { continue };
    private _busyUntil = _veh getVariable ["AIC_gunBusy", -1];
    if (_skipBusy && { _busyUntil isEqualType 0 } && { _busyUntil >= _now }) then { continue };
    if (getNumber (configOf _veh >> "artilleryScanner") != 1) then { continue };
    if (!alive gunner _veh || { !canFire _veh }) then { continue };
    _seen pushBack _veh;

    if (!_filterKind && { !_filterRange }) then {
        _guns pushBack [_veh, []];
        continue;
    };

    private _mags = getArtilleryAmmo [_veh];
    if (_filterKind) then {
        _mags = _mags select { ([_x, _kind] call AIC_fnc_artilleryMagScore) >= 0 };
    };
    if (_filterRange && { _mags isNotEqualTo [] }) then {
        _mags = _mags select {
            _target inRangeOfArtillery [[_veh], _x]
            && {
                private _eta = _veh getArtilleryETA [_target, _x];
                _eta isEqualType 0 && { _eta >= 0 }
            }
        };
    };
    if (_mags isNotEqualTo []) then {
        _guns pushBack [_veh, _mags];
    };
} forEach (units _group);

_guns
