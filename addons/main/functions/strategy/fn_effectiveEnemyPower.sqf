/*
    Function: AIC_fnc_effectiveEnemyPower

    Description:
        Computes effective enemy power and own/enemy power ratio for stance and
        Jev state evaluation, preventing fog-of-war blowup (ownPower / 1) when
        no live enemy contacts are currently spotted while hostile objectives
        remain. The objectives' estimates ("estPower", AIC_fnc_updateObjectives)
        count every contact within the radius + AIC_OBJ_THREAT_RANGE, so one
        enemy group can be in several of them: of objectives whose ranges
        overlap only the largest estimate is added (a lower bound, never a
        double count). Speculative unobserved-garrison priors are capped so total
        estimated objective power does not exceed 0.85 * ownPower from priors
        alone (preventing DEFENSIVE no-recon deadlock). Shared by
        AIC_fnc_determineStance and AIC_fnc_jevState.

    Parameters:
        0: HASHMAP - commander

    Returns:
        ARRAY - [estEnemy (NUMBER), ratio (NUMBER), hasHostileObj (BOOL)]

    Example:
        ([_cmd] call AIC_fnc_effectiveEnemyPower) params ["_effEnemy", "_ratio"];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith { [0, 1, false] };

private _ownPower = _cmd getOrDefault ["ownPower", 0];
if !(_ownPower isEqualType 0) then { _ownPower = 0; };
private _enemyPower = _cmd getOrDefault ["enemyPower", 0];
if !(_enemyPower isEqualType 0) then { _enemyPower = 0; };
private _side = _cmd getOrDefault ["side", sideUnknown];

private _perPriority = ([_cmd, "garrisonPerPriority"] call AIC_fnc_getSetting) max 0;
private _aggrRaw = [_cmd, "aggression"] call AIC_fnc_getSetting;
if !(_aggrRaw isEqualType 0) then { _aggrRaw = 0.5; };
private _aggr = (_aggrRaw max 0) min 1;
private _now = time;
private _objEst = 0;
private _estimates = []; // [estPower, -index in _estPlaces]
private _estPlaces = []; // [pos ([] unknown), estimate range]
private _priorAdd = 0;
private _hasHostileObj = false;
private _hasUnobservedHostile = false;
{
    if (_x isEqualType createHashMap) then {
        private _owner = _x getOrDefault ["owner", sideUnknown];
        if !(_owner isEqualType sideUnknown) then { _owner = sideUnknown; };
        private _isHostile = _owner isNotEqualTo _side
            && { _owner isNotEqualTo sideUnknown }
            && { (_side getFriend _owner) < AIC_HOSTILE_FRIEND };
        private _contestedOwn = _owner isEqualTo sideUnknown
            && { (_x getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side };
        if (_isHostile || { _contestedOwn }) then {
            _hasHostileObj = true;
            if (_contestedOwn) then { _hasUnobservedHostile = true; };
            private _est = _x getOrDefault ["estPower", 0];
            if !(_est isEqualType 0 && { _est > 0 }) then { _est = 0; };
            if (_est > 0) then {
                private _pos = _x getOrDefault ["pos", []];
                if (!(_pos isEqualType []) || { count _pos < 2 }) then { _pos = []; };
                private _radius = _x getOrDefault ["radius", 300];
                if !(_radius isEqualType 0) then { _radius = 300; };
                _estimates pushBack [_est, -(count _estPlaces)];
                _estPlaces pushBack [_pos, (_radius max 10) + AIC_OBJ_THREAT_RANGE];
            };
            if (_isHostile) then {
                private _priority = _x getOrDefault ["priority", 1];
                if !(_priority isEqualType 0) then { _priority = 1; };
                private _seenAt = _x getOrDefault ["ownerTime", -1e6];
                if !(_seenAt isEqualType 0) then { _seenAt = -1e6; };
                private _reconContacts = _x getOrDefault ["reconContacts", 0];
                if !(_reconContacts isEqualType 0) then { _reconContacts = 0; };
                private _reconAt = _x getOrDefault ["reconTime", -1e6];
                if (_reconAt isEqualType 0 && { _reconContacts >= 0 }) then { _seenAt = _seenAt max _reconAt; };
                if ((_now - _seenAt) > AIC_EST_HALF_LIFE) then {
                    _hasUnobservedHostile = true;
                    private _prior = _priority * _perPriority * AIC_EST_PRIOR_SHARE;
                    if (_prior > _est) then { _priorAdd = _priorAdd + (_prior - _est); };
                };
            };
        };
    };
} forEach (_cmd getOrDefault ["objectives", []]);

// the same contacts may stand behind the estimates of neighbouring objectives
// (and a group that moved on behind an old one): largest first, an estimate
// only adds up when its range is clear of all those already counted
_estimates sort false;
private _counted = [];
{
    _x params ["_est", "_idx"];
    private _place = _estPlaces select -_idx;
    _place params ["_pos", "_range"];
    if (_pos isEqualTo [] || { (_counted findIf { ((_x select 0) distance2D _pos) <= ((_x select 1) + _range) }) < 0 }) then {
        _objEst = _objEst + _est;
        if (_pos isNotEqualTo []) then { _counted pushBack _place; };
    };
} forEach _estimates;

if (_priorAdd > 0) then {
    private _maxPriorShare = ((0.5 + _aggr) / 0.95) min 0.85;
    private _priorCap = ((_ownPower * _maxPriorShare) - _objEst) max 0;
    _objEst = _objEst + (_priorAdd min _priorCap);
};

private _estEnemy = _enemyPower max _objEst;
private _ratio = 1;
if (_estEnemy <= 0) then {
    if (_hasUnobservedHostile) then {
        private _fallbackShare = ((0.5 + _aggr) / 0.95) min 0.75;
        _estEnemy = (_ownPower * _fallbackShare) max 1;
        _ratio = _ownPower / _estEnemy;
    } else {
        _ratio = (_ownPower / 1) min 3;
        _estEnemy = 0;
    };
} else {
    _ratio = _ownPower / (_estEnemy max 1);
};

[_estEnemy, _ratio, _hasHostileObj]
