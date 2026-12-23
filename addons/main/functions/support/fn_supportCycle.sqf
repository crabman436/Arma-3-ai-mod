/*
    Function: AIC_fnc_supportCycle

    Description:
        Fire support / CAS step of the commander cycle (server only).

        Artillery (if "useArtillery" and "artyCooldown" elapsed since
        "lastArtyTime"): walks the threat clusters strongest first (only
        clusters with power >= 2, a contact seen within the last 120 s, and
        at least one non-air [or grounded aircraft] contact with position
        error "err" <= 500 m; defensive illumination also skips air-only
        clusters),
        finds an ARTY group with a gun that has the cluster centre
        inRangeOfArtillery (non-smoke/illum magazine) and calls
        AIC_fnc_fireMission. If that mission is refused (e.g. danger close)
        the next cluster / group is tried; one battery fires per cycle. Rounds per gun scale with cluster
        power (2..6).

        Fire plan (setting "firePlan"; off = as above):
        - "artyCooldown" is the turn of each battery (record "lastHE"), not of
          the side: every battery whose turn it is fires in the same cycle,
          one per target. A target fired at within "artyCooldown" gets
          another battery only from power AIC_FIRE_MASS on;
        - all batteries in range fire before an assault, shared out over the
          enemies known there, AIC_FIRE_SPREAD m apart where nobody is seen
          (assault "prepShot");
        - a supporting attack that starts with the main one (AIC_fnc_hHour) has
          a share in "prepTarget" ([position, time, share]): that part of the
          batteries, once. Until the main attack's fire has come the guns
          keep their turn for it (also without "firePlan"), save for enemies
          near a place of ours;
        - when it goes in the fire lifts: nothing on the place any more
          (AIC_fnc_fireLifted), a battery takes the way out behind it;
        - enemies near a place we hold come first after that, and on an alarm
          the planned target on the way they come is fired at
          (AIC_fnc_firePlan);
        - while an assault is forming up, the shells for the fire before it
          are kept (AIC_fnc_gunReserve, also without "firePlan"), save for
          enemies near a place of ours;
        - the side fires AIC_FIRE_ROUNDS_MIN rounds of high explosive in half
          an "artyCooldown" (a minute) at most ("heLog").

        Smoke ("smokeRequests"): one request served per cycle, the assaults'
        screens before those of broken squads ("_defSmoke_" ids,
        AIC_fnc_updateGroups). Each kind has its own AIC_SMOKE_COOLDOWN
        ("lastSmokeTime" / "lastDefSmokeTime"), so a broken squad's screen
        never holds an assault's back.

        Air (if "useAir"; a new sortie waits for "airCooldown" since
        "lastAirTime", an aircraft already up on a sortie with ammunition
        left goes straight on; no strike with own troops within
        AIC_CAS_DANGER_CLOSE of the target, none on a cluster with an
        anti-air vehicle, no helicopter where a shoulder launcher was seen;
        danger close counts every alive unit of the own and allied sides,
        vehicle crews included, within AIC_CAS_DANGER_CLOSE plus the
        cluster's spread of its centre (engine nearEntities query);
        planes are sent at armour, gunships at infantry; AIC_fnc_airDefence):
        walks the threat clusters strongest first (setting
        "gunshipsWithAssault": those at an assault that goes in before all
        others, there at the strongest enemy clear of our own men (planes
        with the wide margin as elsewhere), and
        helicopters are kept for it at first: AIC_fnc_assaultsToSupport)
        and tasks the nearest
        available armed HELI/PLANE group within reach (helis 6 km, planes
        15 km) with AIC_fnc_tasksAir. An air group is available when its
        task is "IDLE", or "SUPPORT" and it has reached its loiter waypoint
        (or the sortie is older than 600 s), it can move, has fuel >= 25 %
        and real weapons (not only countermeasures); a plane done with its
        sortie and due for its turnaround (no combat ammo, fuel below
        AIC_PLANE_RTB_FUEL or damage above 0.3) is left to
        AIC_fnc_rearmCycle while a held airfield can take it and it is not
        waiting on a rearmGaveUp retry cooldown (AIC_REARM_RETRY). With
        "useTransport" on,
        helicopters armed only with machine guns (AIC_fnc_vehicleArmament
        < 2, i.e. door gunners) are left to the transport system. Clusters
        already being struck by another air group (within 300 m) are skipped.

        Weather (AIC_fnc_flyingWeather): no CAS tasking at all while fog >
        AIC_CAS_MAX_FOG or rain > AIC_CAS_MAX_RAIN; helicopters are not
        tasked while the wind is stronger than AIC_HELI_MAX_WIND m/s
        (planes still are). Once the commander has at least one group, an
        aircraft already airborne on a sortie (task "SUPPORT") when the
        weather closes in for its kind is called home: RTB with force
        (AIC_fnc_issueOrder: its home, else the HQ), checked before targets.
        Artillery is not affected.

        Groups owned by the transport system (task "TRANSPORT",
        "TRANSPORTED" or "RTB") are never used for fire support or CAS:
        a helicopter ferrying troops or flying home after a drop is left
        alone.

        Jev advice (commander "advice", AIC_fnc_jevAdvisor; "jevWeight" 0
        = off): prep_fires p > AIC_ADVICE_YES with confidence >=
        AIC_ADVICE_SURE while the main effort's (or "_assault"'s)
        assault (or, without one, the one staging assault) is in
        state "STAGE" puts that objective first for the artillery only
        (the commander's "prepTarget" and the CAS order are left as they
        are); with no fresh cluster within 600 m the objective centre itself
        is shelled with a short mission. Counter-battery against a fresh
        enemy ARTY cluster (<= 60 s) halves the effective HE cooldown
        (floor 45 s); moving ground clusters get ballistic lead from
        getArtilleryETA (capped 250 m), and wide clusters (> 30 m spread)
        fire with battery sheaf dispersion. Fresh airborne contacts let
        idle AA-armed aircraft scramble for CAP-only on a 30 s "lastCapTime"
        floor, bypassing ground "airCooldown"; one sortie per airborne
        contact: those within 800 m of an unfinished intercept's target
        (record "capGroup", where it is seen now) or target spot are left
        to it. A ground strike goes before an intercept, except of an armed
        aircraft (AIC_fnc_vehicleArmament 2: not a transport with door guns)
        within AIC_CAP_FIRST_RANGE of one of our groups, bases or aircraft.
        Cooldown and danger close apply as always.

    Parameters:
        0: HASHMAP - commander

    Returns:
        ARRAY - [artyFired (BOOL), airTasked (BOOL)]

    Example:
        [_cmd] call AIC_fnc_supportCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith { [false, false] };
if (count _cmd == 0) exitWith { [false, false] };

private _threats = (_cmd getOrDefault ["threats", []]) select { _x isEqualType createHashMap && { count (_x getOrDefault ["pos", []]) >= 2 } };

private _groups = _cmd getOrDefault ["groups", []];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (_groups isEqualTo []) exitWith { [false, false] };

private _now = time;
private _retreatThreshold = [_cmd, "retreatThreshold"] call AIC_fnc_getSetting;

// Jev advice (AIC_fnc_jevAdvisor): prep_fires asks for artillery on the main
// effort while its assault is still forming up (state "STAGE"); without a
// main effort named, on the one staging assault
private _prepPos = [];
private _advice = _cmd getOrDefault ["advice", createHashMap];
if !(_advice isEqualType createHashMap) then { _advice = createHashMap; };
if ((([_cmd, "jevWeight"] call AIC_fnc_getSetting) max 0) > 0 && { count _advice > 0 }) then {
    private _rec = _advice getOrDefault ["prep_fires", createHashMap];
    if !(_rec isEqualType createHashMap) then { _rec = createHashMap; };
    private _p = _rec getOrDefault ["value", 0];
    if !(_p isEqualType 0) then { _p = 0; };
    private _conf = _rec getOrDefault ["confidence", 0];
    if !(_conf isEqualType 0) then { _conf = 0; };
    if (_p > AIC_ADVICE_YES && { _conf >= AIC_ADVICE_SURE }) then {
        private _assaults = _cmd getOrDefault ["assaults", createHashMap];
        if !(_assaults isEqualType createHashMap) then { _assaults = createHashMap; };
        private _meRec = _advice getOrDefault ["main_effort", createHashMap];
        if !(_meRec isEqualType createHashMap) then { _meRec = createHashMap; };
        private _mainEffort = _meRec getOrDefault ["value", ""];
        if !(_mainEffort isEqualType "") then { _mainEffort = ""; };
        private _staging = (keys _assaults) select {
            private _a = _assaults get _x;
            _a isEqualType createHashMap && { (_a getOrDefault ["state", ""]) isEqualTo "STAGE" }
        };
        private _target = "";
        if (_mainEffort in _staging) then {
            _target = _mainEffort;
        } else {
            private _advAssault = _advice getOrDefault ["_assault", ""];
            if (_advAssault isEqualType "" && { _advAssault in _staging }) then {
                _target = _advAssault;
            } else {
                if (count _staging == 1) then { _target = _staging select 0; };
            };
        };
        if (_target != "") then {
            _prepPos = (_assaults get _target) getOrDefault ["pos", []];
            if !(_prepPos isEqualType []) then { _prepPos = []; };
        };
    };
};
private _hasAirTarget = ((_cmd getOrDefault ["knownEnemies", []]) findIf {
    _x isEqualType createHashMap
        && { (_x getOrDefault ["airborne", false]) isEqualTo true }
        && { (_x getOrDefault ["lastSeen", -1e6]) isEqualType 0 }
        && { (_now - (_x getOrDefault ["lastSeen", -1e6])) <= 45 }
}) >= 0;
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _aaMagCache = AIC_ns getOrDefault ["aaMagClasses", createHashMap];
AIC_ns set ["aaMagClasses", _aaMagCache];
private _fnc_isAaMag = {
    params ["_mag"];
    if (_mag isEqualTo "") exitWith { false };
    private _hit = _aaMagCache get _mag;
    if (!isNil "_hit") exitWith { _hit };
    private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
    private _ok = _ammo isNotEqualTo "" && { (getNumber (configFile >> "CfgAmmo" >> _ammo >> "airLock")) >= 2 };
    _aaMagCache set [_mag, _ok];
    _ok
};
// weather closing in or heli due for maintenance: recall airborne sorties
private _flyWeather = [false] call AIC_fnc_flyingWeather;
private _heliWeather = [true] call AIC_fnc_flyingWeather;
private _sideTop = _cmd getOrDefault ["side", sideUnknown];
{
    private _grp = _x;
    private _rec = _groupData getOrDefault [hashValue _grp, createHashMap];
    if (
        isNull _grp
        || { !((_rec getOrDefault ["task", ""]) isEqualTo "SUPPORT") }
        || { !((_rec getOrDefault ["type", ""]) in ["HELI", "PLANE"]) }
    ) then { continue };
    private _veh = objectParent ([_grp] call AIC_fnc_groupLeader);
    if (isNull _veh || { !alive _veh } || { isTouchingGround _veh }) then { continue };
    private _isHeli = _veh isKindOf "Helicopter";
    private _badWeather = !_heliWeather && { !([_isHeli] call AIC_fnc_flyingWeather) };
    private _heliMaint = false;
    if (_isHeli && { !_badWeather }) then {
        private _loiterIdx = _grp getVariable ["AIC_airLoiterWp", -1];
        private _cur = currentWaypoint _grp;
        private _atLoiter = (_loiterIdx >= 0 && { _cur >= _loiterIdx }) || { _cur >= count waypoints _grp };
        private _heliNeedAmmo = false;
        if (_atLoiter) then {
            private _hHasAny = [_veh] call AIC_fnc_hasCombatAmmo;
            private _hHasGround = [_veh, true] call AIC_fnc_hasCombatAmmo;
            private _hHasAa = ((magazinesAllTurrets _veh) findIf { (_x select 2) > 0 && { [_x select 0] call _fnc_isAaMag } }) >= 0;
            private _hPylons = getPylonMagazines _veh;
            private _hHasGroundWep = (_hPylons findIf { _x isNotEqualTo "" && { [_x, true] call AIC_fnc_isCombatMag } }) >= 0;
            if (!_hHasGroundWep) then {
                _hHasGroundWep = (([_veh] call AIC_fnc_vehicleWeapons) findIf {
                    ((compatibleMagazines _x) findIf { [_x, true] call AIC_fnc_isCombatMag }) >= 0
                }) >= 0;
            };
            _heliNeedAmmo = (!_hHasAny)
                || { _hHasGroundWep && { !_hHasGround } && { !_hHasAa || { !_hasAirTarget } } };
        };
        _heliMaint = (fuel _veh) < 0.25
            || { _atLoiter && { _heliNeedAmmo || { (damage _veh) > 0.3 } } };
    };
    if (!_badWeather && { !_heliMaint }) then { continue };
    private _rtbPos = [];
    private _baseId = "";
    if (_isHeli) then {
        _baseId = [_cmd, getPosATL _veh] call AIC_fnc_nearestBase;
        if (_baseId isNotEqualTo "") then {
            _rtbPos = [_cmd, _grp, [_cmd, _baseId] call AIC_fnc_getObjective, true] call AIC_fnc_parkSlot;
        };
    };
    if ([_cmd, _grp, "RTB", _rtbPos, _baseId, true] call AIC_fnc_issueOrder) then {
        if (_badWeather) then {
            ["supportCycle: %1 air group %2 recalled, weather (fog %3, rain %4, wind %5 m/s)", [
                _sideTop, groupId _grp,
                (round (fog * 100)) / 100, (round (rain * 100)) / 100, round (vectorMagnitude wind)
            ]] call AIC_fnc_log;
        } else {
            ["supportCycle: %1 heli group %2 recalled for maintenance (fuel %3, dmg %4)", [
                _sideTop, groupId _grp, (round ((fuel _veh) * 100)) / 100, (round ((damage _veh) * 100)) / 100
            ]] call AIC_fnc_log;
        };
    };
} forEach _groups;

// for the log: what each gun has left, every five minutes
if ((_now - (_cmd getOrDefault ["gunsLog", -1e6])) >= 300) then {
    _cmd set ["gunsLog", _now];
    private _rows = [];
    {
        private _grp = _x;
        if (isNull _grp || { ((_groupData getOrDefault [hashValue _grp, createHashMap]) getOrDefault ["type", ""]) isNotEqualTo "ARTY" }) then { continue };
        private _guns = [];
        {
            private _veh = objectParent _x;
            if (!isNull _veh && { alive _veh } && { getNumber (configOf _veh >> "artilleryScanner") == 1 }) then { _guns pushBackUnique _veh; };
        } forEach (units _grp);
        {
            private _he = 0;
            private _smoke = 0;
            {
                _x params ["_mag", "", "_left"];
                if (([_mag, "HE"] call AIC_fnc_artilleryMagScore) >= 0) then { _he = _he + _left; };
                if (([_mag, "SMOKE"] call AIC_fnc_artilleryMagScore) >= 0) then { _smoke = _smoke + _left; };
            } forEach (magazinesAllTurrets _x);
            _rows pushBack format ["%1 %2 at %3: %4 HE, %5 smoke", groupId _grp, typeOf _x, mapGridPosition _x, _he, _smoke];
        } forEach _guns;
    } forEach _groups;
    if (_rows isNotEqualTo []) then {
        ["supportCycle (%1): rounds left, %2", [_sideTop, _rows joinString "; "]] call AIC_fnc_log;
    };
};

// (smoke asked for by an assault, preparatory fire, an assault going in
// at night, or fresh airborne contacts for CAP, needs no ground threat cluster)
private _assaultsAll = _cmd getOrDefault ["assaults", createHashMap];
if !(_assaultsAll isEqualType createHashMap) then { _assaultsAll = createHashMap; };
private _anyGo = ((values _assaultsAll) findIf { _x isEqualType createHashMap && { (_x getOrDefault ["state", ""]) isEqualTo "GO" } }) >= 0;
private _smokeReqs = _cmd getOrDefault ["smokeRequests", []];
if !(_smokeReqs isEqualType []) then { _smokeReqs = []; };
// a screen for a broken squad (AIC_fnc_updateGroups), not for an assault
private _fnc_isDefSmoke = {
    params ["_sId"];
    _sId isEqualType "" && { (_sId select [0, 10]) isEqualTo "_defSmoke_" }
};
if (_smokeReqs isNotEqualTo []) then {
    private _origSmokeCount = count _smokeReqs;
    _smokeReqs = _smokeReqs select {
        if !(_x isEqualType [] && { count _x >= 3 } && { (_x select 1) isEqualType 0 } && { (_x select 0) isEqualType [] } && { (_x select 0) isNotEqualTo [] }) then {
            false
        } else {
            private _sId = _x select 2;
            private _age = _now - (_x select 1);
            private _defends = [_sId] call _fnc_isDefSmoke;
            private _keep = if (_defends) then {
                _age <= 60
            } else {
                private _aRec = _assaultsAll getOrDefault [_sId, createHashMap];
                // (a screen not begun by then comes too late)
                _age <= ([AIC_SMOKE_LATE, AIC_SMOKE_REQUEST_MAX] select ((_x param [3, false]) isEqualTo true))
                    && { _aRec isEqualType createHashMap }
                    && { (_aRec getOrDefault ["state", ""]) isEqualTo "GO" }
            };
            if (!_keep) then {
                private _last = _now - (_cmd getOrDefault [["lastSmokeTime", "lastDefSmokeTime"] select _defends, -1e6]);
                ["supportCycle (%1): OBSCURATION smoke screen for '%2': dropped after %3 s with %4 point(s) to go, %5", [
                    _sideTop, _sId, round _age, count (_x select 0),
                    if (_last < AIC_SMOKE_COOLDOWN) then { format ["the last one was laid %1 s ago", round _last] } else { "no gun was free or the assault is over" }
                ]] call AIC_fnc_log;
            };
            _keep
        }
    };
    if ((count _smokeReqs) != _origSmokeCount) then {
        _cmd set ["smokeRequests", _smokeReqs];
    };
};
private _prep = _cmd getOrDefault ["prepTarget", []];
private _hasPrepTarget = _prep isEqualType [] && { count _prep >= 2 }
    && { (_prep select 0) isEqualType [] } && { count (_prep select 0) >= 2 }
    && { (_prep select 1) isEqualType 0 } && { (_now - (_prep select 1)) <= AIC_PREP_FIRE_TIME };
// defensive fire on the ways into our places, fire lifted behind a place we assault
([_cmd] call AIC_fnc_firePlan) params ["_defFires", "_liftFires", "_heldPlaces"];
if (_threats isEqualTo [] && { count _prepPos < 2 } && { !_hasPrepTarget } && { _smokeReqs isEqualTo [] } && { !_anyGo } && { !_hasAirTarget } && { _defFires isEqualTo [] }) exitWith { [false, false] };

// newest sighting inside a cluster
private _fnc_freshness = {
    params ["_cluster"];
    private _newest = -1e6;
    {
        if (_x isEqualType createHashMap) then { _newest = _newest max (_x getOrDefault ["lastSeen", -1e6]); };
    } forEach (_cluster getOrDefault ["contacts", []]);
    _now - _newest
};

// true when a cluster has a fresh (<= 120 s) ground (or grounded aircraft)
// contact, or no contact list (synthetic prep target / minimal test record);
// when _maxErr >= 0, that same contact must also have "err" (default 0) <= _maxErr
private _fnc_hasGroundTarget = {
    params ["_cluster", ["_maxErr", -1, [0]]];
    private _rawContacts = _cluster getOrDefault ["contacts", []];
    private _contacts = if (_rawContacts isEqualType []) then { _rawContacts select { _x isEqualType createHashMap } } else { [] };
    if (_contacts isEqualTo []) exitWith { true };
    (_contacts findIf {
        private _isAir = (_x getOrDefault ["type", ""]) in ["HELI", "PLANE"];
        private _groundedAir = false;
        if (_isAir) then {
            private _known = _x getOrDefault ["known", []];
            if (_known isEqualType []) then {
                _groundedAir = (_known findIf { _x isEqualType objNull && { alive _x } && { _x isKindOf "Air" } && { isTouchingGround _x } }) >= 0;
            };
        };
        private _seen = _x getOrDefault ["lastSeen", -1e6];
        private _fresh = _seen isEqualType 0 && { (_now - _seen) <= 120 };
        private _errOk = true;
        if (_maxErr >= 0) then {
            private _err = _x getOrDefault ["err", 0];
            _errOk = _err isEqualType 0 && { _err <= _maxErr };
        };
        (!_isAir || { _groundedAir }) && { _fresh } && { _errOk }
    }) >= 0
};

private _fnc_groupsOfType = {
    params ["_types"];
    _groups select {
        private _g = _x;
        private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
        !isNull _g
        && { count _rec > 0 }
        && { (_rec getOrDefault ["type", ""]) in _types }
        && { !((_rec getOrDefault ["task", "IDLE"]) in ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB"]) }
        && { ({ alive _x } count units _g) > 0 }
    }
};

// an assault just started (AIC_fnc_assaultCycle, "prepTarget"): the clusters
// on its objective come first for AIC_PREP_FIRE_TIME seconds
private _fnc_prepFirst = {
    params ["_list", ["_p", _prep]];
    if (
        !(_p isEqualType []) || { count _p < 2 }
        || { !((_p select 0) isEqualType []) } || { count (_p select 0) < 2 }
        || { !((_p select 1) isEqualType 0) } || { (_now - (_p select 1)) > AIC_PREP_FIRE_TIME }
    ) exitWith { _list };
    private _pPos = _p select 0;
    (_list select { ((_x get "pos") distance2D _pPos) < 600 }) + (_list select { ((_x get "pos") distance2D _pPos) >= 600 })
};
// the staff's prep_fires puts its objective first for the guns only
private _artyPrep = if (count _prepPos >= 2) then { [_prepPos, _now] } else { _prep };
// the assault it was fired for has gone in: the guns are done with that place
private _prepOver = count _prepPos < 2 && { _hasPrepTarget } && { [_cmd, _prep select 0] call AIC_fnc_fireLifted };
if (_prepOver) then { _artyPrep = []; };

// ======================================================================= OBSCURATION (SMOKE), FFE (HE) AND COORD ILLUM
// OBSCURATION (smoke) and COORD ILLUM (illumination) are laid by whatever
// battery has the rounds and the range; the guns' turn at the enemy
// ("lastArtyTime" / artyCooldown) is not used up by them. FFE / IMMEDIATE
// SUPPRESSION (HE) runs before COORD ILLUM so a single battery lighting
// a night assault does not lock itself out of HE on the same cycle; smoke
// stays ahead of HE to screen active assaults.
//  - smoke: AIC_fnc_assaultCycle asks for a screen on the near edge of the
//    objective as an assault goes in ("smokeRequests" = [[points], time,
//    id]), AIC_fnc_updateGroups for one in front of a squad that broke (id
//    "_defSmoke_..."); the first ready (not danger-close-blocked) request is
//    served, the assaults' before the others and each kind on its own cooldown,
//    AIC_SMOKE_ROUNDS from 1 gun per point, one screen per AIC_SMOKE_COOLDOWN
//    s; if matching batteries in range exist but are currently busy the
//    request waits up to AIC_SMOKE_REQUEST_MAX s. Requests older than
//    AIC_SMOKE_REQUEST_MAX s, or served / found impossible, are dropped.
//  - illumination, at night: over the objective of an assault in GO whose
//    infantry going in is mostly without night vision (hmd), and over the
//    enemy at a place of ours under attack whose infantry garrison is; one
//    round from 1 gun every AIC_ILLUM_INTERVAL s per place (assault /
//    objective key "illumTime"), one place per cycle.
private _artyFired = false;
private _useArty = ([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true;
private _useSmoke = ([_cmd, "useSmoke"] call AIC_fnc_getSetting) isEqualTo true;
private _useIllum = ([_cmd, "useIllumination"] call AIC_fnc_getSetting) isEqualTo true;
private _artyCooldown = [_cmd, "artyCooldown"] call AIC_fnc_getSetting;
if (_useArty) then {
    private _artyGroups = [["ARTY"]] call _fnc_groupsOfType;
    if (_artyGroups isEqualTo []) exitWith {};
    private _sideS = _cmd getOrDefault ["side", sideUnknown];
    // nearest battery with a free gun that can fire this kind at the point;
    // returns [group, hasCapableInRange] so callers distinguish busy vs impossible
    // (_finish: also one about to change position, for the rest of a screen)
    private _leaveAtOnce = ([_cmd, "gunsLeaveAtOnce"] call AIC_fnc_getSetting) isEqualTo true;
    private _fnc_battery = {
        params ["_kind", "_target", ["_finish", true]];
        private _found = grpNull;
        private _bestDist = 1e9;
        private _hasCapable = false;
        {
            private _grp = _x;
            // (changing position, AIC_fnc_moveGuns: it is only busy)
            if (_grp getVariable ["AIC_gunsMoving", false]) then {
                _hasCapable = true;
                if (_kind isNotEqualTo "SMOKE" || { _leaveAtOnce && { !_finish } }) then { continue };
            };
            private _guns = [_grp, false, _kind, _target] call AIC_fnc_artyGuns;
            if (_guns isNotEqualTo []) then {
                _hasCapable = true;
                private _grpDist = 1e9;
                {
                    private _veh = _x select 0;
                    private _busyUntil = _veh getVariable ["AIC_gunBusy", -1];
                    if (!(_busyUntil isEqualType 0) || { _busyUntil < time }) then {
                        _grpDist = _grpDist min (_veh distance2D _target);
                    };
                } forEach _guns;
                if (_grpDist < _bestDist) then {
                    _bestDist = _grpDist;
                    _found = _grp;
                };
            };
        } forEach _artyGroups;
        [_found, _hasCapable]
    };

    // --- smoke screens for the assaults
    // (1 gun per point so a multi-gun battery spreads points in one cycle;
    // a one-gun section lays the points one a cycle: a request keeps the
    // points not yet laid, marked started, and a started screen is not held
    // by the cooldown)
    if (_useSmoke) then {
        private _fnc_smokeFriendly = {
            params ["_unit"];
            private _uSide = side group _unit;
            alive _unit
            && { _uSide isEqualTo _sideS || { _uSide in [west, east, independent] && { (_sideS getFriend _uSide) >= AIC_HOSTILE_FRIEND } } }
        };
        if (_smokeReqs isNotEqualTo []) then {
            _smokeReqs = (_smokeReqs select { !([_x select 2] call _fnc_isDefSmoke) })
                + (_smokeReqs select { [_x select 2] call _fnc_isDefSmoke });
            private _cooldownOk = (_now - (_cmd getOrDefault ["lastSmokeTime", -1e6])) >= AIC_SMOKE_COOLDOWN;
            private _defCooldownOk = (_now - (_cmd getOrDefault ["lastDefSmokeTime", -1e6])) >= AIC_SMOKE_COOLDOWN;
            private _wOff = [-(wind select 0) * 12, -(wind select 1) * 12, 0];
            private _wLen = vectorMagnitude _wOff;
            if (_wLen > 60) then { _wOff = _wOff vectorMultiply (60 / _wLen); };
            private _newReqs = [];
            private _served = false;
            {
                private _req = _x;
                private _started = (_req param [3, false]) isEqualTo true;
                private _isDef = [_req select 2] call _fnc_isDefSmoke;
                private _lastSmoke = _cmd getOrDefault ["lastSmokeTime", -1e6];
                // (the cooldown is for one assault asking again, another one has its own)
                private _another = !_isDef && { (_req select 2) isNotEqualTo (_cmd getOrDefault ["lastSmokeFor", ""]) };
                if (_served || { !_started && { !_another } && { !([_cooldownOk, _defCooldownOk] select _isDef) } }) then {
                    _newReqs pushBack _req;
                    continue;
                };
                private _left = [];
                private _laid = 0;
                private _anyBattery = false;
                private _anyFreeCapable = false;
                {
                    private _pRaw = [_x select 0, _x select 1, 0];
                    private _p = _pRaw;
                    if (_wLen >= 2) then {
                        private _pWind = _pRaw vectorAdd _wOff;
                        private _blk = (_pWind nearEntities [["CAManBase", "LandVehicle", "Ship", "Air"], AIC_SMOKE_DANGER]) findIf {
                            if (_x isKindOf "CAManBase") then { [_x] call _fnc_smokeFriendly } else { ((crew _x) findIf { [_x] call _fnc_smokeFriendly }) >= 0 }
                        };
                        if (!surfaceIsWater _pWind && { _blk < 0 }) then { _p = _pWind; };
                    };
                    (["SMOKE", _p, _started || { _laid > 0 }] call _fnc_battery) params ["_grp", "_capable"];
                    if (_capable) then { _anyBattery = true; };
                    if (!isNull _grp) then {
                        _anyFreeCapable = true;
                        if ([_cmd, _grp, _p, AIC_SMOKE_ROUNDS, "SMOKE", false, 1] call AIC_fnc_fireMission) then {
                            _laid = _laid + 1;
                            if (!_isDef) then { _cmd set ["lastSmokeFor", _req select 2]; };
                            // fireMission stamped the assaults' cooldown
                            if (_isDef) then {
                                _cmd set ["lastSmokeTime", _lastSmoke];
                                _cmd set ["lastDefSmokeTime", time];
                            };
                        } else {
                            _left pushBack _x;
                        };
                    } else {
                        _left pushBack _x;
                    };
                } forEach ((_req select 0) select { _x isEqualType [] && { count _x >= 2 } });
                if (_left isEqualTo [] || { !_anyBattery }) then {
                    // laid in full, or nobody has smoke with the range: spent
                    if (_laid > 0) then { _served = true; };
                    ["supportCycle (%1): OBSCURATION smoke screen for '%2': %3 point(s) laid, %4 to go%5", [
                        _sideS, _req param [2, ""], _laid, count _left,
                        if (_anyBattery) then { "" } else {
                            format [" (no battery with smoke in range: %1)", ["none left", "too far"] select ((_artyGroups findIf { ([_x, false, "SMOKE"] call AIC_fnc_artyGuns) isNotEqualTo [] }) >= 0)]
                        }
                    ]] call AIC_fnc_log;
                } else {
                    _req set [0, _left];
                    if (_laid > 0) then {
                        _req set [3, true];
                        _served = true;
                        ["supportCycle (%1): OBSCURATION smoke screen for '%2': %3 point(s) laid, %4 to go", [
                            _sideS, _req param [2, ""], _laid, count _left
                        ]] call AIC_fnc_log;
                    };
                    _newReqs pushBack _req;
                    // unstarted request waiting on busy guns keeps cooldown priority
                    if (!_started && { !_anyFreeCapable }) then {
                        if (_isDef) then { _defCooldownOk = false; } else { _cooldownOk = false; };
                    };
                };
            } forEach _smokeReqs;
            _smokeReqs = _newReqs;
        };
        _cmd set ["smokeRequests", _smokeReqs];
    };

    // --- HE artillery (before illumination so lighting doesn't preempt HE)
    private _fnc_hasFreshArty = {
        params ["_cluster"];
        private _contacts = _cluster getOrDefault ["contacts", []];
        if !(_contacts isEqualType []) exitWith { false };
        (_contacts findIf {
            if !(_x isEqualType createHashMap) exitWith { false };
            private _xp = _x getOrDefault ["pos", []];
            private _seen = _x getOrDefault ["lastSeen", -1e6];
            private _err = _x getOrDefault ["err", 0];
            (_x getOrDefault ["type", ""]) isEqualTo "ARTY"
                && { !((_x getOrDefault ["airborne", false]) isEqualTo true) }
                && { _xp isEqualType [] && { count _xp >= 2 } }
                && { _seen isEqualType 0 && { (_now - _seen) <= 60 } }
                && { _err isEqualType 0 && { _err <= 500 } }
        }) >= 0
    };
    private _hasFreshEnemyArty = (_threats findIf {
        (_x getOrDefault ["hasArty", false]) isEqualTo true && { [_x] call _fnc_hasFreshArty }
    }) >= 0;
    private _effArtyCd = if (_hasFreshEnemyArty) then {
        ((_artyCooldown * 0.5) max 45) min _artyCooldown
    } else {
        _artyCooldown
    };
    // whose turn is it: the side's, or with a fire plan each battery's own
    private _firePlan = ([_cmd, "firePlan"] call AIC_fnc_getSetting) isEqualTo true;
    private _fnc_turn = {
        params ["_grp"];
        _now - ((_groupData getOrDefault [hashValue _grp, createHashMap]) getOrDefault ["lastHE", -1e6])
    };
    // (a minute's rounds with the usual "artyCooldown" of 120 s; a mission that asks
    // for less or more fire gets it)
    private _fnc_roundsLeft = {
        private _spent = 0;
        { if ((_now - (_x select 0)) < (_artyCooldown * 0.5)) then { _spent = _spent + (_x select 2); }; } forEach (_cmd getOrDefault ["heLog", []]);
        (AIC_FIRE_ROUNDS_MIN - _spent) max 0
    };
    private _sinceArty = if (_firePlan) then {
        selectMax (_artyGroups apply { [_x] call _fnc_turn })
    } else {
        _now - (_cmd getOrDefault ["lastArtyTime", -1e6])
    };
    if (_sinceArty >= _effArtyCd) then {
        private _cbOnly = _sinceArty < _artyCooldown;
        private _useAirHe = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true;
        private _artyPrepOk = !_cbOnly && { _artyPrep isEqualType [] } && { count _artyPrep >= 2 }
            && { (_artyPrep select 0) isEqualType [] } && { count (_artyPrep select 0) >= 2 }
            && { (_artyPrep select 1) isEqualType 0 } && { (_now - (_artyPrep select 1)) <= AIC_PREP_FIRE_TIME };
        private _artyPrepPos = if (_artyPrepOk) then { _artyPrep select 0 } else { [] };
        private _fnc_atOurs = {
            params ["_pt"];
            (_heldPlaces findIf { ((_x select 0) distance2D _pt) < ((_x select 1) + AIC_OBJ_THREAT_RANGE) }) >= 0
        };
        // (the places whose enemies get the last shells too; without the fire plan nobody has listed them)
        private _ownPlaces = if (_firePlan) then { _heldPlaces } else {
            ((_cmd getOrDefault ["objectives", []]) select {
                _x isEqualType createHashMap && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", sideUnknown]) } && { count (_x getOrDefault ["pos", []]) >= 2 }
            }) apply { [_x get "pos", _x getOrDefault ["radius", 300]] }
        };
        private _artyTargets = _threats select {
            private _pow = _x getOrDefault ["power", 0];
            private _cnt = _x getOrDefault ["count", 0];
            private _vel = _x getOrDefault ["vel", [0, 0, 0]];
            private _fastSingle = _cnt == 1 && { _vel isEqualType [] } && { count _vel >= 2 }
                && { (vectorMagnitude [_vel select 0, _vel select 1, 0]) > 6 };
            private _isPrep = _artyPrepOk && { ((_x get "pos") distance2D _artyPrepPos) < 600 };
            private _isArty = (_x getOrDefault ["hasArty", false]) isEqualTo true;
            private _hasPriority = _isArty || { (_x getOrDefault ["aaLevel", 0]) >= 2 };
            private _hasContacts = (_x getOrDefault ["contacts", []]) isNotEqualTo [];
            (!_cbOnly || { _isArty && { [_x] call _fnc_hasFreshArty } })
                && { _pow >= 2 }
                && { ([_x] call _fnc_freshness) <= ([120, 60] select _cbOnly) }
                && { [_x, 500] call _fnc_hasGroundTarget }
                && { !_fastSingle }
                && { !_hasContacts || { _pow >= 3 } || { _hasPriority } || { _isPrep } || { [_x get "pos"] call _fnc_atOurs } }
        };
        if (!_cbOnly) then { _artyTargets append _defFires; };
        // rank ARTY and AA (when useAir is on) ahead of ordinary troop clusters,
        // enemies near a place of ours too (fire plan)
        if (count _artyTargets > 1) then {
            private _heKeys = [];
            {
                private _prio = (_x getOrDefault ["power", 0])
                    + ([0, 25] select ((_x getOrDefault ["hasArty", false]) isEqualTo true))
                    + ([0, 18] select ((_x getOrDefault ["aaLevel", 0]) >= 2 && { _useAirHe }))
                    + ([0, AIC_DEF_FIRE_PRIO] select ([_x get "pos"] call _fnc_atOurs));
                _heKeys pushBack [_prio, _forEachIndex];
            } forEach _artyTargets;
            _heKeys sort false;
            _artyTargets = _heKeys apply { _artyTargets select (_x select 1) };
        };
        if (!_cbOnly) then {
            _artyTargets = [_artyTargets, _artyPrep] call _fnc_prepFirst;
            // preparatory fire (an assault's "prepTarget", or the staff's advice)
            // with no fresh cluster on the objective: only fire if an active
            // assault targets it or no owned objective covers the point
            private _prepAt = [];
            if (count _prepPos >= 2) then { _prepAt = _prepPos; } else {
                if (_hasPrepTarget && { !_prepOver }) then { _prepAt = _prep select 0; };
            };
            if (count _prepAt >= 2 && { (_artyTargets findIf { ((_x get "pos") distance2D _prepAt) < 600 }) < 0 }) then {
                private _activeAssaultNear = ((values _assaultsAll) findIf {
                    _x isEqualType createHashMap
                        && { (_x getOrDefault ["state", ""]) in ["GO", "STAGE"] }
                        && { count (_x getOrDefault ["pos", []]) >= 2 }
                        && { ((_x get "pos") distance2D _prepAt) <= 100 }
                }) >= 0;
                private _ownedObjNear = ((_cmd getOrDefault ["objectives", []]) findIf {
                    _x isEqualType createHashMap
                        && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _sideS }
                        && { count (_x getOrDefault ["pos", []]) >= 2 }
                        && { ((_x get "pos") distance2D _prepAt) <= ((_x getOrDefault ["radius", 300]) max 100) }
                }) >= 0;
                if (_activeAssaultNear || { !_ownedObjNear }) then {
                    _artyTargets = [createHashMapFromArray [["pos", +_prepAt], ["power", 2], ["count", 0], ["contacts", []]]] + _artyTargets;
                };
            };
            _artyTargets = _artyTargets + _liftFires;
        };
        // for the log: reason -> where nobody fires because of it
        private _noHe = createHashMap;
        private _fnc_noHe = { params ["_why", "_at"]; (_noHe getOrDefault [_why, [], true]) pushBackUnique (mapGridPosition [_at select 0, _at select 1, 0]); };
        if (_artyTargets isNotEqualTo []) then {
            // pre-compute usable guns + candidate magazines per group
            private _batteries = [];
            {
                private _grp = _x;
                private _turn = if (_firePlan) then { [_grp] call _fnc_turn } else { _sinceArty };
                if (_turn < _effArtyCd) then { continue };
                // the same magazine rule AIC_fnc_fireMission fires with
                private _guns = [_grp, true, "HE"] call AIC_fnc_artyGuns;
                // (its turn has come only against the enemy's guns)
                if (_guns isNotEqualTo []) then { _batteries pushBack [_grp, _guns, _turn < _artyCooldown, [_cmd, _grp] call AIC_fnc_gunReserve]; };
            } forEach _artyGroups;
            if (_batteries isNotEqualTo []) then {
                private _fnc_artyFriendly = {
                    params ["_unit"];
                    private _uSide = side group _unit;
                    alive _unit
                    && { _uSide isEqualTo _sideS || { _uSide in [west, east, independent] && { (_sideS getFriend _uSide) >= AIC_HOSTILE_FRIEND } } }
                };
                private _fnc_heDangerClose = {
                    params ["_pt", ["_log", false]];
                    private _near = _pt nearEntities [["CAManBase", "LandVehicle", "Ship", "Air"], 150];
                    private _friendlyIdx = _near findIf {
                        if (_x isKindOf "CAManBase") then {
                            [_x] call _fnc_artyFriendly
                        } else {
                            !(_x isKindOf "Air" && {
                                private _p = getPosASL _x;
                                private _h = if (surfaceIsWater _p) then { _p select 2 } else { (getPosATL _x) select 2 };
                                _h > 50
                            })
                            && { ((crew _x) findIf { [_x] call _fnc_artyFriendly }) >= 0 }
                        }
                    };
                    if (_friendlyIdx >= 0) exitWith {
                        if (_log && { !isNil "AIC_ns" } && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
                            ["supportCycle (%1): DANGER CLOSE - friendly %2 within %3 m of %4, FFE mission refused", [
                                _sideS, _near select _friendlyIdx, 150, mapGridPosition _pt
                            ]] call AIC_fnc_log;
                        };
                        true
                    };
                    false
                };
                // our own men on their way there: where they are while the rounds land
                private _closing = [];
                {
                    private _l = [_x] call AIC_fnc_groupLeader;
                    if (!isNull _l && { !((vehicle _l) isKindOf "Air") }) then {
                        private _v = velocity (vehicle _l);
                        _v set [2, 0];
                        private _speed = vectorMagnitude _v;
                        if (_speed > 1) then {
                            // who drives to an assembly area or a drop-off point stops there
                            private _r = _groupData getOrDefault [hashValue _x, createHashMap];
                            private _stop = switch (true) do {
                                case ((_r getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED"]): { _r getOrDefault ["dropPos", []] };
                                case ((_r getOrDefault ["staged", false]) isEqualTo true): { _r getOrDefault ["stagePos", []] };
                                default { [] };
                            };
                            private _most = if (_stop isEqualType [] && { count _stop >= 2 }) then { (_l distance2D _stop) / _speed } else { 1e6 };
                            _closing pushBack [getPosATL _l, _v, _most];
                        };
                    };
                } forEach _groups;
                private _fnc_closingIn = {
                    params ["_pt", "_eta"];
                    (_closing findIf {
                        _x params ["_at", "_v", "_most"];
                        (_at distance2D _pt) < 1000
                        && {
                            // the nearest he comes to it between the first and the last round
                            private _way = _pt vectorDiff _at;
                            _way set [2, 0];
                            private _when = (_way vectorDotProduct _v) / (_v vectorDotProduct _v);
                            _when = ((_when max _eta) min (_eta + 25)) min _most;
                            ((_at vectorAdd (_v vectorMultiply _when)) distance2D _pt) < 200
                        }
                    }) >= 0
                };
                // the fire before an assault waits for own men to be clear of it:
                // the guns keep their turn for it (AIC_PREP_FIRE_TIME s)
                private _prepHeld = false;
                // (fire plan: the batteries are shared out over the enemies there)
                private _prepLeft = if (_artyPrepOk) then { { ((_x get "pos") distance2D _artyPrepPos) < 600 } count _artyTargets } else { 0 };
                // (a supporting attack: its share of them, once)
                private _prepMost = 1e6;
                if (_firePlan && { _artyPrepOk } && { (_artyPrep param [2, 1]) < 1 }) then {
                    _prepMost = floor ((_artyPrep select 2) * count _artyGroups);
                    if (((values _assaultsAll) findIf {
                        _x isEqualType createHashMap && { ((_x getOrDefault ["pos", [1e9, 1e9, 0]]) distance2D _artyPrepPos) < 50 } && { (_x getOrDefault ["prepShot", -1]) >= (_artyPrep select 1) }
                    }) >= 0) then { _prepMost = 0; };
                };
                // the main attack's hour is set and its fire is still to come: the guns wait for it
                // (not for good, should it never be called for: the place is out of their range)
                private _mainAssault = _assaultsAll getOrDefault [(_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""], createHashMap];
                private _keepGuns = (_mainAssault getOrDefault ["state", ""]) isEqualTo "STAGE" && { "hHour" in _mainAssault } && { !("prepShot" in _mainAssault) }
                    && { time < ((_mainAssault get "hHour") + AIC_PREP_FIRE_DELAY) };

                {
                    private _cluster = _x;
                    private _power = _cluster getOrDefault ["power", 0];
                    private _wantHeavy = (_cluster getOrDefault ["armorPower", 0]) > 0;

                    // aim wide clusters at ARTY > AA L2 > strongest fresh ground contact
                    private _cPos = _cluster get "pos";
                    private _bestAimPos = _cPos;
                    private _bestAimContact = createHashMap;
                    private _bestAimRank = -1;
                    private _spread = 0;
                    {
                        if !(_x isEqualType createHashMap) then { continue };
                        private _xp = _x getOrDefault ["pos", []];
                        private _seen = _x getOrDefault ["lastSeen", -1e6];
                        private _err = _x getOrDefault ["err", 0];
                        if (_xp isEqualType [] && { count _xp >= 2 }
                            && { !((_x getOrDefault ["airborne", false]) isEqualTo true) }
                            && { _seen isEqualType 0 } && { (_now - _seen) <= 120 }
                            && { _err isEqualType 0 } && { _err <= 500 }
                            && { !_cbOnly || { (_x getOrDefault ["type", ""]) isEqualTo "ARTY" && { (_now - _seen) <= 60 } } }) then {
                            _spread = _spread max (_xp distance2D _cPos);
                            private _cp = _x getOrDefault ["power", 0];
                            if !(_cp isEqualType 0) then { _cp = 0; };
                            private _rank = _cp;
                            if ((_x getOrDefault ["type", ""]) isEqualTo "ARTY") then { _rank = _rank + 1000; };
                            if ((_x getOrDefault ["aaLevel", 0]) >= 2) then { _rank = _rank + 500; };
                            if (_rank > _bestAimRank) then {
                                _bestAimRank = _rank;
                                _bestAimPos = _xp;
                                _bestAimContact = _x;
                            };
                        };
                    } forEach (_cluster getOrDefault ["contacts", []]);
                    private _target = [_bestAimPos select 0, _bestAimPos select 1, 0];
                    // (the fire before an assault is worth more than a chance target)
                    private _isPrepShot = _artyPrepOk && { (_cPos distance2D _artyPrepPos) < 600 };
                    if (_prepHeld && { !_isPrepShot }) then { ["the fire before an assault comes first", _target] call _fnc_noHe; continue };
                    private _rounds = ((2 + floor (_power / 4)) min 6) max ([2, AIC_PREP_FIRE_ROUNDS] select _isPrepShot);
                    private _quota = 1;
                    private _isGuns = (_cluster getOrDefault ["hasArty", false]) isEqualTo true && { [_cluster] call _fnc_hasFreshArty };
                    if (_firePlan) then {
                        _rounds = _cluster getOrDefault ["planRounds", _rounds];
                        if (_isPrepShot) then {
                            _quota = ceil (({ (_x select 1) isNotEqualTo [] } count _batteries) / (_prepLeft max 1));
                            _prepLeft = _prepLeft - 1;
                            _quota = _quota min _prepMost;
                        };
                    };
                    if (_quota < 1) then { ["its share of the guns has fired", _target] call _fnc_noHe; continue };
                    if (_keepGuns && { !_isPrepShot } && { !([_cPos] call _fnc_atOurs) }) then { ["the guns wait for the main attack", _target] call _fnc_noHe; continue };
                    // our infantry is going in there; or fired at a moment ago and not worth more
                    if (_firePlan && { [_cmd, _target] call AIC_fnc_fireLifted }) then { ["our infantry is going in there", _target] call _fnc_noHe; continue };
                    private _again = [_artyCooldown, _effArtyCd] select _isGuns;
                    if (_firePlan && { !_isPrepShot } && { _power < AIC_FIRE_MASS } && { ((_cmd getOrDefault ["heLog", []]) findIf {
                        (_now - (_x select 0)) < _again && { ((_x select 1) distance2D _target) < AIC_FIRE_SAME }
                    }) >= 0 }) then { ["fired at a moment ago", _target] call _fnc_noHe; continue };
                    private _sheaf = if (_spread > 30) then { ((_spread * 0.45) min 60) max 20 } else { 0 };

                    private _aimSrc = if (count _bestAimContact > 0) then { _bestAimContact } else { _cluster };
                    private _aimVel = _aimSrc getOrDefault ["vel", [0, 0, 0]];
                    private _aimStamp = _aimSrc getOrDefault ["lastSeen", _aimSrc getOrDefault ["newestSeen", -1e6]];
                    private _aimAge = if (_aimStamp isEqualType 0) then { (_now - _aimStamp) max 0 } else { 1e6 };
                    private _aimErr = _aimSrc getOrDefault ["err", _aimSrc getOrDefault ["minErr", 1e6]];
                    private _vx = if (_aimVel isEqualType [] && { count _aimVel >= 2 } && { (_aimVel select 0) isEqualType 0 }) then { _aimVel select 0 } else { 0 };
                    private _vy = if (_aimVel isEqualType [] && { count _aimVel >= 2 } && { (_aimVel select 1) isEqualType 0 }) then { _aimVel select 1 } else { 0 };
                    private _speed = sqrt (_vx * _vx + _vy * _vy);
                    private _canLead = _aimAge <= 45 && { _aimErr isEqualType 0 } && { _aimErr < 100 } && { _speed >= 1.5 } && { _speed <= 12 };

                    // rank in-range batteries by ETA (caliber bonus for heavy vs infantry)
                    private _ranked = [];
                    {
                        _x params ["_grp", "_guns", "_gunsOnly"];
                        if (_gunsOnly && { !_isGuns }) then { continue };
                        private _bestScore = 1e9;
                        private _rawBestEta = -1;
                        {
                            private _veh = _x select 0;
                            {
                                private _mag = _x;
                                if (_target inRangeOfArtillery [[_veh], _mag]) then {
                                    private _eta = _veh getArtilleryETA [_target, _mag];
                                    if (_eta isEqualType 0 && { _eta >= 0 }) then {
                                        private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
                                        private _ih = if (_ammo isNotEqualTo "") then { getNumber (configFile >> "CfgAmmo" >> _ammo >> "indirectHit") } else { 0 };
                                        private _pref = (_wantHeavy && { _ih > 60 }) || { !_wantHeavy && { _ih <= 60 } };
                                        private _score = _eta * ([1, 0.75] select _pref);
                                        if (_score < _bestScore) then {
                                            _bestScore = _score;
                                            _rawBestEta = _eta;
                                        };
                                    };
                                };
                            } forEach (_x select 1);
                        } forEach _guns;
                        if (_bestScore < 1e9) then { _ranked pushBack [_bestScore, _forEachIndex, _rawBestEta]; };
                    } forEach _batteries;

                    if (_ranked isEqualTo []) then {
                        [["too far", "the guns fire at another target"] select ((_batteries findIf { (_x select 1) isEqualTo [] }) >= 0), _target] call _fnc_noHe;
                    } else {
                        private _why = "the gun did not fire";
                        _ranked sort true;
                        private _staticChecked = false;
                        private _staticBlocked = false;
                        private _hits = 0;
                        {
                            _x params ["", "_bIdx", "_rawEta"];
                            (_batteries select _bIdx) params ["_battGrp", "_battGuns", "", "_spare"];
                            // (the last shells are for the assault that is forming up, or for who comes to a place of ours)
                            if (_isPrepShot || { (_ownPlaces findIf { ((_x select 0) distance2D _cPos) < ((_x select 1) + AIC_OBJ_THREAT_RANGE) }) >= 0 }) then { _spare = 1e6; };
                            if (_spare < 2) then { _why = "the last shells are for the assault that is forming up"; continue };
                            private _fireTarget = _target;
                            private _useLead = false;
                            if (_canLead && { _rawEta > 0 }) then {
                                private _leadT = (_rawEta + (_aimAge min 15)) min 45;
                                private _leadDist = (_speed * _leadT) min 250;
                                private _leadPos = [
                                    (_target select 0) + (_vx / _speed) * _leadDist,
                                    (_target select 1) + (_vy / _speed) * _leadDist,
                                    0
                                ];
                                if (!surfaceIsWater _leadPos && { !([_leadPos, false] call _fnc_heDangerClose) }) then {
                                    private _leadReach = _battGuns findIf {
                                        private _gv = _x select 0;
                                        ((_x select 1) findIf {
                                            _leadPos inRangeOfArtillery [[_gv], _x] && {
                                                private _le = _gv getArtilleryETA [_leadPos, _x];
                                                _le isEqualType 0 && { _le >= 0 }
                                            }
                                        }) >= 0
                                    };
                                    if (_leadReach >= 0 && { !([_cmd, _leadPos] call AIC_fnc_fireLifted) }) then {
                                        _fireTarget = _leadPos;
                                        _useLead = true;
                                    };
                                };
                            };
                            if (!_useLead) then {
                                if (!_staticChecked) then {
                                    _staticChecked = true;
                                    _staticBlocked = [_target, true] call _fnc_heDangerClose;
                                };
                                if (_staticBlocked) then { _why = "own men within 150 m"; continue };
                                // (nobody seen there: the batteries take a piece of the place each)
                                if (_hits > 0 && { (_cluster getOrDefault ["contacts", []]) isEqualTo [] }) then {
                                    private _piece = _target getPos [AIC_FIRE_SPREAD, _hits * 137.5];
                                    _piece set [2, 0];
                                    if (!surfaceIsWater _piece && { !([_piece, false] call _fnc_heDangerClose) }) then { _fireTarget = _piece; };
                                };
                            };
                            if ([_fireTarget, _rawEta max 10] call _fnc_closingIn) then {
                                if (_isPrepShot) then { _prepHeld = true; };
                                _why = "own men on their way there";
                                continue
                            };
                            // what is left of the side's rounds for now, shared with
                            // the batteries still to fire at the same place
                            private _shots = _rounds min _spare;
                            private _maxGuns = 0;
                            if (_firePlan) then {
                                private _left = call _fnc_roundsLeft;
                                private _nGuns = count _battGuns;
                                if (_isPrepShot) then {
                                    { _nGuns = _nGuns + count ((_batteries select (_x select 1)) select 1); } forEach (_ranked select [_forEachIndex + 1, (_quota - _hits - 1) max 0]);
                                };
                                _shots = _shots min (floor (_left / (_nGuns max 1)));
                                if (_shots < 2) then {
                                    _shots = 2;
                                    _maxGuns = floor (_left / 2);
                                };
                                if (_left < 2) then { _shots = 0; };
                            };
                            if (_shots < 1) then { _why = "enough rounds for this minute"; break };
                            if ([_cmd, _battGrp, _fireTarget, _shots, "HE", true, _maxGuns, _sheaf] call AIC_fnc_fireMission) then {
                                _artyFired = true;
                                _hits = _hits + 1;
                                // (AIC_fnc_assaultCycle waits until it has landed)
                                if (_isPrepShot) then {
                                    private _lands = (_rawEta max 0) + 4 * _shots;
                                    _prepMost = _prepMost - 1;
                                    if (_firePlan) then {
                                        // (until the last battery's has)
                                        (_cmd getOrDefault ["prepFired", [[0, 0, 0], -1e6, 0]]) params ["_firedAt", "_shot", "_landed"];
                                        if ((_firedAt distance2D _artyPrepPos) < 50) then { _lands = _lands max (_shot + _landed - time); };
                                    };
                                    {
                                        if (_x isEqualType createHashMap && { ((_x getOrDefault ["pos", [1e9, 1e9, 0]]) distance2D _artyPrepPos) < 50 }) then { _x set ["prepShot", time]; };
                                    } forEach (values _assaultsAll);
                                    _cmd set ["prepFired", [+_artyPrepPos, time, _lands]];
                                };
                                private _plan = _cluster getOrDefault ["plan", []];
                                if (_plan isNotEqualTo []) then {
                                    (_plan select 0) set [_plan select 1, time];
                                    ["supportCycle (%1): %2 at %3", [
                                        _sideS, ["defensive fire on the way in", "the fire lifts to the road behind the place"] select ((_plan select 1) isEqualTo "liftShot"), mapGridPosition _fireTarget
                                    ]] call AIC_fnc_log;
                                };
                                // (this battery has had its turn)
                                (_batteries select _bIdx) set [1, []];
                                if (!_firePlan || { _hits >= _quota }) then { break };
                            };
                        } forEach _ranked;
                        if (_hits == 0) then { [_why, _target] call _fnc_noHe; };
                    };

                    if (_artyFired && { !_firePlan || { (_batteries findIf { (_x select 1) isNotEqualTo [] }) < 0 } }) then { break };
                } forEach _artyTargets;
            } else {
                private _why = ["no high explosive left, or no gun in order", "the guns fire, move or had their turn a moment ago"]
                    select ((_artyGroups findIf { ([_x, false, "HE"] call AIC_fnc_artyGuns) isNotEqualTo [] }) >= 0);
                { [_why, _x get "pos"] call _fnc_noHe; } forEach _artyTargets;
            };
        };
        if (count _noHe > 0 && { (_now - (_cmd getOrDefault ["noShellsLog", -1e6])) > 60 }) then {
            _cmd set ["noShellsLog", _now];
            private _rows = [];
            { _rows pushBack format ["%1 (%2)", _x, _y joinString ", "]; } forEach _noHe;
            ["supportCycle (%1): no shells for %2 of %3 targets: %4", [
                _sideS, count (flatten (values _noHe)), count _artyTargets, _rows joinString "; "
            ]] call AIC_fnc_log;
        };
    };

    // --- illumination (1 gun per flare, after HE)
    private _hasIllumBattery = false;
    if (_useIllum && { ([] call AIC_fnc_timeToNight) == 0 }) then {
        {
            if (([_x, true, "ILLUM"] call AIC_fnc_artyGuns) isNotEqualTo []) exitWith {
                _hasIllumBattery = true;
            };
        } forEach _artyGroups;
    };
    if (_hasIllumBattery) then {
        // more than half the men on foot have no night vision
        private _fnc_needsLight = {
            params ["_grps"];
            private _see = [_grps] call AIC_fnc_nightVisionShare;
            _see >= 0 && { _see < 0.5 }
        };
        private _lit = false;
        // (a) the assaults going in
        {
            private _a = _y;
            if (_lit || { !(_a isEqualType createHashMap) } || { (_a getOrDefault ["state", ""]) isNotEqualTo "GO" }) then { continue };
            if ((_now - (_a getOrDefault ["illumTime", -1e6])) < AIC_ILLUM_INTERVAL) then { continue };
            private _aPos = _a getOrDefault ["pos", []];
            if (!(_aPos isEqualType []) || { count _aPos < 2 }) then { continue };
            private _aId = _a getOrDefault ["id", ""];
            private _roles = _a getOrDefault ["roles", createHashMap];
            if !(_roles isEqualType createHashMap) then { _roles = createHashMap; };
            private _inf = _groups select {
                private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
                (_rec getOrDefault ["task", ""]) isEqualTo "ATTACK"
                && { (_rec getOrDefault ["objective", ""]) isEqualTo _aId }
                && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" }
                && { !((_roles getOrDefault [hashValue _x, ""]) in ["SBF", "RESERVE"]) }
            };
            if (_inf isEqualTo [] || { !([_inf] call _fnc_needsLight) }) then { continue };
            private _p = [_aPos select 0, _aPos select 1, 0];
            (["ILLUM", _p] call _fnc_battery) params ["_grp"];
            if (!isNull _grp && { [_cmd, _grp, _p, 1, "ILLUM", false, 1] call AIC_fnc_fireMission }) then {
                _a set ["illumTime", _now];
                _lit = true;
            };
        } forEach _assaultsAll;
        // (b) our places under attack: the garrison calls for light over the enemy
        if (!_lit) then {
            {
                private _o = _x;
                if (_lit || { !(_o isEqualType createHashMap) }) then { continue };
                private _oPos = _o getOrDefault ["pos", []];
                if (!(_oPos isEqualType []) || { count _oPos < 2 }) then { continue };
                private _owner = _o getOrDefault ["owner", sideUnknown];
                private _contested = (_owner isEqualTo sideUnknown) && { (_o getOrDefault ["prevOwner", sideUnknown]) isEqualTo _sideS };
                if (!(_owner isEqualTo _sideS) && { !_contested }) then { continue };
                if ((_now - (_o getOrDefault ["illumTime", -1e6])) < AIC_ILLUM_INTERVAL) then { continue };
                private _r = _o getOrDefault ["radius", 150];
                if !(_r isEqualType 0) then { _r = 150; };
                private _near = _threats findIf {
                    ((_x get "pos") distance2D _oPos) < (_r + AIC_OBJ_THREAT_RANGE)
                    && { ([_x] call _fnc_freshness) <= 120 }
                    && { [_x] call _fnc_hasGroundTarget }
                };
                if (_near < 0) then { continue };
                private _oId = _o getOrDefault ["id", ""];
                private _def = _groups select {
                    private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
                    (_rec getOrDefault ["task", ""]) in ["DEFEND", "REINFORCE"]
                    && { (_rec getOrDefault ["objective", ""]) isEqualTo _oId }
                    && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" }
                    && { private _dl = [_x] call AIC_fnc_groupLeader; !isNull _dl && { (_dl distance2D _oPos) < (_r + 100) } }
                };
                if (_def isEqualTo [] || { !([_def] call _fnc_needsLight) }) then { continue };
                private _tp = (_threats select _near) get "pos";
                private _p = [_tp select 0, _tp select 1, 0];
                (["ILLUM", _p] call _fnc_battery) params ["_grp"];
                if (!isNull _grp && { [_cmd, _grp, _p, 1, "ILLUM", false, 1] call AIC_fnc_fireMission }) then {
                    _o set ["illumTime", _now];
                    _lit = true;
                };
            } forEach (_cmd getOrDefault ["objectives", []]);
        };
        // (c) non-NVG friendly ground groups taking fire in the open
        if (!_lit) then {
            {
                if (_lit) then { break };
                private _g = _x;
                if (isNull _g || { ({ alive _x } count (units _g)) == 0 }) then { continue };
                private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
                if !((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "STATIC"]) then { continue };
                private _hitAt = _rec getOrDefault ["lastHit", -1e6];
                if !(_hitAt isEqualType 0) then { _hitAt = -1e6; };
                // (also when it is only shot at, from far away)
                if ((_now - (_hitAt max (_rec getOrDefault ["lastPassed", -1e6]))) >= 30) then { continue };
                if ((_now - (_rec getOrDefault ["illumTime", -1e6])) < AIC_ILLUM_INTERVAL) then { continue };
                if !([[_g]] call _fnc_needsLight) then { continue };
                private _gLdr = [_g] call AIC_fnc_groupLeader;
                if (isNull _gLdr) then { continue };
                private _gp = getPosATL _gLdr;
                private _near = _threats findIf {
                    ((_x get "pos") distance2D _gp) <= 500
                    && { ([_x] call _fnc_freshness) <= 120 }
                    && { [_x] call _fnc_hasGroundTarget }
                };
                if (_near < 0) then { continue };
                private _tp = (_threats select _near) get "pos";
                private _beyond = _tp getPos [50, _gp getDir _tp];
                private _p = [_beyond select 0, _beyond select 1, 0];
                (["ILLUM", _p] call _fnc_battery) params ["_grp"];
                if (!isNull _grp && { [_cmd, _grp, _p, 1, "ILLUM", false, 1] call AIC_fnc_fireMission }) then {
                    _rec set ["illumTime", _now];
                    _lit = true;
                };
            } forEach _groups;
        };
    };
};

// ======================================================================= AIR
private _airTasked = false;
private _useAir = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true;
// no CAS in thick fog or heavy rain; no helicopters in a strong wind
// (_flyWeather / _heliWeather from AIC_fnc_flyingWeather above)
private _airCooldown = [_cmd, "airCooldown"] call AIC_fnc_getSetting;

if (_useAir && {_flyWeather}) then {
    private _airGroups = [["HELI", "PLANE"]] call _fnc_groupsOfType;
    if (_airGroups isEqualTo []) exitWith {};
    // with transport on, helicopters armed only with machine guns (door
    // gunners) are kept for rides; CAS is for gunships and planes
    private _keepTransports = ([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true;

    // only fresh ground clusters for CAS; airborne threats still reach CAP below
    private _airTargets = [_threats select {
        ([_x] call _fnc_freshness) <= 120
        && { [_x, 500] call _fnc_hasGroundTarget }
    }] call _fnc_prepFirst;
    if (_airTargets isEqualTo [] && { !_hasAirTarget }) exitWith {};

    // a new ground sortie waits for airCooldown; an aircraft already up goes
    // straight on; urgent CAP scrambles use a 30 s "lastCapTime" floor
    private _cooldownOver = (_now - (_cmd getOrDefault ["lastAirTime", -1e6])) >= _airCooldown;
    private _capCooldownOver = (_now - (_cmd getOrDefault ["lastCapTime", -1e6])) >= (_airCooldown min 30);
    private _side = _cmd getOrDefault ["side", sideUnknown];
    private _heldAirfields = -1;
    private _fnc_ensureHeldAirfields = {
        if (_heldAirfields isEqualType []) exitWith { _heldAirfields };
        private _afs = call AIC_fnc_airfields;
        if (_afs isEqualTo []) exitWith { _heldAirfields = []; _heldAirfields };
        private _owned = (_cmd getOrDefault ["objectives", []]) select {
            _x isEqualType createHashMap
            && { count (_x getOrDefault ["pos", []]) >= 2 }
            && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side }
        };
        if (_owned isEqualTo []) exitWith { _heldAirfields = []; _heldAirfields };
        _heldAirfields = _afs select {
            private _fPos = _x select 1;
            (_owned findIf {
                (_fPos distance2D (_x get "pos")) <= ((_x getOrDefault ["radius", 300]) + AIC_AIRFIELD_HOLD_RANGE)
            }) >= 0
        };
        _heldAirfields
    };

    // where air defences keep aircraft away, those held down by our fire left out
    private _aaZones = [_cmd] call AIC_fnc_airDefences;
    private _aaSites = _cmd getOrDefault ["airDefences", createHashMap];
    private _airEnemyContacts = [];
    {
        if !(_x isEqualType createHashMap) then { continue };
        private _cPos = _x getOrDefault ["pos", []];
        private _seen = _x getOrDefault ["lastSeen", -1e6];
        if !(_cPos isEqualType [] && { count _cPos >= 2 } && { _seen isEqualType 0 }) then { continue };
        private _age = _now - _seen;
        if ((_x getOrDefault ["airborne", false]) isEqualTo true && { _age <= 45 }) then {
            _airEnemyContacts pushBack _x;
        };
    } forEach (_cmd getOrDefault ["knownEnemies", []]);
    private _capUrgent = _airEnemyContacts isNotEqualTo [] && { _capCooldownOver };

    private _available = [];   // [group, vehicle, maxRange, isPlane, onSortie, hasGroundAmmo, hasAaAmmo]
    private _busyTargets = []; // positions on the ground currently being struck
    private _busyAir = [];     // where the targets of unfinished intercepts are seen now
    {
        private _grp = _x;
        private _rec = _groupData getOrDefault [hashValue _grp, createHashMap];
        private _task = _rec getOrDefault ["task", "IDLE"];
        private _taskPos = _rec getOrDefault ["taskPos", []];

        // done with its sortie (the test AIC_fnc_rearmCycle uses), or a
        // sortie so old it is given up
        private _done = switch (_task) do {
            case "IDLE": { true };
            case "SUPPORT": {
                private _loiterIdx = _grp getVariable ["AIC_airLoiterWp", -1];
                private _cur = currentWaypoint _grp;
                (_loiterIdx >= 0 && { _cur >= _loiterIdx }) || { _cur >= count waypoints _grp }
            };
            default { false };
        };
        private _free = _done || { _task == "SUPPORT" && { (_now - (_rec getOrDefault ["taskTime", 0])) > 600 } };

        if (!_free) then {
            // an aircraft has long left the spot its interceptor was sent to
            private _capGroup = _rec getOrDefault ["capGroup", grpNull];
            if (_task == "SUPPORT" && { isNull _capGroup } && { _taskPos isEqualType [] } && { count _taskPos >= 2 }) then { _busyTargets pushBack _taskPos; };
            if (_task == "SUPPORT" && { !isNull _capGroup }) then {
                private _capIdx = _airEnemyContacts findIf { (_x getOrDefault ["group", grpNull]) isEqualTo _capGroup };
                if (_capIdx >= 0) then { _busyAir pushBack ((_airEnemyContacts select _capIdx) get "pos"); };
            };
            continue;
        };
        private _onSortie = _task == "SUPPORT";
        private _capOnly = !_onSortie && { !_cooldownOver };
        if (_capOnly && { !_capUrgent }) then { continue };
        // on its way to an airfield to rearm (AIC_fnc_rearmCycle)
        if ((_rec getOrDefault ["airfield", -1]) >= 0) then { continue };
        if ((_rec getOrDefault ["strength", 1]) <= _retreatThreshold) then { continue };

        private _veh = objectParent ([_grp] call AIC_fnc_groupLeader);
        if (isNull _veh || { !alive _veh } || { !alive ([_veh] call AIC_fnc_driverOf) } || { !canMove _veh } || { !canFire _veh } || { fuel _veh < 0.25 }) then { continue };
        if (!_heliWeather && { _veh isKindOf "Helicopter" }) then { continue };

        // require a manned armed turret or manned aircraft pylon turret
        private _pylons = getPylonMagazines _veh;
        private _hasMannedTurret = ([_veh, true] call AIC_fnc_vehicleWeapons) isNotEqualTo [];
        private _hasCombatPylon = (_pylons findIf { _x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag } }) >= 0
            && { alive (driver _veh) || { alive (gunner _veh) } };
        if (!_hasMannedTurret && { !_hasCombatPylon }) then { continue };

        private _hasAnyAmmo = [_veh] call AIC_fnc_hasCombatAmmo;
        private _hasGroundAmmo = [_veh, true] call AIC_fnc_hasCombatAmmo;
        private _hasAaAmmo = ((magazinesAllTurrets _veh) findIf { (_x select 2) > 0 && { [_x select 0] call _fnc_isAaMag } }) >= 0;
        if (_capOnly && { !_hasAaAmmo }) then { continue };

        // a plane due for its turnaround is kept for AIC_fnc_rearmCycle while
        // a held airfield can take it and it is not waiting on rearmGaveUp
        private _isPlane = _veh isKindOf "Plane";
        // (a damaged helicopter stays down until it is repaired: AIC_fnc_rearmCycle)
        if (!_isPlane && { (damage _veh) > 0.3 }) then { continue };
        private _rearmGaveUp = _rec getOrDefault ["rearmGaveUp", -1e6];
        private _rearmRetryReady = !(_rearmGaveUp isEqualType 0) || { (_now - _rearmGaveUp) >= AIC_REARM_RETRY };
        private _hasGroundWep = (_pylons findIf { _x isNotEqualTo "" && { [_x, true] call AIC_fnc_isCombatMag } }) >= 0;
        if (!_hasGroundWep && { _isPlane }) then {
            _hasGroundWep = (([_veh] call AIC_fnc_vehicleWeapons) findIf {
                private _w = _x;
                ((compatibleMagazines _w) findIf { [_x, true] call AIC_fnc_isCombatMag }) >= 0
            }) >= 0;
        };
        private _planeNeedsRearm = _isPlane
            && { _rearmRetryReady }
            && { (!_hasAnyAmmo) || { _hasGroundWep && { !_hasGroundAmmo } } || { (fuel _veh) < AIC_PLANE_RTB_FUEL } || { (damage _veh) > 0.3 } }
            && {
                private _fields = call _fnc_ensureHeldAirfields;
                if (!isTouchingGround _veh) then { _fields = [_cmd, _fields, fuel _veh] call AIC_fnc_quietAirfields; };
                ([_cmd, getPosATL _veh, _fields] call AIC_fnc_heldAirfield) isNotEqualTo []
            };
        if (_planeNeedsRearm && { !_hasAaAmmo || { _airEnemyContacts isEqualTo [] } || { (fuel _veh) < AIC_PLANE_RTB_FUEL } || { (damage _veh) > 0.3 } }) then { continue };

        if (!_hasAnyAmmo) then { continue };
        if (_keepTransports && { _veh isKindOf "Helicopter" } && { ([_veh] call AIC_fnc_vehicleArmament) < 2 } && { !_hasAaAmmo }) then { continue };

        _available pushBack [_grp, _veh, [6000, 15000] select _isPlane, _isPlane, _onSortie, _hasGroundAmmo && { !_planeNeedsRearm } && { !_capOnly }, _hasAaAmmo];
    } forEach _airGroups;

    if (_available isEqualTo []) exitWith {};

    // ------------------------------------------------------------ air intercept (CAP)
    // one aircraft against the nearest of these airborne contacts, unless each has its own
    private _fnc_intercept = {
        params ["_targets"];
        private _aaAir = _available select { (_x select 6) && { (_x select 4) || { _capCooldownOver } } };
        if (_aaAir isNotEqualTo []) then {
            private _bestCap = [];
            private _bestCapPos = [];
            private _bestCapKey = 1e9;
            {
                private _tPos = _x get "pos";
                if (_busyAir findIf { (_x distance2D _tPos) < 800 } >= 0) then { continue };
                private _heliAaVeto = (_aaZones findIf {
                    _x params ["_ap", "_lvl"];
                    (_tPos distance2D _ap) < ([1100, 2200] select (_lvl >= 2))
                }) >= 0;
                private _planeAaVeto = (_aaZones findIf {
                    _x params ["_ap", "_lvl"];
                    _lvl >= 2 && { (_tPos distance2D _ap) < 1400 }
                }) >= 0;
                {
                    _x params ["", "_veh", "_maxRange", "_isPlane", "_onSortie"];
                    if (!_isPlane && { _heliAaVeto }) then { continue };
                    if (_isPlane && { _planeAaVeto }) then { continue };
                    private _d = _veh distance2D _tPos;
                    if (_d <= _maxRange) then {
                        private _key = (_d * ([1.4, 1] select _isPlane)) * ([1, 0.7] select _onSortie);
                        if (_key < _bestCapKey) then {
                            _bestCapKey = _key;
                            _bestCap = _x;
                            _bestCapPos = _tPos;
                        };
                    };
                } forEach _aaAir;
            } forEach _targets;
            if (_bestCap isNotEqualTo [] && { [_cmd, _bestCap select 0, _bestCapPos, "CAP"] call AIC_fnc_tasksAir }) then {
                _airTasked = true;
            };
        };
    };

    // an armed enemy aircraft (more than door guns) near our troops, a base or our own
    // aircraft goes before any ground target: a side's only jet does not bomb a squad
    // while a gunship is over its men
    private _dangerous = _airEnemyContacts select {
        private _at = _x get "pos";
        private _craft = _x getOrDefault ["known", []];
        if (!(_craft isEqualType []) || { _craft isEqualTo [] }) then { _craft = units (_x getOrDefault ["group", grpNull]); };
        (_craft findIf { private _v = vehicle _x; alive _v && { _v isKindOf "Air" } && { ([_v] call AIC_fnc_vehicleArmament) >= 2 } }) >= 0
        && {
            (_groups findIf { private _l = [_x] call AIC_fnc_groupLeader; !isNull _l && { (_l distance2D _at) < AIC_CAP_FIRST_RANGE } }) >= 0
            || {
                ((_cmd getOrDefault ["objectives", []]) findIf {
                    _x isEqualType createHashMap && { (_x getOrDefault ["isBase", false]) isEqualTo true } && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side }
                    && { count (_x getOrDefault ["pos", []]) >= 2 } && { ((_x get "pos") distance2D _at) < AIC_CAP_FIRST_RANGE }
                }) >= 0
            }
        }
    };
    if (_dangerous isNotEqualTo []) then { [_dangerous] call _fnc_intercept; };

    // ------------------------------------------------------------ ground CAS
    // the assaults first (setting "gunshipsWithAssault"): what stands at them, theirs in turn
    private _assaults = [_cmd] call AIC_fnc_assaultsToSupport;
    private _keepHelis = (_assaults findIf { _x select 2 }) >= 0;
    private _fnc_assaultOf = {
        params ["_p"];
        _assaults findIf { ((_x select 0) distance2D _p) < (_x select 1) }
    };
    private _fnc_groundOf = {
        params ["_cluster"];
        (_cluster getOrDefault ["contacts", []]) select {
            _x isEqualType createHashMap && { count (_x getOrDefault ["pos", []]) >= 2 } && { (_x getOrDefault ["airborne", false]) isNotEqualTo true }
            && { (_now - (_x getOrDefault ["lastSeen", -1e6])) <= 120 } && { (_x getOrDefault ["err", 0]) <= 500 }
        }
    };
    if (_assaults isNotEqualTo []) then {
        private _ranked = [];
        {
            private _rank = count _assaults;
            {
                private _i = [_x get "pos"] call _fnc_assaultOf;
                if (_i >= 0) then { _rank = _rank min _i; };
            } forEach ([_x] call _fnc_groundOf);
            _ranked pushBack [_rank, _forEachIndex];
        } forEach _airTargets;
        _ranked sort true;
        _airTargets = _ranked apply { _airTargets select (_x select 1) };
    };
    // (ours, or fought over and ours before)
    private _ourPlaces = (_cmd getOrDefault ["objectives", []]) select {
        _keepHelis && { _x isEqualType createHashMap } && { count (_x getOrDefault ["pos", []]) >= 2 } && {
            private _owner = _x getOrDefault ["owner", sideUnknown];
            _owner isEqualTo _side || { _owner isEqualTo sideUnknown && { (_x getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side } }
        }
    };
    // (why there was no strike: struck already, out of reach, air defence, own men near, helicopters
    // kept for an assault)
    private _no = [0, 0, 0, 0, 0];
    private _fnc_no = { params ["_why"]; _no set [_why, (_no select _why) + 1] };
    if (!_airTasked) then {{
        private _cluster = _x;
        private _cPos = _cluster get "pos";
        // its strongest fresh contact on the ground, as the guns aim: the middle of a wide
        // cluster, or of one with an aircraft in it, may be half a kilometre from everybody
        private _ground = [_cluster] call _fnc_groundOf;
        private _strongest = -1;
        {
            private _p = _x getOrDefault ["power", 0];
            if (_p > _strongest) then { _strongest = _p; _cPos = _x get "pos"; };
        } forEach _ground;
        // at an assault our own men are among them. For helicopters: the strongest that stands clear
        // of them, the error of his position counted in (the crew is shown less round him), at most
        // six are looked at. Planes keep to the wide margin (3.)
        private _around = 400;
        private _noneClear = false;
        private _there = _ground select { ([_x get "pos"] call _fnc_assaultOf) >= 0 };
        if (_there isNotEqualTo []) then {
            private _order = [];
            { if ((_x getOrDefault ["err", 0]) <= AIC_CAS_ASSAULT_SHOW) then { _order pushBack [-(_x getOrDefault ["power", 0]), _forEachIndex] } } forEach _there;
            _order sort true;
            _order = _order select [0, 6];
            private _clear = _order findIf {
                private _c = _there select (_x select 1);
                private _p = _c get "pos";
                private _wide = _c getOrDefault ["err", 0];
                {
                    private _d = (_x get "pos") distance2D _p;
                    if (_d < AIC_CAS_ASSAULT_SHOW) then { _wide = _wide max (_d + (_x getOrDefault ["err", 0])); };
                } forEach _ground;
                (_busyTargets findIf { (_x distance2D _p) < 300 }) < 0 && { ([_side, _p, AIC_CAS_DANGER_CLOSE + _wide] call AIC_fnc_nearestOwn) == 1e6 }
            };
            _around = AIC_CAS_ASSAULT_SHOW;
            _noneClear = _clear < 0;
            if (!_noneClear) then { _cPos = (_there select ((_order select _clear) select 1)) get "pos"; };
        };
        // (a plane's crew is shown what is within 400 m of it: AIC_fnc_tasksAir)
        _ground = _ground select { ((_x get "pos") distance2D _cPos) < 400 };
        // helicopters wait for the assault, but not while one of our places is attacked
        private _wait = _keepHelis && { _there isEqualTo [] } && {
            (_ourPlaces findIf { ((_x get "pos") distance2D _cPos) < ((_x getOrDefault ["radius", 300]) + AIC_CAS_ASSAULT_AREA) }) < 0
        };
        if (_busyTargets findIf { (_x distance2D _cPos) < 300 } >= 0) then { [0] call _fnc_no; continue };

        // 1. any ground-armed aircraft within reach
        private _inRangeAir = [];
        private _hasPlaneInRange = false;
        {
            if !(_x select 5) then { continue };
            private _d = (_x select 1) distance2D _cPos;
            if (_d <= (_x select 2)) then {
                _inRangeAir pushBack [_x, _d];
                if (_x select 3) then { _hasPlaneInRange = true; };
            };
        } forEach _available;
        if (_inRangeAir isEqualTo []) then { [1] call _fnc_no; continue };

        // 2. what is down there and in adjacent AA envelopes
        private _contacts = (_cluster getOrDefault ["contacts", []]) select { _x isEqualType createHashMap };
        private _adStop = [1, 2] select _hasPlaneInRange;
        private _airDefence = 0;
        private _adAbort = false;
        {
            private _cGrp = _x getOrDefault ["group", grpNull];
            private _cKnown = _x getOrDefault ["known", []];
            if !(_cKnown isEqualType []) then { _cKnown = []; };
            // (men with launchers our guns have just hit: AIC_fnc_airDefenceCycle)
            private _held = ((_aaSites getOrDefault [hashValue _cGrp, createHashMap]) getOrDefault ["quietUntil", -1]) > _now;
            if (!_held && { !("known" in _x) || { _cKnown isNotEqualTo [] } }) then {
                _airDefence = _airDefence max ([_cGrp, _cKnown] call AIC_fnc_airDefence);
            };
            if (_airDefence >= _adStop) exitWith { _adAbort = true; };
        } forEach _contacts;
        // what is in the way is dealt with first
        {
            _x params ["_ap", "_lvl", "_site"];
            if ((_cPos distance2D _ap) < ([1100, 2200] select (_lvl >= 2))) then { _site set ["wanted", _now]; };
        } forEach _aaZones;
        if (_adAbort) then { [2] call _fnc_no; continue };

        private _heliAaVeto = _airDefence >= 1 || {
            (_aaZones findIf {
                _x params ["_ap", "_lvl"];
                (_cPos distance2D _ap) < ([1100, 2200] select (_lvl >= 2))
            }) >= 0
        };
        private _planeAaVeto = (_aaZones findIf {
            _x params ["_ap", "_lvl"];
            _lvl >= 2 && { (_cPos distance2D _ap) < 1400 }
        }) >= 0;

        // 3. danger close: friendly units within the spread of what is attacked plus the margin
        private _spread = 0;
        { _spread = _spread max ((_x get "pos") distance2D _cPos); } forEach _ground;
        private _close = ([_side, _cPos, AIC_CAS_DANGER_CLOSE + _spread] call AIC_fnc_nearestOwn) < 1e6;
        if (_close && { _there isEqualTo [] || { _noneClear } }) then { [3] call _fnc_no; continue };

        private _armourShare = if (_ground isEqualTo []) then { 0 } else { ({ (_x getOrDefault ["type", ""]) in ["ARMOR", "MECH"] } count _ground) / (count _ground) };

        // 4. the aircraft that fits the target best: planes for armour, gunships
        //    for infantry, nearer is better, one already up is cheaper to use
        private _best = [];
        private _bestKey = 1e9;
        {
            _x params ["_entry", "_d"];
            _entry params ["", "", "", "_isPlane", "_onSortie"];
            if (!_isPlane && { _heliAaVeto || { _wait } || { _noneClear } }) then { continue };
            if (_isPlane && { _planeAaVeto || { _close } }) then { continue };
            private _suit = if (_isPlane) then { 0.8 + _armourShare } else { 1.2 - 0.4 * _armourShare };
            private _key = (_d / _suit) * ([1, 0.7] select _onSortie);
            if (_key < _bestKey) then {
                _bestKey = _key;
                _best = _entry;
            };
        } forEach _inRangeAir;

        if (_best isNotEqualTo [] && { [_cmd, _best select 0, _cPos, "CAS", [_around, 400] select (_best select 3)] call AIC_fnc_tasksAir }) then {
            _airTasked = true;
            if (_there isNotEqualTo []) then {
                private _own = [_side, _cPos, 1000] call AIC_fnc_nearestOwn;
                ["supportCycle (%1): that strike is for an assault, own troops %2 m from the target", [_side, if (_own > 1000) then { "over 1000" } else { round _own }]] call AIC_fnc_log;
            };
            break;
        };
        [if (_heliAaVeto) then { 2 } else { if (_wait) then { 4 } else { [2, 3] select (_close || { _noneClear }) } }] call _fnc_no;
    } forEach _airTargets};
    if (!_airTasked && { _airTargets isNotEqualTo [] } && { (_available findIf { _x select 5 }) >= 0 } && { (_now - (_cmd getOrDefault ["noStrikeLog", -1e6])) > 60 }) then {
        _cmd set ["noStrikeLog", _now];
        ["supportCycle (%1): no air strike on %2 targets with %3 aircraft ready: %4 struck already, %5 out of reach, %6 air defence, %7 own troops near, %8 not the assault's", [
            _side, count _airTargets, { _x select 5 } count _available, _no select 0, _no select 1, _no select 2, _no select 3, _no select 4
        ]] call AIC_fnc_log;
    };

    // ------------------------------------------------------------ air intercept (CAP), the rest
    if (!_airTasked && { _airEnemyContacts isNotEqualTo [] }) then { [_airEnemyContacts] call _fnc_intercept; };
};

[_artyFired, _airTasked]
