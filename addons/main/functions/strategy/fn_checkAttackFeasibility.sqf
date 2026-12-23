/*
    Function: AIC_fnc_checkAttackFeasibility

    Description:
        Pure feasibility check for staffing a planner target against shared
        garrison surplus budgets (server only, F04). Candidate groups are
        ordered most effective first so each garrison's remaining surplus
        budget goes to its best contributors; groups sharing a home compete
        for one local copy of that home's surplus (surplus minus
        _releasedPower). Makes zero mutations to _garrisons, _releasedPower,
        _target, or _cands.

        Thresholds match AIC_fnc_allocateForces:
          - ATTACK (not holding): committed + availEff >= requiredMin
            ("required" when the target has none)
          - ATTACK (holding):     committed + availEff >= requiredBase * 0.75,
            or requiredMin when that is less (an attack started at even
            strength is not called off for having no more than that)
          - DEFEND / REINFORCE:   committed + availEff >= required * 0.6

    Parameters:
        0: HASHMAP - target record ("task", "urban", "required", "requiredBase", "requiredMin", "committed", "id", "kind")
        1: ARRAY   - candidate group info HashMaps ("power", "rawPower", "type", "hv", "home", "garrisoned", "qrfBase", "outpost", "opReserve")
        2: BOOL    - true if the target is an ATTACK already holding force (hysteresis)
        3: HASHMAP - garrison status map (read-only: "surplus", "released")
        4: HASHMAP - running released power per garrison base id (read-only)
        5: BOOL    - whether garrison management is enabled
        6: STRING  - HQ objective id (or "")
        7: CODE    - (optional) suitability callback [_type, _task, _urban] -> NUMBER, default { 1 }

    Returns:
        BOOL - true if committed plus spare effective power meets the target threshold

    Example:
        private _ok = [_target, _cands, _holding, _garrisons, _releasedPower, _manageGarrisons, _hqObjId, _fnc_suit] call AIC_fnc_checkAttackFeasibility;
*/

params [
    ["_target", createHashMap, [createHashMap]],
    ["_cands", [], [[]]],
    ["_holding", false, [false]],
    ["_garrisons", createHashMap, [createHashMap]],
    ["_releasedPower", createHashMap, [createHashMap]],
    ["_manageGarrisons", false, [false]],
    ["_hqObjId", "", [""]],
    ["_fnc_suit", { 1 }, [{}]]
];

if (!isServer) exitWith { false };
if (count _target == 0) exitWith { false };

private _task = _target getOrDefault ["task", "ATTACK"];
private _urban = (_target getOrDefault ["urban", false]) isEqualTo true;
private _required = _target getOrDefault ["required", 0];
if !(_required isEqualType 0) then { _required = 0; };
private _committed = _target getOrDefault ["committed", 0];
if !(_committed isEqualType 0) then { _committed = 0; };

private _fnc_isHome = {
    params ["_info"];
    private _home = _info getOrDefault ["home", ""];
    private _id = _target getOrDefault ["id", ""];
    (_id != "" && { _home == _id }) || { (_target getOrDefault ["kind", ""]) == "HQ" && { _hqObjId != "" } && { _home == _hqObjId } }
};

private _fnc_surplusHome = {
    params ["_info"];
    // (the reserve of an operation is not counted among the guard of the place
    // it waits at, AIC_fnc_garrisonStatus: what that place can spare is no limit)
    if ((_info getOrDefault ["qrfBase", ""]) != "" || { (_info getOrDefault ["opReserve", false]) isEqualTo true }) exitWith { "" };
    if ((_info getOrDefault ["outpost", []]) isNotEqualTo []) exitWith { "" };
    if (!_manageGarrisons || { !((_info getOrDefault ["garrisoned", false]) isEqualTo true) }) exitWith { "" };
    if ([_info] call _fnc_isHome) exitWith { "" };
    private _home = _info getOrDefault ["home", ""];
    private _entry = _garrisons getOrDefault [_home, createHashMap];
    if (!(_entry isEqualType createHashMap) || { count _entry == 0 }) exitWith { "" };
    private _released = _entry getOrDefault ["released", createHashMap];
    if (_released isEqualType createHashMap && { (_info getOrDefault ["hv", ""]) in _released }) exitWith { "" };
    _home
};

private _fnc_homeSpare = {
    params ["_home"];
    private _entry = _garrisons getOrDefault [_home, createHashMap];
    private _surplus = if (_entry isEqualType createHashMap) then { _entry getOrDefault ["surplus", 0] } else { 0 };
    if !(_surplus isEqualType 0) then { _surplus = 0; };
    private _relPow = _releasedPower getOrDefault [_home, 0];
    if !(_relPow isEqualType 0) then { _relPow = 0; };
    _surplus - _relPow
};

// estimate with one shared surplus budget per garrison: groups of one home
// compete for its surplus, highest efficiency density (eff / raw) first (zero mutation to inputs)
private _availEff = 0;
private _budget = createHashMap;
// ([density, eff, index]: sort compares later elements on ties, never a HashMap)
private _byEff = [];
{
    private _pw = _x getOrDefault ["power", 0];
    if !(_pw isEqualType 0) then { _pw = 0; };
    private _raw = _x getOrDefault ["rawPower", _pw];
    if !(_raw isEqualType 0) then { _raw = _pw; };
    private _suit = [_x getOrDefault ["type", "INF"], _task, _urban] call _fnc_suit;
    if (isNil "_suit" || { !(_suit isEqualType 0) }) then { _suit = 1; };
    private _eff = _pw * _suit;
    private _density = if (_raw > 0) then { _eff / _raw } else { 1e9 };
    _byEff pushBack [_density, _eff, _forEachIndex];
} forEach _cands;
_byEff sort false;

{
    _x params ["", "_eff", "_ci"];
    private _info = _cands select _ci;
    private _home = [_info] call _fnc_surplusHome;
    if (_home == "") then {
        _availEff = _availEff + _eff;
    } else {
        if !(_home in _budget) then { _budget set [_home, [_home] call _fnc_homeSpare]; };
        private _left = _budget get _home;
        private _raw = _info getOrDefault ["rawPower", 0];
        if !(_raw isEqualType 0) then { _raw = 0; };
        if (_left >= _raw) then {
            _budget set [_home, _left - _raw];
            _availEff = _availEff + _eff;
        };
    };
} forEach _byEff;

if (_task == "ATTACK") then {
    if (_holding) then {
        // hysteresis for groups already attacking (without the stall boost,
        // which only asks for more new force)
        private _reqBase = _target getOrDefault ["requiredBase", _required];
        if !(_reqBase isEqualType 0) then { _reqBase = _required; };
        private _reqMin = _target getOrDefault ["requiredMin", _required];
        if !(_reqMin isEqualType 0) then { _reqMin = _required; };
        (_committed + _availEff) >= ((_reqBase * 0.75) min _reqMin)
    } else {
        private _reqMin = _target getOrDefault ["requiredMin", _required];
        if !(_reqMin isEqualType 0) then { _reqMin = _required; };
        (_committed + _availEff) >= (_reqMin min _required)
    }
} else {
    (_committed + _availEff) >= (_required * 0.6)
}
