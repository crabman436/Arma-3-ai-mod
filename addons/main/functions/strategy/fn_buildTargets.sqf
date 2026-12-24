/*
    Function: AIC_fnc_buildTargets

    Description:
        Builds and scores planner target HashMaps for AIC_fnc_allocateForces
        (I02): HQ defence (only while owned/contested, preventing duplicate
        "" + "BASE_HQ" targets when manageGarrisons is false), objective
        DEFEND/ATTACK targets with armorThreat aggregation and urban 1.25x
        defender multiplier, and DEFENSIVE counter-attack cluster targets.
        A place nobody holds and nobody was seen at is a walk-in for one
        squad ("walkIn"), unless there is no other objective to attack: then
        the best of them is attacked like any other, with the main force.
        A place of ours in alarm (setting "earlyAlarm"): what gathers there
        counts too, however far out it is, and a squad of which a man or two
        have been seen counts as a squad, a truck more than there are squads as
        one that is still aboard. Is that more than its garrison has, the place
        asks for help (objective "helpAsked": when; target "alarmNeed": how much;
        AIC_fnc_allocateForces, AIC_fnc_garrisonQrf). It goes on asking after the
        alarm (AIC_ALARM_TIME) as long as they are still seen there. In a place
        taken less than AIC_SECURE_TIME ago those inside it do not count. Two
        places in alarm do not ask for help against the same squads: the one that
        is nearer to where its alarm says they are asks, the other one only for
        those nobody has asked for.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - validated objective HashMaps
        2: ARRAY   - validated threat cluster HashMaps
        3: ARRAY   - threat signature array matching objThreats
        4: HASHMAP - live assaults map (objective id -> assault record)
        5: ARRAY   - HQ position [x, y, z]
        6: STRING  - HQ objective id (or "")
        7: BOOL    - true if the commander's side owns/contests the HQ
        8: STRING  - stance ("OFFENSIVE", "BALANCED", "DEFENSIVE")
        9: NUMBER  - ownPower (min 1)
       10: NUMBER  - garrisonPerPriority setting

    Returns:
        ARRAY - [targets (ARRAY), hqThreat (NUMBER), threatAtObj (HASHMAP)]

    Example:
        ([_cmd, _objectives, _threats, _threatSig, _liveAssaults, _hq, _hqObjId, _hqOwned, _stance, _ownPower, _perPriority] call AIC_fnc_buildTargets) params ["_targets", "_hqThreat", "_threatAtObj"];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_objectives", [], [[]]],
    ["_threats", [], [[]]],
    ["_threatSig", [], [[]]],
    ["_liveAssaults", createHashMap, [createHashMap]],
    ["_hq", [0, 0, 0], [[]]],
    ["_hqObjId", "", [""]],
    ["_hqOwned", true, [true]],
    ["_stance", "BALANCED", [""]],
    ["_ownPower", 1, [0]],
    ["_perPriority", 8, [0]]
];

if (count _cmd == 0) exitWith { [[], 0, createHashMap] };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _minRatio = linearConversion [0.5, 1, [_cmd, "aggression"] call AIC_fnc_getSetting, AIC_ATTACK_RATIO, 1, true];
// (what an assault under way needs before it goes in, whatever the stance is
// by then; never more than AIC_fnc_checkAttackFeasibility lets it go on with)
private _goRatio = _minRatio min (AIC_ATTACK_RATIO * 0.75 / AIC_ASSAULT_ENOUGH);
if (_stance != "OFFENSIVE") then { _minRatio = AIC_ATTACK_RATIO; };
private _careful = ([_cmd, "carefulWalkIns"] call AIC_fnc_getSetting) isEqualTo true;
// (without "stagedAssaults" nobody gathers: AIC_fnc_helpCycle does nothing then)
private _together = ([_cmd, "helpTogether"] call AIC_fnc_getSetting) isEqualTo true && { ([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isEqualTo true };
private _early = ([_cmd, "earlyAlarm"] call AIC_fnc_getSetting) isEqualTo true;

// an alarm at a place of ours: [power of the enemies seen near it or near where the alarm
// says they are, the same with every squad taken for a whole one, contacts]. Who stands in a
// place of his own is at home there (as in AIC_fnc_watchReport), and the last ones inside a
// place that we have just taken are no attack on it
// (which of the known enemies help has been asked for in this plan: only once for each)
private _called = [];
private _theirs = if (_early) then { [_cmd, 50] call AIC_fnc_enemyPlaces } else { [] };
private _fnc_alarmed = {
    params ["_p", "_r", "_at", "_inner"];
    private _seen = 0;
    private _likely = 0;
    private _who = [];
    private _aboard = 0;
    {
        if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["airborne", false]) isEqualTo true} || {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"]}
            || {(_now - (_x getOrDefault ["lastSeen", -1e6])) > AIC_ALARM_TIME}) then {continue};
        private _ep = _x getOrDefault ["pos", []];
        if (count _ep < 2 || {(_ep distance2D _p) < _inner} || {(_ep distance2D _p) > _r && {(_ep distance2D _at) > AIC_ALARM_NEAR}}
            || {(_theirs findIf {(_ep distance2D (_x select 0)) < (_x select 1)}) >= 0}) then {continue};
        private _pw = _x getOrDefault ["power", 0];
        _seen = _seen + _pw;
        if (_forEachIndex in _called) then {continue};
        _who pushBack _forEachIndex;
        if ((_x getOrDefault ["type", ""]) isEqualTo "INF") then {
            _likely = _likely + (_pw max AIC_ALARM_SQUAD);
            _aboard = _aboard - 1;
        } else {
            _likely = _likely + _pw;
            // (a car or truck without a gun: who gets off it is a contact of his own)
            if ((_x getOrDefault ["type", ""]) isEqualTo "MOTOR" && {_pw < 2}) then {_aboard = _aboard + 1};
        };
    } forEach (_cmd getOrDefault ["knownEnemies", []]);
    [_seen, _likely + AIC_ALARM_SQUAD * (_aboard max 0), _who]
};
// (the place he is nearest to asks first)
if (_early) then {
    private _order = [];
    {
        private _at = _x getOrDefault ["alarmPos", []];
        private _r = _x getOrDefault ["radius", 300];
        if !(_r isEqualType 0) then {_r = 300};
        private _on = count _at >= 2 && {(_now - ((_x getOrDefault ["alarmTime", -1e6]) max (_x getOrDefault ["helpAsked", -1e6]))) < AIC_ALARM_TIME};
        _order pushBack [if (_on) then {(_at distance2D (_x get "pos")) - _r} else {1e6}, _forEachIndex];
    } forEach _objectives;
    _order sort true;
    _objectives = _order apply {_objectives select (_x select 1)};
};

private _fnc_threatAndArmorAt = {
    params ["_p", "_r"];
    private _sum = 0;
    private _armor = 0;
    {
        if (((_x get "pos") distance2D _p) <= _r) then {
            private _pw = _x getOrDefault ["power", 0];
            if (_pw isEqualType 0) then { _sum = _sum + _pw; };
            private _ap = _x getOrDefault ["armorPower", 0];
            if (_ap isEqualType 0) then { _armor = _armor + _ap; };
        };
    } forEach _threats;
    [_sum, _armor]
};

private _fnc_isUrban = {
    params ["_p", "_r"];
    private _searchR = ((_r min 300) max 50);
    private _n = count (nearestTerrainObjects [_p, ["HOUSE", "BUILDING", "CHURCH", "CHAPEL"], _searchR, false, true]);
    _n >= 12 || { (_n + count ([_p, _searchR] call AIC_fnc_placedHouses)) >= 12 }
};

private _fnc_newTarget = {
    params ["_id", "_name", "_tpos", "_radius", "_task", "_required", "_score", "_kind", "_threat", "_urban", ["_armorThreat", 0, [0]]];
    createHashMapFromArray [
        ["id", _id], ["name", _name], ["pos", +_tpos], ["radius", _radius],
        ["task", _task], ["required", _required], ["committed", 0],
        ["score", _score], ["kind", _kind], ["threat", _threat],
        ["urban", _urban], ["armorThreat", _armorThreat], ["antiArmor", 0],
        ["members", []]
    ]
};

// reuse per-objective threat sums from AIC_fnc_scoreObjectives when fresh and matching
private _otMap = createHashMap;
private _ot = _cmd getOrDefault ["objThreats", []];
if (_ot isEqualType [] && { count _ot == 3 } && { (_ot select 0) isEqualType 0 }
    && { (_now - (_ot select 0)) >= 0 } && { (_now - (_ot select 0)) <= 2 }
    && { (_ot select 2) isEqualType createHashMap } && { (_ot select 1) isEqualTo _threatSig }) then {
    _otMap = _ot select 2;
};
private _threatAtObj = createHashMap;
private _targets = [];

// HQ under threat (only while owned/contested so we never emit DEFEND on an enemy-held sole BASE_HQ)
([_hq, 1000] call _fnc_threatAndArmorAt) params ["_hqThreat", "_hqArmor"];
if (_hqThreat > 0 && { _hqOwned }) then {
    _targets pushBack ([
        _hqObjId, "HQ", _hq, 200, "DEFEND", (_hqThreat * 1.2) max 3,
        1000 + _hqThreat, "HQ", _hqThreat, false, _hqArmor
    ] call _fnc_newTarget);
};

// objectives
{
    private _obj = _x;
    private _id = _obj getOrDefault ["id", ""];
    if (!(_id isEqualType "") || { _id == "" }) then { continue };
    private _opos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    if (!(_radius isEqualType 0) || { _radius <= 0 }) then { _radius = 300; };
    // avoid duplicate HQ DEFEND targets (whether manageGarrisons is true or false)
    if (_hqThreat > 0 && { _hqOwned } && {
        _id == _hqObjId
        || { _id == AIC_BASE_ID && { (_opos distance2D _hq) <= (_radius max 50) } }
    }) then { continue };

    private _priority = _obj getOrDefault ["priority", 1];
    if !(_priority isEqualType 0) then { _priority = 1; };
    private _score = _obj getOrDefault ["score", 0];
    if !(_score isEqualType 0) then { _score = 0; };
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    if !(_owner isEqualType sideUnknown) then { _owner = sideUnknown; };
    private _name = _obj getOrDefault ["name", _id];
    private _prevOwner = _obj getOrDefault ["prevOwner", sideUnknown];
    // a town of ours under attack (updateObjectives: contested now, ours before)
    private _contestedOwn = _owner isEqualTo sideUnknown && { _prevOwner isEqualTo _side };

    private _tRange = _radius + AIC_OBJ_THREAT_RANGE;
    private _cachedT = _otMap getOrDefault [_id, []];
    private _threat = 0;
    private _armor = 0;
    if (count _cachedT >= 4 && { (_cachedT select 0) isEqualTo [_opos select 0, _opos select 1] } && { (_cachedT select 1) == _radius }) then {
        _threat = _cachedT select 2;
        _armor = _cachedT select 3;
    } else {
        if (_threats isNotEqualTo []) then {
            ([_opos, _tRange] call _fnc_threatAndArmorAt) params ["_tSum", "_aSum"];
            _threat = _tSum;
            _armor = _aSum;
        };
    };
    private _alarmNeed = 0;
    if (_early && { _owner isEqualTo _side }) then {
        private _at = [_cmd, _id] call AIC_fnc_alarmPos;
        // (he still gathers there: squads that were reported are not reported again for AIC_WATCH_SAME s)
        if (_at isEqualTo [] && { (_now - (_obj getOrDefault ["helpAsked", -1e6])) < AIC_ALARM_TIME }) then { _at = _obj getOrDefault ["alarmPos", []]; };
        if (count _at < 2) exitWith {};
        private _inner = [0, _radius] select ((_now - (_obj getOrDefault ["takenTime", -1e6])) < AIC_SECURE_TIME);
        ([_opos, _tRange, _at, _inner] call _fnc_alarmed) params ["_seen", "_likely", "_who"];
        _threat = _threat max _seen;
        // (garrisons off: whoever is there counts as "committed" in the plan)
        private _there = ((_cmd getOrDefault ["garrisons", createHashMap]) getOrDefault [_id, createHashMap]) getOrDefault ["present", 0];
        private _want = AIC_ALARM_WANT * _likely;
        if (_want <= _there || { (_obj getOrDefault ["givenUntil", -1]) > _now }) exitWith {};
        _alarmNeed = _want;
        _called append _who;
        // (one line for each alarm)
        if ((_now - (_obj getOrDefault ["helpAsked", -1e6])) > AIC_ALARM_TIME) then {
            ["%1: '%2' asks for help: %3 enemy groups seen, %4 power wanted, %5 there", [_side, _name, count _who, round _want, round _there]] call AIC_fnc_log;
        };
        _obj set ["helpAsked", _now];
    };
    _threatAtObj set [_id, _threat];
    // the slowly decaying enemy estimate: contacts that expired are not forgotten
    private _est = _obj getOrDefault ["estPower", 0];
    if !(_est isEqualType 0) then { _est = 0; };

    if (_owner isEqualTo _side || { _contestedOwn }) then {
        _obj deleteAt "thoughtEmpty";
        _obj deleteAt "walkInLost";
        // contested: defended in every stance, whatever the clusters say
        // (not a place just given up, AIC_fnc_frontPostures)
        if ((_threat > 0 || { _contestedOwn }) && { (_obj getOrDefault ["givenUntil", -1]) <= _now }) then {
            private _known = if (_contestedOwn) then { _threat max _est } else { _threat };
            _targets pushBack ([
                _id, _name, _opos, _radius, "DEFEND", (_known * 1.2) max 3,
                _score, "OBJ", _known, false, _armor
            ] call _fnc_newTarget);
            (_targets select (count _targets - 1)) set ["alarmNeed", _alarmNeed];
            // (it will not hold: what retaking it takes, AIC_fnc_helpCycle)
            if (_contestedOwn && { _together }) then { (_targets select (count _targets - 1)) set ["helpNeed", _obj getOrDefault ["helpNeed", 0]]; };
        };
    } else {
        private _isUnknown = _owner isEqualTo sideUnknown;
        private _isHostile = !_isUnknown && { (_side getFriend _owner) < AIC_HOSTILE_FRIEND };
        // an own base the enemy took (BASE_HQ, own base markers) is retaken in every stance
        private _lostBase = _isHostile && { (_obj getOrDefault ["source", ""]) isEqualTo "BASE" };
        // objectives held by a friendly third side are left alone; an assault
        // under way is ended by AIC_fnc_assaultCycle, not by a stance change
        if ((_isUnknown || { _isHostile }) && {
            _stance != "DEFENSIVE" || { _lostBase } || { _id in _liveAssaults }
            // strong enough on this part of the front (AIC_fnc_frontPostures)
            || { (_obj getOrDefault ["posture", ""]) isEqualTo "ATTACK" }
        }) then {
            private _floor = AIC_ATTACK_MIN_FORCE + (if (_isHostile) then { 2 * (_priority min 3) } else { 0 });
            private _known = _threat max _est;
            // nobody has looked at an enemy-held place for a while (an own
            // leader close by, "ownerTime", or a recon, "reconTime"):
            // assume a garrison. After a look the estimate stands alone, so
            // a recon that saw nothing lowers what the attack is sized for
            // (a lost scout with "reconContacts" -1 does not drop the floor)
            private _seenAt = _obj getOrDefault ["ownerTime", -1e6];
            if !(_seenAt isEqualType 0) then { _seenAt = -1e6; };
            private _reconContacts = _obj getOrDefault ["reconContacts", 0];
            if !(_reconContacts isEqualType 0) then { _reconContacts = 0; };
            private _reconAt = _obj getOrDefault ["reconTime", -1e6];
            if (_reconAt isEqualType 0 && { _reconContacts >= 0 }) then { _seenAt = _seenAt max _reconAt; };
            if (_isHostile && { (_now - _seenAt) > AIC_EST_HALF_LIFE }) then {
                _known = _known max (_priority * _perPriority * AIC_EST_PRIOR_SHARE);
            };
            // it was thought empty, a squad was to walk in, and an enemy holds
            // it: the two or three men seen so far are not all. Until a scout
            // has had a look a garrison is assumed (setting "carefulWalkIns")
            if (_careful && { _isHostile } && { (_obj getOrDefault ["thoughtEmpty", false]) isEqualTo true }) then {
                _obj deleteAt "thoughtEmpty";
                _obj set ["walkInContact", _now];
                ["%1: '%2' was thought empty and is held, no squad walks in there", [_side, _id]] call AIC_fnc_log;
            };
            private _metAt = _obj getOrDefault ["walkInContact", -1e6];
            if (_careful && { _isHostile } && { (_now - _metAt) < AIC_EST_HALF_LIFE } && { _reconContacts < 0 || { _reconAt < _metAt } }) then {
                _known = _known max AIC_WALKIN_GARRISON max (_priority * _perPriority * AIC_EST_PRIOR_SHARE);
            };
            // the squad that was to walk in broke or died on its way there
            // (AIC_fnc_walkInLost): the next one does not follow it alone
            private _goneAt = _obj getOrDefault ["walkInLost", -1e6];
            if (_careful && { _isUnknown } && { (_now - _goneAt) < AIC_EST_HALF_LIFE } && { _reconContacts != 0 || { _reconAt < _goneAt } }) then {
                _known = _known max AIC_WALKIN_GARRISON;
            };
            // the same for a place whose garrison has just been beaten: whoever did
            // that is still there, however few of them are seen
            if (_isHostile) then { _known = _known max ([_cmd, _obj] call AIC_fnc_lostTo); };
            // a stalled assault asks for more (AIC_fnc_assaultCycle)
            private _boost = _obj getOrDefault ["attackBoost", 1];
            if !(_boost isEqualType 0) then { _boost = 1; };
            // terrain never changes: the urban test is cached on the objective
            private _urban = _obj getOrDefault ["urban", -1];
            if !(_urban isEqualType true) then {
                _urban = [_opos, _radius] call _fnc_isUrban;
                _obj set ["urban", _urban];
            };
            // nobody holds it and nobody was seen there: one squad walks in
            // (an important place is looked at first, as for an attack)
            // (not once an assault on it is planned)
            private _fullFloor = _floor;
            private _walkIn = _isUnknown && { _known <= 0 } && { !(_id in _liveAssaults) } && {
                _priority < AIC_RECON_MIN_PRIORITY || { _reconContacts == 0 && { (_now - _seenAt) <= AIC_RECON_MAX_AGE } }
            };
            _obj set ["walkIn", _walkIn];
            if (_walkIn) then { _floor = AIC_WALKIN_FORCE; _obj set ["thoughtEmpty", true]; };
            // defenders in built-up terrain hold an advantage: scale known threat, not the empty floor
            private _effKnown = _known * ([1, 1.25] select _urban);
            private _reqBase = (_effKnown * AIC_ATTACK_RATIO) max _floor;
            // what an assault needs before it goes in (AIC_fnc_assaultCycle):
            // 0 while no enemy is known there
            _obj set ["attackNeed", _effKnown * _goRatio];
            // (what it is made of, for the log: AIC_fnc_needNote)
            _obj set ["needFrom", ["plan", _known, _threat, _est, ([1, 1.25] select _urban) * _goRatio, 0]];
            // what the attack is asked to bring (without the boost of a stalled one)
            _obj set ["attackAsk", _reqBase];
            // what is enough whoever is still on the road: the full attack on
            // the garrison to be expected there, however little a scout has seen
            _obj set ["attackFull", ((_known max (_priority * _perPriority * AIC_EST_PRIOR_SHARE)) * ([1, 1.25] select _urban) * AIC_ATTACK_RATIO) max _fullFloor];
            private _t = [
                _id, _name, _opos, _radius, "ATTACK", _reqBase * (_boost max 1),
                _score, "OBJ", _known, _urban, _armor
            ] call _fnc_newTarget;
            // the boost asks for more new force; whether an attack under way
            // can go on is judged without it
            _t set ["requiredBase", _reqBase];
            // an aggressive general attacks with less than AIC_ATTACK_RATIO
            // when he has no more: down to even strength at aggression 1
            _t set ["requiredMin", ((_effKnown * _minRatio) max _floor) * (_boost max 1)];
            _t set ["walkIn", _walkIn];
            if (_walkIn) then { _t set ["fullFloor", _fullFloor * (_boost max 1)]; };
            // a failed assault leaves the objective alone for a while
            private _failedUntil = _obj getOrDefault ["failedUntil", -1];
            if !(_failedUntil isEqualType 0) then { _failedUntil = -1; };
            _t set ["cooldown", _now < _failedUntil];
            _targets pushBack _t;
        };
    };
} forEach _objectives;

// nothing but empty places to go for: the best one gets the main force
private _attacks = _targets select { (_x get "task") == "ATTACK" && { !(_x getOrDefault ["cooldown", false]) } };
if (_attacks isNotEqualTo [] && { (_attacks findIf { !(_x getOrDefault ["walkIn", false]) }) < 0 }) then {
    private _best = _attacks select 0;
    { if ((_x get "score") > (_best get "score")) then { _best = _x; }; } forEach _attacks;
    private _full = _best get "fullFloor";
    { _best set [_x, _full]; } forEach ["required", "requiredBase", "requiredMin"];
    _best set ["walkIn", false];
    { if ((_x getOrDefault ["id", ""]) isEqualTo (_best get "id")) exitWith { _x set ["walkIn", false]; }; } forEach _objectives;
};

// DEFENSIVE: counter-attack weak clusters close to what we hold
if (_stance == "DEFENSIVE") then {
    private _ownObjs = _objectives select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side };
    {
        private _cl = _x;
        private _cpos = _cl get "pos";
        if (surfaceIsWater _cpos) then { continue };
        private _cpow = _cl getOrDefault ["power", 0];
        if (!(_cpow isEqualType 0) || { _cpow <= 0 }) then { continue };
        if (_cpow > 0.35 * _ownPower) then { continue };
        // never send ground squads to counter-attack an air-only flyover, a
        // naval contact, or a stale/low-confidence rumor (missing optional fields stay eligible)
        private _rawContacts = _cl getOrDefault ["contacts", []];
        private _contacts = if (_rawContacts isEqualType []) then { _rawContacts select { _x isEqualType createHashMap } } else { [] };
        if (_contacts isNotEqualTo [] && {
            (_contacts findIf {
                private _cType = _x getOrDefault ["type", ""];
                private _isAir = _cType in ["HELI", "PLANE"];
                private _isNaval = _cType isEqualTo "NAVAL";
                private _groundedAir = false;
                if (_isAir) then {
                    private _known = _x getOrDefault ["known", []];
                    if (_known isEqualType []) then {
                        _groundedAir = (_known findIf { _x isEqualType objNull && { alive _x } && { _x isKindOf "Air" } && { isTouchingGround _x } }) >= 0;
                    };
                };
                private _seen = _x getOrDefault ["lastSeen", _now];
                private _fresh = _seen isEqualType 0 && { (_now - _seen) <= AIC_EST_FRESH };
                private _err = _x getOrDefault ["err", 0];
                private _accurate = _err isEqualType 0 && { _err <= 500 };
                !_isNaval && { !_isAir || { _groundedAir } } && { _fresh } && { _accurate }
            }) < 0
        }) then { continue };

        private _near = (_hqOwned && { (_cpos distance2D _hq) < AIC_THREAT_RADIUS })
            || { (_ownObjs findIf { ((_x get "pos") distance2D _cpos) < ((_x getOrDefault ["radius", 300]) + 1000) }) >= 0 };
        if (!_near) then { continue };

        // already covered by a DEFEND target right there
        private _covered = (_targets findIf {
            (_x get "task") == "DEFEND" && { ((_x get "pos") distance2D _cpos) < ((_x get "radius") + 300) }
        }) >= 0;
        if (_covered) then { continue };

        private _cArmor = _cl getOrDefault ["armorPower", 0];
        if !(_cArmor isEqualType 0) then { _cArmor = 0; };
        _targets pushBack ([
            "", "counter-attack", _cpos, 250, "ATTACK", (_cpow * 1.5) max 3,
            20 + _cpow, "CLUSTER", _cpow, false, _cArmor
        ] call _fnc_newTarget);
    } forEach _threats;
};

// an air defence in the way of our aircraft which the guns cannot reach or
// did not destroy (AIC_fnc_airDefenceCycle)
if (_stance != "DEFENSIVE") then {
    {
        if !(_y get "hunt") then { continue };
        private _p = _y get "pos";
        if (surfaceIsWater _p) then { continue };
        // the attack on the place it stands at takes care of it
        if ((_targets findIf { (_x get "task") == "ATTACK" && { ((_x get "pos") distance2D _p) < ((_x get "radius") + 300) } }) >= 0) then { continue };
        private _pow = _y get "power";
        private _armor = 0;
        {
            if ((_x getOrDefault ["pos", [-1e6, -1e6]]) distance2D _p < 300) then {
                _pow = _pow max (_x getOrDefault ["power", 0]);
                _armor = _armor max (_x getOrDefault ["armorPower", 0]);
            };
        } forEach _threats;
        if (_pow > 0.35 * _ownPower) then { continue };
        _targets pushBack ([
            "", "air defence", _p, 200, "ATTACK", (_pow * 1.5) max 3,
            20 + _pow, "CLUSTER", _pow, false, _armor
        ] call _fnc_newTarget);
    } forEach (_cmd getOrDefault ["airDefences", createHashMap]);
};

// order targets by score, highest first
private _sortable = [];
{ _sortable pushBack [_x get "score", _forEachIndex]; } forEach _targets;
_sortable sort false;
_targets = _sortable apply { _targets select (_x select 1) };

[_targets, _hqThreat, _threatAtObj]
