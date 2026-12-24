/*
    Function: AIC_fnc_garrisonQrf

    Description:
        Maintains and assigns per-base quick-reaction forces (server only; I02
        extraction of step 2a from AIC_fnc_garrisonCycle). Keeps existing QRF
        roles while valid, clears invalid ones (or all when "useQRF" is off),
        and assigns each held base with at least "qrfMinVehicleGroups" fit
        MOTOR / MECH / ARMOR groups its strongest ready MOTOR / MECH group
        (record "qrfSince": since when). Tanks count, they defend the base
        meanwhile, but are never the QRF themselves. For "qrfKeepTime" s it
        keeps the role also when fewer of them are left there. While a place
        within its reach (AIC_QRF_RANGE) asks for help (objective
        "helpAsked", younger than AIC_ALARM_TIME) one such group is enough.
        A hunt at its own base (AIC_fnc_huntCycle, record "hunt") is part of
        its job.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - [group, record] entries from AIC_fnc_garrisonCycle
        2: ARRAY   - owned home objective HashMaps
        3: HASHMAP - objective id -> objective HashMap
        4: SIDE    - commander side
        5: BOOL    - setting "useQRF"
        6: BOOL    - setting "useMorale"
        7: ARRAY   - settled tasks (["IDLE", "DEFEND", "PATROL"])
        8: HASHMAP - (optional) queued group hashes from AIC_fnc_queuedGroups

    Returns:
        NUMBER - count of QRF roles assigned plus cleared (so callers refresh
                 garrisonStatus whenever QRF accounting changes)

    Example:
        private _qrfChanged = [_cmd, _entries, _homes, _objById, _side, _useQRF, _useMorale, _settleTasks, _queued] call AIC_fnc_garrisonQrf;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_entries", [], [[]]],
    ["_homes", [], [[]]],
    ["_objById", createHashMap, [createHashMap]],
    ["_side", sideUnknown, [sideUnknown]],
    ["_useQRF", false, [false]],
    ["_useMorale", false, [false]],
    ["_settleTasks", ["IDLE", "DEFEND", "PATROL"], [[]]],
    ["_queued", createHashMap, [createHashMap]]
];

if (!isServer || { count _cmd == 0 } || { _entries isEqualTo [] }) exitWith { 0 };

private _baseIds = (_homes select { (_x getOrDefault ["isBase", false]) isEqualTo true }) apply { _x get "id" };
private _baseSet = createHashMap;
{ _baseSet set [_x, true]; } forEach _baseIds;
private _qrfHeld = createHashMap; // base id -> true: it has its QRF
private _qrfNew = 0;
private _qrfCleared = 0;

private _fnc_broken = {
    params ["_rec"];
    private _until = _rec getOrDefault ["brokenUntil", -1];
    _useMorale && { _until isEqualType 0 } && { _until > time }
};

private _fnc_atObjective = {
    params ["_grp", "_obj"];
    private _l = [_grp] call AIC_fnc_groupLeader;
    private _r = _obj getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then { _r = 300; };
    !isNull _l && { alive _l } && { ((getPosATL _l) distance2D (_obj get "pos")) <= (_r * 1.5) }
};

// a base keeps a QRF only while it has at least "qrfMinVehicleGroups"
// motorised / mechanised / tank groups of its own there (a lone APC is not
// held back from the attacks for it)
private _qrfMin = round (([_cmd, "qrfMinVehicleGroups"] call AIC_fnc_getSetting) max 1);
// (a place near by asks for help, AIC_fnc_buildTargets: then the only one goes too)
private _asking = _homes select { (time - (_x getOrDefault ["helpAsked", -1e6])) < AIC_ALARM_TIME };
private _fnc_min = {
    params ["_base"];
    if (_asking isEqualTo []) exitWith { _qrfMin };
    private _p = (_objById getOrDefault [_base, createHashMap]) getOrDefault ["pos", []];
    if (count _p < 2 || { (_asking findIf { (_x get "id") isNotEqualTo _base && { ((_x get "pos") distance2D _p) <= AIC_QRF_RANGE } }) < 0 }) exitWith { _qrfMin };
    1
};
private _qrfKeep = ([_cmd, "qrfKeepTime"] call AIC_fnc_getSetting) max 0;
// (after an intruder at its own base: still at home)
private _fnc_hunts = {
    params ["_rec", "_base"];
    _base isNotEqualTo "" && { (_rec getOrDefault ["task", ""]) isEqualTo "PURSUE" } && { (_rec getOrDefault ["hunt", ""]) isEqualTo _base }
};
private _qrfEntries = [];
private _vehCounts = createHashMap;
private _bestVehByBase = createHashMap;
{
    _x params ["_grp", "_rec"];
    private _role = _rec getOrDefault ["role", ""];
    if (_role isEqualTo "QRF") then { _qrfEntries pushBack _x; };
    private _home = _rec getOrDefault ["home", ""];
    if !(_home in _baseSet) then { continue };
    private _type = _rec getOrDefault ["type", ""];
    if !(_type in ["MOTOR", "MECH", "ARMOR"]) then { continue };
    private _task = _rec getOrDefault ["task", "IDLE"];
    if (!(_task in ["IDLE", "DEFEND", "PATROL", "REINFORCE"]) && { !([_rec, _home] call _fnc_hunts) }) then { continue };
    if ((_rec getOrDefault ["transportOnly", false]) isEqualTo true) then { continue };
    if ((_rec getOrDefault ["antiAir", false]) isEqualTo true) then { continue };
    if ((_grp getVariable ["AIC_hold", false]) isEqualTo true) then { continue };
    private _strength = _rec getOrDefault ["strength", 1];
    if !(_strength isEqualType 0) then { _strength = 1; };
    if (_strength < 0.7) then { continue };
    if ([_rec] call _fnc_broken) then { continue };
    private _morale = _rec getOrDefault ["morale", 1];
    if !(_morale isEqualType 0) then { _morale = 1; };
    if (_useMorale && { _morale < AIC_MORALE_SHAKY }) then { continue };
    private _atBase = (_role isEqualTo "QRF" && { (_rec getOrDefault ["qrfBase", ""]) isEqualTo _home })
        || { [_grp, _objById get _home] call _fnc_atObjective };
    if (!_atBase) then { continue };
    _vehCounts set [_home, (_vehCounts getOrDefault [_home, 0]) + 1];
    // (a tank counts, but stays for the attacks and the defence of the base)
    if (_useQRF && { _type isNotEqualTo "ARMOR" } && { _role isNotEqualTo "QRF" } && { _task in _settleTasks } && { !((hashValue _grp) in _queued) }) then {
        private _power = _rec getOrDefault ["power", 0];
        if !(_power isEqualType 0) then { _power = 0; };
        private _curBest = _bestVehByBase getOrDefault [_home, [-1, []]];
        if (_power > (_curBest select 0)) then {
            _bestVehByBase set [_home, [_power, _x]];
        };
    };
} forEach _entries;

// keep or clear the roles handed out earlier
{
    _x params ["_grp", "_rec"];
    private _base = _rec getOrDefault ["qrfBase", ""];
    if !(_base isEqualType "") then { _base = ""; };
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _strength = _rec getOrDefault ["strength", 1];
    if !(_strength isEqualType 0) then { _strength = 1; };
    private _morale = _rec getOrDefault ["morale", 1];
    if !(_morale isEqualType 0) then { _morale = 1; };
    private _why = switch (true) do {
        case (!_useQRF): { "quick-reaction forces are off" };
        case (!(_base in _baseSet)): { "its base is no longer held" };
        case (_base in _qrfHeld): { "the base has one already" };
        case (!((_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH"])): { "it is no longer motorised or mechanised" };
        case ((_rec getOrDefault ["transportOnly", false]) isEqualTo true): { "it is transport-only" };
        case ((_rec getOrDefault ["antiAir", false]) isEqualTo true): { "it is anti-air" };
        case ((_grp getVariable ["AIC_hold", false]) isEqualTo true): { "it was told to hold" };
        case (_strength < 0.7): { "its strength is too low" };
        case (_useMorale && { _morale < AIC_MORALE_SHAKY }): { "its morale is shaken" };
        case ((_vehCounts getOrDefault [_base, 0]) < ([_base] call _fnc_min) && { (time - (_rec getOrDefault ["qrfSince", -1e6])) >= _qrfKeep }): { format ["the base has fewer than %1 vehicle groups, it fights with the rest", _qrfMin] };
        case ((_rec getOrDefault ["home", ""]) isNotEqualTo _base): { "it has a new home" };
        case ([_rec] call _fnc_broken): { "it is broken" };
        case (!(_task in ["IDLE", "DEFEND", "PATROL", "REINFORCE"]) && { !([_rec, _base] call _fnc_hunts) }): { format ["it is on %1", _task] };
        default { "" };
    };
    if (_why isEqualTo "") then {
        _qrfHeld set [_base, true];
    } else {
        _rec deleteAt "role";
        _rec deleteAt "qrfBase";
        _rec deleteAt "qrfSince";
        _rec deleteAt "qrfThreatTime";
        _qrfCleared = _qrfCleared + 1;
        ["garrisonCycle: %1 group %2 is no longer the QRF of '%3', %4", [_side, groupId _grp, _base, _why]] call AIC_fnc_log;
    };
} forEach _qrfEntries;

// every held base without one gets its strongest ready motorised / mechanised group
if (_useQRF) then {
    {
        private _baseId = _x;
        if (_baseId in _qrfHeld) then { continue };
        if ((_vehCounts getOrDefault [_baseId, 0]) < ([_baseId] call _fnc_min)) then { continue };
        private _bestPair = _bestVehByBase getOrDefault [_baseId, []];
        if (_bestPair isNotEqualTo []) then {
            _bestPair params ["_bestPower", "_best"];
            _best params ["_grp", "_rec"];
            _rec set ["role", "QRF"];
            _rec set ["qrfBase", _baseId];
            _rec set ["qrfSince", time];
            _qrfHeld set [_baseId, true];
            _qrfNew = _qrfNew + 1;
            ["garrisonCycle: %1 group %2 (%3, power %4) is the QRF of '%5'", [
                _side, groupId _grp, _rec getOrDefault ["type", ""], round _bestPower, _baseId
            ]] call AIC_fnc_log;
        };
    } forEach _baseIds;
};

_qrfNew + _qrfCleared
