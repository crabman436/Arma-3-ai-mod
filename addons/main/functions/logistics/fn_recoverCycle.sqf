/*
    Function: AIC_fnc_recoverCycle

    Description:
        Brings broken groups home (server; setting "recoverBroken"). A
        group whose morale broke (AIC_fnc_updateGroups) falls back to its
        rally spot (AIC_fnc_rallySpot) with the record key "recover":
        {"phase", "spot", "base" (objective id or ""), "place" (a held place
        that is the spot, or ""), "time" (phase start), "tryTime"}. Phases,
        one step per commander cycle:
          RALLY - on its way. Once its retreat is over (task no longer
                  RETREAT; AIC_fnc_monitorOrders ends it) or the leader is
                  within AIC_RECOVER_ARRIVE of the spot, it holds there
                  (DEFEND at the spot, no objective; AIC_fnc_monitorGarrison
                  puts the men into cover) -> WAIT.
          WAIT  - gathering. With "fallBackTogether" what is left of two
                  squads becomes one there (AIC_fnc_joinRemnants), and
                  others on their way to the same spot are waited for,
                  AIC_RALLY_MEET s at most. After AIC_RECOVER_WAIT s at the spot and no
                  engagement in the last 60 s: with no base held, or the
                  spot a base itself, the recovery is over (the garrison
                  system has the group). Else a ride home is asked for
                  (AIC_fnc_findTransport, any distance; AIC_fnc_orderTransport
                  with a DEFEND at the base as the final order) -> RIDE.
                  Without a vehicle it asks again every AIC_RECOVER_RETRY s;
                  after AIC_RECOVER_TIMEOUT s, or as long as the walk takes
                  (AIC_RECOVER_WALK s per m), it walks (DEFEND at the base,
                  AIC_fnc_issueOrder, which may still find it a ride) -> WALK.
                  Half a squad or less does not ask while attack squads wait
                  for a vehicle (record "rideWait") or the next attack
                  gathers or has just left (operation "gather", "left",
                  AIC_NEXT_RIDES s; setting "keepPressure").
          RIDE / WALK - on the way home. The leader within 1.5 x the
                  base's radius of it and the group no longer riding ->
                  HOME: its losses are replaced (AIC_fnc_refillGroup, setting
                  "replaceLosses") and the recovery is over; the garrison
                  system keeps it at the base (its home).
        A group given another order meanwhile (task ATTACK / REINFORCE /
        RECON / SUPPORT / PATROL, or a DEFEND of another place) is left to
        it: the recovery is dropped. So is a dead group's. If the base or rally
        place falls or disappears, the group is redirected to another held base
        (if any): on the ground (marching, waiting for its ride, or aboard a
        ground vehicle or a landed helicopter) it is ordered there at once,
        which ends the ride; in the air only the ride's final order / home
        change, and a helicopter due to land at the fallen base, still more
        than 600 m out, is diverted to an LZ AIC_LZ_OFFSET_HELI short of it
        (AIC_fnc_transportRelocateLz). In WAIT, groups already
        within min(transportMinDistance, 800 m) of the base skip transport
        lookup and march directly (WALK); with "backInTheFight" that is measured
        to where home begins, 1.5 x the base's radius from its middle. With that
        setting a squad does not go home at all when it is fit again or when the
        place it fell back from is ours by now (AIC_fnc_backToFight; recover
        "from": [[objective id, key of the assault], ...]; "fit", "fitSince",
        "fitLate"). Men that could not be replaced upon
        arrival are retried via record keys "refillDue" ([base id, since]) and
        "refillTry" every AIC_RECOVER_RETRY s for up to an hour while the
        group stays at the base. While a record holds "recover",
        AIC_fnc_garrisonCycle sends the group nowhere and
        AIC_fnc_availableGroups leaves it out of the plans.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - groups whose phase changed this cycle

    Example:
        [_cmd] call AIC_fnc_recoverCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith { 0 };
private _side = _cmd getOrDefault ["side", sideUnknown];
private _changes = 0;
private _on = ([_cmd, "recoverBroken"] call AIC_fnc_getSetting) isEqualTo true;
private _together = ([_cmd, "fallBackTogether"] call AIC_fnc_getSetting) isEqualTo true;
private _toEdge = ([_cmd, "backInTheFight"] call AIC_fnc_getSetting) isEqualTo true;
// the vehicles are for the attack first: squads wait for one (AIC_fnc_waitForRide),
// or the next attack is about to leave (AIC_fnc_operationCycle)
// (asked every cycle: AIC_fnc_spareTruck counts from the first time)
private _attackFirst = [_cmd] call AIC_fnc_ridesWanted;
_attackFirst = _attackFirst && { ([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true };
// and for squads that walk to a place of ours under attack
_attackFirst = ((([_cmd] call AIC_fnc_helpWanted) select 0) isNotEqualTo []) || { _attackFirst };

// a recovery given up: the group is left to the garrison system (IDLE where
// it stands, so garrisonCycle homes it; a DEFEND of a held place or the base stays)
private _fnc_giveUp = {
    params ["_grp", "_rec", "_why"];
    private _rc = _rec getOrDefault ["recover", createHashMap];
    if (_toEdge && { "from" in _rc }) then { _rec set ["brokeIn", +(_rc get "from")] }; // (see below)
    _rec deleteAt "recover";
    _rec deleteAt "refillDue";
    if ((_rec getOrDefault ["task", ""]) in ["DEFEND", "RETREAT"] && { (_rec getOrDefault ["objective", ""]) isEqualTo "" }) then {
        [_cmd, _grp, "IDLE", [], "", true] call AIC_fnc_issueOrder;
    };
    ["recover: %1 group %2: %3 (phase %4)", [_side, groupId _grp, _why, _rc getOrDefault ["phase", ""]]] call AIC_fnc_log;
};

// men who cannot get out here: in a flying aircraft, on its ropes or under a parachute
private _fnc_inAir = {
    params ["_rec", "_units"];
    (_rec getOrDefault ["paraStarted", false]) isEqualTo true
    || { (_rec getOrDefault ["ropeBusy", false]) isEqualTo true }
    || { (_units findIf {
        private _v = objectParent _x;
        !isNull _v && { _v isKindOf "Air" } && { !([_v] call AIC_fnc_isLanded) }
    }) >= 0 }
};

// a helicopter on its way to land at the base that fell: that base is a hot
// LZ now, known contacts or not, so it sets down short of it (a rope
// insertion is left to the hot LZ check of AIC_fnc_transportCycle)
private _fnc_divertLz = {
    params ["_grp", "_rec", "_lostPos"];
    private _tGrp = _rec getOrDefault ["transport", grpNull];
    private _veh = _rec getOrDefault ["transportVeh", objNull];
    private _drop = _rec getOrDefault ["dropPos", []];
    if (isNull _tGrp || { !(_veh isKindOf "Helicopter") } || { count _drop < 2 } || { count _lostPos < 2 }) exitWith {};
    private _tRec = _groupData getOrDefault [hashValue _tGrp, createHashMap];
    if (
        (_tRec getOrDefault ["transport", grpNull]) isNotEqualTo _grp
        || { (_rec getOrDefault ["transportPhase", ""]) isNotEqualTo "RIDE" }
        || { (_rec getOrDefault ["insert", "LAND"]) isEqualTo "ROPE" }
        || { (_rec getOrDefault ["paraStarted", false]) isEqualTo true }
        || { (_rec getOrDefault ["aborting", false]) isEqualTo true }
        || { (_drop distance2D _lostPos) >= AIC_LZ_OFFSET_HELI }
        || { (_veh distance2D _drop) <= 600 }
    ) exitWith {};
    private _rides = (values _groupData) select { _x isEqualType createHashMap && { (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORT" } };
    private _helis = (_rides apply { _x getOrDefault ["transportVeh", objNull] }) select { _x isKindOf "Helicopter" };
    private _short = _lostPos getPos [AIC_LZ_OFFSET_HELI, _lostPos getDir _veh];
    if ([_cmd, _rec, _tRec, _tGrp, _veh, "drop", _helis, _rides, _groupData, _short, "hotLzMoved"] call AIC_fnc_transportRelocateLz) then {
        ["recover: the base %1 group %2 is flown to fell, %3 lands short of it at %4", [_side, groupId _grp, groupId _tGrp, (_rec get "dropPos") apply { round _x }]] call AIC_fnc_log;
    };
};

// the setting off: whoever was being recovered is let go
if (!_on) exitWith {
    {
        if (_x isEqualType createHashMap && { count (_x getOrDefault ["recover", createHashMap]) > 0 }) then {
            private _g = _x getOrDefault ["group", grpNull];
            if (!isNull _g) then { [_g, _x, "recovery is off"] call _fnc_giveUp; } else { _x deleteAt "recover"; };
        };
    } forEach (values _groupData);
    0
};

{
    private _rec = _x;
    if !(_rec isEqualType createHashMap) then { continue };
    private _rc = _rec getOrDefault ["recover", createHashMap];
    if (!(_rc isEqualType createHashMap) || { count _rc == 0 }) then { continue };
    private _grp = _rec getOrDefault ["group", grpNull];
    private _alive = if (isNull _grp) then { [] } else { (units _grp) select { alive _x } };
    if (isNull _grp || { _alive isEqualTo [] }) then { _rec deleteAt "recover"; continue };
    private _leader = [_grp] call AIC_fnc_groupLeader;
    if (isNull _leader || { !alive _leader }) then { _leader = _alive select 0; };
    private _task = _rec getOrDefault ["task", "IDLE"];
    private _phase = _rc getOrDefault ["phase", ""];
    private _spot = _rc getOrDefault ["spot", []];
    private _baseId = _rc getOrDefault ["base", ""];
    private _oldBase = _baseId;
    private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
    private _basePos = _base getOrDefault ["pos", []];
    private _baseChanged = false;
    if (!(_basePos isEqualType []) || { count _basePos < 2 } || { (_base getOrDefault ["owner", sideUnknown]) isNotEqualTo _side }) then {
        // the base fell or is gone: another one, if any
        _baseId = [_cmd, getPosATL _leader] call AIC_fnc_nearestBase;
        _base = [_cmd, _baseId] call AIC_fnc_getObjective;
        _basePos = _base getOrDefault ["pos", []];
        _baseChanged = _baseId isNotEqualTo _oldBase;
        _rc set ["base", _baseId];
    };
    private _hasBase = _baseId isNotEqualTo "" && { _basePos isEqualType [] } && { count _basePos >= 2 };

    // re-tasked by the planner or the garrison system: no longer ours
    private _objId = _rec getOrDefault ["objective", ""];
    private _ours = switch (_task) do {
        case "RETREAT"; case "IDLE": { true };
        case "DEFEND": { _objId in ["", _baseId, _oldBase, _rc getOrDefault ["place", ""]] };
        case "TRANSPORTED": { ((_rec getOrDefault ["final", createHashMap]) getOrDefault ["objective", ""]) in [_baseId, _oldBase, ""] };
        default { false };
    };
    // (a job for one that is fit again may be the base or the HQ as well: any order that takes it away from the spot)
    if (_ours && { "fit" in _rc } && { _phase isEqualTo "WAIT" }) then {
        private _to = _rec getOrDefault ["taskPos", []];
        if (_task isEqualTo "TRANSPORTED" || { _task isEqualTo "DEFEND" && { count _to >= 2 } && { count _spot >= 2 } && { (_to distance2D _spot) > 100 } }) then { _ours = false };
    };
    if (!_ours) then {
        // (still not the assault it broke in: AIC_fnc_backToFight, AIC_fnc_allocateForces)
        if (_toEdge && { "from" in _rc }) then { _rec set ["brokeIn", +(_rc get "from")] };
        _rec deleteAt "recover";
        ["recover: %1 group %2 given another job (%3), recovery dropped", [_side, groupId _grp, _task]] call AIC_fnc_log;
        continue;
    };
    private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
    private _calm = !(_engaged isEqualType 0) || { (time - _engaged) > 60 };

    switch (_phase) do {
        case "RALLY": {
            private _placeId = _rc getOrDefault ["place", ""];
            private _place = if (_placeId isNotEqualTo "") then { [_cmd, _placeId] call AIC_fnc_getObjective } else { createHashMap };
            private _placeOwned = count _place > 0 && { (_place getOrDefault ["owner", sideUnknown]) isEqualTo _side };
            if (_placeId isNotEqualTo "" && { !_placeOwned }) then {
                // the rally place fell or is gone: redirect to held base if available, else clear
                _placeId = "";
                _rc set ["place", ""];
                if (_hasBase) then {
                    _spot = +_basePos;
                    _rc set ["spot", _spot];
                    _rc set ["place", _baseId];
                    _placeId = _baseId;
                    _place = _base;
                    _placeOwned = true;
                    _rc set ["tryTime", time];
                    [_cmd, _grp, "RETREAT", _spot, _baseId, true] call AIC_fnc_issueOrder;
                    _task = "RETREAT";
                };
            };
            private _pr = _place getOrDefault ["radius", 300];
            if !(_pr isEqualType 0) then { _pr = 300 };
            private _arrive = if (_placeOwned) then { AIC_NEAR_HQ_GROUND max (_pr * 1.5) } else { AIC_NEAR_HQ_GROUND };
            private _arrived = (count _spot < 2)
                || { (_leader distance2D _spot) < AIC_RECOVER_ARRIVE }
                || { _task isNotEqualTo "RETREAT" && { (_leader distance2D _spot) < _arrive } };
            if (!_arrived) then {
                if (_task isNotEqualTo "RETREAT") then {
                    if ((time - (_rc getOrDefault ["time", time])) > AIC_RECOVER_TIMEOUT) then {
                        [_grp, _rec, "could not reach rally spot in time, left to the garrison system"] call _fnc_giveUp;
                        _changes = _changes + 1;
                    } else {
                        if ((time - (_rc getOrDefault ["tryTime", -1e6])) > 60) then {
                            _rc set ["tryTime", time];
                            [_cmd, _grp, "RETREAT", _spot, _placeId, true] call AIC_fnc_issueOrder;
                        };
                    };
                };
            } else {
                // the spot a held place: its garrison has the group from here
                if (_placeOwned) then {
                    if ((_place getOrDefault ["isBase", false]) isEqualTo true) then {
                        // home already: refill and done (men still missing are
                        // retried while the group stays, as after a ride)
                        _rec set ["home", _placeId];
                        private _added = [_cmd, _grp, _placeId] call AIC_fnc_refillGroup;
                        if (_added > 0) then {
                            [_cmd, _grp, false] call AIC_fnc_setGroupSim;
                            _rec set ["garrisonDone", false];
                            _rec set ["garrisonToken", -1];
                        };
                        if (_task isEqualTo "RETREAT") then {
                            [_cmd, _grp, "DEFEND", _spot, _placeId, true] call AIC_fnc_issueOrder;
                        };
                        if (([_rec] call AIC_fnc_squadSize) < (_rec getOrDefault ["initialSize", 1])) then {
                            _rec set ["refillDue", [_placeId, time]];
                        };
                        _rec deleteAt "recover";
                        _changes = _changes + 1;
                    } else {
                        [_cmd, _grp, "DEFEND", _spot, _placeId, true] call AIC_fnc_issueOrder;
                        _rc set ["phase", "WAIT"];
                        _rc set ["time", time];
                        _changes = _changes + 1;
                    };
                } else {
                    [_cmd, _grp, "DEFEND", _spot, "", true] call AIC_fnc_issueOrder;
                    _rc set ["phase", "WAIT"];
                    _rc set ["time", time];
                    _changes = _changes + 1;
                    ["recover: %1 group %2 gathers at %3, %4", [_side, groupId _grp, mapGridPosition _spot, ["no base to go home to", format ["home is '%1'", _baseId]] select _hasBase]] call AIC_fnc_log;
                };
            };
        };
        case "WAIT": {
            if (_together && { (_rc getOrDefault ["place", ""]) isEqualTo "" }) then {
                if ([_cmd, _rec] call AIC_fnc_joinRemnants) then { _changes = _changes + 1; continue };
            };
            private _waited = time - (_rc getOrDefault ["time", time]);
            if (_waited < AIC_RECOVER_WAIT || { !_calm }) then { continue };
            // (men have just joined: a ride for all of them, in the next cycle)
            if ((time - (_rec getOrDefault ["joinedAt", -1e6])) < AIC_JOIN_SETTLE) then { continue };
            // (others from this fight are on their way here)
            if (_together && { _waited < AIC_RALLY_MEET } && { count _spot >= 2 } && { ((values _groupData) findIf {
                _x isEqualType createHashMap && { private _o = _x getOrDefault ["recover", createHashMap];
                    (_o getOrDefault ["phase", ""]) isEqualTo "RALLY" && { ((_o getOrDefault ["spot", [0, 0]]) distance2D _spot) < 50 } }
            }) >= 0 }) then { continue };
            // (fit again, or its place is ours by now: it does not go home)
            private _fight = [_cmd, _rec] call AIC_fnc_backToFight;
            if (_fight > 0) then {
                if (_fight > 1) then { _changes = _changes + 1 };
                continue
            };
            if (!_hasBase) then { [_grp, _rec, "no base to go home to, left to the garrison system"] call _fnc_giveUp; _changes = _changes + 1; continue };
            // (on its way home it is nobody's again)
            private _fnc_leaves = { params ["_how"]; _rc set ["phase", _how]; _rc set ["time", time]; _rc deleteAt "fit" };
            // (home begins 1.5 x the base's radius from its middle, see RIDE / WALK)
            private _wayHome = _leader distance2D _basePos;
            if (_toEdge) then { _wayHome = (_wayHome - 1.5 * (_base getOrDefault ["radius", 300])) max 0 };
            private _useTransport = ([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true;
            private _minRide = ([_cmd, "transportMinDistance"] call AIC_fnc_getSetting) min 800;
            // (nobody waits for a vehicle in view of a place the enemy holds)
            private _seen = [_cmd, getPosATL _leader] call AIC_fnc_placeSees;
            if (!_useTransport || { _wayHome <= _minRide } || { _seen }) then {
                _rec set ["home", _baseId];
                _rec set ["homeTime", time];
                [_cmd, _grp, "DEFEND", _basePos, _baseId, true] call AIC_fnc_issueOrder;
                // (its last ride was shot up, or an enemy is near: issueOrder did not look for one. Once out of view it
                // is asked about all the same, AIC_fnc_ridesAhead)
                if (_seen && { _useTransport } && { _wayHome > _minRide } && { (_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" }) then { _rec set ["hiddenFirst", true] };
                ["WALK"] call _fnc_leaves;
                _changes = _changes + 1;
                ["recover: %1 group %2 is %3 m from '%4', marches directly%5", [
                    _side, groupId _grp, round (_leader distance2D _basePos), _baseId,
                    if (!_useTransport) then { " (transport disabled)" } else { ["", " (in view of a place the enemy holds)"] select _seen }
                ]] call AIC_fnc_log;
                continue;
            };
            if ((time - (_rc getOrDefault ["tryTime", -1e6])) < AIC_RECOVER_RETRY) then { continue };
            _rc set ["tryTime", time];
            // (never longer than the walk home takes; before they walk even a tank will do)
            private _patience = AIC_RECOVER_TIMEOUT min (AIC_RECOVER_WALK * _wayHome);
            private _late = (time - (_rc getOrDefault ["time", time])) > _patience;
            if (_attackFirst && { !_late } && { (2 * ([_rec] call AIC_fnc_squadSize)) <= (_rec getOrDefault ["initialSize", 0]) }) then { continue };
            private _tGrp = [_cmd, _grp, _basePos, -1, [], _late] call AIC_fnc_findTransport;
            private _ok = !isNil "_tGrp" && { _tGrp isEqualType grpNull } && { !isNull _tGrp }
                && { [_cmd, _tGrp, _grp, _basePos, "DEFEND", _basePos, _baseId] call AIC_fnc_orderTransport };
            if (_ok) then {
                _rec set ["home", _baseId];
                _rec set ["homeTime", time];
                ["RIDE"] call _fnc_leaves;
                _changes = _changes + 1;
                ["recover: %1 group %2 is picked up by %3 and taken home to '%4'", [_side, groupId _grp, groupId _tGrp, _baseId]] call AIC_fnc_log;
            } else {
                if (_late) then {
                    _rec set ["home", _baseId];
                    _rec set ["homeTime", time];
                    [_cmd, _grp, "DEFEND", _basePos, _baseId, true] call AIC_fnc_issueOrder;
                    ["WALK"] call _fnc_leaves;
                    _changes = _changes + 1;
                    ["recover: %1 group %2 waited %3 s for a ride, walks home to '%4'", [_side, groupId _grp, round _patience, _baseId]] call AIC_fnc_log;
                };
            };
        };
        case "RIDE"; case "WALK": {
            if (!_hasBase) then { [_grp, _rec, "no base to go home to, left to the garrison system"] call _fnc_giveUp; _changes = _changes + 1; continue };
            private _r = _base getOrDefault ["radius", 300];
            if !(_r isEqualType 0) then { _r = 300 };
            if (_task isNotEqualTo "TRANSPORTED" && { (_leader distance2D _basePos) < (_r * 1.5) }) then {
                _rec set ["home", _baseId];
                private _n = [_cmd, _grp, _baseId] call AIC_fnc_refillGroup;
                if (_n > 0) then {
                    [_cmd, _grp, false] call AIC_fnc_setGroupSim;
                    _rec set ["garrisonDone", false];
                    _rec set ["garrisonToken", -1];
                };
                _rec deleteAt "recover";
                // what could not be replaced now (a threat near the base, the budget
                // spent) is tried again while the group stays at the base
                _rec set ["refillDue", [_baseId, time]];
                _changes = _changes + 1;
                ["recover: %1 group %2 is home at '%3', %4 men replaced (%5 of %6)", [
                    _side, groupId _grp, _baseId, _n, [_rec] call AIC_fnc_squadSize, _rec getOrDefault ["initialSize", 0]
                ]] call AIC_fnc_log;
            } else {
                // a ride that ended short of home (aborted), a march given up
                // (stuck -> IDLE) or a base that fell on the way: walk (again)
                private _since = time - (_rc getOrDefault ["time", time]);
                if (_since > AIC_RECOVER_TIMEOUT) then {
                    [_grp, _rec, "could not get home in time, left to the garrison system"] call _fnc_giveUp;
                    _changes = _changes + 1;
                    continue;
                };
                // do not abort a ride mid-flight when the base falls: redirect final/home so the
                // squad marches to the new base after landing. Any other ride would still go to
                // the lost base (it is steered by "dropPos", not by "final"): it ends below
                if (_task isEqualTo "TRANSPORTED" && { [_rec, _alive] call _fnc_inAir }) then {
                    if (_baseChanged) then {
                        _rec set ["home", _baseId];
                        _rec set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +_basePos], ["objective", _baseId]]];
                        _rec set ["taskPos", +_basePos];
                        _rec set ["objective", _baseId];
                        [_grp, _rec, ([_cmd, _oldBase] call AIC_fnc_getObjective) getOrDefault ["pos", []]] call _fnc_divertLz;
                    };
                    continue;
                };
                private _walkAgain = _baseChanged
                    || { _task isEqualTo "IDLE" }
                    || { _phase isEqualTo "RIDE" && { _task isNotEqualTo "TRANSPORTED" } && { _since > 60 } };
                // (a changed base at once: the change is seen in this one cycle only)
                if (_walkAgain && { _baseChanged || { (time - (_rc getOrDefault ["tryTime", -1e6])) > 60 } }) then {
                    _rc set ["tryTime", time];
                    _rec set ["home", _baseId];
                    [_cmd, _grp, "DEFEND", _basePos, _baseId, true] call AIC_fnc_issueOrder;
                    if (_phase isEqualTo "RIDE") then { _rc set ["phase", "WALK"]; _rc set ["time", time]; };
                };
            };
        };
        default { _rec deleteAt "recover" };
    };
} forEach (values _groupData);

// replacements still due (record "refillDue" = [base id, since]): tried again
// every AIC_RECOVER_RETRY s while the group is at that base, for an hour at most
{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then { continue };
    private _due = _rec getOrDefault ["refillDue", []];
    if (!(_due isEqualType []) || { count _due < 2 }) then { continue };
    private _grp = _rec getOrDefault ["group", grpNull];
    private _alive = if (isNull _grp) then { [] } else { (units _grp) select { alive _x } };
    if (isNull _grp || { _alive isEqualTo [] } || { (time - (_due select 1)) > 3600 }) then { _rec deleteAt "refillDue"; continue };
    if ((time - (_rec getOrDefault ["refillTry", -1e6])) < AIC_RECOVER_RETRY) then { continue };
    _rec set ["refillTry", time];
    private _initial = _rec getOrDefault ["initialSize", 0];
    private _men = [_rec] call AIC_fnc_squadSize;
    if (!(_initial isEqualType 0) || { _men >= _initial }) then { _rec deleteAt "refillDue"; continue };
    private _b = [_cmd, _due select 0] call AIC_fnc_getObjective;
    private _bPos = _b getOrDefault ["pos", []];
    private _r = _b getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then { _r = 300 };
    private _ldr = [_grp] call AIC_fnc_groupLeader;
    if (isNull _ldr || { !alive _ldr }) then { _ldr = _alive select 0; };
    if (count _b == 0 || { (_b getOrDefault ["owner", sideUnknown]) isNotEqualTo _side } || { !(_bPos isEqualType []) } || { count _bPos < 2 } || { ((getPosATL _ldr) distance2D _bPos) > (_r * 1.5) }) then { _rec deleteAt "refillDue"; continue };
    private _added = [_cmd, _grp, _due select 0] call AIC_fnc_refillGroup;
    if (_added > 0) then {
        [_cmd, _grp, false] call AIC_fnc_setGroupSim;
        _rec set ["garrisonDone", false];
        _rec set ["garrisonToken", -1];
        if ((_men + _added) >= _initial) then { _rec deleteAt "refillDue"; };
    };
} forEach _groupData;

_changes
