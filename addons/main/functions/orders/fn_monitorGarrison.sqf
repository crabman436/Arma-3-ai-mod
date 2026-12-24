/*
 * Name: AIC_fnc_monitorGarrison
 * Description:
 *   Drives the building occupation of an infantry DEFEND group from the
 *   commander cycle (called by AIC_fnc_monitorOrders for every awake INF
 *   group with task DEFEND), so no scheduled script has to wait for it.
 *   Garrison state lives in the group record and is valid only while the
 *   record's "garrisonToken" equals the group variable "AIC_orderToken"
 *   (AIC_fnc_clearWaypoints increments the token, AIC_fnc_issueOrder resets
 *   the keys, so every new order starts over):
 *     - not garrisoned yet: once the leader is within (radius * 0.5) max 50
 *       plus 30 m of the centre (the MOVE of AIC_fnc_orderDefend ends up to
 *       0.4 radius out with a 25 m completion radius, so the leader may halt
 *       a little past the half-way mark), AIC_fnc_garrisonBuildings hands out positions (static
 *       weapons, buildings, perimeter); "garrisonToken", "garrisonTime"
 *       (time) and "garrisonDone" (true when nobody was sent) are set.
 *     - garrisoned: every unit that reached its position (1.2 m, or 3 m and its move is over)
 *       is stopped there (doStop, by AIC_fnc_postWatch the moment it gets
 *       there; the leader is only stopped when posted as
 *       a sentry or inside a building, otherwise he keeps his HOLD
 *       waypoint), takes its stance (setUnitPos: "UP" in a building,
 *       "MIDDLE" on the perimeter) and watches the threat, or outwards
 *       without one, a man in a building out of the side he sees out of
 *       (AIC_fnc_lookOut). A unit whose move ended short of its spot
 *       (unitReady away from it: a door the engine gave up on, a blocked
 *       path) is sent once more (unit variable "AIC_garrisonRetry"); the
 *       second time, or "garrisonWalk" s after "garrisonTime", it is stopped where it
 *       is, crouched ("MIDDLE": nobody stands in the street), watching like
 *       the others. Gunners that have not reached their gun are left alone
 *       until the timeout. Whoever falls unconscious on his way keeps his
 *       post. When no unit is left to place, "garrisonDone" = true.
 *     - done: when the threat moves more than 45 degrees away from the
 *       direction the garrison watches ("garrisonWatchDir"), everybody on
 *       foot turns to it. Once it has been calm for AIC_PATH_CALM s, whoever
 *       is not at his spot any more (a fight, a wounded man carried off, a
 *       dressing station) is sent back to it.
 *   AIC_fnc_dynSimCycle parks an INF DEFEND group only once its garrison
 *   is done, so units never freeze halfway to their positions.
 *
 * Parameters:
 *   0: GROUP   - infantry group
 *   1: HASHMAP - its group record
 *   2: ARRAY   - DEFEND centre (record "taskPos")
 *   3: NUMBER  - (optional) defended radius, default 150 (clamped to 30..200)
 *   4: ARRAY   - (optional) position of the nearest threat, default [] (none)
 *   5: BOOL    - (optional) man static weapons, default true
 *   6: NUMBER  - (optional) the group's sector (bearing), -1 none, default -1
 *   7: BOOL    - (optional) hold the pathfinding of placed men
 *                (AIC_fnc_garrisonPath), default true
 *
 * Returns:
 *   BOOL - true when the garrison is done (all units placed or timed out)
 *
 * Example:
 *   [_group, _rec, _rec get "taskPos", 300] call AIC_fnc_monitorGarrison;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]],
    ["_center", [], [[]]],
    ["_radius", 150, [0]],
    ["_threatPos", [], [[]]],
    ["_manStatics", true, [true]],
    ["_sector", -1, [0]],
    ["_holdPath", true, [true]]
];

if (isNull _group || {count _rec == 0} || {count _center < 2}) exitWith {false};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};

private _token = _group getVariable ["AIC_orderToken", 0];
private _valid = (_rec getOrDefault ["garrisonToken", -1]) isEqualTo _token;
private _hasThreat = count _threatPos >= 2;
if (_valid && {(_rec getOrDefault ["garrisonDone", false]) isEqualTo true}) exitWith {
    // calm again after a fight: the men still at their spot are held again
    // (AIC_fnc_garrisonPath; whoever moved keeps his pathfinding)
    if (_holdPath && {(time - (_rec getOrDefault ["lastEngaged", -1e6])) > AIC_PATH_CALM}) then {
        private _back = (units _group) select {
            alive _x && {!(_x getVariable ["AIC_pathOff", false])} && {!(_x getVariable ["AIC_helping", false])}
            && {private _s = _x getVariable ["AIC_garrisonSpot", []]; _s isNotEqualTo [] && {((ASLToAGL getPosASL _x) distance _s) < 3}}
        };
        if (_back isNotEqualTo []) then {[_group, false, _back] call AIC_fnc_garrisonPath};
    };
    // whoever left his spot for the fight goes back to it; if he does not get
    // there he stays where he ends up, without a spot. (Not a leader with a HOLD
    // waypoint instead of a post, who would walk off again; not to a spot of an
    // order long gone, which a man treated elsewhere may still have)
    private _strays = [];
    if ((time - (_rec getOrDefault ["lastEngaged", -1e6])) > AIC_PATH_CALM) then {
        _strays = (units _group) select {
            alive _x && {!isPlayer _x} && {isNull objectParent _x} && {(_x getVariable ["AIC_down", -1]) < 0} && {(lifeState _x) isNotEqualTo "INCAPACITATED"} && {!captive _x} && {!(_x getVariable ["AIC_helping", false])}
            && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
            && {_x isNotEqualTo _leader || {_x getVariable ["AIC_sentry", false]} || {(_x getVariable ["AIC_buildingPos", []]) isNotEqualTo []}}
            && {private _s = _x getVariable ["AIC_garrisonSpot", []]; _s isNotEqualTo [] && {((ASLToAGL getPosASL _x) distance _s) >= 4} && {(_s distance2D _center) < 1.2 * _radius + 150}}
        };
    };
    if (_strays isNotEqualTo []) exitWith {
        [_group, true, [], true] call AIC_fnc_garrisonPath;
        private _far = 0;
        {
            private _man = _x;
            private _spot = _man getVariable "AIC_garrisonSpot";
            _far = _far max (_man distance2D _spot);
            {_man setVariable _x} forEach [["AIC_garrisonPos", _spot], ["AIC_garrisonSpot", nil], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]];
            [_man, "doMove", _spot] call AIC_fnc_do;
        } forEach _strays;
        {_rec set _x} forEach [["garrisonDone", false], ["garrisonTime", time], ["garrisonWalk", 90 + _far]];
        [_group] spawn AIC_fnc_postWatch;
        ["garrison: %1 men of %2 go back to their positions", [count _strays, groupId _group]] call AIC_fnc_log;
        false
    };
    // already in place: follow the threat around the town
    if (_hasThreat) then {
        private _dir = _center getDir _threatPos;
        private _old = _rec getOrDefault ["garrisonWatchDir", -1];
        if (_old < 0 || {(abs ((_dir - _old + 540) % 360 - 180)) > 45}) then {
            _rec set ["garrisonWatchDir", _dir];
            private _watch = (units _group) select {alive _x && {isNull objectParent _x} && {!(_x getVariable ["AIC_sentry", false])}};
            [_watch, _threatPos] call AIC_fnc_lookOut;
        };
    };
    true
};

// --- not garrisoned for this order yet: wait for the leader to arrive
if (!_valid) exitWith {
    _radius = (_radius min 200) max 30;
    private _done = false;
    // a squad on foot goes straight to its positions once it is near, instead
    // of gathering at the post first (not under fire: then it fights its way)
    private _early = _leader distance2D _center < (AIC_GARRISON_EARLY max _radius)
        && {(time - (_rec getOrDefault ["lastEngaged", -1e6])) > 30}
        && {((units _group) findIf {alive _x && {!isNull objectParent _x}}) < 0};
    // (also a leader that stopped short of that ring but near the place,
    // once the order is older than AIC_STUCK_TIMEOUT: it would wait forever)
    private _d = _leader distance2D _center;
    if (_early || {_d < (((_radius * 0.5) max 50) + 30)}
        || {_d < (_radius + 80) && {(time - (_rec getOrDefault ["taskTime", time])) > AIC_STUCK_TIMEOUT}}) then {
        private _sent = [_group, _center, _radius, _threatPos, _manStatics, _sector] call AIC_fnc_garrisonBuildings;
        _done = _sent == 0;
        _rec set ["garrisonToken", _token];
        _rec set ["garrisonTime", time];
        // time to walk there: a position lies up to the radius beyond the
        // post, and a man walks 1.5 m/s round the houses (whoever runs out
        // of time is halted in the open)
        _rec set ["garrisonWalk", 90 + _d + _radius];
        _rec set ["garrisonDone", _done];
        if (!_done) then {[_group] spawn AIC_fnc_postWatch};
    };
    _done
};

// --- garrisoned: stop units at their positions, give up once the time to walk
// there is over
private _age = time - (_rec getOrDefault ["garrisonTime", time]);
// (whoever was given another position on the way, AIC_fnc_nextPost, has a second walk)
private _moves = 0;
{_moves = _moves + (_x getVariable ["AIC_garrisonMoves", 0])} forEach (units _group);
if (_moves > (_rec getOrDefault ["garrisonMoves", 0])) then {_rec set ["garrisonWalk", (_rec getOrDefault ["garrisonWalk", 120]) max (_age + 90)]};
_rec set ["garrisonMoves", _moves];
private _timedOut = _age > (_rec getOrDefault ["garrisonWalk", 120]);
private _atSpot = [];
private _unassign = [];
private _stopUnits = [];
private _stanceByMode = createHashMap;
private _watchThreat = [];
private _watchOut = [];
{
    private _bp = _x getVariable ["AIC_garrisonPos", []];
    // (busy with a wounded man, AIC_fnc_treatMan: he goes on when that is over)
    if (_bp isNotEqualTo [] && {!(_x getVariable ["AIC_helping", false])}) then {
        private _gun = _x getVariable ["AIC_gunnerOf", objNull];
        if (!isNull _gun && {alive _gun} && {(gunner _gun) in [objNull, _x]} && {!_timedOut || {!isNull objectParent _x}}) then {
            // gunner: done once seated; a slow one keeps walking to his gun until timeout
            if (!isNull objectParent _x) then {_x setVariable ["AIC_garrisonPos", nil]};
        } else {
            if (!isNull _gun) then {
                // gun was destroyed, taken by someone else, or unreachable before timeout: release him to settle on foot
                if ((_gun getVariable ["AIC_gunner", objNull]) isEqualTo _x) then {_gun setVariable ["AIC_gunner", nil]};
                _x setVariable ["AIC_gunnerOf", nil];
                if ((_x getVariable ["AIC_buildingPos", []]) isEqualTo [] && {(_x getVariable ["AIC_garrisonStance", ""]) isEqualTo ""}) then {
                    _x setVariable ["AIC_garrisonStance", "MIDDLE"];
                };
                _unassign pushBack _x;
            };
            // unitReady knows only local units: one on a headless client is
            // "ready" once it stands still (wait past RPC arrival at t=0); one
            // halted by AIC_fnc_postWatch never is
            private _ready = (_x getVariable ["AIC_garrisonHalt", []]) isEqualTo _bp
                || {if (local _x) then {unitReady _x} else {_age > 5 && {(abs (speed _x)) < 0.5}}};
            // (on his way to the door he passes below his window: not there yet)
            private _off = (ASLToAGL getPosASL _x) distance _bp;
            private _there = _off < 1.2 || {_off < 3 && {_ready || {_timedOut}}};
            // (out cold short of it: the squad does not wait for him, but the post stays
            // his. Awake again he is one who has left his spot, above)
            if (!_there && {_ready || {_timedOut}} && {isNull _gun} && {(lifeState _x) isEqualTo "INCAPACITATED"}) then {
                private _man = _x;
                {_man setVariable _x} forEach [["AIC_garrisonPos", nil], ["AIC_garrisonSpot", _bp], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]];
                continue;
            };
            // a man caught on something never gets "ready": standing still for
            // AIC_GARRISON_STILL s counts as the end of his move
            if (!_ready && {!_there} && {_age > AIC_GARRISON_STUCK_AFTER}) then {
                private _still = _x getVariable ["AIC_garrisonStill", []];
                if (_still isEqualTo [] || {((_still select 0) distance (getPosASL _x)) > 2}) then {
                    _x setVariable ["AIC_garrisonStill", [getPosASL _x, time]];
                } else {
                    if ((time - (_still select 1)) > AIC_GARRISON_STILL) then {
                        _ready = true;
                        _x setVariable ["AIC_garrisonStill", nil];
                    };
                };
            };
            if (_ready && {!_there} && {!_timedOut} && {!(_x getVariable ["AIC_garrisonRetry", false])}) then {
                // the move ended short of the spot (a door the engine gave up
                // on, a blocked path): once more before it settles for the open
                _x setVariable ["AIC_garrisonRetry", true];
                _x setVariable ["AIC_garrisonHalt", nil];
                [_x, "doMove", _bp] call AIC_fnc_do;
            } else {
                if (_there || {_ready} || {_timedOut}) then {
                    private _isSentry = _x getVariable ["AIC_sentry", false];
                    if (_x != _leader || {_isSentry} || {(_x getVariable ["AIC_buildingPos", []]) isNotEqualTo []}) then {
                        _stopUnits pushBack _x;
                    };
                    // at its spot: the stance it was given (UP in a window);
                    // short of it, in the open: crouched, not standing in the street
                    private _stance = if (_there) then {_x getVariable ["AIC_garrisonStance", "UP"]} else {"MIDDLE"};
                    private _sList = _stanceByMode get _stance;
                    if (isNil "_sList") then {
                        _stanceByMode set [_stance, [_x]];
                    } else {
                        _sList pushBack _x;
                    };
                    if (_hasThreat && {!_isSentry}) then {
                        _watchThreat pushBack _x;
                    } else {
                        _watchOut pushBack _x;
                    };
                    _x setVariable ["AIC_garrisonPos", nil];
                    _x setVariable ["AIC_garrisonRetry", nil];
                    _x setVariable ["AIC_garrisonStill", nil];
                    // at his spot: nowhere to walk (AIC_fnc_garrisonPath)
                    if (_there) then {
                        _x setVariable ["AIC_garrisonSpot", _bp];
                        _atSpot pushBack _x;
                    };
                };
            };
        };
    };
} forEach ((units _group) select {alive _x});
if (_unassign isNotEqualTo []) then {
    [_unassign, "batch", [["unassignVehicle"], ["orderGetIn", false]]] call AIC_fnc_do;
};
if (_stopUnits isNotEqualTo []) then {
    [_stopUnits, "doStop"] call AIC_fnc_do;
};
{
    [_y, "batch", [["setUnitPos", _x]]] call AIC_fnc_do;
} forEach _stanceByMode;
[_watchThreat, _threatPos] call AIC_fnc_lookOut;
[_watchOut, [], _center] call AIC_fnc_lookOut;
// (not while the group is engaged: then it may need to move)
if (_holdPath && {_atSpot isNotEqualTo []} && {(time - (_rec getOrDefault ["lastEngaged", -1e6])) > AIC_PATH_CALM}) then {
    [_group, false, _atSpot] call AIC_fnc_garrisonPath;
};
_rec set ["garrisonWatchDir", if (_hasThreat) then {_center getDir _threatPos} else {-1}];

private _done = ((units _group) findIf {alive _x && {(_x getVariable ["AIC_garrisonPos", []]) isNotEqualTo []}}) < 0;
_rec set ["garrisonDone", _done];
// (men sent somewhere else since, or on their second try)
if (!_done) then {[_group] spawn AIC_fnc_postWatch};
_done
