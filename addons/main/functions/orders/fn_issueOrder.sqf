/*
 * Name: AIC_fnc_issueOrder
 * Description:
 *   Central order dispatcher. Gives a group under a commander a task,
 *   creates the matching waypoints through the order functions and
 *   updates the group record in the commander's "groupData"
 *   ("task", "taskPos", "taskTime", "objective", plus the stuck-detection
 *   keys "lastPos" / "lastMoveTime").
 *   The order is skipped when the same task for the same objective is
 *   already active (for orders without objective: same task and taskPos
 *   within 400 m for ATTACK/REINFORCE, 50 m for the other tasks), unless
 *   _force is true.
 *   Task -> function:
 *     "ATTACK"    -> ground groups at an objective: AIC_fnc_orderAssault
 *                    (a staged assault, AIC_fnc_assaultFor); otherwise
 *                    AIC_fnc_orderAttack (radius = objective radius). A
 *                    group whose leader is already inside the objective
 *                    radius fights where it is (AIC_fnc_orderAttack): it
 *                    is never sent out to an assembly area
 *     "DEFEND"    -> AIC_fnc_orderDefend    (radius = objective radius, max 200).
 *                    Infantry gets a sector of the objective
 *                    ("defendSector"): the slice the other defenders cover
 *                    least, read from the objective's "sectors" map
 *                    (hashValue group -> [group, bearing], stale entries
 *                    dropped on read). The sector is kept while the group
 *                    goes on defending the same objective, and chosen anew
 *                    when it comes from another task or another defender
 *                    holds a sector within AIC_SECTOR_MIN_GAP degrees.
 *     "PATROL"    -> AIC_fnc_orderPatrol    (radius = objective radius, or
 *                                            setting "objectiveRadius")
 *     "RETREAT"   -> AIC_fnc_orderRetreat   (empty pos -> commander "hq"),
 *                    away from the nearest known threat first (within
 *                    AIC_THREAT_RADIUS of the leader) unless the caller
 *                    handed one over in the group variable "AIC_retreatFrom"
 *     "REINFORCE" -> AIC_fnc_orderReinforce
 *     "SUPPORT"   -> air: SAD over pos then LOITER near HQ;
 *                    ground: AIC_fnc_orderReinforce
 *     "RTB"       -> AIC_fnc_orderRetreat (a transport going home after a
 *                    drop; empty pos -> its "home" objective, then "hq")
 *     "RECON"     -> AIC_fnc_orderRecon     (radius = objective radius):
 *                    watch the objective from an overwatch point. Record
 *                    "reconStart" is the time the job began (kept when the
 *                    same job is re-issued, e.g. by stuck detection) and
 *                    "reconLimit" the s after it within which the scout must
 *                    reach its point (AIC_RECON_TIMEOUT + AIC_RECON_TIME_PER_M
 *                    per m from the leader to the objective), for
 *                    AIC_fnc_monitorOrders' timeout
 *     "IDLE"      -> clears waypoints, group holds in place
 *     "TRANSPORT" / "TRANSPORTED" -> only with force: re-runs
 *                    AIC_fnc_orderTransport for the pair stored in the
 *                    record ("transport" partner, cargo "final" order)
 *   A group told to hold (group variable "AIC_hold") stays at its post: any
 *   ATTACK, DEFEND, PATROL, REINFORCE or RECON becomes DEFEND there, without an
 *   objective (AIC_fnc_holdPost; not while it is broken or badly weakened).
 *   Empty/invalid position falls back to: objective position, then (for
 *   RTB) the group's "home" objective, then (for RETREAT/DEFEND/RTB) the
 *   HQ, then the leader's position.
 *
 *   A group on "RECON" is not re-ordered while the job runs (like a
 *   transport ride, it is followed by AIC_fnc_monitorOrders, which ends
 *   it): any order but a RETREAT is skipped unless _force is true.
 *
 *   Logistics:
 *     - Groups whose current task is "TRANSPORT" or "TRANSPORTED" are
 *       managed by AIC_fnc_transportCycle: any order to them is skipped
 *       unless _force is true. A forced order ends the pairing (cargo units
 *       leave the transport vehicle, a transport's helipads are deleted,
 *       "transport" / "final" are cleared).
 *     - An ATTACK on an objective the side owns becomes DEFEND.
 *     - Before dispatching, the group is woken (AIC_fnc_setGroupSim false).
 *       Skipped (identical) orders do not wake it, so parked garrisons
 *       that keep their order stay parked.
 *     - A group whose members mostly sit in a vehicle driven by another
 *       commanded group (a squad placed in a helicopter, split off by
 *       AIC_fnc_splitPassengers): a far ATTACK / REINFORCE / DEFEND order
 *       becomes a ride with that very vehicle (AIC_fnc_orderTransport, the
 *       ride starts in the vehicle; never with a quick-reaction force's
 *       vehicle, record "role" "QRF"), any other order dismounts the group
 *       (AIC_fnc_dismountCarrier, repeated by AIC_fnc_monitorOrders).
 *     - INF groups ordered to ATTACK / REINFORCE / DEFEND farther than
 *       "transportMinDistance" (setting "useTransport" on, group not
 *       already TRANSPORTED, at least half of it on foot, no ride aborted
 *       for it in the last 600 s - record "rideAbortTime" - not engaged in
 *       the last 60 s, no enemy within AIC_PICKUP_DANGER_RADIUS) look for a ride
 *       with AIC_fnc_findTransport. If AIC_fnc_orderTransport succeeds the
 *       function returns true without dispatching: the record now holds
 *       task "TRANSPORTED" (taskPos = target, objective = objective id,
 *       "final" = this order), so the same plan entry next cycle is
 *       skipped as externally managed. A group no single vehicle fits is
 *       split into teams first, if each team gets its own vehicle
 *       (AIC_fnc_splitForRide). Before any of that, a trip longer than
 *       "airliftDistance" or over water between two held airfields puts the
 *       squad on a transport plane (AIC_fnc_airliftFor), several squads per
 *       plane.
 *     - With setting "walkFirst" the squad does not wait for a truck that is not
 *       beside it: it sets off on foot and the truck drives after it
 *       (AIC_fnc_sendAfter, AIC_fnc_meetCycle).
 *     - Without that setting an unforced ATTACK of an INF group that found no ride can wait for a
 *       vehicle that is out (AIC_fnc_waitForRide): the order is queued again,
 *       the group keeps its current task and the function returns true.
 *     - An unforced ATTACK of a group on foot or with its own vehicle that
 *       would be there long before the others waits the same way
 *       (AIC_fnc_setOutLater, setting "arriveTogether").
 *     - With nothing to wait for either a tank with seats takes it (setting
 *       "armourPairs"; otherwise tanks are among the first choices).
 *     - A squad that got off in front of an enemy place (AIC_fnc_safeRoads,
 *       record "roadWalk") walks the rest of the way to the same goal: no
 *       ride for AIC_ROAD_FOOT s, it would only take it past the enemy.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group to order
 *   2: STRING  - task
 *   3: ARRAY   - target position ([] allowed, see above)
 *   4: STRING  - (optional) objective id, default ""
 *   5: BOOL    - (optional) force re-issue even if identical, default false
 *
 * Returns:
 *   BOOL - true if the order was issued (also when it became a transport
 *          ride), false if skipped/invalid
 *
 * Example:
 *   [_cmd, _grp, "ATTACK", _obj get "pos", _obj get "id"] call AIC_fnc_issueOrder;
 */

#include "\z\aic\addons\main\script_component.hpp"

// in one frame: a script of its own that leads a group (AIC_fnc_ambushWatch and
// the like) must not order it while the cycle's order is half done, or the
// record says one thing and the waypoints another
if (canSuspend) exitWith {
    private _args = _this;
    private _done = false;
    isNil {
        _done = _args call AIC_fnc_issueOrder;
        true
    };
    _done
};

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_task", "", [""]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]],
    ["_force", false, [false]]
];

if (!isServer) exitWith {false};
if (count _cmd == 0 || {isNull _group} || {_task isEqualTo ""}) exitWith {false};
private _leader = [_group, true] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};

_task = toUpperANSI _task;
if !(_task in ["IDLE", "ATTACK", "DEFEND", "PATROL", "RETREAT", "REINFORCE", "SUPPORT", "RTB", "TRANSPORT", "TRANSPORTED", "RECON"]) exitWith {
    ["issueOrder: unknown task '%1' for group %2", [_task, groupId _group]] call AIC_fnc_log;
    false
};

// --- Group record ------------------------------------------------------------
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then {
    _groupData = createHashMap;
    _cmd set ["groupData", _groupData];
};
private _key = hashValue _group;
private _record = _groupData getOrDefault [_key, createHashMap];
if (count _record == 0) then {
    // Not registered yet (should be rare) - create a complete record
    _record = [_group, _cmd] call AIC_fnc_newGroupRecord;
    _groupData set [_key, _record];
};
private _type = _record getOrDefault ["type", ""];
if !(_type isEqualType "") then { _type = ""; };
if (_type isEqualTo "") then {
    _type = [_group] call AIC_fnc_classifyGroup;
    _record set ["type", _type];
};

// --- Told to hold: it stays at its post -----------------------------------------
private _holdPost = if (_task in ["ATTACK", "DEFEND", "PATROL", "REINFORCE", "RECON"]) then {[_cmd, _group, _record] call AIC_fnc_holdPost} else {[]};
if (_holdPost isNotEqualTo []) then {
    _task = "DEFEND";
    _pos = _holdPost;
    _objective = "";
};

// --- Externally managed: transport rides --------------------------------------
private _curTask = _record getOrDefault ["task", "IDLE"];
if !(_curTask isEqualType "") then { _curTask = "IDLE"; };
if (!_force && {_curTask in ["TRANSPORT", "TRANSPORTED"]}) exitWith {
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["issueOrder: group %1 is %2, order %3 skipped (transport system owns it)", [groupId _group, _curTask, _task]] call AIC_fnc_log;
    };
    false
};
// --- Externally managed: a recon job (AIC_fnc_monitorOrders ends it) -----------
// or in ambush (AIC_fnc_ambushWatch), a feint (AIC_fnc_feintCycle), a rear guard (AIC_fnc_frontPostures)
// (a falling-back group may always retreat)
if (!_force && {_curTask in ["RECON", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"]} && {_task isNotEqualTo "RETREAT"}) exitWith {
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["issueOrder: group %1 is on %3, order %2 skipped", [groupId _group, _task, _curTask]] call AIC_fnc_log;
    };
    false
};

// --- Objective lookup --------------------------------------------------------
private _objRec = createHashMap;
if (_objective isNotEqualTo "") then {
    _objRec = [_cmd, _objective] call AIC_fnc_getObjective;
};
// ours by now (the ride arrived after the capture): the group holds it
if (_task == "ATTACK" && {count _objRec > 0} && {(_objRec getOrDefault ["owner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", civilian])}) then {_task = "DEFEND"};
private _defRadius = [_cmd, "objectiveRadius"] call AIC_fnc_getSetting;
private _radius = _objRec getOrDefault ["radius", _defRadius];
if !(_radius isEqualType 0) then { _radius = _defRadius; };

// --- Resolve target position --------------------------------------------------
private _hq = _cmd getOrDefault ["hq", []];
if (!(_hq isEqualType []) || {count _hq < 2}) then { _hq = []; };
private _fnc_validPos = {
    params [["_p", []]];
    _p isEqualType [] && {count _p >= 2} && {(_p select 0) isEqualType 0} && {(_p select 1) isEqualType 0}
};

if !([_pos] call _fnc_validPos) then {
    private _objPos = _objRec getOrDefault ["pos", []];
    private _homePos = [];
    if (_task == "RTB") then {
        private _home = _record getOrDefault ["home", ""];
        if (_home isEqualType "" && {_home isNotEqualTo ""}) then {
            _homePos = ([_cmd, _home] call AIC_fnc_getObjective) getOrDefault ["pos", []];
        };
    };
    _pos = switch (true) do {
        case ([_objPos] call _fnc_validPos): {_objPos};
        case ([_homePos] call _fnc_validPos): {_homePos};
        case (_task in ["RETREAT", "DEFEND", "RTB"] && {[_hq] call _fnc_validPos}): {_hq};
        default {getPosATL _leader};
    };
};
_pos = [_pos select 0, _pos select 1, 0];

// an assault's infantry is carried to its assembly area (or GO line of
// departure), not into the objective itself
private _fnc_rideDest = {
    params ["_g", "_t", "_p", "_o", "_r"];
    private _dest = +_p;
    if (_t != "ATTACK") exitWith {_dest};
    private _gRec = _groupData getOrDefault [hashValue _g, createHashMap];
    private _gType = _gRec getOrDefault ["type", ""];
    if !(_gType isEqualType "") then {_gType = ""};
    if (_gType != "INF") exitWith {_dest};
    private _gLeader = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _gLeader) exitWith {_dest};
    private _gObj = if (_o isNotEqualTo "") then {[_cmd, _o] call AIC_fnc_getObjective} else {createHashMap};
    private _inside = count _gObj > 0 && {((getPosATL _gLeader) distance2D _p) < _r};
    if (_inside) exitWith {_dest};
    private _a = [_cmd, _g, _p, _o] call AIC_fnc_assaultFor;
    private _stage = _a getOrDefault ["stage", []];
    // a place thought empty (no assembly area): the ride ends short of it, where
    // the squad sees who holds it before he can reach it
    if (count _a == 0 && {(_gObj getOrDefault ["walkIn", false]) isEqualTo true} && {([_cmd, "carefulWalkIns"] call AIC_fnc_getSetting) isEqualTo true}) then {
        private _off = (_r + AIC_UNSEEN_STANDOFF) min ((_gLeader distance2D _p) * 0.75);
        {
            private _q = _p getPos [_off, (_p getDir _gLeader) + _x];
            if (!surfaceIsWater _q) exitWith {_stage = [_q select 0, _q select 1, 0]};
        } forEach [0, 45, -45, 90, -90];
    };
    // an assault already going in: to its line of departure, on its side,
    // not back out to the assembly area
    if ((_a getOrDefault ["state", ""]) isEqualTo "GO") then {
        private _dir = _a getOrDefault ["dir", _p getDir _gLeader];
        if !(_dir isEqualType 0) then {_dir = _p getDir _gLeader};
        private _q = _p getPos [_r + 300, _dir];
        if (!surfaceIsWater _q) then {_stage = [_q select 0, _q select 1, 0]};
    };
    if (_stage isNotEqualTo []) then {_dest = +_stage};
    _dest
};

// --- Forced re-run of a transport ride ----------------------------------------
if (_task in ["TRANSPORT", "TRANSPORTED"]) exitWith {
    private _r = call {
        private _partner = _record getOrDefault ["transport", grpNull];
        if (!(_partner isEqualType grpNull) || {isNull _partner}) exitWith {
            ["issueOrder: %1 for group %2 needs a transport partner, none recorded", [_task, groupId _group]] call AIC_fnc_log;
            false
        };
        private _tGrp = if (_task == "TRANSPORT") then {_group} else {_partner};
        private _cGrp = if (_task == "TRANSPORT") then {_partner} else {_group};
        private _cRec = _groupData getOrDefault [hashValue _cGrp, createHashMap];
        private _final = _cRec getOrDefault ["final", createHashMap];
        if (!(_final isEqualType createHashMap) || {count _final == 0}) exitWith {
            ["issueOrder: %1 for group %2: cargo %3 has no final order", [_task, groupId _group, groupId _cGrp]] call AIC_fnc_log;
            false
        };
        private _fPos = _final getOrDefault ["pos", []];
        if !([_fPos] call _fnc_validPos) then { _fPos = _pos; };
        private _fTask = _final getOrDefault ["task", "DEFEND"];
        if !(_fTask isEqualType "") then { _fTask = "DEFEND"; };
        private _fObj = _final getOrDefault ["objective", ""];
        if !(_fObj isEqualType "") then { _fObj = ""; };
        private _fObjRec = if (_fObj isNotEqualTo "") then {[_cmd, _fObj] call AIC_fnc_getObjective} else {createHashMap};
        private _fRad = _fObjRec getOrDefault ["radius", _defRadius];
        if !(_fRad isEqualType 0) then { _fRad = _defRadius; };
        private _fDest = [_cGrp, _fTask, _fPos, _fObj, _fRad] call _fnc_rideDest;
        [_cmd, _tGrp, _cGrp, _fDest, _fTask, _fPos, _fObj] call AIC_fnc_orderTransport
    };
    if (isNil "_r" || {!(_r isEqualType true)}) then { _r = false; };
    _r
};

// --- Skip identical active orders --------------------------------------------
private _curObj = _record getOrDefault ["objective", ""];
private _curPos = _record getOrDefault ["taskPos", []];
if (!_force && {_curTask == _task}) then {
    private _same = if (_objective isNotEqualTo "") then {
        _curObj == _objective
    } else {
        // Objective-less orders: ATTACK/REINFORCE targets (e.g. counter-attacks
        // on a drifting threat-cluster centre) count as the same job within
        // 400 m - the same tolerance AIC_fnc_allocateForces uses. Fixed
        // points (HQ DEFEND/PATROL/RETREAT, SUPPORT) use 50 m.
        private _tol = if (_task in ["ATTACK", "REINFORCE"]) then {AIC_REISSUE_TOL_MOVING} else {AIC_REISSUE_TOL_FIXED};
        _curObj isEqualTo "" && {[_curPos] call _fnc_validPos} && {(_curPos distance2D _pos) < _tol}
    };
    if (_same) then { _task = "" };
};
if (_task isEqualTo "") exitWith {false};

// --- Too early: it would stand at the assembly area alone -----------------------
// (it stays at its post, parked if it is, and the order is queued again)
if (_task == "ATTACK" && {!_force} && {[_cmd, _group, _pos, _objective] call AIC_fnc_setOutLater}) exitWith {true};

// --- Wake the group (parked by dynamic simulation) ----------------------------
// (one that waits for a ride is asked again every AIC_WAVE_RETRY s: it stays
// parked until it walks, below, or rides: AIC_fnc_orderTransport wakes it)
private _asleep = !_force && {_task == "ATTACK"} && {"rideWait" in _record}
    && {(_record getOrDefault ["cache", []]) isEqualTo []} && {isNull objectParent _leader};
if (!_asleep) then {
    [_cmd, _group, false] call AIC_fnc_setGroupSim;
    // a crew that rests beside its vehicle first of all gets in
    [_group] call AIC_fnc_crewBack;
};

// --- A forced order ends a transport pairing ----------------------------------
private _clearedRide = false;
if (_curTask isEqualTo "TRANSPORTED") then {
    private _veh = _record getOrDefault ["transportVeh", objNull];
    // (a flying helicopter lands first unless still carrying another main cargo group)
    if (_veh isEqualType objNull) then {
        private _tGrp = _record getOrDefault ["transport", grpNull];
        private _tRec = if (_tGrp isEqualType grpNull && {!isNull _tGrp}) then {_groupData getOrDefault [hashValue _tGrp, createHashMap]} else {createHashMap};
        private _busyOther = (_tRec getOrDefault ["task", ""]) isEqualTo "TRANSPORT"
            && {(_tRec getOrDefault ["transport", grpNull]) isNotEqualTo _group};
        [_group, _veh, !_busyOther, true] call AIC_fnc_dismountCarrier;
    };
};
if (_curTask isEqualTo "TRANSPORT") then {
    [_record] call AIC_fnc_deleteHelipads;
    private _veh = _record getOrDefault ["transportVeh", objNull];
    if (_veh isEqualType objNull && {!isNull _veh} && {alive _veh} && {_veh isKindOf "Air"}) then { [_veh, "land", "NONE"] call AIC_fnc_do; };
};
if (_curTask in ["TRANSPORTED", "TRANSPORT"]) then {
    // off an airlift too (AIC_fnc_airliftCycle drops it from the lift) and drop stale ride state
    [_record] call AIC_fnc_clearRideFields;
    _clearedRide = true;
};

// --- Already inside the objective ------------------------------------------------
// (a garrison whose town became contested, attackers inside a town that
// flipped back): no assembly area, the group fights where it is
private _inside = _task == "ATTACK" && {count _objRec > 0}
    && {((getPosATL _leader) distance2D _pos) < _radius};

// --- Where a ride ends ---------------------------------------------------------
// an assault's troops are carried to its assembly area, not to the objective
private _rideDest = [_group, _task, _pos, _objective, _radius] call _fnc_rideDest;

// --- On foot from here: got off in front of an enemy place (AIC_fnc_safeRoads) ---
private _walks = false;
private _walk = _record getOrDefault ["roadWalk", []];
if (_walk isNotEqualTo []) then {
    _walk params ["_stop", "_to", "_toObj", "_since"];
    private _same = if (_objective isNotEqualTo "") then {_objective isEqualTo _toObj} else {(_to distance2D _pos) < AIC_ROAD_SAME};
    if (!_same || {(time - _since) > AIC_ROAD_FOOT}) exitWith {_record deleteAt "roadWalk"};
    // (not one whose ride ended long before that)
    _walks = ((getPosATL _leader) distance2D _pos) < (_stop distance2D _pos) + 300;
};

// --- Aboard another commanded group's vehicle ---------------------------------
// (a squad placed in a helicopter / truck, split off by AIC_fnc_splitPassengers)
private _rideAbort = _record getOrDefault ["rideAbortTime", -1e6];
if !(_rideAbort isEqualType 0) then { _rideAbort = -1e6; };
if (_curTask isNotEqualTo "TRANSPORTED") then {
    private _alive = (units _group) select {alive _x};
    private _carrier = objNull;
    private _aboard = 0;
    {
        private _v = objectParent _x;
        if (!isNull _v) then {
            private _n = { objectParent _x isEqualTo _v } count _alive;
            if (_n > _aboard) then { _aboard = _n; _carrier = _v; };
        };
    } forEach _alive;
    if (!isNull _carrier && { (_aboard * 2) >= count _alive }) then {
        private _drv = driver _carrier;
        private _cGrp = if (isNull _drv) then { grpNull } else { group _drv };
        private _cRec = if (isNull _cGrp) then { createHashMap } else { _groupData getOrDefault [hashValue _cGrp, createHashMap] };
        if (!(_cGrp isEqualTo _group) && { count _cRec > 0 } && { alive _drv }) then {
            private _far = ((getPosATL _leader) distance2D _pos) > ([_cmd, "transportMinDistance"] call AIC_fnc_getSetting);
            private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
            private _cBroken = _cRec getOrDefault ["brokenUntil", -1];
            private _cHome = _cRec getOrDefault ["home", ""];
            if !(_cHome isEqualType "") then { _cHome = ""; };
            private _cTransportOnly = (_cRec getOrDefault ["transportOnly", false]) isEqualTo true;
            private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
            if !(_garrisons isEqualType createHashMap) then { _garrisons = createHashMap; };
            private _cEngaged = _cRec getOrDefault ["lastEngaged", -1e6];
            private _gEngaged = _record getOrDefault ["lastEngaged", -1e6];
            private _isHeli = (_carrier isKindOf "Air") && { !(_carrier isKindOf "Plane") };
            private _rideOk = _task in ["ATTACK", "REINFORCE", "DEFEND"] && { _far } && { !_walks }
                && { ([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true }
                && { (time - _rideAbort) >= AIC_RIDE_ABORT_COOLDOWN }
                // (ARMOR: a squad the mission maker has put into a tank with seats rides on in it)
                && { (_cRec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR", "HELI"] }
                && { (_cRec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND", "PATROL"] }
                // a base's quick-reaction force and anti-air vehicles give no rides (as AIC_fnc_findTransport)
                && { (_cRec getOrDefault ["role", ""]) isNotEqualTo "QRF" }
                && { !((_cRec getOrDefault ["antiAir", false]) isEqualTo true) }
                && { !_useMorale || { !(_cBroken isEqualType 0) } || { _cBroken <= time } }
                && { _cTransportOnly || { (((_garrisons getOrDefault [_cHome, createHashMap]) getOrDefault ["threat", 0]) max 0) <= 0 } }
                && { !(_cEngaged isEqualType 0) || { (time - _cEngaged) >= 60 } }
                && { !(_gEngaged isEqualType 0) || { (time - _gEngaged) >= 60 } }
                && { ([_cmd, getPosATL _leader, AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }
                && { !_isHeli || { (([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true) && { [true] call AIC_fnc_flyingWeather } } }
                && { alive _carrier && { canMove _carrier } && { (locked _carrier) != 2 } }
                && { (fuel _carrier) >= ([AIC_RIDE_MIN_FUEL, AIC_RIDE_MIN_FUEL_AIR] select (_carrier isKindOf "Air")) }
                && { ([_carrier, _cGrp, _group] call AIC_fnc_freeSeats) >= count _alive }
                && { _cTransportOnly || { [_cmd, _cGrp] call AIC_fnc_canLeaveGarrison } };
            if (_rideOk) then {
                _cGrp setVariable ["AIC_transportVehicle", _carrier];
                private _r = [_cmd, _cGrp, _group, _rideDest, _task, _pos, _objective] call AIC_fnc_orderTransport;
                if (!isNil "_r" && {_r isEqualTo true}) then { _task = "TRANSPORTED"; };
            };
            if (_task isNotEqualTo "TRANSPORTED") then {
                // no ride: get out (AIC_fnc_monitorOrders repeats this until they are out)
                [_group, _carrier, (_cRec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT"] call AIC_fnc_dismountCarrier;
            };
        };
    };
};

// --- Long infantry moves: try to get a ride -----------------------------------
// (no new ride within 600 s of an aborted one: "rideAbortTime" is set by
// AIC_fnc_transportCycle, so a failing vehicle cannot cause abort/re-ride loops)
private _noRide = false; // it looked for one and there is none
_record deleteAt "rideLack";
private _told = "hiddenFirst" in _record;
_record deleteAt "hiddenFirst";
private _after = false; // it walks, and a truck drives after it if that is faster (AIC_fnc_sendAfter)
if (_type == "INF" && {_task in ["ATTACK", "REINFORCE", "DEFEND"]} && {_curTask isNotEqualTo "TRANSPORTED"} && {!_walks}
    && {(time - _rideAbort) >= AIC_RIDE_ABORT_COOLDOWN}
    && {([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true}) then {
    private _minDist = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;
    private _alive = (units _group) select {alive _x};
    private _mounted = {!isNull objectParent _x} count _alive;
    // nobody calls a vehicle into a firefight
    private _engaged = _record getOrDefault ["lastEngaged", -1e6];
    if (_alive isNotEqualTo [] && {(_mounted * 2) <= count _alive}
        && {((getPosATL _leader) distance2D _pos) > _minDist}
        && {!(_engaged isEqualType 0) || {(time - _engaged) > 60}}
        && {([_cmd, getPosATL _leader, AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo []}) then {
        // in view of a place the enemy holds nobody waits for a vehicle or gets in: on foot out of its
        // sight first (setting "hiddenPickup"), then AIC_fnc_ridesAhead asks again
        if ([_cmd, getPosATL _leader] call AIC_fnc_placeSees) exitWith {
            _record set ["hiddenFirst", true];
            if (!_told) then {
                ["%1: group %2 sets off on foot to '%3' from %4, in view of a place the enemy holds: no vehicle comes there", [
                    _cmd getOrDefault ["side", sideUnknown], groupId _group, _objective, mapGridPosition _leader
                ]] call AIC_fnc_log;
            };
        };
        // far, or over the water, between two held airfields: by plane (AIC_fnc_airliftFor)
        if ([_cmd, _group, _task, _pos, _objective] call AIC_fnc_airliftFor) exitWith { _task = "TRANSPORTED"; };
        // a helicopter ride another squad is just boarding near by, going the same way (AIC_fnc_joinRide)
        if ([_cmd, _group, _task, _pos, _objective] call AIC_fnc_joinRide) exitWith { _task = "TRANSPORTED"; };
        // (a vehicle that help for a place under attack could use is for that help, not for a squad that
        // moves to another place; one that a squad with a much longer way to its attack waits for is not for one
        // with a short way; and help does not wait for one that comes from too far away)
        private _yields = false;
        private _first = ([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true;
        private _helps = _first && {_task in ["REINFORCE", "DEFEND"]} && {[_cmd, _objective] call AIC_fnc_placeAttacked};
        private _others = _first && {!_force} && {!_helps};
        private _fnc_ride = {
            // (one that drives after it already, or after a squad beside it)
            private _g = [_cmd, _group, _pos, _objective] call AIC_fnc_meetTruck;
            if (!isNull _g) exitWith {_g};
            _g = [_cmd, _group, _pos] call AIC_fnc_findTransport;
            if (isNull _g || {!_others && {!_helps}}) exitWith {_g};
            private _v = _g getVariable ["AIC_transportVehicle", objNull];
            private _left = _leader distance2D _pos;
            private _his = if (_helps) then {[_v, _leader, _left] call AIC_fnc_rideFaster} else {
                (_task != "ATTACK" || {(([_cmd, _group, "", _v] call AIC_fnc_longerWay) select 0) < AIC_RIDES_LONGER * _left})
                    && {((([_cmd, _v] call AIC_fnc_helpWanted) select 0) findIf {(_x select 1) isNotEqualTo _key}) < 0}
            };
            if (_his) exitWith {_g};
            _g setVariable ["AIC_transportVehicle", nil];
            _yields = true;
            grpNull
        };
        private _tGrp = call _fnc_ride;
        // too big for any one vehicle: teams, if each gets a vehicle of its own
        if (isNull _tGrp && {!_yields} && {[_cmd, _group, _pos, _task, _objective] call AIC_fnc_splitForRide}) then {
            _tGrp = call _fnc_ride;
        };
        if (!isNil "_tGrp" && {_tGrp isEqualType grpNull} && {!isNull _tGrp}) then {
            _after = [_cmd, _tGrp, _group, _task, _pos, _objective, _rideDest] call AIC_fnc_sendAfter;
            if (_after) exitWith {};
            private _r = [_cmd, _tGrp, _group, _rideDest, _task, _pos, _objective] call AIC_fnc_orderTransport;
            if (!isNil "_r" && {_r isEqualTo true}) then { _task = "TRANSPORTED"; };
        } else {
            _noRide = !_yields;
        };
    };
};
// every vehicle is out: wait for one to come back when that is faster than
// walking (its order is queued again)
if (_task == "ATTACK" && {_type == "INF"} && {!_force} && {!_walks} && {!_after} && {!("hiddenFirst" in _record)} && {(time - _rideAbort) >= AIC_RIDE_ABORT_COOLDOWN}
    && {[_cmd, _group, _pos, _objective] call AIC_fnc_waitForRide}) exitWith {true};
_record deleteAt "rideWait";
// (a truck that drives after it for another order turns back: AIC_fnc_meetCycle)
private _meet = _record getOrDefault ["rideMeet", []];
if (_meet isNotEqualTo [] && {_task isNotEqualTo (_meet select 2) || {_objective isNotEqualTo (_meet select 4)} || {((_meet select 3) distance2D _pos) > AIC_ROAD_SAME}}) then {_record deleteAt "rideMeet"};
// nothing else can come: a tank with room for them
if (_noRide && {([_cmd, "armourPairs"] call AIC_fnc_getSetting) isEqualTo true}) then {
    private _tGrp = [_cmd, _group, _pos, -1, [], true] call AIC_fnc_findTransport;
    if (!isNull _tGrp && {([_cmd, _tGrp, _group, _rideDest, _task, _pos, _objective] call AIC_fnc_orderTransport) isEqualTo true}) then {_task = "TRANSPORTED"};
};
if (_asleep) then {[_cmd, _group, false] call AIC_fnc_setGroupSim};
if (_task isEqualTo "TRANSPORTED") exitWith {
    [_group, false] call AIC_fnc_setMarch;
    _record set ["staged", false];
    _record set ["overwatch", false];
    _record set ["overwatchPos", []];
    _record set ["assaultRole", ""];
    ["%1: group %2 rides with %3 to %4 obj '%5'", [
        _cmd getOrDefault ["side", sideUnknown], groupId _group,
        groupId (_record getOrDefault ["transport", grpNull]), _pos apply {round _x}, _objective
    ]] call AIC_fnc_log;
    true
};

// --- Dispatch ----------------------------------------------------------------
private _prevStaged = _record getOrDefault ["staged", false];
private _prevOverwatch = _record getOrDefault ["overwatch", false];
private _prevOverwatchPos = _record getOrDefault ["overwatchPos", []];
private _prevAssaultRole = _record getOrDefault ["assaultRole", ""];
_record set ["staged", false];
_record set ["overwatch", false];
_record set ["overwatchPos", []];
_record set ["assaultRole", ""];
// a new order ends any landing (only AIC_fnc_transportCycle lands at an LZ)
if (_type == "HELI") then {
    private _air = objectParent _leader;
    if (!isNull _air && {_air isKindOf "Air"}) then {
        [_air, "land", "NONE"] call AIC_fnc_do;
        // landed with the engine off after an RTB: the AI pilot does not start
        // it for new waypoints (as AIC_fnc_orderTransport does for rides)
        if (_task isNotEqualTo "IDLE" && {alive _air} && {!isEngineOn _air}) then {[_air, "engineOn", true] call AIC_fnc_do};
    };
};
private _ok = switch (_task) do {
    case "ATTACK": {
        // a flanking team goes through its point (AIC_fnc_splitForAttack), once
        private _via = _group getVariable ["AIC_attackVia", []];
        _group setVariable ["AIC_attackVia", nil];
        // objectives are taken by a staged assault, everything else directly
        private _assault = if (_type in ["INF", "MOTOR", "MECH", "ARMOR"] && {!_inside}) then {
            [_cmd, _group, _pos, _objective] call AIC_fnc_assaultFor
        } else {
            // inside already: only an assault under way that takes the place
            // block by block has a next step for it (AIC_fnc_sweepBlocks)
            private _run = if (_inside) then {(_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap]} else {createHashMap};
            if ((_run getOrDefault ["state", ""]) isEqualTo "GO" && {
                (_type == "INF" && {(_run getOrDefault ["blocks", []]) isNotEqualTo []})
                // armour behind a squad, or on its way back out (AIC_fnc_closeSupport)
                || {_type in ["MECH", "ARMOR"] && {((_run getOrDefault ["roles", createHashMap]) getOrDefault [_key, ""]) in ["SUPPORT", "SBF"]}}
            }) then {_run} else {createHashMap}
        };
        // sent to walk in (AIC_fnc_monitorOrders stops it if the place is held after all)
        _record set ["walkIn", count _assault == 0 && {(_objRec getOrDefault ["walkIn", false]) isEqualTo true}];
        if (count _assault == 0) then {
            [_group, _pos, _radius, _type, _via] call AIC_fnc_orderAttack
        } else {
            [_group, _pos, _radius, _type, _via, _assault, _record] call AIC_fnc_orderAssault
        }
    };
    case "DEFEND": {
        // trucks wait behind the town instead of on the threatened side, and
        // anti-air vehicles stay ready in the middle of what they protect
        private _antiAir = (_record getOrDefault ["antiAir", false]) isEqualTo true;
        private _rear = _antiAir || {(_record getOrDefault ["transportOnly", false]) isEqualTo true};
        private _threatPos = [_cmd, _pos] call AIC_fnc_nearestThreat;
        // no cluster known yet: the side the sentries raised the alarm on
        if (_threatPos isEqualTo [] && {_objective isNotEqualTo ""}) then {_threatPos = [_cmd, _objective] call AIC_fnc_alarmPos};
        // a place just taken: the way the enemy went (AIC_fnc_secureCycle)
        if (_threatPos isEqualTo [] && {(time - (_objRec getOrDefault ["takenTime", -1e6])) < AIC_SECURE_TIME}) then {
            private _way = _objRec getOrDefault ["enemyWay", []];
            if (count _way >= 2) then {_threatPos = [_way select 0, _way select 1, 0]};
        };
        // infantry: a sector of its own, the slice of the place the other
        // defenders cover least (kept while it defends this objective), a
        // band (belt or core, AIC_fnc_garrisonPost) and the post where it holds
        private _sector = -1;
        private _post = [];
        private _postR = 0;
        // a large town: a block of its own (AIC_fnc_garrisonBlock)
        private _block = if (_type == "INF" && {_objective isNotEqualTo ""} && {count _objRec > 0}) then {
            [_cmd, _group, _objRec, _threatPos] call AIC_fnc_garrisonBlock
        } else {[]};
        if (_block isNotEqualTo []) then {
            _post = _block select 0;
            _postR = _block select 1;
            _sector = _block select 2;
        };
        if (_block isEqualTo [] && {_type == "INF"} && {_objective isNotEqualTo ""} && {count _objRec > 0}) then {
            _record deleteAt "defendBlock";
            _sector = _record getOrDefault ["defendSector", -1];
            private _band = _record getOrDefault ["defendBand", ""];
            if !(_band isEqualType "") then {_band = ""};
            // the sectors the other defenders of this objective hold, from
            // the objective's own map (no scan over every group record);
            // entries of groups that no longer defend it are dropped
            private _sectors = _objRec getOrDefault ["sectors", createHashMap];
            if !(_sectors isEqualType createHashMap) then {_sectors = createHashMap};
            _objRec set ["sectors", _sectors];
            private _others = [];
            private _otherBands = [];
            {
                private _entry = _sectors get _x;
                private _g = if (_entry isEqualType [] && {count _entry >= 2}) then {_entry select 0} else {grpNull};
                private _r = if (_g isEqualType grpNull && {!isNull _g}) then {_groupData getOrDefault [hashValue _g, createHashMap]} else {createHashMap};
                if (
                    count _r == 0
                    || {({alive _x} count (units _g)) == 0}
                    || {(_r getOrDefault ["task", ""]) isNotEqualTo "DEFEND"}
                    || {(_r getOrDefault ["objective", ""]) isNotEqualTo _objective}
                    || {(_r getOrDefault ["defendSectorObj", ""]) isNotEqualTo _objective}
                ) then {
                    _sectors deleteAt _x;
                } else {
                    if (_g isNotEqualTo _group) then {
                        _others pushBack (_entry select 1);
                        _otherBands pushBack (_entry param [2, "belt"]);
                    };
                };
            } forEach (keys _sectors);
            // keep the sector while defending on; choose again when coming
            // from another task or when another defender holds the same slice
            if (
                (_record getOrDefault ["defendSectorObj", ""]) isNotEqualTo _objective || {_sector < 0}
                || {_curTask isNotEqualTo "DEFEND"}
                || {(_others findIf {(abs ((_sector - _x + 540) % 360 - 180)) < AIC_SECTOR_MIN_GAP}) >= 0}
            ) then {
                // the band with it: every AIC_CORE_EVERY-th defender of the place
                // holds the core, the rest the belt (one group alone: the belt)
                private _n = (count _others) + 1;
                private _cores = {_x isEqualTo "core"} count _otherBands;
                _band = ["belt", "core"] select (_cores < floor (_n / AIC_CORE_EVERY));
                _sector = if (_others isEqualTo []) then {
                    // the first defender takes the threatened side, else any
                    if (_threatPos isNotEqualTo []) then {_pos getDir _threatPos} else {random 360}
                } else {
                    private _best = 0;
                    private _bestGap = -1;
                    for "_a" from 0 to 330 step 30 do {
                        private _gap = 360;
                        {_gap = _gap min (abs ((_a - _x + 540) % 360 - 180))} forEach _others;
                        if (_gap > _bestGap) then {_bestGap = _gap; _best = _a};
                    };
                    (_best + (random 20) - 10 + 360) % 360
                };
                _record set ["defendSector", _sector];
                _record set ["defendSectorObj", _objective];
            };
            if (_band isEqualTo "") then {_band = "belt"};
            _record set ["defendBand", _band];
            _sectors set [hashValue _group, [_group, _sector, _band]];
            // where it holds: its post in a large place (AIC_fnc_garrisonPost;
            // a small place is one area, no post)
            private _pp = [_objRec, _sector, _band] call AIC_fnc_garrisonPost;
            if (_pp isNotEqualTo []) then {
                _post = _pp select 0;
                _postR = _pp select 1;
            };
        };
        // (told to hold: its own post, and the men stay close to it)
        if (_holdPost isNotEqualTo []) then {
            _post = _holdPost;
            _postR = AIC_HOLD_RADIUS;
            _record set ["defendSector", -1];
            _record set ["defendSectorObj", ""];
            _record deleteAt "defendBlock";
        };
        _record set ["defendPost", _post];
        _record set ["defendPostR", _postR];
        // (the radius the men take their positions in: AIC_fnc_monitorOrders reads it from the record)
        // at a quiet base vehicles are parked, spread over the place
        // (AIC_fnc_parkVehicles; not in the middle of a town: there the
        // fighting vehicles take posts in the streets); trucks always, on the
        // side away from a threat
        private _parked = if (
            !_antiAir && {_type in ["MOTOR", "MECH", "ARMOR"]} && {count _objRec > 0}
            && {_rear || {
                _threatPos isEqualTo [] && {(_objRec getOrDefault ["isBase", false]) isEqualTo true}
                && {!(([_objRec] call AIC_fnc_garrisonLayout) getOrDefault ["town", false])}
            }}
        ) then {
            [_cmd, _group, _objRec, _threatPos] call AIC_fnc_parkVehicles
        } else {
            []
        };
        _record set ["inPark", _parked isNotEqualTo []];
        // or in the one motor pool of a base (setting "spreadParking" off, no room)
        private _park = if (
            _holdPost isEqualTo [] && _parked isEqualTo [] && !_antiAir && {_threatPos isEqualTo []} && {_type in ["MOTOR", "MECH", "ARMOR"]}
            && {_rear || {count _objRec == 0} || {!(([_objRec] call AIC_fnc_garrisonLayout) getOrDefault ["town", false])}}
        ) then {
            [_cmd, _group, _objRec] call AIC_fnc_parkSlot
        } else {
            []
        };
        // elsewhere every vehicle gets a post of its own at the approaches,
        // anti-air near the middle (AIC_fnc_garrisonVehicles); trucks stay in the rear
        private _vehPosts = _parked;
        if (
            _parked isEqualTo [] && {_park isEqualTo []} && {!_rear || {_antiAir}} && {_type in ["MOTOR", "MECH", "ARMOR"]}
            && {_objective isNotEqualTo ""} && {count _objRec > 0}
            && {([_cmd, "garrisonVehiclePosts"] call AIC_fnc_getSetting) isEqualTo true}
        ) then {
            _vehPosts = [_cmd, _group, _objRec, _threatPos, (_record getOrDefault ["postChange", false]) isEqualTo true] call AIC_fnc_garrisonVehicles;
        };
        if (_holdPost isNotEqualTo []) then {
            _vehPosts = (_record getOrDefault ["holdVehicles", []]) select {
                private _v = _x select 0;
                alive _v && {canMove _v} && {(group driver _v) isEqualTo _group}
            };
            // (it has another vehicle by now)
            private _own = objectParent _leader;
            if (_vehPosts isEqualTo [] && {_type in ["MOTOR", "MECH", "ARMOR"]} && {!isNull _own} && {canMove _own} && {(group driver _own) isEqualTo _group}) then {
                _vehPosts = [[_own, _holdPost, getDir _own]];
            };
        };
        _record set ["vehPosts", _vehPosts isNotEqualTo []];
        [_group, _pos, [_radius min 200, 60] select _rear, _type, _threatPos, _rear, _park, _sector, _post, _vehPosts, _parked isNotEqualTo []] call AIC_fnc_orderDefend
    };
    case "PATROL": {
        // armed cars also drive to the next owned objective
        private _link = [];
        if (_type == "MOTOR") then {
            private _bestDist = AIC_PATROL_LINK_RANGE;
            private _side = _cmd getOrDefault ["side", sideUnknown];
            {
                private _p = _x getOrDefault ["pos", []];
                if ((_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {count _p >= 2}
                    && {(_x getOrDefault ["id", ""]) isNotEqualTo _objective}
                    && {(_p distance2D _pos) < _bestDist}) then {
                    _bestDist = _p distance2D _pos;
                    _link = _p;
                };
            } forEach (_cmd getOrDefault ["objectives", []]);
        };
        [_group, _pos, _radius, _type, _link] call AIC_fnc_orderPatrol
    };
    case "RETREAT": {
        // away from the enemy first; a threat the caller handed over
        // ("AIC_retreatFrom" = [pos, time], set just now) takes precedence
        private _handed = _group getVariable ["AIC_retreatFrom", []];
        private _from = [];
        if !(_handed isEqualType [] && {count _handed == 2} && {(_handed select 1) isEqualType 0} && {(time - (_handed select 1)) < 5}) then {
            private _lPos = getPosATL _leader;
            private _threats = _cmd getOrDefault ["threats", []];
            if (_threats isEqualType []) then {
                private _wx = 0;
                private _wy = 0;
                private _wSum = 0;
                {
                    if (_x isEqualType createHashMap) then {
                        private _tp = _x getOrDefault ["pos", []];
                        private _pw = _x getOrDefault ["power", 0];
                        if (_tp isEqualType [] && {count _tp >= 2} && {_pw isEqualType 0} && {_pw > 0}) then {
                            private _d = _lPos distance2D _tp;
                            if (_d <= AIC_THREAT_RADIUS) then {
                                private _w = _pw / ((_d max 100) * (_d max 100));
                                _wx = _wx + ((_lPos select 0) - (_tp select 0)) * _w;
                                _wy = _wy + ((_lPos select 1) - (_tp select 1)) * _w;
                                _wSum = _wSum + _w;
                            };
                        };
                    };
                } forEach _threats;
                if (_wSum > 0) then {
                    private _vx = _wx / _wSum;
                    private _vy = _wy / _wSum;
                    private _vLen = sqrt (_vx * _vx + _vy * _vy);
                    if (_vLen > 1) then {
                        _from = [(_lPos select 0) - (_vx / _vLen) * 500, (_lPos select 1) - (_vy / _vLen) * 500, 0];
                    };
                };
            };
            if (_from isEqualTo []) then {
                _from = [_cmd, _lPos, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat;
            };
        };
        [_group, _pos, _type, _from] call AIC_fnc_orderRetreat
    };
    case "RTB":       { [_group, _pos, _type] call AIC_fnc_orderRetreat };
    case "REINFORCE": { [_group, _pos, _type] call AIC_fnc_orderReinforce };
    case "SUPPORT": {
        if (_type in ["HELI", "PLANE"]) then {
            private _r = [_group, _pos, 200, _type] call AIC_fnc_orderAttack;
            if (_r) then {
                private _home = if ([_hq] call _fnc_validPos) then {[_hq select 0, _hq select 1, 0]} else {getPosATL _leader};
                private _wpL = _group addWaypoint [_home, 0];
                _wpL setWaypointType "LOITER";
                _wpL setWaypointLoiterType "CIRCLE_L";
                _wpL setWaypointLoiterRadius (if (_type == "PLANE") then {1200} else {400});
                _wpL setWaypointBehaviour "AWARE";
                _wpL setWaypointCombatMode "YELLOW";
                _wpL setWaypointSpeed "NORMAL";
                // AIC_fnc_supportCycle treats the group as free again once it reaches this waypoint
                _group setVariable ["AIC_airLoiterWp", _wpL select 1];
            };
            _r
        } else {
            [_group, _pos, _type] call AIC_fnc_orderReinforce
        };
    };
    case "RECON": {
        private _reconOk = [_group, _pos, _radius, _type, _record] call AIC_fnc_orderRecon;
        // a new job (not the same one re-issued) starts the timeout clock
        // (and its time limit: the way there plus the watch, AIC_fnc_monitorOrders)
        if (_reconOk && { _curTask isNotEqualTo "RECON" || { _curObj isNotEqualTo _objective } }) then {
            _record set ["reconStart", time];
            _record set ["reconLimit", AIC_RECON_TIMEOUT + AIC_RECON_TIME_PER_M * ((getPosATL _leader) distance2D _pos)];
            _record deleteAt "reconFirstSeen";
        };
        _reconOk
    };
    case "IDLE": { true };
    default {false};
};
if (isNil "_ok") then { _ok = false; };
if (!_ok && {!(_type in ["STATIC", "ARTY"])} && {_task isNotEqualTo "IDLE"}) exitWith {
    _record set ["staged", _prevStaged];
    _record set ["overwatch", _prevOverwatch];
    _record set ["overwatchPos", _prevOverwatchPos];
    _record set ["assaultRole", _prevAssaultRole];
    if (_clearedRide) then {
        [_record, true] call AIC_fnc_setIdle;
        ["issueOrder: %1 order failed for group %2 (%3), ride cleared, set IDLE", [_task, groupId _group, _type]] call AIC_fnc_log;
    } else {
        ["issueOrder: %1 order failed for group %2 (%3), record unchanged", [_task, groupId _group, _type]] call AIC_fnc_log;
    };
    false
};

// a long move is a march: no automatic combat mode (the crawl), vehicles on
// roads in column. AIC_fnc_monitorOrders ends it near the target or on contact
if (_type in ["INF", "MOTOR", "MECH", "ARMOR"] && {_task isNotEqualTo "IDLE"}) then {
    private _marchDest = switch (true) do {
        case (_task == "ATTACK" && {(_record getOrDefault ["staged", false]) isEqualTo true} && {(_record getOrDefault ["stagePos", []]) isEqualType []} && {count (_record getOrDefault ["stagePos", []]) >= 2}): {
            _record get "stagePos"
        };
        case (_task == "ATTACK" && {(_record getOrDefault ["overwatch", false]) isEqualTo true} && {(_record getOrDefault ["overwatchPos", []]) isEqualType []} && {count (_record getOrDefault ["overwatchPos", []]) >= 2}): {
            _record get "overwatchPos"
        };
        case (_task == "DEFEND" && {(_record getOrDefault ["defendPost", []]) isEqualType []} && {count (_record getOrDefault ["defendPost", []]) >= 2}): {
            _record get "defendPost"
        };
        default { _pos };
    };
    private _march = _ok && {_task in ["ATTACK", "REINFORCE", "DEFEND", "RETREAT", "RTB"]}
        && {((getPosATL _leader) distance2D _marchDest) > AIC_MARCH_RANGE};
    [_group, _march] call AIC_fnc_setMarch;
    // to the assembly area together with the others of the attack
    if (_march && {_task == "ATTACK"} && {_type != "INF"} && {_objective isNotEqualTo ""} && {_marchDest isNotEqualTo _pos}) then {
        [_cmd, _group, _marchDest, _objective] call AIC_fnc_joinColumn;
    };
    // round the places the enemy holds (not on the way out of a fight)
    if (_march && {_type != "INF"} && {_task != "RETREAT"}) then {[_cmd, _group, _marchDest] call AIC_fnc_safeRoads};
};

// Static/arty groups return false from movement orders but still hold the
// task (they fight in place), so the record is updated regardless.
if (_task isEqualTo "IDLE") then {
    // a VTOL aborting a rearm RTB owns a "pickupLz" pad; setIdle clears "airfield"
    private _airfield = _record getOrDefault ["airfield", -1];
    if (_airfield isEqualType 0 && { _airfield >= 0 }) then {
        [_record] call AIC_fnc_deleteHelipads;
    };
    [_record, true] call AIC_fnc_setIdle;
} else {
    if (_curTask isEqualTo "RTB") then {
        private _airfield = _record getOrDefault ["airfield", -1];
        if (_airfield isEqualType 0 && { _airfield >= 0 }) then {
            [_record] call AIC_fnc_deleteHelipads;
            _record set ["airfield", -1];
            _record set ["turnaround", -1];
        };
    };
    if (_task isNotEqualTo "DEFEND") then {
        _record set ["vehPosts", false];
    };
    if (_task isNotEqualTo _curTask || { _objective isNotEqualTo _curObj }) then {
        _record set ["stuckCount", 0];
    };
    _record set ["task", _task];
    _record set ["taskPos", _pos];
    _record set ["taskTime", time];
    _record set ["objective", _objective];
    // a new order starts building occupation over (AIC_fnc_monitorGarrison)
    _record set ["garrisonToken", -1];
    _record set ["garrisonDone", false];
    // attacking infantry: steady while nobody is there, in COMBAT when somebody is
    if (_ok && {_type isEqualTo "INF"} && {_task in ["ATTACK", "REINFORCE", "SUPPORT"]}
        && {([_cmd, "steadyAssaults"] call AIC_fnc_getSetting) isEqualTo true}) then {
        [_cmd, _group, _record, _group getVariable ["AIC_orderToken", 0]] spawn AIC_fnc_attackPace;
    };
};
_record set ["lastPos", getPosATL _leader];
_record set ["lastMoveTime", time];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["%1: group %2 (%3) -> %4 %5 obj '%6'%7", [
        _cmd getOrDefault ["side", sideUnknown], groupId _group, _type, _task,
        _pos apply {round _x}, _objective, if (_force) then {" (forced)"} else {""}
    ]] call AIC_fnc_log;
};

true
