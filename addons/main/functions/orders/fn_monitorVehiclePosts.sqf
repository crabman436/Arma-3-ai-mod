/*
 * Name: AIC_fnc_monitorVehiclePosts
 * Description:
 *   Settles a ground vehicle group on the posts AIC_fnc_garrisonVehicles
 *   handed out (called by AIC_fnc_monitorOrders for every awake MOTOR /
 *   MECH / ARMOR DEFEND group whose record says "vehPosts"), one step per
 *   commander cycle, nothing scheduled. The state lives in the group record
 *   under the garrison keys and is valid while "garrisonToken" equals the
 *   group variable "AIC_orderToken" (a new order starts over):
 *     - first call for an order: "garrisonToken" / "garrisonTime" are set.
 *     - every vehicle with a post ("AIC_vehPost") that is at it (within
 *       AIC_VEHPOST_NEAR), or that stopped short of it (speed under 0.5;
 *       sent once more after 30 s, then left where it stands after 90 s),
 *       or whose AIC_VEHPOST_TIMEOUT s are up, is posted ("AIC_vehPosted"):
 *       stopped (doStop; the leader's vehicle keeps its HOLD waypoint
 *       instead), watching the threat, or out along its facing without
 *       one, and its engine is stopped while no threat is known.
 *     - once every vehicle is posted, the men riding in cargo (not the
 *       crew) get out (unit variable "AIC_dismounted" = their vehicle;
 *       AIC_fnc_clearWaypoints puts them back in on the next order), and
 *       the men on foot take positions around the leader's post
 *       (AIC_fnc_garrisonBuildings with AIC_VEHPOST_INF_RADIUS, no static
 *       weapons) and are settled by AIC_fnc_monitorGarrison like a squad's.
 *       AIC_fnc_classifyGroup still counts the dismounted men as the
 *       vehicle's passengers, so the group stays mechanised.
 *     - done ("garrisonDone") once every vehicle is posted and every man
 *       on foot is placed; a known threat then turns the vehicles to it
 *       when it moves more than 45 degrees ("garrisonWatchDir").
 *     - a group in its parking places (record "inPark", AIC_fnc_parkVehicles): each vehicle
 *       that stands within 2 x AIC_VEHPOST_NEAR of its place is put straight
 *       into it once, while no player is within AIC_FORT_PLAYER_NEAR. The
 *       leader's vehicle is held there like the others while no threat is
 *       known (the engine sends fuel and ammunition trucks off by itself). One
 *       that stopped short of its place for good gives it up ("parkBad" of
 *       the objective) and the group is given others, twice per objective
 *       (record "parkMoves": [objective, times]).
 *   AIC_fnc_dynSimCycle parks such a group only once it is done.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - vehicle group
 *   2: HASHMAP - its group record
 *   3: ARRAY   - (optional) position of the nearest threat, default [] (none)
 *   4: NUMBER  - (optional) the group's sector (bearing), -1 none, default -1
 *   5: BOOL    - (optional) hold the pathfinding of placed men
 *                (AIC_fnc_monitorGarrison), default true
 *
 * Returns:
 *   BOOL - true when the group is settled
 *
 * Example:
 *   [_cmd, _group, _rec, _threatPos] call AIC_fnc_monitorVehiclePosts;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]],
    ["_threatPos", [], [[]]],
    ["_sector", -1, [0]],
    ["_holdPath", true, [true]]
];

if (isNull _group || {count _rec == 0}) exitWith {false};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};
private _hasThreat = count _threatPos >= 2;

private _token = _group getVariable ["AIC_orderToken", 0];
if ((_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo _token) then {
    _rec set ["garrisonToken", _token];
    _rec set ["garrisonTime", time];
    _rec set ["garrisonDone", false];
    _rec set ["garrisonWatchDir", -1];
    _rec deleteAt "vehInfPlaced";
    _rec deleteAt "vehDismountTime";
};
private _age = time - (_rec getOrDefault ["garrisonTime", time]);

// the vehicles of the group with a post
private _leaderVeh = [_leader] call AIC_fnc_vehicleOf;
private _vehicles = [];
{
    private _v = objectParent _x;
    if (alive _x && {!isNull _v} && {alive _v} && {(_v getVariable ["AIC_vehPost", []]) isNotEqualTo []} && {!(_v in _vehicles)}) then {
        _vehicles pushBack _v;
    };
    // a dismounted man's vehicle still counts
    private _dm = _x getVariable ["AIC_dismounted", objNull];
    if (alive _x && {!isNull _dm} && {alive _dm} && {(_dm getVariable ["AIC_vehPost", []]) isNotEqualTo []} && {!(_dm in _vehicles)}) then {
        _vehicles pushBack _dm;
    };
} forEach (units _group);

// --- wait for arrival near objective before scattering vehicles to posts ---
if (!(_group getVariable ["AIC_vehPostsDeployed", true])) exitWith {
    private _objId = _rec getOrDefault ["objective", ""];
    private _objRec = if (_objId isEqualType "" && {_objId isNotEqualTo ""}) then {[_cmd, _objId] call AIC_fnc_getObjective} else {createHashMap};
    private _objPos = _objRec getOrDefault ["pos", _rec getOrDefault ["taskPos", []]];
    private _objR = _objRec getOrDefault ["radius", 150];
    if (!(_objR isEqualType 0) || {_objR <= 0}) then {_objR = 150};
    private _arrived = (_objPos isEqualType [] && {count _objPos >= 2} && {(_leader distance2D _objPos) <= (_objR + 400)})
        || {(_vehicles findIf {(_x distance2D ((_x getVariable "AIC_vehPost") select 0)) <= 450}) >= 0};
    if (!_arrived) exitWith {
        _rec set ["garrisonTime", time];
        false
    };
    _group setVariable ["AIC_vehPostsDeployed", true];
    [_group, false] call AIC_fnc_setMarch;
    _rec set ["garrisonTime", time];
    private _watchCount = 0;
    {
        private _v = _x;
        if (!(_v getVariable ["AIC_vehPosted", false]) && {_v isNotEqualTo _leaderVeh}) then {
            private _p = (_v getVariable "AIC_vehPost") select 0;
            private _crewStop = (crew _v) select {alive _x && {(group _x) isEqualTo _group} && {!isPlayer _x}};
            if (_crewStop isNotEqualTo []) then {[_crewStop, "doStop"] call AIC_fnc_do};
            [_v, "doMove", _p] call AIC_fnc_do;
            _watchCount = _watchCount + 1;
        };
    } forEach _vehicles;
    if (_watchCount > 0) then {
        private _watchId = (_group getVariable ["AIC_vehWatchId", 0]) + 1;
        _group setVariable ["AIC_vehWatchId", _watchId];
        _group setVariable ["AIC_vehWatch", true];
        [_group, _token, _threatPos, _watchId] spawn AIC_fnc_vehiclePostWatch;
    };
    false
};

// held, and so is whoever sits at the wheel now: the speed of 0 belongs to the man, not to the vehicle, and one
// who has been out and is back again drives off with the next order (or by himself, to refuel somebody)
private _fnc_held = {
    private _d = driver _this;
    (_this getVariable ["AIC_vehHeld", false])
    && {isNull _d || {!alive _d} || {isPlayer _d} || {(group _d) isNotEqualTo _group} || {_d getVariable ["AIC_driveOff", false]}}
};

// --- done: follow the threat round --------------------------------------------------------
if ((_rec getOrDefault ["garrisonDone", false]) isEqualTo true) exitWith {
    private _calm = (time - (_rec getOrDefault ["lastEngaged", -1e6])) > AIC_PATH_CALM;
    // a vehicle let go (an engagement, a handover) that drifted off its post
    // is sent back once the group is calm, the watcher with it
    if (_calm) then {
        private _back = _vehicles select {
            _x isNotEqualTo _leaderVeh && {!(_x call _fnc_held)}
            && {(_x distance2D ((_x getVariable "AIC_vehPost") select 0)) > (3 * AIC_VEHPOST_HOLD)}
        };
        if (_back isNotEqualTo []) then {
            {
                // (the vehicle kept apart: the select below sets _x to each man)
                private _v = _x;
                _v setVariable ["AIC_vehPosted", false];
                _v setVariable ["AIC_vehPostRetry", nil];
                [(crew _v) select {alive _x && {(group _x) isEqualTo _group} && {!isPlayer _x}}, "doStop"] call AIC_fnc_do;
                [_v, "doMove", (_v getVariable "AIC_vehPost") select 0] call AIC_fnc_do;
            } forEach _back;
            _rec set ["garrisonDone", false];
            _rec set ["garrisonTime", time];
            _rec set ["garrisonWatchDir", -1];
            private _watchId = (_group getVariable ["AIC_vehWatchId", 0]) + 1;
            _group setVariable ["AIC_vehWatchId", _watchId];
            _group setVariable ["AIC_vehWatch", true];
            [_group, _token, _threatPos, _watchId] spawn AIC_fnc_vehiclePostWatch;
        };
        private _reHold = _vehicles select {
            _x isNotEqualTo _leaderVeh && {!(_x call _fnc_held)}
            && {(_x distance2D ((_x getVariable "AIC_vehPost") select 0)) <= (3 * AIC_VEHPOST_HOLD)}
        };
        {
            [_x, _group] call AIC_fnc_holdVehicle;
        } forEach _reHold;
    };
    // the leader took over a held vehicle (his own was lost): its driver drives
    // again. A parked one stays held while all is quiet
    private _parked = _calm && {!_hasThreat} && {(_rec getOrDefault ["inPark", false]) isEqualTo true};
    if (!_parked && {!isNull _leaderVeh} && {_leaderVeh getVariable ["AIC_vehHeld", false]}) then {
        [_leaderVeh, _group] call AIC_fnc_releaseVehicle;
    };
    if (_calm && {(_rec getOrDefault ["inPark", false]) isEqualTo true}) then {
        {
            private _v = _x;
            if (_v getVariable ["AIC_parkTidy", false]) then {continue};
            (_v getVariable "AIC_vehPost") params ["_p", "_dir"];
            if ((_v distance2D _p) > (2 * AIC_VEHPOST_NEAR) || {(abs (speed _v)) > 0.5} || {!isTouchingGround _v}) then {continue};
            if (((allPlayers - entities "HeadlessClient_F") findIf {(_x distance2D _p) < AIC_FORT_PLAYER_NEAR}) >= 0) then {continue};
            if (((_p nearEntities [["Man", "LandVehicle", "Air"], 6]) - [_v]) isNotEqualTo []) then {continue};
            // (hulls, not middles: another truck 8 m off, nose to tail, would be thrown and its crew dead)
            if (!([_v, _p, _dir] call AIC_fnc_hullRoom)) then {continue};
            _v setVariable ["AIC_parkTidy", true];
            // (in one go, not turned in its old place for a frame)
            isNil {
                [_v, "setDir", _dir] call AIC_fnc_do;
                [_v, "setPosATL", [_p select 0, _p select 1, 0.1]] call AIC_fnc_do;
            };
        } forEach _vehicles;
    };
    // the leader's parked vehicle (let go by an engagement, or never held):
    // held where it belongs, sent back from further off
    if (_parked && {_leaderVeh in _vehicles} && {!(_leaderVeh call _fnc_held)} && {(abs (speed _leaderVeh)) < 0.5}) then {
        private _p = (_leaderVeh getVariable "AIC_vehPost") select 0;
        if ((_leaderVeh distance2D _p) <= (2 * AIC_VEHPOST_NEAR)) then {
            [_leaderVeh, _group] call AIC_fnc_holdVehicle;
            [_leaderVeh, "engineOn", false] call AIC_fnc_do;
        } else {
            _leaderVeh setVariable ["AIC_parkTidy", nil];
            [_leaderVeh, "doMove", _p] call AIC_fnc_do;
        };
    };
    private _infPlaced = (_rec getOrDefault ["vehInfPlaced", false]) isEqualTo true;
    if (_infPlaced && {_holdPath} && {_calm}) then {
        private _backFoot = (units _group) select {
            alive _x && {isNull objectParent _x} && {!(_x getVariable ["AIC_pathOff", false])} && {!(_x getVariable ["AIC_helping", false])}
            && {private _s = _x getVariable ["AIC_garrisonSpot", []]; _s isNotEqualTo [] && {((ASLToAGL getPosASL _x) distance _s) < 3}}
        };
        if (_backFoot isNotEqualTo []) then {[_group, false, _backFoot] call AIC_fnc_garrisonPath};
    };
    if (_hasThreat) then {
        private _dir = (getPosATL _leader) getDir _threatPos;
        private _old = _rec getOrDefault ["garrisonWatchDir", -1];
        if (_old < 0 || {(abs ((_dir - _old + 540) % 360 - 180)) > 45}) then {
            _rec set ["garrisonWatchDir", _dir];
            if (_vehicles isNotEqualTo []) then {[_vehicles, "doWatch", _threatPos] call AIC_fnc_do};
            if (_infPlaced) then {
                private _watchFoot = (units _group) select {alive _x && {isNull objectParent _x} && {!(_x getVariable ["AIC_sentry", false])}};
                [_watchFoot, _threatPos] call AIC_fnc_lookOut;
            };
        };
    };
    true
};

// --- the vehicles: stop each at its post ---------------------------------------------------
private _moving = 0;
private _inPark = (_rec getOrDefault ["inPark", false]) isEqualTo true;
private _objective = _rec getOrDefault ["objective", ""];
(_rec getOrDefault ["parkMoves", ["", 0]]) params ["_movedAt", "_moves"];
if (_movedAt isNotEqualTo _objective) then {_moves = 0};
private _giveUp = [];
{
    private _v = _x;
    if (_v getVariable ["AIC_vehPosted", false]) then {continue};
    // (waits for mines to be cleared: AIC_fnc_mineHold)
    if (!isNil {_v getVariable "AIC_mineHeld"}) then {_rec set ["garrisonTime", time]; _moving = _moving + 1; continue};
    (_v getVariable "AIC_vehPost") params ["_p", "_dir"];
    private _d = _v distance2D _p;
    private _spd = abs (speed _v);
    // at its post: on the spot and slowing down (a car driving through at
    // speed is not there yet), or halted within 3 x the post radius of it (2 x
    // of a parking place: from there it is put straight into it)
    private _there = (_d < AIC_VEHPOST_NEAR && {_spd < 8}) || {_d < (([3, 2] select _inPark) * AIC_VEHPOST_NEAR) && {_spd < 0.5}};
    private _stopped = _spd < 0.5;
    private _retried = _v getVariable ["AIC_vehPostRetry", false];
    // how long it has not moved (on a busy server a route can take a minute)
    private _still = _v getVariable ["AIC_vehStill", []];
    if (_still isEqualTo [] || {(_v distance2D (_still select 0)) > 3}) then {
        _still = [getPosATL _v, time];
        _v setVariable ["AIC_vehStill", _still];
    };
    private _stillFor = time - (_still select 1);
    if (!_there && {_stopped} && {_age > 30} && {!_retried} && {_age < AIC_VEHPOST_TIMEOUT}) then {
        // stopped short (a blocked lane, a move the driver gave up on): once
        // more, out of the formation (doStop) so the leader's hold does not pull it back
        _v setVariable ["AIC_vehPostRetry", true];
        if (_v isNotEqualTo _leaderVeh) then {
            private _crewStop = (crew _v) select {alive _x && {(group _x) isEqualTo _group} && {!isPlayer _x}};
            if (_crewStop isNotEqualTo []) then {[_crewStop, "doStop"] call AIC_fnc_do};
        };
        [_v, "doMove", _p] call AIC_fnc_do;
        _moving = _moving + 1;
        continue;
    };
    if (_inPark && {!_there} && {_stopped} && {_retried} && {_age > 90} && {_stillFor > 50} && {_moves < 2} && {_d > (2 * AIC_VEHPOST_NEAR)}) then {
        _giveUp pushBack _v;
        _moving = _moving + 1;
        continue;
    };
    if (_there || {_stopped && {_retried} && {_age > 90} && {_stillFor > 50} && {!_inPark || {_moves >= 2} || {_age > 200}}} || {_age > AIC_VEHPOST_TIMEOUT && {_d < 300 || {_spd < 2} || {_age > (AIC_VEHPOST_TIMEOUT * 2)}}}) then {
        // the leader's vehicle holds by its waypoint; the others' crews are
        // stopped (doStop takes men) and the driver's movement switched off,
        // so the vehicle neither circles round the spot its move ended at
        // nor drifts back into formation (AIC_fnc_vehiclePostWatch does the
        // same the second a vehicle reaches its post; AIC_fnc_clearWaypoints
        // and AIC_fnc_garrisonPath let it go)
        // (a parked leader's vehicle is held too: the engine sends fuel and
        // ammunition trucks off by itself to vehicles that need them)
        if (_v isNotEqualTo _leaderVeh || {_inPark && {_there} && {!_hasThreat}}) then {
            [_v, _group] call AIC_fnc_holdVehicle;
        };
        [_v, "doWatch", if (_hasThreat) then {_threatPos} else {_p getPos [300, _dir]}] call AIC_fnc_do;
        if (!_hasThreat) then {[_v, "engineOn", false] call AIC_fnc_do};
        _v setVariable ["AIC_vehPosted", true];
        _v setVariable ["AIC_vehPostRetry", nil];
        [_cmd, _rec, _v] call AIC_fnc_vehPostLog;
    } else {
        _moving = _moving + 1;
    };
} forEach _vehicles;
if (_giveUp isNotEqualTo []) exitWith {
    private _objRec = [_cmd, _objective] call AIC_fnc_getObjective;
    private _claims = _objRec getOrDefault ["parkClaims", createHashMap];
    private _bad = _objRec getOrDefault ["parkBad", []];
    _objRec set ["parkBad", _bad];
    {
        if (((_claims get _x) select 0) in _giveUp) then {
            _claims deleteAt _x;
            _bad pushBackUnique _x;
        };
    } forEach (keys _claims);
    _rec set ["parkMoves", [_objective, _moves + 1]];
    ["parking: %1 of group %2 cannot get to its place at '%3', another one", [count _giveUp, groupId _group, _objRec getOrDefault ["name", ""]]] call AIC_fnc_log;
    [_cmd, _group, "DEFEND", _objRec getOrDefault ["pos", _rec getOrDefault ["taskPos", []]], _objective, true] call AIC_fnc_issueOrder;
    false
};
if (_moving > 0) exitWith {
    // re-spawn the watcher if an engagement / HC handover cleared it before all posts settled
    if (
        _age < AIC_VEHPOST_TIMEOUT
        && {!(_group getVariable ["AIC_vehWatch", false])}
        && {(_vehicles findIf {_x isNotEqualTo _leaderVeh && {!(_x getVariable ["AIC_vehPosted", false])}}) >= 0}
    ) then {
        private _watchId = (_group getVariable ["AIC_vehWatchId", 0]) + 1;
        _group setVariable ["AIC_vehWatchId", _watchId];
        _group setVariable ["AIC_vehWatch", true];
        [_group, _token, _threatPos, _watchId] spawn AIC_fnc_vehiclePostWatch;
    };
    false
};

// --- the men in cargo get out and take positions round the leader's post --------------------
private _post0 = _group getVariable ["AIC_vehPost0", []];
private _post = switch (true) do {
    case (_post0 isEqualType [] && {count _post0 >= 2} && {(_post0 select 1) isEqualTo _token}): {_post0 select 0};
    case (!isNull _leaderVeh && {(_leaderVeh getVariable ["AIC_vehPost", []]) isNotEqualTo []}): {(_leaderVeh getVariable "AIC_vehPost") select 0};
    case (_vehicles isNotEqualTo []): {((_vehicles select 0) getVariable ["AIC_vehPost", [getPosATL _leader]]) select 0};
    default {getPosATL _leader};
};
if !("vehDismountTime" in _rec) then {
    private _out = [];
    {
        private _v = objectParent _x;
        if (alive _x && {!isNull _v} && {_v in _vehicles} && {(_v getCargoIndex _x) >= 0} && {!isPlayer _x}) then {
            _x setVariable ["AIC_dismounted", _v];
            _out pushBack _x;
        };
    } forEach (units _group);
    if (_out isNotEqualTo []) then {
        [_out, "batch", [["unassignVehicle"], ["orderGetIn", false]]] call AIC_fnc_do;
        [_out, "doGetOut"] call AIC_fnc_do;
        ["garrison: group %1 dismounts %2 men at its post", [groupId _group, count _out]] call AIC_fnc_log;
    };
    _rec set ["vehDismountTime", time];
    // keep -1 until garrisonDone so posted vehicles turn to any threat on the next cycle
    _rec set ["garrisonWatchDir", -1];
};
// (they need a moment to climb out; a man still aboard after that is told
// again, for up to AIC_VEHPOST_OUT_MAX s, then he rides along as crew)
private _sinceOut = time - (_rec getOrDefault ["vehDismountTime", time]);
if (_sinceOut < 8) exitWith {false};
private _stillIn = (units _group) select {
    alive _x && {!isNull objectParent _x} && {(objectParent _x) isEqualTo (_x getVariable ["AIC_dismounted", objNull])}
};
if (_stillIn isNotEqualTo []) then {
    if (_sinceOut < AIC_VEHPOST_OUT_MAX) exitWith {
        [_stillIn, "doGetOut"] call AIC_fnc_do;
    };
    {_x setVariable ["AIC_dismounted", nil]} forEach _stillIn;
};
if (_stillIn isNotEqualTo [] && {_sinceOut < AIC_VEHPOST_OUT_MAX}) exitWith {false};

private _onFoot = (units _group) select {alive _x && {isNull objectParent _x} && {!isPlayer _x}};
if (_onFoot isEqualTo []) exitWith {
    _rec set ["garrisonDone", true];
    true
};
if !((_rec getOrDefault ["vehInfPlaced", false]) isEqualTo true) exitWith {
    // positions once (buildings and cover near the post; no static weapons: the
    // vehicles are the guns here); AIC_fnc_monitorGarrison settles them
    _rec set ["vehInfPlaced", true];
    _rec set ["garrisonTime", time];
    private _sent = [_group, _post, AIC_VEHPOST_INF_RADIUS, _threatPos, false, _sector] call AIC_fnc_garrisonBuildings;
    if (_sent == 0) then {_rec set ["garrisonDone", true]} else {[_group] spawn AIC_fnc_postWatch};
    _sent == 0
};
private _infDone = [_group, _rec, _post, AIC_VEHPOST_INF_RADIUS, _threatPos, false, _sector, _holdPath] call AIC_fnc_monitorGarrison;
if (_infDone) then {_rec set ["garrisonWatchDir", -1]};
_infDone
