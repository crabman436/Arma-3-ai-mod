/*
    Function: AIC_fnc_garrisonStandTo

    Description:
        Runs garrison stand-to alerts and night sentry doubling (server only;
        I02 extraction of steps 5 and 6 from AIC_fnc_garrisonCycle). During an
        alert, patrols switch to DEFEND, armed vehicles re-orient toward the
        threatened bearing, and awake calm INF DEFEND groups whose assigned
        sector faces away (> 110 deg off) shift to cover an unguarded threatened
        sector (rate-limited by "standToTime" > 180 s). When calm again,
        stood-to groups resume their prior task ("standToFrom": the one they
        had when they first stood to; a patrol moved to another side during
        the alert still goes back on patrol). At night, settled awake INF
        garrisons post extra sentries.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - [group, record] entries from AIC_fnc_garrisonCycle
        2: HASHMAP - garrison status from AIC_fnc_garrisonStatus
        3: HASHMAP - objective id -> objective HashMap
        4: HASHMAP - queued group hashValue map (AIC_fnc_queuedGroups)
        5: SIDE    - commander side
        6: ARRAY   - donor group types
        7: BOOL    - setting "useMorale"

    Returns:
        ARRAY - [standToCount, nightRepostedCount]

    Example:
        [_cmd, _entries, _status, _objById, _queued, _side, _donorTypes, _useMorale] call AIC_fnc_garrisonStandTo;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_entries", [], [[]]],
    ["_status", createHashMap, [createHashMap]],
    ["_objById", createHashMap, [createHashMap]],
    ["_queued", createHashMap, [createHashMap]],
    ["_side", sideUnknown, [sideUnknown]],
    ["_donorTypes", ["INF", "MOTOR", "MECH", "ARMOR"], [[]]],
    ["_useMorale", false, [false]]
];

if (!isServer || { count _cmd == 0 } || { _entries isEqualTo [] }) exitWith { [0, 0] };

private _fnc_radius = {
    params [["_obj", createHashMap, [createHashMap]]];
    private _r = _obj getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then { _r = 300; };
    _r
};

private _fnc_shaken = {
    params ["_rec"];
    if (!_useMorale) exitWith { false };
    private _until = _rec getOrDefault ["brokenUntil", -1];
    private _morale = _rec getOrDefault ["morale", 1];
    (_until isEqualType 0 && { _until > time })
    || { _morale isEqualType 0 && { _morale < AIC_MORALE_SHAKY } }
};

private _fnc_alert = {
    params ["_obj", "_entry"];
    private _alert = (_entry getOrDefault ["threatDist", 1e6]) <= (([_obj] call _fnc_radius) + AIC_STANDTO_RANGE)
        || { (time - (_obj getOrDefault ["alarmTime", -1e6])) < AIC_ALARM_TIME };
    if (_alert) then { _obj set ["alertTime", time]; };
    _alert || { (time - (_obj getOrDefault ["alertTime", -1e6])) < AIC_STANDTO_HOLD }
};

private _fnc_angDiff = {
    params ["_a", "_b"];
    abs (((_a - _b + 540) % 360) - 180)
};

// ------------------------------------------------------------ 5. stand-to
private _standTo = 0;
private _threatByHome = createHashMap;
{
    _x params ["_grp", "_rec"];
    private _home = _rec getOrDefault ["home", ""];
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _type = _rec getOrDefault ["type", ""];
    private _stood = (_rec getOrDefault ["standTo", false]) isEqualTo true;
    // re-tasked away from home since it stood to: that stand-to is over
    if (_stood && { (_rec getOrDefault ["objective", ""]) isNotEqualTo _home }) then {
        _rec set ["standTo", false];
        _rec deleteAt "standToFrom";
        _rec deleteAt "standToTime";
        _stood = false;
    };
    private _entry = _status getOrDefault [_home, createHashMap];
    if (
        count _entry == 0
        || { !(_home in _objById) }
        || { !(_type in _donorTypes) }
        || { (_rec getOrDefault ["transportOnly", false]) isEqualTo true }
        || { (_rec getOrDefault ["objective", ""]) isNotEqualTo _home }
    ) then { continue };

    private _homeObj = _objById get _home;
    private _homePos = _homeObj get "pos";
    if ([_homeObj, _entry] call _fnc_alert) then {
        if (_task isEqualTo "PATROL") then {
            if ([_cmd, _grp, "DEFEND", _homePos, _home] call AIC_fnc_issueOrder) then {
                _rec set ["standTo", true];
                _rec set ["standToFrom", "PATROL"];
                _standTo = _standTo + 1;
            };
            continue;
        };
        if (_task isEqualTo "DEFEND" && { _type isEqualTo "INF" }) then {
            private _defSec = _rec getOrDefault ["defendSector", -1];
            private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
            if (
                !dynamicSimulationEnabled _grp
                && { !((_rec getOrDefault ["parked", false]) isEqualTo true) }
                && { !(_engaged isEqualType 0) || { (time - _engaged) > 60 } }
                && { (time - (_rec getOrDefault ["standToTime", -1e6])) > 180 }
                && { (_rec getOrDefault ["defendSectorObj", ""]) isEqualTo _home }
                && { _defSec isEqualType 0 && { _defSec >= 0 } }
            ) then {
                if !(_home in _threatByHome) then {
                    private _tp = [_cmd, _homePos] call AIC_fnc_nearestThreat;
                    if (_tp isEqualTo []) then { _tp = [_cmd, _home] call AIC_fnc_alarmPos; };
                    _threatByHome set [_home, _tp];
                };
                private _threatPos = _threatByHome get _home;
                if (_threatPos isNotEqualTo []) then {
                    private _threatDir = _homePos getDir _threatPos;
                    if (([_threatDir, _defSec] call _fnc_angDiff) > 110) then {
                        private _covered = (_entries findIf {
                            _x params ["_og", "_or"];
                            _og isNotEqualTo _grp
                            && { (_or getOrDefault ["type", ""]) isEqualTo "INF" }
                            && { (_or getOrDefault ["task", ""]) isEqualTo "DEFEND" }
                            && { (_or getOrDefault ["objective", ""]) isEqualTo _home }
                            && { (_or getOrDefault ["defendSectorObj", ""]) isEqualTo _home }
                            && {
                                private _os = _or getOrDefault ["defendSector", -1];
                                _os isEqualType 0 && { _os >= 0 } && { ([_threatDir, _os] call _fnc_angDiff) <= 75 }
                            }
                        }) >= 0;
                        if (!_covered) then {
                            private _oldSec = _defSec;
                            _rec set ["standToTime", time];
                            _rec set ["defendSector", _threatDir];
                            if ([_cmd, _grp, "DEFEND", _homePos, _home, true] call AIC_fnc_issueOrder) then {
                                _rec set ["standTo", true];
                                // (a patrol called in earlier in this alert stays one)
                                if (!_stood) then { _rec set ["standToFrom", "DEFEND"]; };
                                _standTo = _standTo + 1;
                            } else {
                                _rec set ["defendSector", _oldSec];
                            };
                        };
                    };
                };
            };
            continue;
        };
        // armed vehicles move to the side the attack comes from
        private _holdDir = _grp getVariable ["AIC_holdDir", -1];
        // (the threat side only for the groups that can use it)
        private _threatPos = [];
        if (
            _task isEqualTo "DEFEND"
            && { _type isNotEqualTo "INF" }
            && { !((_rec getOrDefault ["antiAir", false]) isEqualTo true) }
            && { (time - (_rec getOrDefault ["standToTime", -1e6])) > 120 }
            && {
                if !(_home in _threatByHome) then {
                    private _tp = [_cmd, _homePos] call AIC_fnc_nearestThreat;
                    if (_tp isEqualTo []) then { _tp = [_cmd, _home] call AIC_fnc_alarmPos; };
                    _threatByHome set [_home, _tp];
                };
                _threatPos = _threatByHome get _home;
                _threatPos isNotEqualTo []
            }
            // parked, or holding the wrong side of the town
            && { _holdDir < 0 || { ([_homePos getDir _threatPos, _holdDir] call _fnc_angDiff) > 60 } }
        ) then {
            _rec set ["standToTime", time];
            if ([_cmd, _grp, "DEFEND", _homePos, _home, true] call AIC_fnc_issueOrder) then {
                _rec set ["standTo", true];
                if (!_stood) then { _rec set ["standToFrom", "DEFEND"]; };
                _standTo = _standTo + 1;
            };
        };
    } else {
        if (_stood) then {
            private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
            if (!(_engaged isEqualType 0) || { (time - _engaged) > 120 }) then {
                _rec set ["standTo", false];
                if (_task isEqualTo "DEFEND") then {
                    // patrols back out, vehicles/infantry back to their place; shaken patrols stay on DEFEND
                    if ((_rec getOrDefault ["standToFrom", "PATROL"]) isEqualTo "PATROL") then {
                        if !([_rec] call _fnc_shaken) then {
                            [_cmd, _grp, "PATROL", _homePos, _home] call AIC_fnc_issueOrder;
                        };
                    } else {
                        private _oldSec = _rec getOrDefault ["defendSector", -1];
                        if (_type isEqualTo "INF") then { _rec set ["defendSector", -1]; };
                        if !([_cmd, _grp, "DEFEND", _homePos, _home, true] call AIC_fnc_issueOrder) then {
                            if (_type isEqualTo "INF") then { _rec set ["defendSector", _oldSec]; };
                        };
                    };
                };
                _rec deleteAt "standToFrom";
            };
        };
    };
} forEach _entries;

if (_standTo > 0) then {
    ["garrisonCycle: %1 stands to, %2 groups take up defensive positions", [_side, _standTo]] call AIC_fnc_log;
};

// ------------------------------------------------------------ 6. night sentries
// at dusk an awake garrison posts the extra sentries the night asks for (a
// change of the watch: nobody else moves); at dawn the night watch stays
private _night = ([] call AIC_fnc_timeToNight) == 0;
private _reposted = 0;
{
    _x params ["_grp", "_rec"];
    if (
        (_rec getOrDefault ["type", ""]) isNotEqualTo "INF"
        || { (_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND" }
    ) then { continue };
    private _taskTime = _rec getOrDefault ["taskTime", -1];
    private _stamp = _rec getOrDefault ["nightSentries", []];
    if (!(_stamp isEqualType []) || { count _stamp < 2 } || { (_stamp select 1) isNotEqualTo _taskTime }) then {
        // a new order: its positions were handed out in today's light
        _rec set ["nightSentries", [_night, _taskTime]];
        continue;
    };
    if ((_stamp select 0) isEqualTo _night) then { continue };
    // day breaks: the night watch stays posted, nothing to do
    if (!_night) then { _rec set ["nightSentries", [_night, _taskTime]]; continue; };
    private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
    if (
        dynamicSimulationEnabled _grp
        || { (_rec getOrDefault ["parked", false]) isEqualTo true }
        || { ({ alive _x } count (units _grp)) < AIC_SENTRY_MIN_GROUP }
        || { _engaged isEqualType 0 && { (time - _engaged) < 120 } }
        // about to leave on a planned order anyway
        || { (hashValue _grp) in _queued }
        // its positions are not all taken yet: AIC_fnc_monitorGarrison is still placing it
        || { (_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo (_grp getVariable ["AIC_orderToken", 0]) }
        || { !((_rec getOrDefault ["garrisonDone", false]) isEqualTo true) }
    ) then { continue };
    private _objId = _rec getOrDefault ["objective", ""];
    private _obj = _objById getOrDefault [_objId, createHashMap];
    private _taskPos = _rec getOrDefault ["taskPos", []];
    if (!(_taskPos isEqualType []) || { count _taskPos < 2 }) then { continue };
    private _threatPos = [_cmd, _taskPos] call AIC_fnc_nearestThreat;
    if (_threatPos isEqualTo []) then { _threatPos = [_cmd, _objId] call AIC_fnc_alarmPos; };
    private _sector = if ((_rec getOrDefault ["defendSectorObj", ""]) isEqualTo _objId) then { _rec getOrDefault ["defendSector", -1] } else { -1 };
    // around the group's post, where its positions are (AIC_fnc_garrisonPost)
    private _centre = _taskPos;
    private _reach = ([_obj] call _fnc_radius) min 200;
    private _post = _rec getOrDefault ["defendPost", []];
    if (_sector >= 0 && { _post isEqualType [] } && { count _post >= 2 }) then {
        _centre = _post;
        private _pr = _rec getOrDefault ["defendPostR", 0];
        if (_pr isEqualType 0 && { _pr > 0 }) then { _reach = _pr; };
    };
    private _n = [_grp, _centre, _reach, _threatPos, false, _sector, true] call AIC_fnc_garrisonBuildings;
    if (_n > 0) then {
        // the new sentries are settled by AIC_fnc_monitorGarrison like the rest
        _rec set ["garrisonDone", false];
        _rec set ["garrisonTime", time];
        _rec set ["garrisonWalk", 90 + 2 * _reach];
        _reposted = _reposted + 1;
    };
    _rec set ["nightSentries", [_night, _taskTime]];
} forEach _entries;
if (_reposted > 0) then {
    ["garrisonCycle: %1 night falls, %2 garrisons double their watch", [_side, _reposted]] call AIC_fnc_log;
};

[_standTo, _reposted]
