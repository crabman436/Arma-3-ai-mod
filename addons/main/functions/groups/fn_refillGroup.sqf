/*
 * Name: AIC_fnc_refillGroup
 * Description:
 *   Replaces the dead of a group that is back at a base (server; setting
 *   "replaceLosses"). New men of the classes the group was registered
 *   with (record "roster", AIC_fnc_newGroupRecord; else the leader's
 *   class) are made beside the leader, up to its "initialSize", with the
 *   group's average skill and the commander's unit handlers
 *   (AIC_fnc_attachGroupEHs). A base gives at most
 *   the men it has in store (AIC_fnc_baseStock, "men") and
 *   "replaceLossesPerHour" men an hour (commander key "refills": base id
 *   -> times), only while the side holds it and no threat cluster or
 *   known contact is within AIC_THREAT_RADIUS of it. A stored squad
 *   (AIC_fnc_cacheGroup) is brought back for it. Nothing for a group
 *   with a player, one riding, or one that is not infantry / motorised /
 *   mechanised / armoured.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the group
 *   2: STRING  - base objective id
 *
 * Returns:
 *   NUMBER - men made
 *
 * Example:
 *   private _n = [_cmd, _group, "BASE_HQ"] call AIC_fnc_refillGroup;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_baseId", "", [""]]
];

if (!isServer || { count _cmd == 0 } || { isNull _group } || { _baseId isEqualTo "" }) exitWith { 0 };
if !(([_cmd, "replaceLosses"] call AIC_fnc_getSetting) isEqualTo true) exitWith { 0 };
private _side = _cmd getOrDefault ["side", sideUnknown];
private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
private _basePos = _base getOrDefault ["pos", []];
if (count _base == 0 || { (_base getOrDefault ["owner", sideUnknown]) isNotEqualTo _side } || { !(_basePos isEqualType []) } || { count _basePos < 2 }) exitWith { 0 };
if (([_cmd, _basePos, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith { 0 };

private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
if (count _rec == 0) exitWith { 0 };
// (no new men for a crew that has no vehicle: AIC_fnc_updateGroups)
if ("crewLost" in _rec) exitWith { 0 };
if (!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]) || { (_rec getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED"] }) exitWith { 0 };
private _alive = (units _group) select { alive _x };
if (_alive isEqualTo [] || { (_alive findIf { isPlayer _x }) >= 0 }) exitWith { 0 };
private _leader = leader _group;
if (isNull _leader || { !alive _leader } || { !isNull objectParent _leader && { !([objectParent _leader] call AIC_fnc_isLanded) } }) exitWith { 0 };

private _initial = _rec getOrDefault ["initialSize", count _alive];
if !(_initial isEqualType 0) then { _initial = count _alive };
private _missing = (round _initial) - ([_rec] call AIC_fnc_squadSize);
if (_missing <= 0) exitWith { 0 };

// the base's budget: men in the last hour
private _perHour = round (([_cmd, "replaceLossesPerHour"] call AIC_fnc_getSetting) max 0);
private _refills = _cmd getOrDefault ["refills", createHashMap];
if !(_refills isEqualType createHashMap) then { _refills = createHashMap };
_cmd set ["refills", _refills];
private _log = (_refills getOrDefault [_baseId, []]) select { (time - _x) < 3600 };
private _budget = (_perHour - (count _log)) max 0;
if (_budget <= 0) exitWith {
    ["refill: base '%1' has no replacements left this hour for group %2", [_baseId, groupId _group]] call AIC_fnc_log;
    0
};
private _n = _missing min _budget;
// and the men it has in store (AIC_fnc_baseStock)
_n = _n min (floor ([_cmd, _base, "men", 0] call AIC_fnc_baseStock));
if (_n <= 0) exitWith {
    ["refill: base '%1' has no men in store for group %2", [_baseId, groupId _group]] call AIC_fnc_log;
    0
};
// (a stored squad, AIC_fnc_cacheGroup: its men come back now that somebody joins them)
if ((_rec getOrDefault ["cache", []]) isNotEqualTo []) then {
    [_cmd, _group] call AIC_fnc_uncacheGroup;
    _alive = (units _group) select { alive _x };
};

// the classes: the roster the group was registered with, else the leader's
private _roster = _rec getOrDefault ["roster", []];
if !(_roster isEqualType []) then { _roster = [] };
// (a class of a mod no longer loaded is no use; none left: the leader's)
_roster = _roster select { _x isEqualType "" && { isClass (configFile >> "CfgVehicles" >> _x) } };
if (_roster isEqualTo []) then { _roster = [typeOf _leader] };
private _have = _alive apply { typeOf _x };
// the ones missing from the roster first, then the roster over again
private _classes = +_roster;
{ private _i = _classes find _x; if (_i >= 0) then { _classes deleteAt _i }; } forEach _have;
while { count _classes < _n } do { _classes append _roster };

private _skill = 0;
{ _skill = _skill + (skill _x); } forEach _alive;
_skill = _skill / (count _alive);

// available seats for MOTOR / MECH / ARMOR replacements (driver, then gunner, then cargo)
private _type = _rec getOrDefault ["type", "INF"];
private _seats = [];
if (_type in ["MOTOR", "MECH", "ARMOR"]) then {
    private _vehicles = [];
    private _fnc_vehUsable = {
        params ["_v"];
        !isNull _v
            && { alive _v }
            && { !(_v isKindOf "StaticWeapon") }
            && { (locked _v) != 2 }
            && { canMove _v }
            && { (fuel _v) >= 0.01 }
            && { (_leader distance2D _v) < 300 }
            && {
                private _d = driver _v;
                isNull _d || { !alive _d } || { (group _d) isEqualTo _group }
            }
            && {
                private _ad = assignedDriver _v;
                isNull _ad || { !alive _ad } || { (group _ad) isEqualTo _group }
            }
    };
    {
        private _v = objectParent _x;
        if (!isNull _v && { (_x getVariable ["AIC_gunnerOf", objNull]) isNotEqualTo _v } && { [_v] call _fnc_vehUsable }) then {
            _vehicles pushBackUnique _v;
        };
        private _av = assignedVehicle _x;
        if (!isNull _av && { [_av] call _fnc_vehUsable }) then {
            _vehicles pushBackUnique _av;
        };
    } forEach _alive;
    private _rawOwn = _rec getOrDefault ["ownVehicles", []];
    if (_rawOwn isEqualType []) then {
        private _keptOwn = _rawOwn select { _x isEqualType objNull && { !isNull _x } && { alive _x } };
        if (count _keptOwn != count _rawOwn) then {
            _rec set ["ownVehicles", _keptOwn];
        };
        {
            if ([_x] call _fnc_vehUsable) then { _vehicles pushBackUnique _x; };
        } forEach _keptOwn;
    };

    // (whoever died in his seat is still sitting in it. A body that is not out at once counts as a free seat below)
    { { if (!alive _x) then { [_x, "moveOut"] call AIC_fnc_do } } forEach (crew _x) } forEach _vehicles;
    {
        // (the seats of a crew that rests beside its vehicle are not free: AIC_fnc_crewOut)
        if (!alive ([_x] call AIC_fnc_driverOf) && { isNull (assignedDriver _x) || { !alive (assignedDriver _x) } } && { !isNull (driver _x) || { (_x emptyPositions "driver") > 0 } }) then {
            _seats pushBack ["assignAsDriver", _x];
        };
    } forEach _vehicles;
    {
        if (!alive (gunner _x) && { isNull (assignedGunner _x) || { !alive (assignedGunner _x) } } && { !isNull (gunner _x) || { (_x emptyPositions "gunner") > 0 } }) then {
            _seats pushBack ["assignAsGunner", _x];
        };
    } forEach _vehicles;
    {
        private _veh = _x;
        private _claimedPaths = ((_veh getVariable ["AIC_restCrew", []]) select {alive (_x select 0)}) apply {_x select 2};
        {
            if ((assignedVehicle _x) isEqualTo _veh) then {
                private _vr = assignedVehicleRole _x;
                if (count _vr >= 2 && { (_vr select 1) isEqualType [] }) then {
                    _claimedPaths pushBackUnique (_vr select 1);
                };
            };
        } forEach _alive;
        {
            _x params ["_u", "_role", "", "_turretPath", ["_isPersonTurret", false]];
            private _is = toLowerANSI _role;
            // (the commander of a wheeled APC sits in a seat that fullCrew calls one to fire from, like a passenger's)
            if (
                _is in ["commander", "turret"]
                && { !_isPersonTurret || { _is isEqualTo "commander" } }
                && { !alive _u }
                && { _turretPath isEqualType [] }
                && { !(_turretPath in _claimedPaths) }
            ) then {
                _seats pushBack ["assignAsTurret", [_veh, _turretPath]];
            };
        } forEach (fullCrew [_veh, "", true]);
    } forEach _vehicles;
    {
        private _veh = _x;
        private _takenCargo = {
            isNull objectParent _x
            && { (assignedVehicle _x) isEqualTo _veh }
            && { ((assignedVehicleRole _x) param [0, ""]) == "cargo" }
        } count _alive;
        private _freeCargo = ((_veh emptyPositions "cargo") - _takenCargo) max 0;
        for "_c" from 1 to _freeCargo do {
            _seats pushBack ["assignAsCargo", _veh];
        };
    } forEach _vehicles;
};

// beside the leader (or his vehicle), on a free spot: not in a wall or a hull
private _lPos = getPosATL (vehicle _leader);
private _made = 0;
private _toBoard = [];
private _grpOwner = if (!local _group) then { groupOwner _group } else { 0 };
private _fnc_doUnit = {
    params ["_target", "_cmdName", "_arg"];
    if (_grpOwner > 0 && { _grpOwner != 2 }) then {
        [_target, _cmdName, _arg, 1] remoteExecCall ["AIC_fnc_execCmd", _grpOwner];
    } else {
        [_target, _cmdName, _arg] call AIC_fnc_do;
    };
};
for "_i" from 0 to (_n - 1) do {
    private _cls = _classes select _i;
    private _p = (_lPos getPos [6, random 360]) findEmptyPosition [0, 25, _cls];
    if (_p isEqualTo []) then { _p = _lPos getPos [8 + random 8, random 360]; };
    private _u = _group createUnit [_cls, [_p select 0, _p select 1, 0], [], 0, "CAN_COLLIDE"];
    if (isNull _u) then { continue };
    [_u, "setSkill", _skill] call _fnc_doUnit;
    [_cmd, _group, _u] call AIC_fnc_attachGroupEHs;
    if (_seats isNotEqualTo []) then {
        (_seats deleteAt 0) params ["_assignCmd", "_veh"];
        [_u, _assignCmd, _veh] call _fnc_doUnit;
        _toBoard pushBack _u;
    };
    _log pushBack time;
    _made = _made + 1;
};
if (_toBoard isNotEqualTo []) then {
    [_toBoard, "allowGetIn", true] call _fnc_doUnit;
    [_toBoard, "orderGetIn", true] call _fnc_doUnit;
};
_refills set [_baseId, _log];
if (_made > 0) then {
    [_cmd, _base, "men", _made] call AIC_fnc_baseStock;
    ["refill: %1 men join group %2 at '%3' (%4 of %5 this hour)", [_made, groupId _group, _baseId, count _log, _perHour]] call AIC_fnc_log;
};
_made
