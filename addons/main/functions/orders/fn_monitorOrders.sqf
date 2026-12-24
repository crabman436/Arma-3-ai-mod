/*
 * Name: AIC_fnc_monitorOrders
 * Description:
 *   Follows up on the orders of every group under a commander.
 *   Completion (task -> "IDLE", taskPos [], objective ""):
 *     ATTACK (objective) : the objective's "owner" is the commander's side
 *                          and the leader arrived (or waypoints done).
 *                          While uncaptured the task is kept; once all its
 *                          waypoints are done, the leader is within the
 *                          arrival radius and the task is older than
 *                          600 s, the order is re-issued with force
 *                          (re-sweep).
 *     ATTACK (no obj.) /
 *     REINFORCE          : leader within arrival radius of taskPos and
 *                          (all waypoints done OR no known enemy contact
 *                          near the target), or older than 20 min with all
 *                          waypoints done.
 *     RETREAT / RTB      : (a finished RETREAT clears the record's
 *                          "rallyObj" / "rallyHq", AIC_fnc_rallyPoint)
 *                          ground: leader within 220 m of taskPos and
 *                          waypoints done or the group has stopped;
 *                          RTB also ends at once if the leader's vehicle
 *                          cannot move any more;
 *                          HELI: within 300 m after 30 s; PLANE: within
 *                          1500 m after 60 s. A helicopter finishing RTB or
 *                          RETREAT is told to land, so the dynamic-simulation
 *                          system can park it. A helicopter airborne and IDLE
 *                          for 180 s (a finished CAS job) gets RTB to its
 *                          place in the nearest base's helicopter park
 *                          (record "landTries" counts these; after
 *                          AIC_HELI_LAND_ATTEMPTS failed returns it lands
 *                          where it is, land "LAND", instead of flying the
 *                          RTB loop again; reset once it is on the ground).
 *     SUPPORT            : after 10 min (air sorties end in a loiter). With
 *                          setting "gunshipsGoHome" an armed helicopter that
 *                          AIC_fnc_supportCycle would not send any more (damage
 *                          above 0.3, no ammunition, fuel below 0.25) breaks
 *                          off at once and gets RTB like an idle one.
 *     RECON              : the group has watched from its overwatch point
 *                          (record "reconPos", within AIC_RECON_ARRIVE m;
 *                          "reconArrive" = time it got there) for
 *                          AIC_RECON_DWELL s, or AIC_fnc_gatherIntel has
 *                          had it report contacts at the objective since
 *                          the job began (objective "reconSeen" later than
 *                          record "reconStart"), or the objective is gone.
 *                          The objective's "reconTime" is set to now,
 *                          "reconContacts" to the number of known contacts
 *                          seen within its radius + AIC_RECON_CONFIRM_RANGE
 *                          since "reconStart" (for AIC_fnc_report),
 *                          "reconWatched" to whether it stayed for the whole
 *                          AIC_RECON_DWELL (else there are at least these),
 *                          and its "reconGroup" cleared; the group goes back to
 *                          AWARE / YELLOW. A group under fire since the job
 *                          began (record "lastHit": Hit / FiredNear /
 *                          UnitKilled, or "lastPassed": bullets pass close
 *                          by; not a mere sighting) ends the job the
 *                          same way (the contact is the intel) and falls
 *                          back to its rally point (AIC_fnc_rallyPoint,
 *                          forced RETREAT, away from the nearest enemy).
 *                          A scout that has not reached its point within
 *                          record "reconLimit" s of "reconStart" (set by
 *                          AIC_fnc_issueOrder: AIC_RECON_TIMEOUT plus
 *                          AIC_RECON_TIME_PER_M per m of the way; default
 *                          AIC_RECON_TIMEOUT) times out: the job ends
 *                          without "reconTime" (nothing was seen); the
 *                          objective's "reconFails" counts these (reset by
 *                          a recon that got there), and from
 *                          AIC_RECON_MAX_FAILS on each timeout stamps
 *                          "reconFailTime" (AIC_fnc_allocateForces then
 *                          treats the place as looked at for a while).
 *                          A recon not yet at its point that has not moved
 *                          for AIC_STUCK_TIMEOUT s gets the same job again
 *                          (its "reconStart" is kept).
 *                          ATTACK on an objective also ends on capture for
 *                          a group waiting at the assembly area (record
 *                          "staged", e.g. an assault's RESERVE).
 *     QRF (realism F)    : a quick-reaction force (record "role" "QRF",
 *                          AIC_fnc_garrisonCycle) on REINFORCE / DEFEND
 *                          away from its base (record "qrfBase": task
 *                          position outside 1.5 x the base radius) stays on
 *                          the job (REINFORCE does not complete) while a
 *                          threat cluster is within the target's radius +
 *                          AIC_OBJ_THREAT_RANGE or the job objective is a
 *                          place of ours still contested (owner unknown,
 *                          "prevOwner" the own side) (record "qrfThreatTime"
 *                          = last time either was true), and AIC_QRF_RELEASE s after
 *                          that (and after the order) it gets DEFEND at its
 *                          base with force: it is the base's QRF again (at
 *                          once when the enemy holds the target objective).
 *                          Settings "useQRF" and "manageGarrisons".
 *     PATROL / DEFEND    : standing orders, never auto-complete. An awake
 *                          INF group on DEFEND occupies buildings through
 *                          AIC_fnc_monitorGarrison (one step per cycle).
 *     TRANSPORT /
 *     TRANSPORTED        : skipped entirely - AIC_fnc_transportCycle owns
 *                          transport rides (only the movement bookkeeping
 *                          below is refreshed).
 *   Stuck detection (group record keys "lastPos" / "lastMoveTime"): the
 *   record remembers the leader position whenever the group moved more
 *   than 20 m. If a moving task (ATTACK, REINFORCE, RETREAT, RTB, PATROL,
 *   DEFEND, SUPPORT) has not moved for AIC_STUCK_TIMEOUT s while the leader
 *   is still far from taskPos (PATROL: regardless of distance; infantry on
 *   DEFEND that has not taken its positions yet, record "garrisonToken":
 *   outside the AIC_fnc_monitorGarrison start radius plus 50 m), the order
 *   is re-issued with force through AIC_fnc_issueOrder. Parked groups
 *   (dynamic simulation enabled) are never treated as stuck. Groups in
 *   contact (enemy within 400 m, or engaged in the last 120 s - record
 *   "lastEngaged"), groups sweeping on a SAD waypoint (COMBAT behaviour
 *   asked for by the waypoint) and STATIC/ARTY/PLANE groups are not treated
 *   as stuck.
 *     - Immobilised vehicles (canMove false, or no fuel): the crews of the
 *       immobile vehicles the group sits in get out (unassigned,
 *       leaveVehicle, record "ownVehicles" without them). With the leader
 *       among them the group is released (IDLE, waypoints cleared):
 *       AIC_fnc_updateGroups reclassifies it on foot next cycle and the
 *       planner / garrison system take it over. Otherwise the order is given
 *       again and the group goes on without the vehicle.
 *     - Record "stuckCount" counts the re-issues since the group last moved
 *       (reset by movement). From AIC_STUCK_REISSUES on the group is released
 *       (IDLE) instead: the place is not reachable with that order, the next
 *       plan or the garrison system gives it another one.
 *   Lingering combat: a group whose last contact is older than 120 s but
 *   that is still in COMBAT behaviour (the engine keeps it there long after
 *   a fight, crawling towards its waypoint) is set back to the behaviour and
 *   speed its current waypoint asks for (CARELESS / SAFE / AWARE / STEALTH,
 *   never the COMBAT of a SAD), at most once per AIC_CALM_REPEAT s (record
 *   "calmTime"). This runs whether the group has moved or not.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - (optional) stop at this diag_tickTime (one group at least)
 *                and go on in the next call, default 0: all in one go
 *                (AIC_fnc_runSteps)
 *   2: ARRAY   - (optional) where it stopped, filled and emptied by this
 *                function: hand over the same array until it is empty
 *
 * Returns:
 *   NUMBER - number of orders that were completed or re-issued
 *
 * Example:
 *   [_commander] call AIC_fnc_monitorOrders;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_end", 0, [0]], ["_state", [], [[]]]];

if (!isServer) exitWith {0};
if (count _cmd == 0) exitWith {0};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (!(_groupData isEqualType createHashMap) || {count _groupData == 0}) exitWith {_state resize 0; 0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _enemies = _cmd getOrDefault ["knownEnemies", []];
if !(_enemies isEqualType []) then { _enemies = []; };
private _defRadius = [_cmd, "objectiveRadius"] call AIC_fnc_getSetting;
private _useSteady = ([_cmd, "steadyMarch"] call AIC_fnc_getSetting) isEqualTo true;
// the places the enemy is known to hold, for squads on foot that march past one (AIC_fnc_walkRound)
private _heldPlaces = if (([_cmd, "walkRound"] call AIC_fnc_getSetting) isEqualTo true) then {[_cmd, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces} else {[]};
private _useQRF = ([_cmd, "useQRF"] call AIC_fnc_getSetting) isEqualTo true
    && {([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true};
private _steady = ([_cmd, "steadyAssaults"] call AIC_fnc_getSetting) isEqualTo true;
private _manStatics = ([_cmd, "garrisonManStatics"] call AIC_fnc_getSetting) isEqualTo true;
private _holdPath = ([_cmd, "garrisonHoldPath"] call AIC_fnc_getSetting) isEqualTo true;
private _early = ([_cmd, "earlyAlarm"] call AIC_fnc_getSetting) isEqualTo true;
private _postsLook = ([_cmd, "postsLookFar"] call AIC_fnc_getSetting) isEqualTo true;
private _hitHome = ([_cmd, "gunshipsGoHome"] call AIC_fnc_getSetting) isEqualTo true;
private _mayChoose = true; // who looks out: one squad a call (a frame) chooses, AIC_fnc_bestEyes
private _threats = _cmd getOrDefault ["threats", []];
if !(_threats isEqualType []) then { _threats = []; };

private _noThreats = _threats isEqualTo [] && {_enemies isEqualTo []};
private _threatMemo = createHashMap;
private _fnc_nearestThreat = {
    params ["_pos", ["_range", AIC_THREAT_RADIUS]];
    if (_noThreats) exitWith {[]};
    private _key = format ["%1_%2_%3", round (_pos select 0), round (_pos select 1), _range];
    if (_key in _threatMemo) exitWith {_threatMemo get _key};
    private _res = [_cmd, _pos, _range] call AIC_fnc_nearestThreat;
    _threatMemo set [_key, _res];
    _res
};
private _alarmMemo = createHashMap;
private _fnc_alarmPos = {
    params ["_oid"];
    if (_oid isEqualTo "") exitWith {[]};
    if (_oid in _alarmMemo) exitWith {_alarmMemo get _oid};
    private _res = [_cmd, _oid] call AIC_fnc_alarmPos;
    _alarmMemo set [_oid, _res];
    _res
};

// (where the call before stopped; _keys: the groups, in the sequence of their records)
_state params [["_from", 0], ["_keys", keys _groupData], ["_changes", 0], ["_calmed", 0], ["_reissue", []], ["_abandon", []], ["_giveUp", []],
    ["_attackSplits", []], ["_goHome", []], ["_fallBack", []], ["_qrfHome", []], ["_consolidate", []]];
_state resize 0;

{
    if (_end > 0 && {_forEachIndex > 0} && {diag_tickTime > _end}) then {
        _state append [_from + _forEachIndex, _keys, _changes, _calmed, _reissue, _abandon, _giveUp, _attackSplits, _goHome, _fallBack, _qrfHome, _consolidate];
        break
    };
    private _rec = _groupData getOrDefault [_x, createHashMap];
    if !(_rec isEqualType createHashMap) then { continue };
    private _group = _rec getOrDefault ["group", grpNull];
    if (isNull _group) then { continue };
    private _leader = [_group, false] call AIC_fnc_groupLeader;
    if (isNull _leader) then { continue };

    private _task = _rec getOrDefault ["task", "IDLE"];
    private _type = _rec getOrDefault ["type", "INF"];
    private _taskPos = _rec getOrDefault ["taskPos", []];
    private _taskTime = _rec getOrDefault ["taskTime", time];
    private _leaderPos = getPosATL _leader;

    // --- movement bookkeeping ---------------------------------------------
    private _lastPos = _rec getOrDefault ["lastPos", []];
    if (!(_lastPos isEqualType []) || {count _lastPos < 2}) then {
        _rec set ["lastPos", _leaderPos];
        _rec set ["lastMoveTime", time];
        _lastPos = _leaderPos;
    };
    if ((_leaderPos distance2D _lastPos) > AIC_MOVE_THRESHOLD) then {
        _rec set ["lastPos", _leaderPos];
        _rec set ["lastMoveTime", time];
        _rec set ["stuckCount", 0];
    };
    private _lastMoveTime = _rec getOrDefault ["lastMoveTime", time];

    // --- a quick-reaction force away from its base (before the parked test:
    // a QRF parked on a quiet DEFEND job must still be called home)
    private _qrfOut = false;
    if (_useQRF && {(_rec getOrDefault ["role", ""]) isEqualTo "QRF"} && {_task in ["REINFORCE", "DEFEND"]}
        && {_taskPos isEqualType []} && {count _taskPos >= 2}) then {
        private _base = [_cmd, _rec getOrDefault ["qrfBase", ""]] call AIC_fnc_getObjective;
        if ((_base getOrDefault ["owner", sideUnknown]) isNotEqualTo _side) then {
            _rec deleteAt "role";
            _rec deleteAt "qrfBase";
            _rec deleteAt "qrfSince";
            _rec deleteAt "qrfThreatTime";
        } else {
            private _bPos = _base getOrDefault ["pos", []];
            private _bRadius = _base getOrDefault ["radius", 300];
            if !(_bRadius isEqualType 0) then { _bRadius = 300; };
            if (count _bPos >= 2 && {(_taskPos distance2D _bPos) > (_bRadius * 1.5)}) then {
            _qrfOut = true;
            private _jobObj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
            private _jobR = _jobObj getOrDefault ["radius", 150];
            if !(_jobR isEqualType 0) then { _jobR = 150; };
            // (a place the enemy has taken is no job for a QRF: home at once)
            private _jobOwner = _jobObj getOrDefault ["owner", _side];
            private _jobLost = !(_jobOwner isEqualTo _side) && {!(_jobOwner isEqualTo sideUnknown)};
            // a town of ours still contested (owner unknown, ours before) keeps
            // it there although no cluster is seen: the enemy is in it
            private _jobContested = _jobOwner isEqualTo sideUnknown
                && {(_jobObj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side};
            if (!_jobLost && {_jobContested || {(_threats findIf {
                _x isEqualType createHashMap && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _taskPos) <= (_jobR + AIC_OBJ_THREAT_RANGE)}
            }) >= 0}}) then {
                _rec set ["qrfThreatTime", time];
            } else {
                private _calm = _rec getOrDefault ["qrfThreatTime", -1e6];
                if !(_calm isEqualType 0) then { _calm = -1e6; };
                if (_jobLost || {(time - (_calm max _taskTime)) > AIC_QRF_RELEASE}) then {
                    _qrfHome pushBack [_group, _base];
                    continue;
                };
            };
            };
        };
    };

    // Parked groups are frozen on purpose: never treat them as stuck
    if (dynamicSimulationEnabled _group || {(_rec getOrDefault ["parked", false]) isEqualTo true}) then {
        _rec set ["lastPos", _leaderPos];
        _rec set ["lastMoveTime", time];
        continue
    };

    // a gunship that is badly hit, empty or low on fuel is of no more use there: home, to be seen to
    if (_hitHome && {_task == "SUPPORT"} && {_type == "HELI"}) then {
        private _air = objectParent _leader;
        if (!isNull _air && {alive _air} && {canMove _air} && {_air isKindOf "Helicopter"} && {!isTouchingGround _air} && {((crew _air) findIf {isPlayer _x}) < 0}) then {
            private _why = switch (true) do {
                case ((damage _air) > 0.3): {"hit"};
                case ((fuel _air) < 0.25): {"low on fuel"};
                case (([_air] call AIC_fnc_vehicleArmament) > 0 && {!([_air] call AIC_fnc_hasCombatAmmo)}): {"out of ammunition"};
                default {""};
            };
            // (without a base there is nobody to see to it)
            if (_why isNotEqualTo "" && {([_cmd, _leaderPos] call AIC_fnc_nearestBase) isNotEqualTo ""}) then {
                ["%1: %2 (%3) breaks off and flies home, %4", [_side, groupId _group, typeOf _air, _why]] call AIC_fnc_log;
                _goHome pushBack _group;
                // (one that hovers would be given its strike again below)
                continue;
            };
        };
    };

    // a helicopter with nothing to do goes to a base, it does not hang in the air
    if (_task == "IDLE" && {_type == "HELI"}) then {
        private _air = objectParent _leader;
        if (!isNull _air && {_air isKindOf "Helicopter"}) then {
            if (isTouchingGround _air) then {
                _rec set ["landTries", 0];
            } else {
                if ((time - _taskTime) > 180) then {
                    // its pad did not work out (blocked, or it set down
                    // elsewhere and took off again): land right here
                    if ((_rec getOrDefault ["landTries", 0]) >= AIC_HELI_LAND_ATTEMPTS) then {
                        [_air, "land", "LAND"] call AIC_fnc_do;
                        _rec set ["taskTime", time];
                    } else {
                        _goHome pushBack _group;
                    };
                };
            };
        };
    };

    if (_task == "IDLE" || {!(_taskPos isEqualType [])} || {count _taskPos < 2}) then { continue };
    // transport rides are followed by AIC_fnc_transportCycle, ambushes by AIC_fnc_ambushWatch,
    // feints by AIC_fnc_feintCycle, rear guards by AIC_fnc_frontPostures, squads
    // that search buildings by AIC_fnc_searchHouses, escorts by AIC_fnc_escortWatch,
    // lookouts by AIC_fnc_lookoutWatch, a pursuit by AIC_fnc_pursueWatch,
    // men who clear mines by AIC_fnc_clearMines
    if (_task in ["TRANSPORT", "TRANSPORTED", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"]) then { continue };

    // a squad on orders that still sits in another group's vehicle (the
    // vehicle was moving when the order came) keeps trying to get out
    private _carrier = objectParent _leader;
    if (_type == "INF" && {!isNull _carrier} && {!(_carrier isKindOf "StaticWeapon")}) then {
        private _drv = driver _carrier;
        if (alive _drv && {!isPlayer _drv} && {(group _drv) isNotEqualTo _group}) then {
            private _cRec = _groupData getOrDefault [hashValue (group _drv), createHashMap];
            [_group, _carrier, (_cRec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT"] call AIC_fnc_dismountCarrier;
        };
    };

    private _dist = _leaderPos distance2D _taskPos;
    if (_type == "NAVAL") then {
        private _navWps = waypoints _group;
        if (_navWps isNotEqualTo []) then {
            private _lastWpPos = waypointPosition (_navWps select -1);
            if (_lastWpPos isEqualType [] && { count _lastWpPos >= 2 } && { (_lastWpPos select 0) != 0 || { (_lastWpPos select 1) != 0 } }) then {
                _dist = _leaderPos distance2D _lastWpPos;
            };
        } else {
            if (_task in ["DEFEND", "RETREAT"]) then { _dist = 0; };
        };
    };

    // a march ends short of the target, at the assembly area, at overwatch, at a defend post, or on contact.
    // A squad on foot ends it for real contact only (AIC_fnc_marchContact) and marches on when that is over
    // (not on its way into an attack, a SAD waypoint: its pace there is another matter)
    private _marching = _group getVariable ["AIC_marching", false];
    private _marchesOn = _useSteady && {_type == "INF"} && {isNull objectParent _leader} && {_task in ["ATTACK", "REINFORCE", "DEFEND"]};
    private _heldAt = _group getVariable ["AIC_marchHeld", -1];
    if (_marching || {_marchesOn && {_heldAt >= 0}}) then {
        private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
        private _atStage = (_rec getOrDefault ["staged", false]) isEqualTo true
            && {count (_rec getOrDefault ["stagePos", []]) >= 2}
            && {(_leaderPos distance2D (_rec get "stagePos")) < 150};
        private _atOverwatch = (_rec getOrDefault ["overwatch", false]) isEqualTo true
            && {(_rec getOrDefault ["overwatchPos", []]) isEqualType []}
            && {count (_rec getOrDefault ["overwatchPos", []]) >= 2}
            && {(_leaderPos distance2D (_rec get "overwatchPos")) < 150};
        private _atDefPost = false;
        if (_task == "DEFEND") then {
            private _dp = _rec getOrDefault ["defendPost", []];
            if (
                (_rec getOrDefault ["defendSectorObj", ""]) isEqualTo (_rec getOrDefault ["objective", ""])
                && {_dp isEqualType [] && {count _dp >= 2}}
                && {(_leaderPos distance2D _dp) < AIC_MARCH_END}
            ) then {
                _atDefPost = true;
            };
            if (!_atDefPost && {_type in ["MOTOR", "MECH", "ARMOR"]} && {(_rec getOrDefault ["vehPosts", false]) isEqualTo true}) then {
                private _lv = objectParent _leader;
                private _vp = [];
                private _posted = false;
                if (!isNull _lv) then {
                    private _rawVp = _lv getVariable ["AIC_vehPost", []];
                    if (_rawVp isEqualType [] && {count _rawVp >= 1}) then { _vp = _rawVp select 0; };
                    _posted = (_lv getVariable ["AIC_vehPosted", false]) isEqualTo true;
                };
                if !(_vp isEqualType [] && {count _vp >= 2}) then {
                    private _post0 = _group getVariable ["AIC_vehPost0", []];
                    if (_post0 isEqualType [] && {count _post0 >= 2} && {(_post0 select 1) isEqualTo (_group getVariable ["AIC_orderToken", 0])}) then {
                        _vp = _post0 select 0;
                    };
                };
                if (_posted || {_vp isEqualType [] && {count _vp >= 2} && {(_leaderPos distance2D _vp) < AIC_MARCH_END}}) then {
                    _atDefPost = true;
                };
            };
        };
        private _close = _dist < AIC_MARCH_END || {_atStage} || {_atOverwatch} || {_atDefPost}
            || {_marchesOn && {(waypointType [_group, currentWaypoint _group]) isEqualTo "SAD"}};
        private _contact = !_close && {
            if (_marchesOn) then {
                [_group] call AIC_fnc_marchContact || {([_leaderPos, AIC_MARCH_CONTACT] call _fnc_nearestThreat) isNotEqualTo []}
            } else {
                (_engaged isEqualType 0 && {(time - _engaged) < 30})
                || {([_leaderPos, 500] call _fnc_nearestThreat) isNotEqualTo []}
            }
        };
        if (_close || {_contact && {_marching}}) then {
            [_group, false] call AIC_fnc_setMarch;
        };
        if (_marchesOn && {!_close}) then {
            if (_contact) then {
                _group setVariable ["AIC_marchHeld", time];
            } else {
                // (never in the middle of a contact drill)
                if (!_marching && {(time - _heldAt) > AIC_MARCH_HALT} && {isNil {_group getVariable "AIC_drill"}}) then {
                    [_group, true] call AIC_fnc_setMarch;
                    // (the engine leaves a squad in COMBAT long after the fight)
                    private _cw = currentWaypoint _group;
                    private _mb = if (_cw < count waypoints _group) then {waypointBehaviour [_group, _cw]} else {""};
                    // (somebody may still shoot from far away: AWARE at least)
                    if (_mb in ["CARELESS", "SAFE", "AWARE", "STEALTH"]) then {
                        [_group, "setBehaviourStrong", ["AWARE", _mb] select (_mb isEqualTo "STEALTH")] call AIC_fnc_do;
                        private _ms = waypointSpeed [_group, _cw];
                        if (_ms in ["LIMITED", "NORMAL", "FULL"]) then {[_group, "setSpeedMode", _ms] call AIC_fnc_do};
                    };
                    ["%1: group %2 marches on", [_side, groupId _group]] call AIC_fnc_log;
                };
            };
        };
        if ((_heldPlaces isNotEqualTo [] || {((_rec getOrDefault ["walkRound", []]) param [2, []]) isNotEqualTo []}) && {!_close} && {!_contact} && {_type == "INF"} && {isNull objectParent _leader} && {_task in ["ATTACK", "REINFORCE", "DEFEND", "RTB"]}) then {
            private _aim = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
            [_cmd, _group, _rec, _heldPlaces, _aim getOrDefault ["pos", []]] call AIC_fnc_walkRound;
        };
    };

    private _wps = waypoints _group;
    private _wpDone = (_wps isEqualTo []) || {(currentWaypoint _group) >= count _wps};
    private _age = time - _taskTime;

    // arrival radius from the objective (if any)
    private _objId = _rec getOrDefault ["objective", ""];
    private _radius = 150;
    private _objRec = createHashMap;
    if (_objId isNotEqualTo "") then {
        _objRec = [_cmd, _objId] call AIC_fnc_getObjective;
        if (count _objRec > 0) then {
            _radius = _objRec getOrDefault ["radius", _defRadius];
        };
    };
    private _arriveR = ((_radius * 0.6) max 100) min 300;

    // --- RECON: ends after the dwell, on fresh intel, on contact or on timeout
    if (_task == "RECON") then {
        private _start = _rec getOrDefault ["reconStart", _taskTime];
        if !(_start isEqualType 0) then {_start = _taskTime};
        private _spot = _rec getOrDefault ["reconPos", []];
        if (!(_spot isEqualType []) || {count _spot < 2}) then {_spot = _taskPos};
        private _arrive = _rec getOrDefault ["reconArrive", -1];
        if !(_arrive isEqualType 0) then {_arrive = -1};
        if (_arrive < 0 && {(_leaderPos distance2D _spot) < AIC_RECON_ARRIVE}) then {
            _arrive = time;
            _rec set ["reconArrive", _arrive];
        };
        // from there they search the place with their field glasses; AIC_fnc_gatherIntel reports what they find
        if (_arrive >= 0) then {
            [_group, _side, _taskPos, (time - (_arrive max (_rec getOrDefault ["reconLook", -1]))) max 4] call AIC_fnc_scanGround;
            _rec set ["reconLook", time];
        };
        // under fire (Hit / FiredNear / UnitKilled, record "lastHit"; bullets close by from any distance, "lastPassed"), not
        // merely in sight of the enemy: seeing it is the scout's job
        private _hit = _rec getOrDefault ["lastHit", -1e6];
        if !(_hit isEqualType 0) then {_hit = -1e6};
        _hit = _hit max (_rec getOrDefault ["lastPassed", -1e6]);
        private _seen = _objRec getOrDefault ["reconSeen", -1e6];
        if !(_seen isEqualType 0) then {_seen = -1e6};
        // the way there may take long on foot: the limit grows with it
        private _limit = _rec getOrDefault ["reconLimit", AIC_RECON_TIMEOUT];
        if !(_limit isEqualType 0) then {_limit = AIC_RECON_TIMEOUT};
        // enemies he has seen on this job, the report not in yet (AIC_fnc_gatherIntel, "lateReports")
        private _owed = ((values (_rec getOrDefault ["reports", createHashMap])) findIf {(_x select 0) >= _start && {(_x select 1) > time}}) >= 0;
        private _outcome = switch (true) do {
            case (count _objRec == 0): {"objective gone"};
            case (_hit > _start): {"engaged"};
            case (_seen > _start): {"contacts reported"};
            // (he waits for his own report: it ends the job when it is in)
            case (_arrive >= 0 && {(time - _arrive) >= AIC_RECON_DWELL} && {!_owed}): {"watched"};
            case (_arrive < 0 && {(time - _start) > _limit}): {"timed out"};
            default {""};
        };
        if (_outcome isEqualTo "") then {
            // held up on the way there: check immobile vehicles and stuckCount limit
            if (_arrive < 0 && {(time - _lastMoveTime) >= AIC_STUCK_TIMEOUT}) then {
                private _immobile = [];
                {
                    private _v = objectParent _x;
                    if (!isNull _v && {!(_v isKindOf "StaticWeapon")} && {!canMove _v || {(fuel _v) < 0.01}}) then {
                        _immobile pushBackUnique _v;
                    };
                } forEach ((units _group) select {alive _x});
                if (_immobile isNotEqualTo [] && {_type != "NAVAL"}) then {
                    private _leaderIn = (objectParent _leader) in _immobile;
                    _abandon pushBack [_group, _rec, _immobile, _leaderIn];
                    if (_leaderIn && {count _objRec > 0} && {(_objRec getOrDefault ["reconGroup", ""]) isEqualTo (hashValue _group)}) then {
                        _objRec set ["reconGroup", ""];
                    };
                } else {
                    if ((_rec getOrDefault ["stuckCount", 0]) >= AIC_STUCK_REISSUES) then {
                        if (count _objRec > 0) then {
                            private _fails = _objRec getOrDefault ["reconFails", 0];
                            if !(_fails isEqualType 0) then {_fails = 0};
                            _fails = _fails + 1;
                            _objRec set ["reconFails", _fails];
                            if (_fails >= AIC_RECON_MAX_FAILS) then {_objRec set ["reconFailTime", time]};
                            if ((_objRec getOrDefault ["reconGroup", ""]) isEqualTo (hashValue _group)) then {_objRec set ["reconGroup", ""]};
                        };
                        _giveUp pushBack [_group, _rec];
                    } else {
                        _reissue pushBack [_group, _task, +_taskPos, _objId, _rec, true];
                    };
                };
            };
            continue;
        };
        if (count _objRec > 0) then {
            // a scout that never got there has seen nothing: no recon time,
            // the planner may send another one, but not for ever: after
            // AIC_RECON_MAX_FAILS timeouts the place counts as looked at
            // for a while ("reconFailTime", AIC_fnc_allocateForces)
            if (_outcome isEqualTo "timed out") then {
                private _fails = _objRec getOrDefault ["reconFails", 0];
                if !(_fails isEqualType 0) then {_fails = 0};
                _fails = _fails + 1;
                _objRec set ["reconFails", _fails];
                if (_fails >= AIC_RECON_MAX_FAILS) then {_objRec set ["reconFailTime", time]};
            } else {
                // what it found: contacts seen around the objective since the job began
                private _range = (_objRec getOrDefault ["radius", _defRadius]) + AIC_RECON_CONFIRM_RANGE;
                private _objPos = _objRec getOrDefault ["pos", _taskPos];
                private _found = {
                    _x isEqualType createHashMap
                    && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _objPos) <= _range}
                    && {(_x getOrDefault ["lastSeen", -1e6]) >= _start}
                } count _enemies;
                // ambushed on the way there before arriving: only count as a look
                // if contacts near the objective were actually seen; otherwise the
                // scout never reached the objective to observe it
                if (_outcome isNotEqualTo "engaged" || {_arrive >= 0} || {_found > 0}) then {
                    _objRec set ["reconFails", 0];
                    _objRec set ["reconTime", time];
                    // (driven off before his report: a look that proves nothing, -1 as for a scout who was lost)
                    _objRec set ["reconContacts", [_found, -1] select (_found == 0 && {_owed})];
                    // (else he left with the first ones he saw, or was shot at: there are at least these)
                    _objRec set ["reconWatched", _outcome isEqualTo "watched"];
                } else {
                    private _fails = _objRec getOrDefault ["reconFails", 0];
                    if !(_fails isEqualType 0) then {_fails = 0};
                    _fails = _fails + 1;
                    _objRec set ["reconFails", _fails];
                    if (_fails >= AIC_RECON_MAX_FAILS) then {_objRec set ["reconFailTime", time]};
                };
            };
            if ((_objRec getOrDefault ["reconGroup", ""]) isEqualTo (hashValue _group)) then {_objRec set ["reconGroup", ""]};
        };
        private _airfield = _rec getOrDefault ["airfield", -1];
        if (_airfield isEqualType 0 && { _airfield >= 0 }) then {
            [_rec] call AIC_fnc_deleteHelipads;
        };
        [_rec, true] call AIC_fnc_setIdle;
        [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        _changes = _changes + 1;
        if (_outcome == "engaged") then {
            private _enemy = [_leader, _leader] call AIC_fnc_nearestEnemy;
            _fallBack pushBack [_group, if (isNull _enemy) then {+_taskPos} else {getPosATL _enemy}];
        };
        ["%1: group %2 ends its recon of '%3' (%4)", [_side, groupId _group, _objId, _outcome]] call AIC_fnc_log;
        continue;
    };

    // --- DEFEND: the post the group holds (AIC_fnc_garrisonPost, record
    // "defendPost" for this objective) and the ground around it; without
    // one the place itself (same radius as AIC_fnc_issueOrder gives
    // AIC_fnc_orderDefend)
    private _defPost = [];
    private _defR = (_objRec getOrDefault ["radius", _defRadius]) min 200;
    private _defSector = -1;
    if (_task == "DEFEND" && {(_rec getOrDefault ["defendSectorObj", ""]) isEqualTo _objId}) then {
        _defSector = _rec getOrDefault ["defendSector", -1];
        private _p = _rec getOrDefault ["defendPost", []];
        if (_p isEqualType [] && {count _p >= 2}) then {
            _defPost = _p;
            private _pr = _rec getOrDefault ["defendPostR", 0];
            if (_pr isEqualType 0 && {_pr > 0}) then {_defR = _pr};
        };
    };
    // --- infantry DEFEND: occupy buildings once arrived (unscheduled, one
    // step per cycle; AIC_fnc_dynSimCycle parks the group only when done).
    // (not one that only waits there for its next job, AIC_fnc_settleIn)
    if (_task == "DEFEND" && {_type == "INF"} && {(_rec getOrDefault ["rests", -1]) <= time || {(_rec getOrDefault ["restsAt", ""]) isNotEqualTo _objId}}) then {
        private _threatPos = [_taskPos] call _fnc_nearestThreat;
        if (_threatPos isEqualTo []) then {_threatPos = [_objId] call _fnc_alarmPos};
        // a place just taken: he comes back the way he went (AIC_fnc_secureCycle)
        if (_threatPos isEqualTo [] && {(time - (_objRec getOrDefault ["takenTime", -1e6])) < AIC_SECURE_TIME}) then {
            private _way = _objRec getOrDefault ["enemyWay", []];
            if (count _way >= 2) then {_threatPos = [_way select 0, _way select 1, 0]};
        };
        private _inPlace = [
            _group, _rec, [_taskPos, _defPost] select (_defPost isNotEqualTo []), _defR,
            _threatPos,
            _manStatics,
            _defSector,
            _holdPath
        ] call AIC_fnc_monitorGarrison;
        // the sentries raise the alarm (also while the man with the launcher changes his place, AIC_fnc_launcherPosts)
        private _watching = _inPlace || {((units _group) findIf {!isNull (_x getVariable ["AIC_tankPost", objNull])}) >= 0};
        if (_watching && {[_cmd, _group, _rec] call AIC_fnc_sentryWatch}) then {
            private _alarmId = if (_objId isNotEqualTo "") then {_objId} else {_rec getOrDefault ["home", ""]};
            if (_alarmId isEqualType "" && {_alarmId isNotEqualTo ""}) then {_alarmMemo deleteAt _alarmId};
        };
    };
    // --- vehicle DEFEND with posts of their own (AIC_fnc_garrisonVehicles):
    // each vehicle settles at its post, the men riding along take positions
    if (_task == "DEFEND" && {_type in ["MOTOR", "MECH", "ARMOR"]} && {(_rec getOrDefault ["vehPosts", false]) isEqualTo true}) then {
        private _threatPos = [_taskPos] call _fnc_nearestThreat;
        if (_threatPos isEqualTo []) then {_threatPos = [_objId] call _fnc_alarmPos};
        private _vInPlace = [_cmd, _group, _rec, _threatPos, _defSector, _holdPath] call AIC_fnc_monitorVehiclePosts;
        if (_vInPlace && {(_rec getOrDefault ["vehInfPlaced", false]) isEqualTo true} && {[_cmd, _group, _rec] call AIC_fnc_sentryWatch}) then {
            private _alarmId = if (_objId isNotEqualTo "") then {_objId} else {_rec getOrDefault ["home", ""]};
            if (_alarmId isEqualType "" && {_alarmId isNotEqualTo ""}) then {_alarmMemo deleteAt _alarmId};
        };
    };

    // --- a patrol, and with setting "postsLookFar" the men at their posts as long as it
    // is quiet, look out for an enemy who gathers farther off than the sentries see
    if (_early && {_task == "PATROL" || {_postsLook && {_task == "DEFEND"} && {_type == "INF"} && {(_rec getOrDefault ["garrisonDone", false]) isEqualTo true}}}
        && {_type in ["INF", "MOTOR", "MECH", "ARMOR"]} && {(_objRec getOrDefault ["owner", sideUnknown]) isEqualTo _side}
        && {(time - (_rec getOrDefault ["watchAt", -1e6])) >= AIC_WATCH_LOOK} && {if (_task == "PATROL") then {(time - (_rec getOrDefault ["lastHit", -1e6])) >= AIC_WATCH_LOOK} else {(time - (_objRec getOrDefault ["alarmTime", -1e6])) > AIC_ALARM_TIME}}) then {
        // (a patrol looks on under an alarm: the next enemy may come from the other side; not while it is shot at)
        private _for = (time - (_rec getOrDefault ["watchAt", -1e6])) min AIC_WATCH_LOOK;
        _rec set ["watchAt", time];
        // (at their posts those who see farthest look, not whoever has the glasses behind his wall)
        private _eyes = if (_task == "PATROL") then {[]} else {[_group, _rec, _mayChoose] call AIC_fnc_bestEyes};
        if (((_rec getOrDefault ["bestEyes", [-1]]) select 0) isEqualTo time) then {_mayChoose = false};
        if (([_cmd, _group, _objRec, [], _for, ["men of group %1 at their posts", "a patrol of group %1"] select (_task == "PATROL"), 0, _eyes] call AIC_fnc_watchReport) select 0) then {
            _alarmMemo deleteAt _objId;
        };
    };

    // --- completion -----------------------------------------------------------
    private _done = switch (_task) do {
        case "ATTACK";
        case "REINFORCE": {
            if (_task == "ATTACK" && {count _objRec > 0}) then {
                // ATTACK on a known objective: only finished once the
                // objective is actually ours (updateObjectives 2:1 rule).
                // Until then the task/objective stay, so issueOrder's
                // same-objective skip keeps the group from being re-ordered.
                ((_objRec getOrDefault ["owner", sideUnknown]) isEqualTo _side)
                && {_dist < _arriveR || {_wpDone} || {(_rec getOrDefault ["overwatch", false]) isEqualTo true}
                    || {(_rec getOrDefault ["staged", false]) isEqualTo true}}
                && {_age > 30}
            } else {
                private _near = _dist < _arriveR;
                private _clear = (_enemies findIf {
                    _x isEqualType createHashMap && {((_x getOrDefault ["pos", [0,0,0]]) distance2D _taskPos) < (_arriveR + 200)}
                }) < 0;
                (_near && {_wpDone || _clear} && {_age > 30}) || {_wpDone && {_age > 1200}}
            };
        };
        case "RETREAT";
        case "RTB": {
            private _lv = objectParent _leader;
            // a transport whose vehicle is wrecked/immobile never gets home:
            // end RTB so the garrison system can take the crew over
            if (_task == "RTB" && {!isNull _lv} && {!alive _lv || {!canMove _lv}} && {(_rec getOrDefault ["airfield", -1]) < 0 || {!alive _lv}}) then { true } else {
                switch (_type) do {
                    // planes end the retreat in a 1200 m LOITER and never stop;
                    // one landing at an airfield to rearm is AIC_fnc_rearmCycle's
                    case "PLANE": { (_rec getOrDefault ["airfield", -1]) < 0 && {_dist < AIC_NEAR_HQ_PLANE} && {_age > 60} };
                    // helicopters HOLD/hover above the rally point; a transport
                    // going back to its parking place (RTB) lands there, not
                    // on the nearest helipad 300 m away
                    case "HELI": { _dist < ([300, 120] select (_task == "RTB")) && {_age > 30} };
                    // vehicles are road-snapped up to 150 m from HQ (+60 m wp radius)
                    default { _dist < 220 && {_wpDone || {(abs (speed vehicle _leader)) < 1}} && {_age > 10} };
                };
            };
        };
        case "SUPPORT": { _age > 600 };
        default { false };
    };
    // a QRF stays on its job until AIC_QRF_RELEASE s after the threat
    if (_qrfOut) then { _done = false; };
    if (_done && {_task == "RTB"}) then {
        private _lv = objectParent _leader;
        if (!isNull _lv && {!alive _lv || {!canMove _lv}} && {!(_lv isKindOf "Ship")}) then {
            if (_lv isKindOf "Air" && {!isTouchingGround _lv} && {!([_lv] call AIC_fnc_isLanded)}) then {
                if ([_group, _lv, true, true] call AIC_fnc_dismountCarrier) then {
                    _rec set ["ownVehicles", (_rec getOrDefault ["ownVehicles", []]) - [_lv]];
                } else {
                    if (alive _lv && {alive (driver _lv)} && {(abs (speed _lv)) > 3}) then {
                        _done = false;
                    };
                };
            } else {
                [_group, _lv, false, true] call AIC_fnc_dismountCarrier;
                _rec set ["ownVehicles", (_rec getOrDefault ["ownVehicles", []]) - [_lv]];
            };
        };
    };
    if (_done) then {
        if (_task in ["RETREAT", "RTB"]) then {
            [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
            [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            // home at a base the side holds: its vehicle is refuelled there
            // (the depot), so a transport fleet does not run dry over a mission
            private _hv = objectParent _leader;
            // (a helicopter waits for the fuel truck, if there is one: AIC_fnc_supplyCycle)
            if (_task == "RTB" && {!isNull _hv} && {alive _hv} && {!(_hv isKindOf "Plane")} && {(fuel _hv) < 1}
                && {!(_hv isKindOf "Air" && {[_cmd, getPosATL _hv, ["fuel"]] call AIC_fnc_supplyTruckNear})}) then {
                private _bId = [_cmd, getPosATL _leader] call AIC_fnc_nearestBase;
                private _bObj = [_cmd, _bId] call AIC_fnc_getObjective;
                if (count _bObj > 0 && {(_hv distance2D (_bObj getOrDefault ["pos", [0, 0, 0]])) < ((_bObj getOrDefault ["radius", 300]) * 1.5)}) then {
                    [_hv, "setFuel", 1] call AIC_fnc_do;
                };
            };
            [_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
        };
        // a transport helicopter back home lands (airborne groups are never parked)
        if (_task in ["RTB", "RETREAT"] && {_type == "HELI"}) then {
            private _veh = objectParent _leader;
            if (!isNull _veh && {alive _veh} && {canMove _veh} && {_veh isKindOf "Helicopter"} && {!isTouchingGround _veh}) then {
                [_group] call AIC_fnc_clearWaypoints;
                // its own place in the helicopter park, if it has one
                private _pad = _rec getOrDefault ["parkPad", objNull];
                if (!(_pad isEqualType objNull) || {isNull _pad} || {(_veh distance2D _pad) > 300}) then {
                    [_veh, "land", "LAND"] call AIC_fnc_do;
                } else {
                    if (local _veh) then {
                        if !(_veh landAt [_pad, "LAND"]) then {
                            [_veh, "land", "LAND"] call AIC_fnc_do;
                        };
                    } else {
                        [_veh, "landAt", [_pad, "LAND"]] call AIC_fnc_do;
                    };
                };
            };
        };
        // a dead/immobile VTOL finishing RTB owns a "pickupLz" pad; setIdle clears "airfield"
        private _airfield = _rec getOrDefault ["airfield", -1];
        if (_airfield isEqualType 0 && { _airfield >= 0 }) then {
            [_rec] call AIC_fnc_deleteHelipads;
        };
        [_rec] call AIC_fnc_setIdle;
        _changes = _changes + 1;
        // a place just taken: the attackers hold it first (consolidation),
        // out of the planner's pool for AIC_CONSOLIDATE s (AIC_fnc_availableGroups)
        private _taken = _task == "ATTACK" && {count _objRec > 0} && {(_objRec getOrDefault ["owner", sideUnknown]) isEqualTo _side};
        // (one still far out goes to the place of ours nearest to him, the base he is
        // still at or the one just taken, and is free for the next attack: "keepPressure")
        private _farOut = _taken && {_dist >= AIC_CONSOLIDATE_RANGE} && {([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true};
        if (_farOut) then {
            private _near = [_dist, _objRec];
            {
                if (_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {(_x getOrDefault ["givenUntil", -1]) <= time}) then {
                    private _d = _leaderPos distance2D (_x getOrDefault ["pos", [1e6, 1e6, 0]]);
                    if (_d < (_near select 0)) then {_near = [_d, _x]};
                };
            } forEach (_cmd getOrDefault ["objectives", []]);
            private _place = _near select 1;
            _consolidate pushBack [_group, _place getOrDefault ["pos", _taskPos], _place getOrDefault ["id", _objId]];
        };
        // (one that need not hold the place, AIC_fnc_briefHolders, AIC_fnc_settleIn, waits there for its next order, but stays free for it)
        private _passes = _taken && {(_rec getOrDefault ["passes", ""]) isEqualTo _objId || {(_rec getOrDefault ["rests", -1]) > time && {(_rec getOrDefault ["restsAt", ""]) isEqualTo _objId}}};
        if (_taken && {!_farOut} && {_passes}) then {_consolidate pushBack [_group, _objRec getOrDefault ["pos", _taskPos], _objId]};
        if (_taken && {!_farOut} && {!_passes}) then {
            // (the worn ones longer, fresh troops go on: setting "keepPressure").
            // From the capture on, not from when the last of them walks in: he
            // comes minutes later and would miss the next attack that much longer
            private _worn = (_rec getOrDefault ["strength", 1]) < AIC_CONSOLIDATE_WORN_AT || {(_rec getOrDefault ["morale", 1]) < AIC_CONSOLIDATE_WORN_AT};
            private _from = _objRec getOrDefault ["takenTime", -1e6];
            if (_from < _taskTime) then {_from = time};
            _rec set ["consolidateUntil", _from + ([AIC_CONSOLIDATE, AIC_CONSOLIDATE_WORN] select (_worn && {([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true}))];
            _consolidate pushBack [_group, _objRec getOrDefault ["pos", _taskPos], _objId];
        };
        if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
            ["%1: group %2 finished %3", [_cmd getOrDefault ["side", sideUnknown], groupId _group, _task]] call AIC_fnc_log;
        };
        continue;
    };

    // --- on its way into a place that was thought empty and is held (objective
    // "walkInContact", AIC_fnc_buildTargets): the order again, with force. The
    // attack has an assembly area now, the squad stops there and waits for the
    // others. Inside already: it fights where it is
    if (_task == "ATTACK" && {(_rec getOrDefault ["walkIn", false]) isEqualTo true}
        && {(_objRec getOrDefault ["walkInContact", -1e6]) >= _taskTime}) then {
        _rec set ["walkIn", false];
        if (_dist > _radius) then {
            _reissue pushBack [_group, _task, +_taskPos, _objId, _rec, false, "held after all"];
            continue;
        };
    };

    // --- a big squad nearing its target splits into fireteams (after this
    // loop: AIC_fnc_splitForAttack adds records to groupData); not for a
    // place that is ours by now
    if (_task == "ATTACK" && {_type == "INF"} && {(_objRec getOrDefault ["owner", sideUnknown]) isNotEqualTo _side}
        && {!((_rec getOrDefault ["staged", false]) isEqualTo true)}
        && {!((_rec getOrDefault ["overwatch", false]) isEqualTo true)}
        && {_dist < AIC_ATTACK_SPLIT_RANGE} && {_dist > 200}
        && {(time - (_rec getOrDefault ["lastSplit", -1e6])) > AIC_ATTACK_SPLIT_COOLDOWN}
        && {({alive _x} count (units _group)) >= AIC_ATTACK_SPLIT_SIZE}) then {
        _attackSplits pushBack [_group, _rec, +_taskPos, _objId];
    };

    // --- re-sweep: ATTACK sitting on an uncaptured objective with its SAD
    // finished for a while -> refresh the order (new SAD) with force.
    if (_task == "ATTACK" && {count _objRec > 0} && {_wpDone} && {_age > 600}
        && {_dist < _arriveR} && {!(_type in ["STATIC", "ARTY"])}) then {
        _reissue pushBack [_group, _task, +_taskPos, _objId, _rec, false];
        continue;
    };

    // (it waits for a road that does not lead past the enemy)
    if ([_cmd, _rec] call AIC_fnc_roadHolds) then { continue };
    // --- stuck detection --------------------------------------------------------
    if (_type in ["STATIC", "ARTY", "PLANE"]) then { continue };
    // waiting in an assembly area or on overwatch (once there) is the order,
    // not being stuck; a group still on its way is checked
    if (_task == "ATTACK" && {
        ((_rec getOrDefault ["overwatch", false]) isEqualTo true && {
            private _owp = _rec getOrDefault ["overwatchPos", []];
            !(_owp isEqualType []) || {count _owp < 2} || {(_leaderPos distance2D _owp) < 150}
        })
        || {(_rec getOrDefault ["staged", false]) isEqualTo true
            && {count (_rec getOrDefault ["stagePos", []]) >= 2}
            && {(_leaderPos distance2D (_rec get "stagePos")) < 150}}
    }) then { continue };
    if !(_task in ["ATTACK", "REINFORCE", "RETREAT", "RTB", "PATROL", "DEFEND", "SUPPORT"]) then { continue };

    // In contact: a close enemy, or a recent engagement (the event handlers
    // stamp "lastEngaged"). Standing still is fighting then, not being stuck.
    // (the nearest enemy only when a test needs it: most groups are neither
    // in lingering combat nor past the stuck timeout)
    private _enemyDist = -1;
    private _fnc_enemyDist = {
        if (_enemyDist < 0) then {
            private _enemy = [_leader, _leader] call AIC_fnc_nearestEnemy;
            _enemyDist = if (isNull _enemy) then {1e6} else {_enemy distance2D _leader};
        };
        _enemyDist
    };
    private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
    private _recent = _engaged isEqualType 0 && {(time - _engaged) < 120};
    // the behaviour the current waypoint asks for ("" with none left)
    private _wpBeh = if ((currentWaypoint _group) < count _wps) then {waypointBehaviour [_group, currentWaypoint _group]} else {""};

    // on its way into an attack: in COMBAT or not is AIC_fnc_attackPace's business
    private _paced = _steady && {_type isEqualTo "INF"} && {_task in ["ATTACK", "REINFORCE", "SUPPORT"]} && {(waypointType [_group, currentWaypoint _group]) isEqualTo "SAD"};

    // Lingering combat: the fight is over (nothing for 120 s, no enemy known
    // within 700 m) but the engine keeps the group in COMBAT behaviour,
    // crawling towards a waypoint that asks for AWARE or SAFE. Back to the
    // pace of its order, at most once per AIC_CALM_REPEAT s (a vehicle's SAD
    // waypoint asks for COMBAT itself and is left alone; a squad on its way into
    // an attack is AIC_fnc_attackPace's: it may be in COMBAT on purpose)
    if (!_recent && {behaviour _leader == "COMBAT"}
        && {_wpBeh in ["CARELESS", "SAFE", "AWARE", "STEALTH"]}
        && {!_paced}
        && {(time - (_rec getOrDefault ["calmTime", -1e6])) > AIC_CALM_REPEAT}
        && {(call _fnc_enemyDist) >= 700}) then {
        _rec set ["calmTime", time];
        [_group, "setBehaviourStrong", _wpBeh] call AIC_fnc_do;
        private _spd = waypointSpeed [_group, currentWaypoint _group];
        if (_spd in ["LIMITED", "NORMAL", "FULL"]) then { [_group, "setSpeedMode", _spd] call AIC_fnc_do; };
        _calmed = _calmed + 1;
    };

    if (time - _lastMoveTime < AIC_STUCK_TIMEOUT) then { continue };

    // a group marching to its assembly area or overwatch spot is measured against that, not the town
    if (_task == "ATTACK") then {
        if ((_rec getOrDefault ["staged", false]) isEqualTo true && {count (_rec getOrDefault ["stagePos", []]) >= 2}) then {
            _dist = _leaderPos distance2D (_rec get "stagePos");
        } else {
            if ((_rec getOrDefault ["overwatch", false]) isEqualTo true && {(_rec getOrDefault ["overwatchPos", []]) isEqualType []} && {count (_rec getOrDefault ["overwatchPos", []]) >= 2}) then {
                _dist = _leaderPos distance2D (_rec get "overwatchPos");
            };
        };
    };
    // DEFEND: AIC_fnc_orderDefend holds vehicle groups up to ~260 m from the
    // centre (100 m offset + 120 m road snap + 40 m completion radius), so a
    // group holding there is not stuck. Infantry that has not taken its
    // positions yet (AIC_fnc_monitorGarrison starts within (radius * 0.5) max
    // 50 plus 30 m of the centre, and the MOVE AIC_fnc_orderDefend gives ends
    // within 0.4 radius) is stuck when it halted 50 m or more outside that:
    // it holds nothing there
    private _far = switch (_task) do {
        case "PATROL": {
            private _cw = currentWaypoint _group;
            private _wpsP = waypoints _group;
            if (_cw < count _wpsP && { (waypointType [_group, _cw]) isEqualTo "HOLD" }) then {
                (_leaderPos distance2D (waypointPosition [_group, _cw])) > 100
            } else {
                true
            }
        };
        case "DEFEND": {
            // a group with a post of its own is measured against the post
            // (a city's belt lies far from the centre, the group is not stuck there)
            private _vehPosted = _type in ["MOTOR", "MECH", "ARMOR"] && {(_rec getOrDefault ["vehPosts", false]) isEqualTo true};
            private _lv = objectParent _leader;
            private _vp = [];
            private _lvPosted = false;
            if (_vehPosted) then {
                if (!isNull _lv) then {
                    private _rawVp = _lv getVariable ["AIC_vehPost", []];
                    if (_rawVp isEqualType [] && {count _rawVp >= 1}) then { _vp = _rawVp select 0; };
                    _lvPosted = (_lv getVariable ["AIC_vehPosted", false]) isEqualTo true;
                };
                if !(_vp isEqualType [] && {count _vp >= 2}) then {
                    private _post0 = _group getVariable ["AIC_vehPost0", []];
                    if (_post0 isEqualType [] && {count _post0 >= 2} && {(_post0 select 1) isEqualTo (_group getVariable ["AIC_orderToken", 0])}) then {
                        _vp = _post0 select 0;
                    };
                };
            };
            switch (true) do {
                case (_vp isEqualType [] && {count _vp >= 2}): {
                    // its vehicle holds its post (settled, or still rolling up to it)
                    !_lvPosted && {!((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)} && {(_leaderPos distance2D _vp) > 100}
                };
                case (_type == "INF" && {(_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo (_group getVariable ["AIC_orderToken", 0])}): {
                    private _to = [_taskPos, _defPost] select (_defPost isNotEqualTo []);
                    (_leaderPos distance2D _to) > (((_defR * 0.5) max 50) + 30 + 50)
                };
                case (_defPost isNotEqualTo []): {
                    (_leaderPos distance2D _defPost) > (_defR + 100)
                };
                default {
                    _dist > ((_arriveR max 200) + 100)
                };
            }
        };
        default { _dist > (_arriveR max 200) };
    };
    if (!_far) then { continue };

    // (a SAD waypoint, or AIC_fnc_attackPace on one, keeps the group in COMBAT on purpose: sweeping is not being stuck)
    if (_recent || {(call _fnc_enemyDist) < 400} || {behaviour _leader == "COMBAT" && {_paced || {_wpBeh == "COMBAT"}}}) then {
        _rec set ["lastMoveTime", time];
        continue;
    };

    // Immobilised vehicles: a crew in a vehicle that cannot move waits for
    // ever (the engine never completes its waypoint). The crews of the
    // immobile vehicles get out; with the leader among them the group is
    // released (IDLE: AIC_fnc_updateGroups reclassifies it on foot, the
    // planner and the garrison system take it from there), otherwise the
    // order is given again and the group goes on without the vehicle
    private _immobile = [];
    {
        private _v = objectParent _x;
        if (!isNull _v && {!(_v isKindOf "StaticWeapon")} && {!canMove _v || {(fuel _v) < 0.01}}) then {
            _immobile pushBackUnique _v;
        };
    } forEach ((units _group) select {alive _x});
    // (a tower is on its way: the crew waits for it, AIC_fnc_towCycle)
    if ((_immobile findIf {!isNull (_x getVariable ["AIC_towBy", grpNull]) || {(time - (_x getVariable ["AIC_towWanted", -1e6])) < 300}}) >= 0) then {continue};
    // (a boat crew never leaves its boat: there is nothing to walk on)
    if (_immobile isNotEqualTo [] && {_type != "NAVAL"}) then {
        _abandon pushBack [_group, _rec, _immobile, (objectParent _leader) in _immobile];
        continue;
    };

    // re-issued AIC_STUCK_REISSUES times without moving: the place is not
    // reachable with this order. Released (IDLE), so the next plan or the
    // garrison system gives it something else (another route, another place)
    if ((_rec getOrDefault ["stuckCount", 0]) >= AIC_STUCK_REISSUES) then {
        _giveUp pushBack [_group, _rec];
        continue;
    };
    _reissue pushBack [_group, _task, +_taskPos, _objId, _rec, true];
} forEach (if (_from > 0) then {_keys select [_from, count _keys]} else {_keys});
if (_state isNotEqualTo []) exitWith {_changes};

{
    _x params ["_group", "_cPos", "_cObjId"];
    if (!isNull _group) then {
        [_cmd, _group, "DEFEND", _cPos, _cObjId, true] call AIC_fnc_issueOrder;
    };
} forEach _consolidate;

{
    _x params ["_group", "_rec", "_taskPos", "_objId"];
    if ([_cmd, _group, _rec, _taskPos, _objId] call AIC_fnc_splitForAttack) then {
        _changes = _changes + 1;
    };
} forEach _attackSplits;

{
    private _goLdr = [_x, false] call AIC_fnc_groupLeader;
    if (isNull _goLdr) then { continue };
    private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
    _rec set ["landTries", (_rec getOrDefault ["landTries", 0]) + 1];
    private _base = [_cmd, getPosATL _goLdr] call AIC_fnc_nearestBase;
    private _slot = [_cmd, _x, [_cmd, _base] call AIC_fnc_getObjective, true] call AIC_fnc_parkSlot;
    [_cmd, _x, "RTB", _slot, _base, true] call AIC_fnc_issueOrder;
    // (a gunner or pilot keeps the target of his strike until somebody takes it back: AIC_fnc_tasksAir, AIC_fnc_airReveal)
    {[_x, "doTarget", objNull] call AIC_fnc_do} forEach (units _x);
    _changes = _changes + 1;
} forEach _goHome;

// a recon that ran into the enemy falls back to its rally point (forced: the
// planner's next RETREAT for it is then the same order)
{
    _x params ["_group", "_from"];
    if (!isNull _group) then {
        private _rally = [_cmd, _group, _from] call AIC_fnc_rallyPoint;
        _group setVariable ["AIC_retreatFrom", [_from, time]];
        [_cmd, _group, "RETREAT", _rally, "", true] call AIC_fnc_issueOrder;
    };
} forEach _fallBack;

// a quick-reaction force whose job is done goes back to its base and is its
// QRF again (AIC_fnc_garrisonCycle keeps the role while home is the base)
{
    _x params ["_group", "_base"];
    if (!isNull _group) then {
        ["%1: QRF group %2 returns to '%3', the threat has gone", [_side, groupId _group, _base get "id"]] call AIC_fnc_log;
        private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
        _rec deleteAt "qrfThreatTime";
        [_cmd, _group, "DEFEND", _base get "pos", _base get "id", true] call AIC_fnc_issueOrder;
        _changes = _changes + 1;
    };
} forEach _qrfHome;

// crews of immobilised vehicles get out: the group goes on without them, or
// is released when its leader sat in one of them
{
    _x params ["_group", "_rec", "_vehicles", "_leaderIn"];
    if (isNull _group) then { continue };
    private _dismounted = [];
    {
        private _veh = _x;
        if (_veh isKindOf "Air" && {!isTouchingGround _veh} && {!([_veh] call AIC_fnc_isLanded)}) then {
            if ([_group, _veh, true, true] call AIC_fnc_dismountCarrier) then {
                _dismounted pushBack _veh;
            };
        } else {
            [_group, _veh, false, true] call AIC_fnc_dismountCarrier;
            _dismounted pushBack _veh;
        };
    } forEach _vehicles;
    if (_dismounted isEqualTo []) then { continue };
    _rec set ["ownVehicles", (_rec getOrDefault ["ownVehicles", []]) - _dismounted];
    {
        private _abVeh = _x;
        if ((_abVeh getVariable ["AIC_vehPost", []]) isNotEqualTo [] || {_abVeh getVariable ["AIC_vehHeld", false]} || {_abVeh getVariable ["AIC_vehSlow", false]}) then {
            [_abVeh, _group, true] call AIC_fnc_releaseVehicle;
        };
    } forEach _dismounted;
    {
        if ((_x getVariable ["AIC_dismounted", objNull]) in _dismounted) then {
            _x setVariable ["AIC_dismounted", nil];
        };
    } forEach (units _group);
    private _abLdr = [_group, false] call AIC_fnc_groupLeader;
    private _leaderOut = _leaderIn && { isNull _abLdr || { (objectParent _abLdr) in _dismounted } || { isNull objectParent _abLdr } };
    ["%1: group %2 abandons %3 immobilised vehicle(s) on %4%5", [
        _side, groupId _group, count _dismounted, _rec getOrDefault ["task", ""],
        if (_leaderOut) then {", released"} else {", goes on without them"}
    ]] call AIC_fnc_log;
    if (_leaderOut) then {
        [_rec, true] call AIC_fnc_setIdle;
        [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        [_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    } else {
        if (!_leaderIn) then {
            [_cmd, _group, _rec getOrDefault ["task", "IDLE"], +(_rec getOrDefault ["taskPos", []]), _rec getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder;
        };
    };
    if (!isNull _abLdr) then { _rec set ["lastPos", getPosATL _abLdr]; };
    _rec set ["lastMoveTime", time];
    _rec set ["stuckCount", 0];
    _changes = _changes + 1;
} forEach _abandon;

// given the same order AIC_STUCK_REISSUES times without moving: released
{
    _x params ["_group", "_rec"];
    if (isNull _group) then { continue };
    ["%1: group %2 cannot carry out %3 (not moved after %4 re-issues), released", [
        _side, groupId _group, _rec getOrDefault ["task", ""], _rec getOrDefault ["stuckCount", 0]
    ]] call AIC_fnc_log;
    [_rec, true] call AIC_fnc_setIdle;
    [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
    [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    private _guLdr = [_group, false] call AIC_fnc_groupLeader;
    if (!isNull _guLdr) then { _rec set ["lastPos", getPosATL _guLdr]; };
    _rec set ["lastMoveTime", time];
    _rec set ["stuckCount", 0];
    _changes = _changes + 1;
} forEach _giveUp;

// Re-issue outside the iteration (issueOrder may touch groupData)
{
    _x params ["_group", "_task", "_taskPos", "_objId", "_rec", ["_stuck", true], ["_why", "re-sweep"]];
    if (!isNull _group) then {
        ["%1: group %2 re-issuing %3 (%4, last move %5 s ago)", [
            _cmd getOrDefault ["side", sideUnknown], groupId _group, _task,
            if (_stuck) then {"stuck"} else {_why},
            round (time - (_rec getOrDefault ["lastMoveTime", time]))
        ]] call AIC_fnc_log;
        [_cmd, _group, _task, _taskPos, _objId, true] call AIC_fnc_issueOrder;
        private _reLdr = [_group, false] call AIC_fnc_groupLeader;
        if (!isNull _reLdr) then { _rec set ["lastPos", getPosATL _reLdr]; };
        _rec set ["lastMoveTime", time];
        if (_stuck) then {
            _rec set ["stuckCount", (_rec getOrDefault ["stuckCount", 0]) + 1];
        };
        _changes = _changes + 1;
    };
} forEach _reissue;

if (_calmed > 0 && {!isNil "AIC_ns"} && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["%1: %2 group(s) taken out of lingering COMBAT behaviour", [_side, _calmed]] call AIC_fnc_log;
};

_changes
