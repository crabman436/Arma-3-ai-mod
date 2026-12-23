/*
    Function: AIC_fnc_allocateRetreats

    Description:
        Handles Section 1 of AIC_fnc_allocateForces (I02): assigns damaged or
        already-retreating groups to DEFEND a quiet rally objective / owned HQ
        or RETREAT to their rally point (aircraft to HQ / owned bases).
        Uses AIC_fnc_groupLeader so dead-leader promotion lag does not skip
        retreating squads, and refuses to DEFEND an enemy-held HQ. With the
        HQ lost and no other rally point, a group already at the HQ is not
        sent on a RETREAT to where it stands: ground groups DEFEND their own
        position (objective "", kept from cycle to cycle), aircraft are only
        marked handled.
        A squad in the houses of a place of its side that is attacked stays
        there until the way out is free (AIC_fnc_holdOut).
        Men sent out from their squad who may go back to it
        (AIC_fnc_teamGoesHome) keep their order, and so does half a squad on its
        way to its other half (AIC_fnc_backToFight, record "backTo").
        Mutates _plan and _handled in place.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - commander groups
        2: HASHMAP - commander groupData
        3: ARRAY   - validated objective HashMaps
        4: ARRAY   - threat cluster centre positions
        5: ARRAY   - HQ position [x, y, z]
        6: STRING  - HQ objective id (or "")
        7: BOOL    - true if the commander's side owns/contests the HQ
        8: ARRAY   - positions of owned bases
        9: NUMBER  - retreat strength threshold
       10: ARRAY   - logistics-owned task names (skipped & marked handled)
       11: ARRAY   - plan array (mutated in place)
       12: HASHMAP - handled group hashValue map (mutated in place)

    Returns:
        ARRAY - the mutated _plan array

    Example:
        [_cmd, _groups, _groupData, _objectives, _threatCentres, _hq, _hqObjId, _hqOwned, _ownBasePositions, _retreatThreshold, _logisticsTasks, _plan, _handled] call AIC_fnc_allocateRetreats;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_groups", [], [[]]],
    ["_groupData", createHashMap, [createHashMap]],
    ["_objectives", [], [[]]],
    ["_threatCentres", [], [[]]],
    ["_hq", [0, 0, 0], [[]]],
    ["_hqObjId", "", [""]],
    ["_hqOwned", true, [true]],
    ["_ownBasePositions", [], [[]]],
    ["_retreatThreshold", 0.3, [0]],
    ["_logisticsTasks", [], [[]]],
    ["_plan", [], [[]]],
    ["_handled", createHashMap, [createHashMap]]
];

if (count _cmd == 0) exitWith { _plan };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
private _quietCache = createHashMap;
private _fnc_quietOwn = {
    params ["_o"];
    private _oid = _o getOrDefault ["id", ""];
    if (_oid isEqualType "" && { _oid != "" } && { _oid in _quietCache }) exitWith { _quietCache get _oid };
    private _p = _o getOrDefault ["pos", []];
    private _r = _o getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then { _r = 300; };
    // (not one that is being given up: the enemy who comes there is stronger than its garrison)
    private _q = (_o getOrDefault ["owner", sideUnknown]) isEqualTo _side
        && { (_o getOrDefault ["givenUntil", -1]) <= time }
        && { _p isEqualType [] } && { count _p >= 2 }
        && { (_threatCentres findIf { (_x distance2D _p) < (_r + AIC_OBJ_THREAT_RANGE) }) < 0 };
    if (_oid isEqualType "" && { _oid != "" }) then { _quietCache set [_oid, _q]; };
    _q
};

private _fnc_assign = {
    params ["_grp", "_task", "_tpos", "_objId"];
    _plan pushBack createHashMapFromArray [
        ["group", _grp],
        ["task", _task],
        ["pos", +_tpos],
        ["objective", _objId]
    ];
    _handled set [hashValue _grp, true];
};

{
    private _grp = _x;
    if (isNull _grp) then { continue };
    private _leader = [_grp] call AIC_fnc_groupLeader;
    if (isNull _leader) then { continue };
    private _hv = hashValue _grp;
    private _rec = _groupData getOrDefault [_hv, createHashMap];
    if (count _rec == 0) then { continue };

    private _type = _rec getOrDefault ["type", "INF"];
    if (_type in ["STATIC", "ARTY", "NAVAL"]) then { continue };
    private _task = _rec getOrDefault ["task", "IDLE"];
    if (_task == "SUPPORT") then { continue };
    // owned by the transport system
    if (_task in _logisticsTasks) then { _handled set [_hv, true]; continue };
    // owned by the recovery system (AIC_fnc_recoverCycle), unless it is fit again (AIC_fnc_backToFight)
    private _recover = _rec getOrDefault ["recover", createHashMap];
    if (_recover isEqualType createHashMap && { count _recover > 0 } && { !("fit" in _recover) }) then { _handled set [_hv, true]; continue };
    private _strength = _rec getOrDefault ["strength", 1];
    if !(_strength isEqualType 0) then { _strength = 1; };

    // men sent out from their squad go back to it, few as they are
    if (_strength <= _retreatThreshold && { [_cmd, _rec] call AIC_fnc_teamGoesHome }) then { _handled set [_hv, true]; continue };
    // nor is half a squad stopped on its way to its other half (AIC_fnc_backToFight)
    (_rec getOrDefault ["backTo", ["", -1e6]]) params ["_backTo", "_backTime"];
    if (_strength <= _retreatThreshold && { _task == "DEFEND" } && { _backTo != "" } && { (time - _backTime) < AIC_TEAM_LIFETIME }
        && { (_rec getOrDefault ["objective", ""]) isEqualTo _backTo }
        && { (([_cmd, _backTo] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", sideUnknown]) }) then { _handled set [_hv, true]; continue };
    // in the houses of its own place it leaves only when the way out is free
    // (asked by AIC_fnc_updateGroups for one that broke)
    private _holds = "holdOut" in _rec;
    if ((_holds || { _task == "DEFEND" && { _strength <= _retreatThreshold } }) && {
        (_holds && { _useMorale }) || { [_cmd, _grp, _rec] call AIC_fnc_holdOut }
    }) then { _handled set [_hv, true]; continue };

    if (_strength <= _retreatThreshold || { _task == "RETREAT" }) then {
        private _lpos = getPosATL _leader;
        // "at HQ" radius must cover where the order functions actually put
        // groups (vehicles: road snap up to ~150 m + defend offset, air:
        // loiter circles), otherwise groups oscillate RETREAT <-> DEFEND.
        private _homeR = switch (_type) do {
            case "PLANE": { AIC_NEAR_HQ_PLANE };
            case "HELI": { AIC_NEAR_HQ_HELI };
            default { AIC_NEAR_HQ_GROUND };
        };
        private _recPos = _rec getOrDefault ["taskPos", []];
        private _fnc_defending = {
            params ["_p", "_ids"];
            _task == "DEFEND"
            && { (_rec getOrDefault ["objective", ""]) in _ids }
            && { _recPos isEqualType [] } && { count _recPos >= 2 }
            && { (_recPos distance2D _p) < AIC_REISSUE_TOL_FIXED }
        };
        private _isAir = _type in ["HELI", "PLANE"];
        // the held, uncontested place it rallies at: while retreating, the
        // rally objective AIC_fnc_rallyPoint gave it (record "rallyObj", only
        // valid on RETREAT); otherwise the place it stands in
        private _rallyId = "";
        private _rallyPos = [];
        private _inRally = false;
        if !(_isAir) then {
            if (_task == "RETREAT") then {
                private _rid = _rec getOrDefault ["rallyObj", ""];
                if (_rid isEqualType "" && { _rid != "" }) then {
                    private _ro = [_cmd, _rid] call AIC_fnc_getObjective;
                    if ([_ro] call _fnc_quietOwn) then {
                        _rallyId = _rid;
                        _rallyPos = [(_ro get "pos") select 0, (_ro get "pos") select 1, 0];
                    };
                };
            } else {
                {
                    private _r = _x getOrDefault ["radius", 300];
                    if !(_r isEqualType 0) then { _r = 300; };
                    private _id = _x getOrDefault ["id", ""];
                    // (the HQ's own place is the HQ branch below)
                    if (_id isEqualType "" && { _id != "" } && { ((_x get "pos") distance2D _lpos) < (_r max _homeR) }
                        && { !_hqOwned || { ((_x get "pos") distance2D _hq) >= _homeR } } && { [_x] call _fnc_quietOwn }) exitWith {
                        _rallyId = _id;
                        _rallyPos = [(_x get "pos") select 0, (_x get "pos") select 1, 0];
                        _inRally = true;
                    };
                } forEach _objectives;
            };
        };
        private _atRally = _rallyId != "" && { _inRally || { (_lpos distance2D _rallyPos) < _homeR } || { [_rallyPos, [_rallyId]] call _fnc_defending } };
        private _defendingHq = _hqOwned && { [_hq, ["", _hqObjId]] call _fnc_defending };
        // the HQ is its destination unless it retreats elsewhere: a group
        // that broke and was sent to a rally point next to the HQ is not
        // turned round into the HQ's garrison (AIC_fnc_updateGroups)
        private _toHq = _task != "RETREAT" || { _isAir }
            || { (_rec getOrDefault ["rallyHq", false]) isEqualTo true }
            || { _recPos isEqualType [] && { count _recPos >= 2 } && { (_recPos distance2D _hq) < _homeR } };
        // an aircraft parked at any owned base is home: its landing place
        // need not be near the HQ (no RETREAT loop for a helicopter that set
        // down at another base)
        private _atOwnBaseAir = _isAir && { (_ownBasePositions findIf { (_x distance2D _lpos) < _homeR }) >= 0 };
        private _atHome = _hqOwned && { _toHq } && { (_lpos distance2D _hq) < _homeR };
        switch (true) do {
            case (_atRally): {
                [_grp, "DEFEND", _rallyPos, _rallyId] call _fnc_assign;
            };
            case (_defendingHq || { _atHome } || { _atOwnBaseAir }): {
                if !(_isAir) then {
                    [_grp, "DEFEND", _hq, _hqObjId] call _fnc_assign;
                } else {
                    _handled set [_hv, true];
                };
            };
            default {
                // ground groups fall back to the nearest held place behind
                // them (sticky while retreating), aircraft to the HQ
                private _dest = if (_isAir) then { _hq } else { [_cmd, _grp] call AIC_fnc_rallyPoint };
                if (isNil "_dest" || { !(_dest isEqualType []) } || { count _dest < 2 }) then { _dest = _hq; };
                // the HQ is lost and nothing else is held: a group already
                // there would finish that RETREAT at once, go IDLE and get it
                // again every cycle. It holds where it is instead; the place
                // it was given stays (vehicles hold up to ~150 m from it)
                private _holding = !_isAir && { _task == "DEFEND" }
                    && { (_rec getOrDefault ["objective", ""]) isEqualTo "" }
                    && { _recPos isEqualType [] } && { count _recPos >= 2 }
                    && { (_recPos distance2D _hq) < _homeR };
                if (!_hqOwned && { (_dest distance2D _hq) < 1 } && { _holding || { (_lpos distance2D _hq) < _homeR } }) then {
                    if (_isAir) then {
                        _handled set [_hv, true];
                    } else {
                        [_grp, "DEFEND", [_lpos, _recPos] select _holding, ""] call _fnc_assign;
                    };
                } else {
                    [_grp, "RETREAT", _dest, ""] call _fnc_assign;
                };
            };
        };
    };
} forEach _groups;

_plan
