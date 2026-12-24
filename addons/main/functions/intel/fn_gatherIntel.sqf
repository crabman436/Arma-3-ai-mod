/*
    Function: AIC_fnc_gatherIntel

    Description:
        Builds the commander's picture of the enemy from what its own groups
        actually know (no omniscience).

        Algorithm (one engine target query per observer):
          - collect the leaders of all commanded groups once ([group, leader]);
            a scout drone (AIC_fnc_droneCycle) is one more pair of eyes for the
            squad of the man who flies it, as long as he is fit;
          - every observer leader lists the hostile targets it knows within
            AIC_INTEL_RANGE (AIC_fnc_hostileTargets: perceived position,
            perceived side, position error, the object, when last seen). A
            leader on a headless client cannot be asked here (AI knowledge exists only where it is local): its
            client's last report is used instead (AIC_fnc_hcKnown, the same
            rows plus the last-seen time; none when older than AIC_HC_STALE). A target counts once the observer has
            recognised it as a hostile side, and the group it belongs to
            (its own group, or its commander's for a vehicle) is a contact;
          - perceived position = the observer's with the smallest position
            error (z forced to 0, ATL; "err" preserved on the contact
            record), lastSeen = newest targetKnowledge last-seen time across
            all observers;
          - detected groups get a fresh contact record (type / power via
            AIC_fnc_classifyGroup / AIC_fnc_groupPower, counting only the
            members and vehicles some observer knows: record "known", the
            objects seen; unseen members of the group are not exposed);
            "gunCars" = light vehicles among them with a manned weapon;
          - velocity ("vel", smoothed, 2D) = the movement of ONE object, the
            one that gave the last cycle's position ("posObj", seen at
            "posSeen"), between two accurate sightings 5..90 s apart; zero
            when it was not seen again: two members of a squad standing
            still apart from each other are no movement;
          - previous contacts not detected this cycle are kept with their old
            (stale) data while lastSeen is within 300 s and the enemy group
            still has alive units; otherwise they are forgotten.
          - late and rough reports (setting "lateReports"): what a group
            sees reaches the commander AIC_REPORT_MIN to AIC_REPORT_MAX s
            after it first sees that enemy group (half as long again while it
            is under fire; at once within AIC_REPORT_HQ m of the HQ). Own
            group record "reports": enemy group -> [last seen, due at]. A
            group that is wiped out before that has told nobody. The
            position on the contact is off by up to AIC_REPORT_OFF m,
            growing with the distance to the observer (record "seenPos" = the
            one perceived, "err" = at least the shift), the strength by up to
            AIC_REPORT_ROUGH (record "reportFactor", getting better every
            cycle it is watched). A contact nobody sees any more loses
            weight, down to AIC_REPORT_FADE of its power when it is
            forgotten (record "powerSeen").
        Writes "knownEnemies" (array of contact records) and "enemyPower".
          - reconnaissance: the contacts a group on task "RECON" itself
            saw (its leader's targetKnowledge last-seen time) after the job
            began (record "reconStart") and within AIC_EST_FRESH s, within
            its objective's radius plus AIC_RECON_CONFIRM_RANGE, confirm the
            objective's enemy estimate: "estPower" becomes at least their
            summed power, "estTime" and "reconSeen" are set to now and
            "reconContacts" to the number of enemy groups seen
            (AIC_fnc_monitorOrders then ends the job;
            AIC_fnc_updateObjectives decays the estimate from there). Old
            knowledge the scout's group had before it set out, or a
            sighting that is no longer fresh, confirms nothing.

    Parameters:
        0: HASHMAP - commander
        1: NUMBER  - (optional) stop asking the leaders at this diag_tickTime
                     and go on in the next call, default 0: all in one go
                     (AIC_fnc_runSteps)
        2: ARRAY   - (optional) where it stopped, filled and emptied by this
                     function: hand over the same array until it is empty

    Returns:
        ARRAY - the "knownEnemies" contact records ([] when it stopped before the end)

    Example:
        [_cmd] call AIC_fnc_gatherIntel;
        systemChat str count (_cmd get "knownEnemies");
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_end", 0, [0]], ["_state", [], [[]]]];

if (count _cmd == 0) exitWith { [] };

private _side = _cmd getOrDefault ["side", sideUnknown];
if !(_side in [west, east, independent, civilian]) exitWith { [] };

// (where the call before stopped)
_state params [["_from", 0], ["_now", time], ["_observers", []], ["_reconJobs", createHashMap], ["_best", createHashMap], ["_observed", createHashMap]];
_state resize 0;
private _forgetAfter = 300;
private _late = ([_cmd, "lateReports"] call AIC_fnc_getSetting) isEqualTo true;
private _hqPos = _cmd getOrDefault ["hq", []];
// (no command post, AIC_fnc_commandPost: nobody at the headquarters takes a report, and all are slower)
private _slow = 1;
if ((_cmd getOrDefault ["postDown", false]) isEqualTo true) then { _hqPos = []; _slow = AIC_POST_SLOW_REPORTS; };
// has the report about this enemy group reached the commander by now?
private _fnc_reported = {
    params ["_rec", "_key", "_leader"];
    if (count _rec == 0 || { count _hqPos >= 2 && { (_leader distance2D _hqPos) < AIC_REPORT_HQ } }) exitWith { true };
    private _reports = _rec getOrDefault ["reports", createHashMap, true];
    private _r = _reports getOrDefault [_key, []];
    if (_r isEqualTo [] || { (_now - (_r select 0)) > _forgetAfter }) then {
        private _delay = _slow * (AIC_REPORT_MIN + random (AIC_REPORT_MAX - AIC_REPORT_MIN));
        private _hitAt = _rec getOrDefault ["lastHit", -1e6];
        if (_hitAt isEqualType 0 && { (_now - _hitAt) < 30 }) then { _delay = _delay * 1.5; };
        _r = [_now, _now + _delay];
        _reports set [_key, _r];
    };
    _r set [0, _now];
    _now >= (_r select 1)
};
// leaders on a headless client: AI knowledge exists only there, so their
// client's last report stands in for AIC_fnc_hostileTargets
private _hcKnown = [] call AIC_fnc_hcKnown;

// ------------------------------------------------------------ own observers
if (_from == 0) then {
    _observers = ((_cmd getOrDefault ["groups", []]) select { !isNull _x && { alive leader _x } }) apply {
        [_x, leader _x]
    };
    {
        private _man = _y getOrDefault ["man", objNull];
        private _pilot = driver (_y getOrDefault ["veh", objNull]);
        if (alive _man && { alive _pilot } && { !captive _man } && { (_man getVariable ["AIC_down", -1]) < 0 }) then {
            _observers pushBack [group _man, leader (group _pilot)];
        };
    } forEach (_cmd getOrDefault ["drones", createHashMap]);
};

// ------------------------------------------------------------ previous contacts by group hash
private _previous = createHashMap;
{
    private _g = _x getOrDefault ["group", grpNull];
    if (!isNull _g) then { _previous set [hashValue _g, _x]; };
} forEach (_cmd getOrDefault ["knownEnemies", []]);

private _contacts = [];
private _seen = createHashMap; // hashValue -> true for groups detected this cycle

// ------------------------------------------------------------ own groups on reconnaissance
// hashValue own group -> [objective record, HashMap hashValue enemy group -> true, job start]
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (_from == 0 && { _groupData isEqualType createHashMap }) then {
    {
        if (_y isEqualType createHashMap && { (_y getOrDefault ["task", ""]) isEqualTo "RECON" }) then {
            private _objId = _y getOrDefault ["objective", ""];
            private _o = if (_objId isEqualType "") then { [_cmd, _objId] call AIC_fnc_getObjective } else { createHashMap };
            private _start = _y getOrDefault ["reconStart", -1];
            if !(_start isEqualType 0) then { _start = -1; };
            if (count _o > 0) then { _reconJobs set [_x, [_o, createHashMap, _start]]; };
        };
    } forEach _groupData;
};

// ------------------------------------------------------------ what the observers know
// one target query per observer leader: every target it knows about with the
// perceived position, perceived side and position error, in one engine call
if (_observers isNotEqualTo []) then {
    // hashValue enemy group -> [minErr, bestPos, group, maxSeen, object at bestPos, when it was seen,
    //     last cycle's "posObj", its sighting now [err, pos, seen] or []]
    // (_observed: hashValue enemy group -> objects of it some observer knows)
    {
        if (_end > 0 && { _forEachIndex > 0 } && { diag_tickTime >= _end }) then {
            _state append [_from + _forEachIndex, _now, _observers, _reconJobs, _best, _observed];
            break
        };
        _x params ["_ownGroup", "_ownLeader"];
        private _ownKey = hashValue _ownGroup;
        private _isRecon = _ownKey in _reconJobs;
        private _ownRec = if (_groupData isEqualType createHashMap) then { _groupData getOrDefault [_ownKey, createHashMap] } else { createHashMap };
        private _reconKeys = 0;
        private _reconStart = -1;
        private _reconObjPos = [];
        private _reconObjRange = 0;
        if (_isRecon) then {
            private _job = _reconJobs get _ownKey;
            private _reconObj = _job select 0;
            _reconKeys = _job select 1;
            _reconStart = _job select 2;
            private _rPos = _reconObj getOrDefault ["pos", []];
            if (_rPos isEqualType [] && { count _rPos >= 2 } && { (_rPos select 0) isEqualType 0 } && { (_rPos select 1) isEqualType 0 }) then {
                _reconObjPos = _rPos;
                private _rRad = _reconObj getOrDefault ["radius", 300];
                if !(_rRad isEqualType 0) then { _rRad = 300; };
                _reconObjRange = _rRad + AIC_RECON_CONFIRM_RANGE;
            };
        };
        private _local = local _ownLeader;
        private _rows = if (_local) then {
            [_ownLeader, _side, AIC_INTEL_RANGE] call AIC_fnc_hostileTargets
        } else {
            // the client's report may be a while old: check it again
            ((_hcKnown getOrDefault [_ownKey, [[]]]) select 0) select {
                private _rObj = _x select 4;
                private _rSide = _x select 2;
                !isNull _rObj
                && { alive _rObj }
                && { _rSide in [west, east, independent, civilian] }
                && { _rSide != _side }
                && { (_side getFriend _rSide) < AIC_HOSTILE_FRIEND }
            }
        };
        if (_local && { count _rows > AIC_HC_ROWS }) then {
            if (_isRecon && { _reconObjPos isNotEqualTo [] }) then {
                // keep targets near the scout's objective ahead of closer distractors
                private _objIdx = [];
                private _otherIdx = [];
                {
                    private _tPos = _x select 0;
                    private _entry = [_tPos distance2D _ownLeader, _forEachIndex];
                    if ((_tPos distance2D _reconObjPos) <= _reconObjRange) then {
                        _objIdx pushBack _entry;
                    } else {
                        _otherIdx pushBack _entry;
                    };
                } forEach _rows;
                _objIdx sort true;
                private _keep = _objIdx select [0, AIC_HC_ROWS];
                private _rem = AIC_HC_ROWS - count _keep;
                if (_rem > 0 && { _otherIdx isNotEqualTo [] }) then {
                    _otherIdx sort true;
                    _keep append (_otherIdx select [0, _rem]);
                };
                _rows = _keep apply { _rows select (_x select 1) };
            } else {
                private _byDist = [];
                { _byDist pushBack [(_x select 0) distance2D _ownLeader, _forEachIndex]; } forEach _rows;
                _byDist sort true;
                _rows = (_byDist select [0, AIC_HC_ROWS]) apply { _rows select (_x select 1) };
            };
        };
        {
            _x params ["_tPos", "", "", "", "_obj", "_err", ["_seenAt", -1, [0]]];
            private _eg = if (_obj isKindOf "CAManBase") then { group _obj } else { group (effectiveCommander _obj) };
            if (isNull _eg) then { continue };
            private _key = hashValue _eg;
            if (_late && { !([_ownRec, _key, _ownLeader] call _fnc_reported) }) then { continue };
            if !(_err isEqualType 0) then { _err = 1e6; };
            // a scout confirms only what it saw itself on this job, lately
            // (not knowledge its group had before it set out)
            if (_isRecon && { _seenAt > _reconStart } && { (_now - _seenAt) <= AIC_EST_FRESH }) then {
                _reconKeys set [_key, true];
            };
            private _objs = _observed getOrDefault [_key, []];
            _objs pushBackUnique _obj;
            _observed set [_key, _objs];
            private _cur = _best getOrDefault [_key, []];
            if (_cur isEqualTo []) then {
                private _prevObj = (_previous getOrDefault [_key, createHashMap]) getOrDefault ["posObj", objNull];
                _cur = [_err, [_tPos select 0, _tPos select 1, 0], _eg, _seenAt, _obj, _seenAt, _prevObj, [], _ownLeader distance2D _tPos];
                _best set [_key, _cur];
            } else {
                if (_err < (_cur select 0)) then {
                    _cur set [0, _err];
                    _cur set [1, [_tPos select 0, _tPos select 1, 0]];
                    _cur set [4, _obj];
                    _cur set [5, _seenAt];
                    _cur set [8, _ownLeader distance2D _tPos];
                };
                if (_seenAt > (_cur select 3)) then {
                    _cur set [3, _seenAt];
                };
            };
            if (_obj isEqualTo (_cur select 6) && { _err < ((_cur select 7) param [0, 1e9]) }) then {
                _cur set [7, [_err, [_tPos select 0, _tPos select 1, 0], _seenAt]];
            };
        } forEach _rows;
    } forEach (if (_from > 0) then { _observers select [_from, count _observers] } else { _observers });
    if (_state isNotEqualTo []) exitWith {};

    {
        _y params ["_err", "_bestPos", "_eg", "_lastSeen", "_posObj", "_posSeen", "", "_again", ["_seenFrom", 0]];
        // a misread side is no contact
        private _eSide = side _eg;
        if (!(_eSide in [west, east, independent, civilian]) || { _eSide == _side } || { (_side getFriend _eSide) >= AIC_HOSTILE_FRIEND }) then { continue };
        private _alive = (units _eg) select { alive _x };
        if (_alive isEqualTo []) then { continue };

        if ((_bestPos select 0) == 0 && { (_bestPos select 1) == 0 }) then {
            private _ePos = getPosATL (_alive select 0);
            _bestPos = [_ePos select 0, _ePos select 1, 0];
            _posObj = objNull;
        };

        private _known = (_observed getOrDefault [_x, []]) select { alive _x };
        private _rec = _previous getOrDefault [_x, createHashMap];
        private _prevSeen = _rec getOrDefault ["lastSeen", -1];
        if !(_prevSeen isEqualType 0) then { _prevSeen = -1; };
        private _prevPos = _rec getOrDefault ["seenPos", _rec getOrDefault ["pos", []]];
        private _prevErr = _rec getOrDefault ["seenErr", _rec getOrDefault ["err", 1e6]];
        if !(_prevErr isEqualType 0) then { _prevErr = 1e6; };
        private _prevPosSeen = _rec getOrDefault ["posSeen", -1];
        if (_lastSeen <= 0) then {
            // reported-only targets with no direct sighting keep their real
            // timestamp if known, otherwise fall back to now
            _lastSeen = if (_prevSeen > 0) then { _prevSeen } else { _now };
        } else {
            _lastSeen = _lastSeen max _prevSeen;
        };
        _rec set ["group", _eg];
        _rec set ["pos", _bestPos];
        _rec set ["err", _err];
        _rec set ["seenPos", _bestPos];
        _rec set ["seenErr", _err];
        if (_late) then {
            // the same shift for a while, not a new one every cycle
            private _off = _rec getOrDefault ["reportOff", []];
            if (_off isEqualTo [] || { (_now - (_off select 2)) > 120 }) then {
                _off = [random 360, random 1, _now];
                _rec set ["reportOff", _off];
            };
            private _shift = (_off select 1) * linearConversion [100, 1500, _seenFrom, 5, AIC_REPORT_OFF, true];
            private _told = _bestPos getPos [_shift, _off select 0];
            _rec set ["pos", [_told select 0, _told select 1, 0]];
            _rec set ["err", _err max _shift];
        };
        _rec set ["posObj", _posObj];
        _rec set ["posSeen", _posSeen];
        _rec set ["known", _known];
        // at least one man: a contact is never nothing (also when the members
        // seen are dead and the rest was never seen: [] would mean "all")
        private _cType = "INF";
        if (_known isEqualTo []) then {
            _rec set ["type", "INF"];
            _rec set ["power", 1];
            _rec set ["aaLevel", 0];
            _rec set ["airborne", false];
            _rec set ["gunCars", 0];
        } else {
            _cType = [_eg, _known] call AIC_fnc_classifyGroup;
            _rec set ["type", _cType];
            _rec set ["power", ([_eg, _known] call AIC_fnc_groupPower) max 1];
            _rec set ["aaLevel", [_eg, _known] call AIC_fnc_airDefence];
            private _isAirborne = _cType in ["HELI", "PLANE"] && {
                (_known findIf { _x isEqualType objNull && { alive _x } && { _x isKindOf "Air" } && { isTouchingGround _x } }) < 0
            };
            _rec set ["airborne", _isAirborne];
            private _cars = [];
            {
                private _v = if (_x isKindOf "CAManBase") then { objectParent _x } else { _x };
                if (!isNull _v && { alive _v } && { ([_v] call AIC_fnc_vehicleType) isEqualTo "MOTOR" }) then { _cars pushBackUnique _v; };
            } forEach _known;
            _rec set ["gunCars", { ([_x, true] call AIC_fnc_vehicleWeapons) isNotEqualTo [] } count _cars];
        };
        if (_late) then {
            if (_rec getOrDefault ["airborne", false]) then { _rec set ["pos", _bestPos]; };
            private _factor = _rec getOrDefault ["reportFactor", 1 - AIC_REPORT_ROUGH + random (2 * AIC_REPORT_ROUGH)];
            _rec set ["power", ((_rec get "power") * _factor) max 1];
            _rec set ["reportFactor", 1 + (_factor - 1) * 0.8];
        };
        _rec set ["powerSeen", _rec get "power"];
        // smoothed 2D velocity when two accurate sightings of the same object
        // (not of two members of the group) are 5..90 s apart
        private _vel = [0, 0, 0];
        _again params [["_againErr", 1e6], ["_againPos", [0, 0, 0]], ["_againSeen", -1]];
        private _dt = if (_againSeen > 0 && { _prevPosSeen > 0 }) then { _againSeen - _prevPosSeen } else { -1 };
        if (
            _dt >= 5 && { _dt <= 90 }
            && { _againErr < 100 } && { _prevErr < 100 }
            && { (_againPos select 0) != 0 || { (_againPos select 1) != 0 } }
            && { _prevPos isEqualType [] } && { count _prevPos >= 2 }
            && { (_prevPos select 0) isEqualType 0 } && { (_prevPos select 1) isEqualType 0 }
        ) then {
            private _inst = [((_againPos select 0) - (_prevPos select 0)) / _dt, ((_againPos select 1) - (_prevPos select 1)) / _dt, 0];
            if ((vectorMagnitude _inst) <= 350) then {
                private _oldVel = _rec getOrDefault ["vel", []];
                _vel = if (_oldVel isEqualType [] && { count _oldVel >= 2 } && { (_oldVel select 0) isEqualType 0 } && { (_oldVel select 1) isEqualType 0 } && { (vectorMagnitude _oldVel) > 0 }) then {
                    [(_oldVel select 0) * 0.4 + (_inst select 0) * 0.6, (_oldVel select 1) * 0.4 + (_inst select 1) * 0.6, 0]
                } else {
                    _inst
                };
            };
        };
        _rec set ["vel", _vel];
        _rec set ["lastSeen", _lastSeen];
        _contacts pushBack _rec;
        _seen set [_x, true];
    } forEach _best;
};

if (_state isNotEqualTo []) exitWith { [] };

// ------------------------------------------------------------ reconnaissance confirms the estimate
// merge confirmed enemy group keys per objective so two scouts confirming the
// same objective in one cycle combine without double-counting or overwriting;
// track whether any reporting scout arrived or waited AIC_RECON_OBSERVE_WAIT s
private _confirmed = createHashMap;
{
    _y params ["_obj", "_keys"];
    if (count _keys == 0) then { continue };
    private _oId = _obj getOrDefault ["id", ""];
    if (!(_oId isEqualType "") || { _oId isEqualTo "" }) then { continue };
    private _sRec = _groupData getOrDefault [_x, createHashMap];
    private _arrived = _sRec isEqualType createHashMap && {
        private _ra = _sRec getOrDefault ["reconArrive", -1];
        _ra isEqualType 0 && { _ra >= 0 }
    };
    private _entry = _confirmed get _oId;
    if (isNil "_entry") then {
        private _merged = createHashMap;
        _merged merge [_keys, true];
        _confirmed set [_oId, [_obj, _merged, [_x], _arrived]];
    } else {
        (_entry select 1) merge [_keys, true];
        (_entry select 2) pushBack _x;
        if (_arrived) then { _entry set [3, true]; };
    };
} forEach _reconJobs;

{
    _y params ["_obj", "_keys", "_scoutKeys", "_anyArrived"];
    private _oPos = _obj getOrDefault ["pos", []];
    if (!(_oPos isEqualType []) || { count _oPos < 2 }) then { continue };
    private _oRadius = _obj getOrDefault ["radius", 300];
    if !(_oRadius isEqualType 0) then { _oRadius = 300; };
    private _sum = 0;
    private _n = 0;
    {
        if (
            (hashValue (_x getOrDefault ["group", grpNull])) in _keys
            && { !((_x getOrDefault ["airborne", false]) isEqualTo true) }
            && { ((_x get "pos") distance2D _oPos) <= (_oRadius + AIC_RECON_CONFIRM_RANGE) }
        ) then {
            private _p = _x getOrDefault ["power", 0];
            if (_p isEqualType 0) then { _sum = _sum + _p; };
            _n = _n + 1;
        };
    } forEach _contacts;
    if (_n > 0) then {
        private _est = _obj getOrDefault ["estPower", 0];
        if !(_est isEqualType 0) then { _est = 0; };
        _obj set ["estPower", _est max _sum];
        _obj set ["estTime", _now];
        // report immediately on first ground sighting for estPower, but finish
        // the recon job only once at OP, multiple/strong contacts seen, or 30 s elapsed
        private _readyConfirm = _anyArrived || { _n >= 2 } || { _sum >= 4 };
        {
            private _sRec = _groupData getOrDefault [_x, createHashMap];
            if (_sRec isEqualType createHashMap && { count _sRec > 0 }) then {
                private _rs = _sRec getOrDefault ["reconStart", -1];
                private _fs = _sRec getOrDefault ["reconFirstSeen", -1];
                if (!(_fs isEqualType 0) || { _fs < 0 } || { _rs isEqualType 0 && { _fs < _rs } }) then {
                    _sRec set ["reconFirstSeen", _now];
                } else {
                    if ((_now - _fs) >= 30) then { _readyConfirm = true; };
                };
            };
        } forEach _scoutKeys;
        if (_readyConfirm) then {
            _obj set ["reconSeen", _now];
            _obj set ["reconContacts", _n];
        };
        if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
            ["gatherIntel: %1 recon reports %2 enemy groups (power %3) at '%4'%5", [_side, _n, _sum, _obj getOrDefault ["id", ""], [" (observing)", ""] select _readyConfirm]] call AIC_fnc_log;
        };
    };
} forEach _confirmed;

// ------------------------------------------------------------ keep recent, not re-detected contacts
{
    private _rec = _y;
    if !(_x in _seen) then {
        private _g = _rec getOrDefault ["group", grpNull];
        private _maxAge = [_forgetAfter, 45] select ((_rec getOrDefault ["airborne", false]) isEqualTo true);
        if (
            !isNull _g
            && { ((units _g) findIf { alive _x }) > -1 }
            && { (_now - (_rec getOrDefault ["lastSeen", -1e6])) <= _maxAge }
        ) then {
            // an old report weighs less and less
            if (_late) then {
                _rec set ["power", ((_rec getOrDefault ["powerSeen", _rec getOrDefault ["power", 1]])
                    * linearConversion [60, _forgetAfter, _now - (_rec getOrDefault ["lastSeen", _now]), 1, AIC_REPORT_FADE, true]) max 1];
            };
            _contacts pushBack _rec;
        };
    };
} forEach _previous;

// ------------------------------------------------------------ store
private _enemyPower = 0;
{ _enemyPower = _enemyPower + (_x getOrDefault ["power", 0]); } forEach _contacts;

_cmd set ["knownEnemies", _contacts];
_cmd set ["enemyPower", _enemyPower];
_cmd set ["threatGridTime", -1];
_cmd set ["threatRev", (_cmd getOrDefault ["threatRev", 0]) + 1];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["gatherIntel: %1 knows %2 enemy groups (power %3, %4 fresh)", [_side, count _contacts, _enemyPower, count _seen]] call AIC_fnc_log;
};

_contacts
