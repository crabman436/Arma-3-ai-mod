/*
    Function: AIC_fnc_groupEvent

    Description:
        What the commander does when one of its groups reports an engine
        event. Called by the server's own handlers (AIC_fnc_attachGroupEHs)
        and, for groups on a headless client, by that client's forwarding
        handlers (AIC_fnc_hcAttach, remoteExecCall to the server; accepted
        from headless clients only). Unscheduled and cheap.

        Events ([kind, arguments]; a headless client appends the record key
        and side of the group, "AIC_hc", so a group the engine already
        deleted is still found):
          - "engaged" [group, underFire]: AIC_fnc_groupEngaged (stamp
            "lastEngaged", with underFire also "lastHit"; wakes a parked
            group). A headless client adds after the side whether this is
            real contact for a squad on the march: the group variable
            "AIC_closeAt", as the server's own FiredNear handler sets it
            (AIC_fnc_marchContact).
          - "passed" [group]: hostile bullets pass close by: stamps the
            record's "lastPassed", nothing else.
          - "UnitKilled" [group, unit, (key, side, false,) shooter]: stamps the unit's
            "AIC_killedAt"; a man for a static weapon hit at it is noted on
            the gun ("AIC_gunLosses", AIC_fnc_deadlyGun);
            for a group with a record: appends [time, "U", group hash,
            objective attacked] to "lossLog", queues the body in "deadQueue"
            (setting "manageCleanup", not players), sets "leaderLost" /
            "leaderLostTime" when the record's "leaderUnit" fell, then
            "engaged" under fire. Killed by artillery: [position, time]
            is noted in "shelled" (setting "dropsApart").
          - "UnitDown" (the same arguments): badly wounded (AIC_fnc_manDown), his
            gun is free for another man: logged
            as a loss like "UnitKilled", the man leaves the squad for the
            commander's group of wounded (key "casualties", not under
            command) and is listed in "wounded" for AIC_fnc_woundedCycle.
          - "Empty" [group]: for a group with a record: deletes its "lz" /
            "pickupLz" helipads, appends [time, "G", ...] to "lossLog" unless
            the record is "merged" (AIC_fnc_teamCycle emptied it, nobody
            died), marks the record "removed", takes the group out of
            "groups" (a new array) and deletes it (AIC_fnc_deleteGroup, in
            the next frame) if "manageCleanup" and no "AIC_keep". The record itself is dropped
            by the next AIC_fnc_registerGroups (the scheduled cycle may be
            iterating "groupData").
          - "VehicleAdded" [group, vehicle]: attaches the vehicle handlers
            on the server (AIC_fnc_attachGroupEHs with the vehicle).
        "lossLog" and "groups" are replaced by new arrays, never changed in
        place; "deadQueue" is append-only (drained by AIC_fnc_cleanupCycle).

    Parameters:
        0: STRING - event kind
        1: ARRAY  - its arguments

    Returns:
        Nothing

    Example:
        ["UnitKilled", [_group, _unit]] call AIC_fnc_groupEvent;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_kind", "", [""]], ["_args", [], [[]]]];

if (!isServer) exitWith {};
if !([isRemoteExecuted, remoteExecutedOwner] call AIC_fnc_fromHC) exitWith {};
// a headless client adds the record key and side: an emptied group may be
// gone (deleted by the engine) before its "Empty" arrives here
_args params [["_group", grpNull, [grpNull]], "_arg", ["_key", "", [""]], ["_side", sideUnknown, [sideUnknown]], ["_close", false, [false]], ["_shooter", objNull, [objNull]]];
if (isNull _group && { _key isEqualTo "" }) exitWith {};
private _validSides = [west, east, independent, civilian];
if (!isNull _group) then {
    private _grpSide = side _group;
    if (_key isEqualTo "" || { !(_side in _validSides) } || { _grpSide in _validSides }) then {
        _key = hashValue _group;
        _side = _grpSide;
    };
};

if (_kind isEqualTo "engaged") exitWith {
    // (first the stamp: the march ends in there)
    if (_close && { !isNull _group }) then { _group setVariable ["AIC_closeAt", time]; };
    if (!isNull _group) then { [_group, [false, _arg] select (!isNil "_arg" && { _arg isEqualTo true })] call AIC_fnc_groupEngaged; };
};

// a man went down, but nobody commands his squad any more, so nobody would look after him: the hit kills him
private _fnc_noCare = {
    if (_kind isEqualTo "UnitDown" && { !isNil "_arg" } && { _arg isEqualType objNull } && { !isNull _arg }) then { _arg setDamage 1; };
};
private _cmd = [_side] call AIC_fnc_getCommander;
if (count _cmd == 0) exitWith _fnc_noCare;

// only groups still under this commander's control
private _gd = _cmd get "groupData";
if (isNil "_gd" || { !(typeName _gd isEqualTo "HASHMAP") }) exitWith _fnc_noCare;
private _rec = _gd get _key;
if (isNil "_rec" || { !(typeName _rec isEqualTo "HASHMAP") } || { count _rec == 0 }) exitWith _fnc_noCare;

if (_kind isEqualTo "passed") exitWith { _rec set ["lastPassed", time]; };

if (_kind isEqualTo "VehicleAdded") exitWith {
    if (!isNull _group && { !isNil "_arg" } && { _arg isEqualType objNull }) then { [_cmd, _group, _arg] call AIC_fnc_attachGroupEHs; };
};

private _settings = _cmd get "settings";
private _hasSettings = !isNil "_settings" && { typeName _settings isEqualTo "HASHMAP" };
private _fnc_flag = {
    params ["_sKey"];
    private _v = nil;
    if (_hasSettings) then { _v = _settings get _sKey; };
    if (!isNil "_v" && { typeName _v isEqualTo "BOOL" }) exitWith { _v };
    ([_cmd, _sKey] call AIC_fnc_getSetting) isEqualTo true
};

// [time, kind, group hash, objective attacked] for the Jev state; a new
// array, the cycle may be iterating the old one
private _fnc_logLoss = {
    params ["_k"];
    private _task = _rec getOrDefault ["task", ""];
    private _final = _rec get "final";
    private _attacking = switch (true) do {
        case (_task isEqualTo "ATTACK"): { _rec getOrDefault ["objective", ""] };
        case (_task isEqualTo "TRANSPORTED" && { !isNil "_final" } && { typeName _final isEqualTo "HASHMAP" } && { (_final getOrDefault ["task", ""]) isEqualTo "ATTACK" }): { _final getOrDefault ["objective", ""] };
        default { "" };
    };
    private _log = (_cmd getOrDefault ["lossLog", []]) + [[time, _k, _key, _attacking]];
    if (count _log > AIC_LOSS_LOG_MAX) then { _log = _log select [count _log - AIC_LOSS_LOG_MAX]; };
    _cmd set ["lossLog", _log];
};

if (_kind in ["UnitKilled", "UnitDown"]) exitWith {
    if (isNil "_arg" || { !(_arg isEqualType objNull) } || { isNull _arg }) exitWith {};
    private _unit = _arg;
    private _down = _kind isEqualTo "UnitDown";
    if (_down) then {
        _unit setVariable ["AIC_down", time];
        private _entry = createHashMapFromArray [["unit", _unit], ["group", _group], ["since", time], ["state", "BLEED"]];
        _cmd set ["wounded", (_cmd getOrDefault ["wounded", []]) + [_entry]];
    } else {
        _unit setVariable ["AIC_killedAt", time];
    };
    ["U"] call _fnc_logLoss;
    // by a shell: for a while no squad gets off near there (AIC_fnc_dropApart)
    private _piece = if (_shooter isKindOf "CAManBase") then { objectParent _shooter } else { _shooter };
    private _shell = (!isNull _piece && { getNumber (configOf _piece >> "artilleryScanner") == 1 })
        // (on foot by now; not with his rifle)
        || { !isNull _shooter && { time < (_shooter getVariable ["AIC_shelling", -1]) } && { (_shooter distance2D _unit) > 300 } };
    if (_shell && { ["dropsApart"] call _fnc_flag }) then {
        private _at = getPosATL _unit;
        _at = [_at select 0, _at select 1, 0];
        private _shelled = (_cmd getOrDefault ["shelled", []]) select { (time - (_x select 1)) < AIC_SHELLED_TIME && { ((_x select 0) distance2D _at) > 25 } };
        _cmd set ["shelled", _shelled + [[_at, time]]];
    };
    private _gun = _unit getVariable ["AIC_gunnerOf", objNull];
    // (one the mission maker put into the seat)
    if (isNull _gun && { (objectParent _unit) isKindOf "StaticWeapon" }) then { _gun = objectParent _unit; };
    if (alive _gun) then {
        if ((_unit distance2D _gun) < AIC_GUN_AT) then {
            if (_shooter isEqualTo _unit) then { _shooter = objNull; };
            private _inMan = _shooter isKindOf "CAManBase";
            private _entry = [time, _side, [objNull, _shooter] select _inMan, [_shooter, objectParent _shooter] select _inMan, false, if (isNull _shooter) then { 0 } else { _shooter distance2D _gun }];
            _gun setVariable ["AIC_gunLosses", (_gun getVariable ["AIC_gunLosses", []]) + [_entry]];
            if ([_cmd, _gun] call AIC_fnc_deadlyGun) then {
                ["%1: two men hit at the %2 at %3, nobody is sent to it for now", [_side, typeOf _gun, mapGridPosition _gun]] call AIC_fnc_log;
            };
        };
        // (whoever lies wounded is not the gun's man any more)
        if (_down) then {
            if ((_gun getVariable ["AIC_gunner", objNull]) isEqualTo _unit) then { _gun setVariable ["AIC_gunner", nil]; };
            _unit setVariable ["AIC_gunnerOf", nil];
            _unit setVariable ["AIC_garrisonPos", nil];
            [[_unit], "batch", [["unassignVehicle"], ["orderGetIn", false]]] call AIC_fnc_do;
        };
    };
    if (!_down && { !isPlayer _unit } && { ["manageCleanup"] call _fnc_flag }) then {
        private _queue = _cmd getOrDefault ["deadQueue", []];
        _queue pushBack _unit;
        _cmd set ["deadQueue", _queue];
    };
    // morale (AIC_fnc_updateGroups): the leader fell
    if (_unit isEqualTo (_rec getOrDefault ["leaderUnit", objNull])) then {
        _rec set ["leaderLost", true];
        _rec set ["leaderLostTime", time];
        // an attack that lost its leader is looked at again at once
        if ((_rec getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE"] && { ["replanOnContact"] call _fnc_flag }) then {
            [_cmd, format ["leader of %1 killed on %2", [groupId _group, _key] select (isNull _group), _rec getOrDefault ["task", ""]]] call AIC_fnc_requestReplan;
        };
    };
    // (a scout hit on the job: "lastHit" ends it in AIC_fnc_monitorOrders)
    if (!isNull _group) then {
        _group setVariable ["AIC_lossAt", time];
        [_group, true] call AIC_fnc_groupEngaged;
    };
    // last: the squad may be empty after this ("Empty")
    if (_down) then {
        private _wounded = _cmd getOrDefault ["casualties", grpNull];
        if (isNull _wounded) then {
            _wounded = createGroup [_side, false];
            _wounded setVariable ["AIC_exclude", true];
            _wounded setVariable ["AIC_keep", true];
            _cmd set ["casualties", _wounded];
        };
        [[_unit], "joinSilent", _wounded] call AIC_fnc_do;
    };
};

if (_kind isEqualTo "Empty") exitWith {
    [_rec] call AIC_fnc_deleteHelipads;
    // a squad merge empties the group without a loss
    if !((_rec getOrDefault ["merged", false]) isEqualTo true) then {
        ["G"] call _fnc_logLoss;
        [_side, _rec, _group] call AIC_fnc_groupLost;
        if (["replanOnContact"] call _fnc_flag) then {
            [_cmd, format ["group %1 wiped out", [groupId _group, _key] select (isNull _group)], true] call AIC_fnc_requestReplan;
        };
    };
    _rec set ["removed", true];
    // a new array, never an in-place delete: a suspended commander cycle may be iterating the old one
    _cmd set ["groups", (_cmd getOrDefault ["groups", []]) select { !isNull _x && { _x isNotEqualTo _group } }];
    if (!isNull _group && { (_group getVariable ["AIC_marching", false]) || { (_group getVariable ["AIC_marchVehicles", []]) isNotEqualTo [] } }) then {
        if !(_group getVariable ["AIC_marching", false]) then { _group setVariable ["AIC_marching", true]; };
        [_group, false] call AIC_fnc_setMarch;
    };
    if (!isNull _group) then {
        {
            if (_x isEqualType objNull && { !isNull _x } && { alive _x }) then {
                [_x, _group, true] call AIC_fnc_releaseVehicle;
            };
        } forEach (_group getVariable ["AIC_postedVehicles", []]);
        _group setVariable ["AIC_postedVehicles", nil];
        _group setVariable ["AIC_vehWatch", nil];
    };
    if (isNull _group || { _group getVariable ["AIC_keep", false] }) exitWith {};
    if !(["manageCleanup"] call _fnc_flag) exitWith {};
    // not in here: men who join another group empty this one, and deleting it
    // before that command is done crashes the game
    [_group] spawn AIC_fnc_deleteGroup;
};
