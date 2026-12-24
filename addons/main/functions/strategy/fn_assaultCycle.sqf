/*
 * Name: AIC_fnc_assaultCycle
 * Description:
 *   Runs the commander's assaults (AIC_fnc_assaultFor), server only.
 *   Members are groups on ATTACK at the objective, and groups riding there.
 *   "STAGE": the assault starts once AIC_ASSAULT_READY of the members' power
 *   has reached the assembly area (a member already inside the objective
 *   counts as ready), AIC_ASSAULT_WAIT seconds after the first group got
 *   there while no member is still riding there (TRANSPORTED, or marching with a
 *   truck that drives after it, record "rideMeet") or (setting
 *   "waitForRest") on foot or driving and coming near fast enough to be there
 *   within AIC_ASSAULT_COMING s, with less than AIC_ASSAULT_FEW in place before
 *   the longest wait is over (record "stageWay"; a ride that has been under way
 *   for AIC_ASSAULT_COMING s only if it will be there before that, too),
 *   AIC_ASSAULT_MAX_WAIT seconds after the first group got there even with
 *   rides under way (AIC_WAVE_STAGE_WAIT with less than half in place and more
 *   to come, a supporting attack of the operation only if they ride; while it
 *   waits like that assault "restUntil" says until when at the latest), AIC_ASSAULT_MAX_TOTAL seconds after the assault was
 *   planned in any case (after the first arrival instead while a member is
 *   still getting closer: moved within AIC_STUCK_TIMEOUT s, or its order
 *   still queued; but never later than AIC_ASSAULT_MAX_TOTAL +
 *   AIC_NIGHT_WAIT_MAX s after it was planned, whoever is in place), or
 *   when groups with AIC_ASSAULT_FIRE_SHARE of the power in place come under
 *   fire, and as long as half that share is (record "lastHit" younger than
 *   30 s: Hit / FiredNear / UnitKilled, not a mere sighting) once half the
 *   assault's power is in place or the fire has lasted AIC_ASSAULT_WAIT s
 *   (assault "underFireSince"). With "waitForRest" the first three of these
 *   times do not run while only vehicles are at the assembly area and a squad
 *   (INF) is to come, AIC_WAVE_STAGE_WAIT s from the first arrival at most
 *   (assault "footLag": s they stood still; the times run from there on, with a
 *   squad in place or not). With artillery of its own (setting
 *   "useArtillery", at least one ARTY group with an alive gunner, canFire,
 *   HE ammo and range to the objective, or one whose guns are being carried to
 *   the next position, group "AIC_gunsCarried", when some had the range before,
 *   assault "artyCould") the commander's "prepTarget" is set
 *   once AIC_PREP_FIRE_READY of the power is at the assembly area (assault
 *   "prepTime"), strong enough and not waiting for its rest, and the GO waits until AIC_PREP_FIRE_DELAY s after that
 *   fire (called then if it was not yet, or is older than
 *   AIC_PREP_FIRE_TIME + AIC_PREP_FIRE_DELAY), unless a group is under
 *   fire, the staff says attack_now (with a group in place), or AIC_ASSAULT_MAX_TOTAL +
 *   AIC_NIGHT_WAIT_MAX s have elapsed. While the stage waits, assault
 *   "stagingReason" says why ("night", "prep fire", "riding",
 *   "approaching", "too weak", "scouts", "h-hour", "ammunition", "forming"; "" once it goes) for
 *   AIC_fnc_jevState.
 *   Strength (setting "attackStrengthCheck"): it goes with
 *   AIC_ASSAULT_SURE x the objective's "attackFull" in place, whoever is
 *   still on the road (a big force is under way for half an hour), but not with
 *   less than half of it while more are coming, and only with
 *   AIC_ASSAULT_ENOUGH of the objective's "attackNeed" (with "waitForRest" at
 *   least of AIC_ASSAULT_LEAST x "attackAsk") in place, under fire
 *   or with a helicopter of its own in the air
 *   AIC_ASSAULT_LEAST if the rest is on its way; too weak for AIC_ASSAULT_WEAK_WAIT s (assault
 *   "weakSince"; AIC_WAVE_STAGE_WAIT s while enough are on their way) it is
 *   called off ("callOffWhy", "failReason" "strong"). With "callOffWhy"
 *   "held" (a walk-in that met an enemy beside the operation,
 *   AIC_fnc_allocateForces) the squad comes back too, but the place may be
 *   the aim of the next operation at once.
 *   The hour (setting "hHour", AIC_fnc_hHour): an assault that could go
 *   by these rules waits for the others of its operation, within limits, and
 *   they start together; squads that wait aboard their helicopters at the
 *   pickup (AIC_fnc_airHold, record "airAssault") count as in place, and it
 *   goes when they have landed. Its preparatory fire is called
 *   AIC_PREP_FIRE_DELAY s before the hour then, not before; the main attack's
 *   comes before a supporting one's, which gets half of the batteries (setting
 *   "firePlan") or none. Not under fire, on the staff's advice or past the
 *   last limit above.
 *   Ammunition (setting "ammoBeforeAttack"): an assault by itself that could
 *   go waits while a truck is on its way to a squad below AIC_AMMO_LOW at the
 *   assembly area (record "ammoDue", AIC_fnc_squadAmmoCycle) that gets there
 *   within AIC_ASSAULT_MAX_WAIT s after the first arrival, the limit of the wait
 *   for its rest; never longer. Not
 *   an attack that starts together with others, nor one whose preparatory
 *   fire has been called, under fire or on the staff's advice. A squad that
 *   goes with so little is in the reserve, not in the first line, as long as
 *   two others go in, and not in support by fire if another one can do that.
 *   Scouts (setting "marchWhileScouting"): while a RECON order for the
 *   objective runs it waits, until AIC_ASSAULT_SCOUT_WAIT s after the first
 *   arrival (for a base just lost no longer than its objective key
 *   "scoutWait" says, AIC_fnc_allocateForces); an assembly area with the enemy within AIC_STAGE_CLEAR m that
 *   nobody has reached is moved (assault "stageMoves").
 *   Every member is then ordered in through AIC_fnc_issueOrder with force.
 *   "GO": the vehicles on overwatch go in when the infantry has swept the
 *   place without taking it (AIC_ASSAULT_PUSH s after GO with every
 *   infantry group's waypoints done, or twice that in any case), or when
 *   the last infantry is gone. On GO without a preparatory fire before it
 *   the commander's "prepTarget" is set to the objective, so the support
 *   cycle fires on it first.
 *   GO clocks (push, reserve, stall, abort): they run from assault
 *   "contactTime", the first time a group going in (not SBF / RESERVE) came
 *   within the objective radius + AIC_ASSAULT_CONTACT, else from
 *   AIC_ASSAULT_APPROACH s after GO; "after GO" below means on that clock.
 *   Stalemate: AIC_ASSAULT_STALL s after GO without a capture the assault is
 *   escalated once ("escalated"): the objective's "attackBoost" becomes
 *   AIC_ASSAULT_BOOST (AIC_fnc_allocateForces asks for that much more
 *   force), preparatory fire is called again and the vehicles on overwatch
 *   go in. AIC_ASSAULT_ABORT s after GO it is called off, unless it is
 *   getting somewhere: it is looked at every AIC_ASSAULT_STALL s (assault
 *   "look"), and goes on for one more such stretch when in the last one it
 *   had more blocks clear than ever before, or when it has somebody inside
 *   and fewer of the enemy were seen there than in the one before while it
 *   kept its strength; at most
 *   AIC_ASSAULT_LAST s and AIC_ASSAULT_BLOCK s for each block of a town.
 *   Called off, its groups regroup like an advised abort (below). Every abort (failed, shaken, advised)
 *   sets the objective's "failedUntil" AIC_ASSAULT_FAIL_COOLDOWN s ahead (no
 *   new attack on it until then; AIC_fnc_assaultFor and AIC_fnc_drainOrders
 *   refuse one too) and its "failReason" ("failed", "shaken", "advice",
 *   for AIC_fnc_report), and drops the ATTACK orders for it still waiting
 *   in the commander's "orderQueue" (the queue is replaced, its
 *   "orderQueueIndex" deleted).
 *   Order delays (AIC_fnc_queueOrder): groups whose ATTACK order on the
 *   objective still waits in the commander's "orderQueue" count as members
 *   on their way: their power counts toward the assault's total (not toward
 *   what is ready), they hold the short wait like riding groups, and they
 *   keep an assault without other members alive.
 *   Operations (AIC_fnc_operationCycle): an assault with "callOff" true is
 *   called off as failed the same way ("failReason" "losses").
 *   Morale (setting "useMorale"): when the average record "morale" (default
 *   1) of the groups on ATTACK at the objective falls below
 *   AIC_MORALE_SHAKY, the assault is called off as failed the same way, in
 *   either state.
 *   An assault ends when the objective is taken or has no members left;
 *   its "attackBoost" is then cleared. If it ended because all members
 *   dropped out while the objective is still not ours, "failedUntil" is set
 *   AIC_ASSAULT_FAIL_COOLDOWN / 3 s ahead (when later than the current
 *   value) and "failReason" is deleted. If the last of them turned round
 *   because every road leads past another enemy place (assault "roadShut",
 *   setting "shutRoads"), it is AIC_ROAD_SHUT s and "failReason" "roads":
 *   the next aim comes at once (AIC_fnc_operationCycle), and
 *   AIC_fnc_roadShut ends it when a place in the way falls.
 *   Night (setting "nightAssaults"): a staging assault on a built-up
 *   objective ("urban") holds at the assembly area while night
 *   (AIC_fnc_timeToNight) is less than AIC_NIGHT_WAIT_MAX s away, then goes
 *   by the usual rules once it is dark (assault "nightHold" is true while it
 *   waits). It drops the hold when a waiting group comes under fire (going
 *   once 0.5 power is ready or after AIC_ASSAULT_WAIT s under fire via
 *   "underFireSince") or goes early on the staff's advice (below), and
 *   in any case once it has existed for AIC_ASSAULT_MAX_TOTAL +
 *   AIC_NIGHT_WAIT_MAX s.
 *   Jev advice (commander "advice", AIC_fnc_jevAdvisor; "jevWeight" 0 =
 *   off): break_off p > AIC_ADVICE_YES with confidence >= AIC_ADVICE_SURE
 *   calls off the assault the staff was asked about ("advice" "_assault";
 *   never while it waits for the night, assault "nightHold"):
 *   its groups DEFEND their home garrison if still held (else the nearest
 *   held base, else the HQ) with force, riding groups have their ride
 *   aborted (or, if aloft in an airlift, their final order set to DEFEND
 *   home), the record is dropped, the
 *   commander's "adviceAbortTime" and "adviceAbort" [time, id] are set
 *   (no second abort, and no new attack on that objective, for
 *   AIC_ADVICE_ABORT_COOLDOWN s) and "advice" "abort" holds the id for
 *   AIC_fnc_report. attack_now p > AIC_ADVICE_YES with confidence >=
 *   AIC_ADVICE_SURE advances the staging assault the staff was asked about
 *   ("advice" "_assault"): it does not wait for the rest, the scout, the night
 *   or the guns once AIC_ADVICE_READY of its power is at the assembly area and,
 *   with "attackStrengthCheck", those are strong enough for what is known of the
 *   enemy (as below). Never the first squad alone, and attacks of an operation
 *   still start together (AIC_fnc_hHour).
 *   Phased assault (realism F): when an assault with infantry goes GO, its
 *   groups on ATTACK get roles (assault "roles": hashValue group -> role,
 *   read by AIC_fnc_orderAssault, which also writes the group record's
 *   "assaultRole"):
 *     "SBF"     - support by fire: vehicle groups with real weapons
 *                 (AIC_fnc_vehicleWeapons) outside the objective and, with
 *                 3+ infantry groups, the infantry group with the most
 *                 machine guns (then the fewest men; one outside the
 *                 objective first); they hold an overwatch position
 *     "ASSAULT" - AIC_ASSAULT_SHARE of the other infantry groups (rounded
 *                 up, at least 1), those already inside the objective
 *                 (always ASSAULT, assault "insideAtGo", including armed
 *                 vehicles already inside), then those at the assembly area
 *                 and the strongest first; they go in
 *     "RESERVE" - the rest (only with 4+ infantry groups), held at the
 *                 assembly area
 *   On a place divided into blocks the groups going in clear it block by
 *   block (AIC_fnc_sweepBlocks) and the exploit rule for the reserve waits
 *   for AIC_SWEEP_BLOCKS_IN cleared blocks, so it follows into them.
 *   Groups joining later have no role and attack as before. The power going
 *   in is that of every group on ATTACK that is not SBF or RESERVE (so the
 *   fireteams a squad splits into near the objective, which have no role,
 *   count too); "goPower" is that power at GO. The reserve is committed
 *   (ATTACK through AIC_fnc_issueOrder with force, role ASSAULT; assault
 *   "reserveCommitted" = time) when that power falls below
 *   AIC_RESERVE_POWER_FRACTION of "goPower", when a group going in is
 *   inside the objective radius (exploit; not one that was inside at GO),
 *   when the staff advises
 *   commit_reserve (p > AIC_ADVICE_YES, confidence >= AIC_ADVICE_SURE; only
 *   the assault the batch was about, if it named one; when that moved a
 *   group, "advice" "commit" and assault "reserveAdvice" are set for
 *   AIC_fnc_report), or when GO has lasted AIC_RESERVE_COMMIT_TIME s
 *   without a capture. Every rule that sends the vehicles on overwatch in
 *   (stall escalation, push) commits an uncommitted reserve first and sends
 *   the vehicles on a later cycle; vehicles sent in become ASSAULT. The
 *   SBF and RESERVE groups do not count for "every infantry group's
 *   waypoints done", and the SBF infantry not for "the infantry is gone".
 *   Without infantry, or with "stagedAssaults" off, there are no roles.
 *   Tanks and infantry together (setting "tanksWithInfantry", built-up
 *   objective): of two or more armoured vehicle groups (MECH, ARMOR) half
 *   get the role "SUPPORT" and go in behind a squad (AIC_fnc_closeSupport),
 *   pairs (AIC_fnc_armourPair) as one, so of only two both;
 *   the ones on overwatch that are sent in later do so too. As long as the
 *   commander has infantry, armour does not go in alone: without infantry
 *   in the assault it stays on overwatch (assault "armourAlone": since) and
 *   more force is asked for; it goes in after AIC_ARMOUR_CLEAR s if nobody
 *   has been seen in the place for that long, and the assault is called off
 *   after AIC_ARMOUR_WAIT s.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - number of assaults started
 *
 * Example:
 *   [_cmd] call AIC_fnc_assaultCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {0};
if (count _cmd == 0) exitWith {0};
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
if (count _assaults == 0) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
private _nightAssaults = ([_cmd, "nightAssaults"] call AIC_fnc_getSetting) isEqualTo true;
// tanks go into towns with infantry only, if the commander has any
private _withInf = ([_cmd, "tanksWithInfantry"] call AIC_fnc_getSetting) isEqualTo true
    && {((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
        _x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) isEqualTo "INF"} && {(_x getOrDefault ["strength", 1]) > 0}
    }) >= 0};
private _toNight = -1; // AIC_fnc_timeToNight, asked once per cycle when needed
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _useArtillery = ([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true;
private _records = (values _groupData) select {
    _x isEqualType createHashMap
    && {!isNull (_x getOrDefault ["group", grpNull])}
    && {({alive _x} count (units (_x get "group"))) > 0}
};

// artillery of our own that can prepare an objective (alive gunner, canFire, HE ammo)
private _artyGuns = [];
// (a battery being carried to its next position has nobody at its guns, but
// stands again in about a minute: AIC_fnc_moveGuns)
private _artyCarried = false;
if (_useArtillery) then {
    private _seenVehs = [];
    {
        if ((_x getOrDefault ["type", ""]) isEqualTo "ARTY"
            && { !((_x getOrDefault ["task", "IDLE"]) in ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB"]) }) then {
            {
                private _veh = _x select 0;
                if !(_veh in _seenVehs) then {
                    _seenVehs pushBack _veh;
                    _artyGuns pushBack _x;
                };
            } forEach ([_x get "group", false, "HE"] call AIC_fnc_artyGuns);
            if (!_artyCarried) then {
                _artyCarried = (((_x get "group") getVariable ["AIC_gunsCarried", []]) findIf {alive _x && {([_x, "HE"] call AIC_fnc_gunRounds) > 0}}) >= 0;
            };
        };
    } forEach _records;
};

// Jev advice (AIC_fnc_jevAdvisor), weight 0 = ignore: break_off aborts the
// assault the staff was asked about (once per AIC_ADVICE_ABORT_COOLDOWN),
// attack_now lets a staging assault go as soon as a group is in place
private _advice = _cmd getOrDefault ["advice", createHashMap];
if !(_advice isEqualType createHashMap) then {_advice = createHashMap};
private _attackNow = false;
private _breakOff = false;
private _commitAdvice = false;
private _adviceAssault = "";
if ((([_cmd, "jevWeight"] call AIC_fnc_getSetting) max 0) > 0 && {count _advice > 0}) then {
    private _fnc_adviceP = {
        params ["_qid"];
        private _rec = _advice getOrDefault [_qid, createHashMap];
        if !(_rec isEqualType createHashMap) exitWith {[-1, 0]};
        private _p = _rec getOrDefault ["value", -1];
        if !(_p isEqualType 0) then {_p = -1};
        private _c = _rec getOrDefault ["confidence", 0];
        if !(_c isEqualType 0) then {_c = 0};
        [_p, _c]
    };
    (["attack_now"] call _fnc_adviceP) params ["_pAttack", "_cAttack"];
    _attackNow = _pAttack > AIC_ADVICE_YES && {_cAttack >= AIC_ADVICE_SURE};
    (["break_off"] call _fnc_adviceP) params ["_pBreak", "_cBreak"];
    _breakOff = _pBreak > AIC_ADVICE_YES && {_cBreak >= AIC_ADVICE_SURE}
        && {(time - (_cmd getOrDefault ["adviceAbortTime", -1e6])) >= AIC_ADVICE_ABORT_COOLDOWN};
    _adviceAssault = _advice getOrDefault ["_assault", ""];
    if !(_adviceAssault isEqualType "") then {_adviceAssault = ""};
    // commit the reserve (realism F): read like break_off, as it changes a
    // running assault
    (["commit_reserve"] call _fnc_adviceP) params ["_pCommit", "_cCommit"];
    _commitAdvice = _pCommit > AIC_ADVICE_YES && {_cCommit >= AIC_ADVICE_SURE};
};

// strong enough to go in (setting "attackStrengthCheck")? A group's power counts
// as the planner counts it (AIC_fnc_allocateForces: _suitOpen, _suitUrban)
private _checkStrength = ([_cmd, "attackStrengthCheck"] call AIC_fnc_getSetting) isEqualTo true;
private _suits = [
    createHashMapFromArray [["INF", 0.8], ["MOTOR", 1.0], ["MECH", 1.2], ["ARMOR", 1.3]],
    createHashMapFromArray [["INF", 1.3], ["MOTOR", 0.9], ["MECH", 1.0], ["ARMOR", 0.7]]
];

// --- phased assault (realism F) -------------------------------------------------
// the group's role in an assault ("" = none: attacks as before)
private _fnc_role = {
    params ["_roles", "_rec"];
    _roles getOrDefault [hashValue (_rec getOrDefault ["group", grpNull]), ""]
};
// machine guns carried by the group's men (classes cached in AIC_ns "mgClasses")
private _fnc_mgCount = {
    params ["_grp"];
    if (isNil "AIC_ns") then {call AIC_fnc_preInit};
    private _cache = AIC_ns getOrDefault ["mgClasses", createHashMap];
    AIC_ns set ["mgClasses", _cache];
    private _n = 0;
    {
        private _w = primaryWeapon _x;
        if (_w isNotEqualTo "") then {
            private _mg = _cache getOrDefault [_w, -1];
            if !(_mg isEqualType true) then {
                _mg = (([_w] call BIS_fnc_itemType) select 1) isEqualTo "MachineGun";
                _cache set [_w, _mg];
            };
            if (_mg) then {_n = _n + 1};
        };
    } forEach ((units _grp) select {alive _x});
    _n
};
// does the group crew a vehicle with real weapons?
private _fnc_armed = {
    params ["_grp"];
    private _vehs = [];
    {
        private _v = objectParent _x;
        if (!isNull _v && {alive _v} && {!(_v in _vehs)}) then {_vehs pushBack _v};
    } forEach ((units _grp) select {alive _x});
    (_vehs findIf {([_x] call AIC_fnc_vehicleWeapons) isNotEqualTo []}) >= 0
};
// power of the groups going in: every group on ATTACK that is not SBF or
// RESERVE, so the fireteams a squad splits into (AIC_fnc_splitForAttack, no
// role) and late joiners count as well
private _fnc_assaultPower = {
    params ["_roles", "_list"];
    private _sum = 0;
    {
        if !(([_roles, _x] call _fnc_role) in ["SBF", "RESERVE"]) then {
            private _p = _x getOrDefault ["power", 0];
            if (_p isEqualType 0) then {_sum = _sum + _p};
        };
    } forEach _list;
    _sum
};
// with little ammunition: behind the others (setting "ammoBeforeAttack")
private _ammoFirst = ([_cmd, "ammoBeforeAttack"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_dry = {
    params ["_rec"];
    _ammoFirst && {(_rec getOrDefault ["ammo", 1]) < AIC_AMMO_LOW}
};
// hands out SBF / ASSAULT / RESERVE when the assault goes GO
private _fnc_assignRoles = {
    params ["_assault", "_list", "_radius"];
    private _inf = _list select {(_x getOrDefault ["type", ""]) isEqualTo "INF"};
    // no infantry: the vehicles go in as before
    if (_inf isEqualTo []) exitWith {};
    // groups already inside the objective: never sent back out as reserve,
    // and no reason to commit the reserve (assault "insideAtGo")
    private _pos = _assault get "pos";
    private _inside = (_list select { private _gl = [_x get "group"] call AIC_fnc_groupLeader; !isNull _gl && { (_gl distance2D _pos) < _radius } }) apply {hashValue (_x get "group")};
    _assault set ["insideAtGo", _inside];
    private _roles = createHashMap;
    {
        private _hv = hashValue (_x get "group");
        if (!((_x getOrDefault ["type", ""]) isEqualTo "INF") && {[_x get "group"] call _fnc_armed}) then {
            _roles set [_hv, ["SBF", "ASSAULT"] select (_hv in _inside)];
        };
    } forEach _list;
    // half of the armour goes in behind the squads (AIC_fnc_closeSupport), the
    // strongest first, of equal ones a pair (a single one if no pair fits);
    // a single vehicle group stays on overwatch
    if (_withInf && {(_assault getOrDefault ["urban", false]) isEqualTo true}) then {
        private _armour = (_list select {
            (_x getOrDefault ["type", ""]) in ["MECH", "ARMOR"] && {([_roles, _x] call _fnc_role) isEqualTo "SBF"}
        }) apply {[round (_x getOrDefault ["power", 0]), 0, hashValue (_x get "group")]};
        // (a pair is not split up, AIC_fnc_armourPair: the only one goes in together)
        private _twos = [];
        {
            private _two = (_x get "groups") apply {hashValue _x};
            if (count _two == 2 && {(_two findIf {private _hv = _x; (_armour findIf {(_x select 2) isEqualTo _hv}) < 0}) < 0}) then {_twos pushBack _two};
        } forEach (_assault getOrDefault ["armour", []]);
        private _half = floor ((count _armour) / 2);
        {
            private _hv = _x select 2;
            private _paired = (_twos findIf {_hv in _x}) >= 0;
            _x set [1, parseNumber (_paired isEqualTo (_half >= 2))];
        } forEach _armour;
        _armour sort false;
        private _in = 0;
        private _seen = [];
        {
            private _hv = _x select 2;
            if (_hv in _seen) then {continue};
            private _i = _twos findIf {_hv in _x};
            private _unit = if (_i < 0) then {[_hv]} else {_twos select _i};
            _seen append _unit;
            if (_in + count _unit > _half && {_in > 0 || {count _unit == 1}}) then {continue};
            {_roles set [_x, "SUPPORT"]} forEach _unit;
            _in = _in + count _unit;
        } forEach _armour;
    };
    // the machine-gun team: one outside the objective, most machine guns,
    // then the smallest team (only with three or more infantry groups: of two,
    // one on overwatch would leave one squad to take the place by itself)
    private _rest = +_inf;
    if (count _inf >= 3) then {
        private _rank = [];
        {
            private _i = _forEachIndex;
            private _g = _x get "group";
            if !((hashValue _g) in _inside) then {
                _rank pushBack [parseNumber ([_x] call _fnc_dry), -([_g] call _fnc_mgCount), {alive _x} count (units _g), _i];
            };
        } forEach _inf;
        if (_rank isNotEqualTo []) then {
            _rank sort true;
            private _sbf = _rest deleteAt ((_rank select 0) select 3);
            _roles set [hashValue (_sbf get "group"), "SBF"];
        };
    };
    // the groups already inside, then the strongest groups at the assembly
    // area lead the assault
    private _order = [];
    private _nInside = 0;
    private _nDry = 0;
    {
        private _gl = [_x get "group"] call AIC_fnc_groupLeader;
        private _lpos = if (isNull _gl) then { _pos } else { getPosATL _gl };
        private _sp = _x getOrDefault ["stagePos", []];
        private _inPlace = (_x getOrDefault ["staged", false]) isEqualTo true && {count _sp >= 2} && {(_lpos distance2D _sp) < 120};
        private _in = (hashValue (_x get "group")) in _inside;
        if (_in) then {_nInside = _nInside + 1};
        private _p = _x getOrDefault ["power", 0];
        if !(_p isEqualType 0) then {_p = 0};
        private _dry = !_in && {[_x] call _fnc_dry};
        if (_dry) then {_nDry = _nDry + 1};
        _order pushBack [[[[2, 1] select _inPlace, 3] select _dry, 0] select _in, -_p, _forEachIndex];
    } forEach _rest;
    _order sort true;
    // (- 0.02: two thirds of 3 is 2, not 3)
    private _nAssault = count _rest;
    if (count _inf >= 3) then {
        _nAssault = ((ceil (((count _rest) * AIC_ASSAULT_SHARE) - 0.02)) max 1 max _nInside) min (count _rest);
    };
    // (but at least two go in, and half of them: the strength was reckoned with all, and
    // no squad takes a place by itself. All as usual if none has more)
    if (_nDry > 0 && {_nDry < count _rest}) then {
        _nAssault = _nAssault min ((count _rest - _nDry) max (ceil ((count _rest) / 2)) max _nInside max 2);
    };
    {
        private _rec = _rest select (_x select 2);
        private _role = ["RESERVE", "ASSAULT"] select (_forEachIndex < _nAssault);
        _roles set [hashValue (_rec get "group"), _role];
    } forEach _order;
    _assault set ["roles", _roles];
    // every group that goes in (ASSAULT, and unarmed vehicles without a role)
    _assault set ["goPower", [_roles, _list] call _fnc_assaultPower];
    _assault set ["reserveCommitted", -1];
    private _count = createHashMap;
    {_count set [_y, (_count getOrDefault [_y, 0]) + 1]} forEach _roles;
    ["%1: assault on '%2' roles: %3 support by fire, %4 assault, %5 vehicles with them, %6 reserve", [
        _side, _assault get "id", _count getOrDefault ["SBF", 0], _count getOrDefault ["ASSAULT", 0], _count getOrDefault ["SUPPORT", 0], _count getOrDefault ["RESERVE", 0]
    ]] call AIC_fnc_log;
};
// is a reserve still waiting to be committed?
private _fnc_reserveWaits = {
    params ["_assault", "_list"];
    private _roles = _assault getOrDefault ["roles", createHashMap];
    count _roles > 0 && {(_list findIf {([_roles, _x] call _fnc_role) isEqualTo "RESERVE"}) >= 0}
};
// the reserve goes in: ATTACK with force, role ASSAULT
private _fnc_commitReserve = {
    params ["_assault", "_list", "_why"];
    private _roles = _assault getOrDefault ["roles", createHashMap];
    private _n = 0;
    {
        if (([_roles, _x] call _fnc_role) isEqualTo "RESERVE") then {
            _roles set [hashValue (_x get "group"), "ASSAULT"];
            if ([_cmd, _x get "group", "ATTACK", _assault get "pos", _assault get "id", true] call AIC_fnc_issueOrder) then {_n = _n + 1};
        };
    } forEach _list;
    // reserve groups that are no longer on the attack lose the role too
    {
        if ((_roles get _x) isEqualTo "RESERVE") then {_roles set [_x, "ASSAULT"]};
    } forEach (keys _roles);
    _assault set ["reserveCommitted", time];
    ["%1: assault on '%2': reserve committed (%3), %4 groups go in", [_side, _assault get "id", _why, _n]] call AIC_fnc_log;
    _n
};
// is there a squad to go in with? (the same test as in AIC_fnc_closeSupport)
private _fnc_onFoot = {
    params ["_roles", "_list"];
    (_list findIf {
        (_x getOrDefault ["type", ""]) isEqualTo "INF" && {([_roles, _x] call _fnc_role) in ["ASSAULT", ""]}
        && {({alive _x && {isNull objectParent _x}} count (units (_x get "group"))) >= AIC_FOLLOW_MEN}
    }) >= 0
};
// the vehicles (and the machine-gun team) on overwatch go in, as ASSAULT;
// armour behind a squad where there is one to go with
private _fnc_pushOverwatch = {
    params ["_assault", "_list"];
    private _roles = _assault getOrDefault ["roles", createHashMap];
    private _behind = _withInf && {(_assault getOrDefault ["urban", false]) isEqualTo true} && {[_roles, _list] call _fnc_onFoot};
    {
        if ((_x getOrDefault ["overwatch", false]) isEqualTo true && {!(([_roles, _x] call _fnc_role) isEqualTo "SUPPORT")}) then {
            if (([_roles, _x] call _fnc_role) isEqualTo "SBF") then {
                _roles set [hashValue (_x get "group"), ["ASSAULT", "SUPPORT"] select (_behind && {(_x getOrDefault ["type", ""]) in ["MECH", "ARMOR"]})];
            };
            [_cmd, _x get "group", "ATTACK", _assault get "pos", _assault get "id", true] call AIC_fnc_issueOrder;
        };
    } forEach _list;
};

// a smoke screen on the near edge of the objective, between the defenders and
// the infantry going in (AIC_fnc_supportCycle lays it with the first battery
// that has smoke rounds and the range; setting "useSmoke")
private _fnc_requestSmoke = {
    params ["_assault", "_objRadius"];
    if !(([_cmd, "useSmoke"] call AIC_fnc_getSetting) isEqualTo true) exitWith {};
    private _reqs = _cmd getOrDefault ["smokeRequests", []];
    if !(_reqs isEqualType []) then {_reqs = []};
    private _id = _assault get "id";
    if ((_reqs findIf {_x isEqualType [] && {(_x param [2, ""]) isEqualTo _id}}) >= 0) exitWith {};
    private _p = _assault get "pos";
    private _dir = _assault getOrDefault ["dir", 0];
    if !(_dir isEqualType 0) then {_dir = 0};
    private _points = [];
    {
        private _q = _p getPos [_objRadius * 0.85, _dir + _x];
        if (!surfaceIsWater _q) then {_points pushBack [_q select 0, _q select 1, 0]};
    } forEach [-20, 20];
    if (_points isEqualTo []) exitWith {};
    _reqs pushBack [_points, time, _id];
    _cmd set ["smokeRequests", _reqs];
    ["%1: assault on '%2' asks for a smoke screen on the objective's edge", [_side, _id]] call AIC_fnc_log;
};

// where a group regroups after an aborted assault: its home garrison if we
// still hold it, else the nearest base we hold, else the HQ; but the nearest
// place we hold if that is far behind (AIC_REGROUP_FAR) and this one is less
// than half as far
private _fnc_regroupDest = {
    params ["_rec"];
    private _grp = _rec getOrDefault ["group", grpNull];
    private _gLdr = if (isNull _grp) then { objNull } else { [_grp] call AIC_fnc_groupLeader };
    private _from = if (isNull _gLdr) then {_cmd getOrDefault ["hq", [0, 0, 0]]} else {getPosATL _gLdr};
    private _home = _rec getOrDefault ["home", ""];
    if !(_home isEqualType "") then {_home = ""};
    private _dest = createHashMap;
    if (_home != "") then {
        _dest = [_cmd, _home] call AIC_fnc_getObjective;
        if (count _dest > 0 && {!((_dest getOrDefault ["owner", sideUnknown]) isEqualTo _side)}) then {_dest = createHashMap};
    };
    if (count _dest == 0) then {
        _dest = [_cmd, [_cmd, _from] call AIC_fnc_nearestBase] call AIC_fnc_getObjective;
    };
    private _far = if (count _dest > 0) then {_from distance2D (_dest get "pos")} else {0};
    if (_far > AIC_REGROUP_FAR) then {
        private _best = _far / 2;
        {
            if (_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {(_x getOrDefault ["givenUntil", -1]) <= time}) then {
                private _d = _from distance2D (_x get "pos");
                if (_d < _best) then {_best = _d; _dest = _x};
            };
        } forEach (_cmd getOrDefault ["objectives", []]);
    };
    if (count _dest == 0) exitWith {[_cmd getOrDefault ["hq", [0, 0, 0]], ""]};
    [_dest getOrDefault ["pos", _cmd getOrDefault ["hq", [0, 0, 0]]], _dest getOrDefault ["id", ""]]
};

// is its time up (AIC_ASSAULT_ABORT s on the GO clock)? Not while it is getting somewhere. Every AIC_ASSAULT_STALL s
// the last stretch is held against the ones before, by what he can know: the blocks his squads report clear, the
// enemy seen at the place and his own men. It is the most of each stretch that counts: contacts come and go, and a
// block that is clear may be lost again. Fewer of the enemy count only with somebody of ours inside the place (else
// nobody is there to see them), and nobody seen at all says nothing. Assault "look":
// [stretch, most blocks clear before it, in it, most enemy power seen in the one before (-1: none yet), in it, own power at its start]
private _fnc_timeUp = {
    params ["_assault", "_obj", "_members", "_goAge"];
    private _radius = _obj getOrDefault ["radius", 300];
    private _clear = count (_assault getOrDefault ["cleared", []]);
    private _own = 0;
    {_own = _own + (_x getOrDefault ["power", 0])} forEach _members;
    private _seen = 0;
    {
        if (_x isEqualType createHashMap && {(time - (_x getOrDefault ["lastSeen", -1e6])) <= AIC_EST_FRESH}
            && {((_x getOrDefault ["pos", [-1e6, -1e6]]) distance2D (_assault get "pos")) <= _radius + AIC_OBJ_THREAT_RANGE}
            && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE"])}) then {_seen = _seen + (_x getOrDefault ["power", 0])};
    } forEach (_cmd getOrDefault ["knownEnemies", []]);
    private _n = floor (_goAge / AIC_ASSAULT_STALL);
    if !("look" in _assault) exitWith {
        _assault set ["look", [_n, 0, _clear, -1, _seen, _own]];
        _goAge >= AIC_ASSAULT_ABORT
    };
    private _blocks = count (_assault getOrDefault ["blocks", []]);
    private _over = _goAge > AIC_ASSAULT_LAST + AIC_ASSAULT_BLOCK * _blocks;
    (_assault get "look") params ["_stretch", "_hadBefore", "_had", "_seenBefore", "_most", "_ownWas"];
    _had = _had max _clear;
    if (_n <= _stretch && {!_over}) exitWith {
        _assault set ["look", [_stretch, _hadBefore, _had, _seenBefore, _most max _seen, _ownWas]];
        false
    };
    _assault set ["look", [_n, _hadBefore max _had, _clear, _most, _seen, _own]];
    if (_goAge < AIC_ASSAULT_ABORT) exitWith {false};
    private _in = (_members findIf {
        private _l = [_x get "group"] call AIC_fnc_groupLeader;
        !isNull _l && {(_l distance2D (_assault get "pos")) < _radius}
    }) >= 0;
    private _fewer = _in && {_seenBefore > 0} && {_most > 0} && {_most <= AIC_ASSAULT_FEWER * _seenBefore * ((_own / (_ownWas max 0.1)) min 1)};
    private _ends = _over || {_had <= _hadBefore && {!_fewer}};
    ["%1: assault on '%2' after %3 s: %4 of %5 blocks clear at best (%6 before), %7 of the enemy seen there (%8 before), %9 of our own (%10 before), somebody inside %11: it %12", [
        _side, _assault getOrDefault ["id", ""], round _goAge, _had, _blocks, _hadBefore, _most toFixed 1, (_seenBefore max 0) toFixed 1, round _own, round _ownWas,
        _in, [["goes on", "gets nowhere"] select _ends, "has had its time"] select _over
    ]] call AIC_fnc_log;
    _ends
};

// ATTACK orders for an objective still in the order queue are dropped when
// its assault ends badly: no late group restarts what was just called off
private _fnc_purgeQueued = {
    params ["_id"];
    private _q = _cmd getOrDefault ["orderQueue", []];
    if !(_q isEqualType []) exitWith {};
    private _left = _q select {
        !(_x isEqualType [] && {count _x >= 5} && {(_x select 2) isEqualTo "ATTACK"} && {(_x select 4) isEqualTo _id})
    };
    if (count _left != count _q) then {
        // a new array (AIC_fnc_queueOrder's index is rebuilt from it)
        _cmd set ["orderQueue", _left];
        _cmd deleteAt "orderQueueIndex";
    };
};

// ATTACK orders still waiting for their delay: objective id -> group records
private _queued = createHashMap;
private _queue = _cmd getOrDefault ["orderQueue", []];
if !(_queue isEqualType []) then {_queue = []};
{
    if (_x isEqualType [] && {count _x >= 5} && {(_x select 2) isEqualTo "ATTACK"} && {(_x select 4) isEqualType ""}) then {
        private _g = _x select 1;
        private _r = if (_g isEqualType grpNull && {!isNull _g}) then {_groupData getOrDefault [hashValue _g, createHashMap]} else {createHashMap};
        if (count _r > 0) then {
            private _list = _queued getOrDefault [_x select 4, []];
            _list pushBack _r;
            _queued set [_x select 4, _list];
        };
    };
} forEach _queue;

// objectives a scout is on his way to or watches (setting "marchWhileScouting":
// the force there waits for his report)
private _marchEarly = ([_cmd, "marchWhileScouting"] call AIC_fnc_getSetting) isEqualTo true
    && {([_cmd, "useRecon"] call AIC_fnc_getSetting) isEqualTo true};
private _scouted = createHashMap;
if (_marchEarly) then {
    {
        if ((_x getOrDefault ["task", ""]) isEqualTo "RECON") then {_scouted set [_x getOrDefault ["objective", ""], true]};
    } forEach _records;
    {
        if (_x isEqualType [] && {count _x >= 5} && {(_x select 2) isEqualTo "RECON"} && {(_x select 4) isEqualType ""}) then {_scouted set [_x select 4, true]};
    } forEach _queue;
};

private _attackingByObj = createHashMap;
private _ridingByObj = createHashMap;
{
    private _t = _x getOrDefault ["task", ""];
    if (_t isEqualTo "ATTACK") then {
        private _oid = _x getOrDefault ["objective", ""];
        if (_oid isEqualType "") then {
            private _list = _attackingByObj get _oid;
            if (isNil "_list") then {
                _attackingByObj set [_oid, [_x]];
            } else {
                _list pushBack _x;
            };
        };
    } else {
        if (_t isEqualTo "TRANSPORTED") then {
            private _final = _x getOrDefault ["final", createHashMap];
            if (_final isEqualType createHashMap && {(_final getOrDefault ["task", ""]) isEqualTo "ATTACK"}) then {
                private _oid = _final getOrDefault ["objective", ""];
                if (_oid isEqualType "") then {
                    private _list = _ridingByObj get _oid;
                    if (isNil "_list") then {
                        _ridingByObj set [_oid, [_x]];
                    } else {
                        _list pushBack _x;
                    };
                };
            };
        };
    };
} forEach _records;

// the attacks of the operation start together (AIC_fnc_hHour)
private _hHour = ([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true;
private _operation = _cmd getOrDefault ["operation", createHashMap];
private _opMain = _operation getOrDefault ["main", ""];
private _opIds = if (_opMain isEqualTo "") then {[]} else {[_opMain] + (_operation getOrDefault ["supports", []])};

// those on their way on foot or in their own vehicles are waited for as well (setting "waitForRest")
private _waitRest = ([_cmd, "waitForRest"] call AIC_fnc_getSetting) isEqualTo true;
// seconds until a member is at its place, by how fast it has come nearer in the
// last one to two samples, or since the last one if that is faster: he may have
// stood until then (straight line; record "stageWay": [assault, time, distance,
// time, distance]). Somebody who does not come nearer: 1e6
private _fnc_eta = {
    params ["_rec", "_from", "_to", "_key"];
    private _d = _from distance2D _to;
    (_rec getOrDefault ["stageWay", []]) params [["_k", "-"], ["_t0", time], ["_d0", _d], ["_t1", time], ["_d1", _d]];
    if (_k isNotEqualTo _key) then {_t0 = time; _d0 = _d; _t1 = time; _d1 = _d};
    if ((time - _t1) >= AIC_ASSAULT_COMING_SAMPLE) then {_t0 = _t1; _d0 = _d1; _t1 = time; _d1 = _d};
    _rec set ["stageWay", [_key, _t0, _d0, _t1, _d1]];
    private _age = time - _t0;
    private _rest = (_d - 100) max 0;
    if (_age < AIC_ASSAULT_COMING_SAMPLE) exitWith {
        private _walks = (_rec getOrDefault ["type", ""]) isEqualTo "INF" && {isNull objectParent ([_rec get "group"] call AIC_fnc_groupLeader)};
        [_rest, ["DRIVE", "FOOT"] select _walks] call AIC_fnc_travelTime
    };
    private _since = time - _t1;
    private _speed = ((_d0 - _d) / _age) max ([0, (_d1 - _d) / (_since max 1)] select (_since >= (AIC_ASSAULT_COMING_SAMPLE / 3)));
    if (_speed < 0.3) exitWith {1e6};
    _rest / _speed
};

private _started = 0;
{
    private _id = _x;
    private _assault = _assaults get _id;

    private _attacking = _attackingByObj getOrDefault [_id, []];
    private _riding = _ridingByObj getOrDefault [_id, []];
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    private _members = _attacking + _riding;
    // (fought over and ours before: its help gathers, AIC_fnc_helpCycle. That
    // is no failed attack, and the help may come again at once)
    private _oursYet = (_obj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side};
    // ordered there, but the order is still on its way (not yet ATTACK)
    private _pending = (_queued getOrDefault [_id, []]) select {
        !((_x getOrDefault ["task", ""]) isEqualTo "ATTACK" && {(_x getOrDefault ["objective", ""]) isEqualTo _id})
    };

    if (count _obj == 0 || {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side}
        || {_members isEqualTo [] && {_pending isEqualTo []} && {(time - (_assault get "time")) > 60}}) then {
        // every group dropped out (released as stuck, wiped out) with the
        // place still not ours: not planned on again at once
        if (count _obj > 0 && {(_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side} && {!_oursYet}) then {
            private _until = _obj getOrDefault ["failedUntil", -1];
            if !(_until isEqualType 0) then {_until = -1};
            // (nobody was beaten: they turned round because every road there leads
            // past another place he holds, AIC_fnc_safeRoads. Until one is open)
            private _roads = (_assault getOrDefault ["roadShut", false]) isEqualTo true;
            private _newUntil = time + ([AIC_ASSAULT_FAIL_COOLDOWN / 3, AIC_ROAD_SHUT] select _roads);
            if (_newUntil > _until) then {
                _obj set ["failedUntil", _newUntil];
                if (_roads) then {_obj set ["failReason", "roads"]} else {_obj deleteAt "failReason"};
            };
        };
        _obj deleteAt "attackBoost";
        _assaults deleteAt _id;
        continue;
    };
    // (somebody is still in it: if they are lost too, that was not the road)
    if (_members isNotEqualTo []) then {_assault deleteAt "roadShut"};

    // GO for too long without a capture: a siege that goes nowhere is called
    // off (_fnc_timeUp). The GO clocks run from the first group going in that came within
    // the objective radius + AIC_ASSAULT_CONTACT ("contactTime"), not from
    // the GO order: a long approach is no failed assault. Without such a
    // group they run anyway AIC_ASSAULT_APPROACH s after GO.
    private _contact = _assault getOrDefault ["contactTime", -1];
    if !(_contact isEqualType 0) then {_contact = -1};
    // (an assault created in GO without "goTime": its creation time)
    private _goTime = _assault getOrDefault ["goTime", _assault getOrDefault ["time", time]];
    if !(_goTime isEqualType 0) then {_goTime = time};
    private _goAge = (time - ([_goTime + AIC_ASSAULT_APPROACH, _contact] select (_contact >= 0))) max 0;
    private _failed = (_assault get "state") isEqualTo "GO" && {[_assault, _obj, _members, _goAge] call _fnc_timeUp};
    // the attackers have lost heart (AIC_fnc_updateGroups "morale")
    private _shaken = false;
    // (the groups that go in: not the reserve held back, not support by fire)
    private _rolesNow = _assault getOrDefault ["roles", createHashMap];
    if !(_rolesNow isEqualType createHashMap) then {_rolesNow = createHashMap};
    private _goingIn = _attacking select {!((_rolesNow getOrDefault [hashValue (_x getOrDefault ["group", grpNull]), ""]) in ["RESERVE", "SBF"])};
    if (_useMorale && { _goingIn isNotEqualTo [] }) then {
        private _sum = 0;
        {
            private _m = _x getOrDefault ["morale", 1];
            if !(_m isEqualType 0) then { _m = 1; };
            _sum = _sum + _m;
        } forEach _goingIn;
        _shaken = (_sum / (count _goingIn)) < AIC_MORALE_SHAKY;
    };
    private _reserveCommittedNow = false;
    if (!_failed && { _shaken } && { (_assault get "state") isEqualTo "GO" } && { (_assault getOrDefault ["reserveCommitted", -1]) < 0 } && { [_assault, _attacking] call _fnc_reserveWaits }) then {
        private _resGroups = _attacking select { ([_rolesNow, _x] call _fnc_role) isEqualTo "RESERVE" };
        if (_resGroups isNotEqualTo []) then {
            private _rSum = 0;
            {
                private _rm = _x getOrDefault ["morale", 1];
                if !(_rm isEqualType 0) then { _rm = 1; };
                _rSum = _rSum + _rm;
            } forEach _resGroups;
            if ((_rSum / (count _resGroups)) >= AIC_MORALE_SHAKY) then {
                [_assault, _attacking, "assault elements shaken"] call _fnc_commitReserve;
                _reserveCommittedNow = true;
                _rolesNow = _assault getOrDefault ["roles", createHashMap];
                if !(_rolesNow isEqualType createHashMap) then { _rolesNow = createHashMap; };
                _shaken = false;
            };
        };
    };
    if (_shaken) then { _failed = true; };
    // its operation has lost too many men (AIC_fnc_operationCycle)
    private _calledOff = (_assault getOrDefault ["callOff", false]) isEqualTo true;
    if (_calledOff) then { _failed = true; };

    // the staff calls the assault off (or it failed): everybody regroups at
    // home, the way a released attack ends (AIC_fnc_allocateForces
    // leftovers), and the objective is left alone for the cooldown
    // (a deliberate wait for the night is no stalled stage: no advised abort then)
    if (_failed || {_breakOff && {_id isEqualTo _adviceAssault} && {!((_assault getOrDefault ["nightHold", false]) isEqualTo true)}}) then {
        // no new attack on it for a while, whatever ended it (an advised
        // abort too: otherwise the same groups are planned on it again);
        // "failReason" tells AIC_fnc_report how it ended
        _obj set ["failedUntil", time + ([AIC_ASSAULT_FAIL_COOLDOWN, 0] select (_oursYet || {_calledOff && {(_assault getOrDefault ["callOffWhy", ""]) isEqualTo "held"}}))];
        _obj set ["failReason", ["advice", ["failed", "shaken"] select _shaken, _assault getOrDefault ["callOffWhy", "losses"]] select ([parseNumber _failed, 2] select _calledOff)];
        [_id] call _fnc_purgeQueued;
        if (_failed) then {
            if (_shaken) then {
                ["%1: assault on '%2' is called off, the attackers are shaken, %3 groups regroup", [_side, _id, count _members]] call AIC_fnc_log;
            } else { if (_calledOff) then {
                ["%1: assault on '%2' is called off (%3), %4 groups regroup", [_side, _id, _assault getOrDefault ["callOffWhy", "losses"], count _members]] call AIC_fnc_log;
            } else {
                ["%1: assault on '%2' has failed after %3 s, %4 groups regroup", [_side, _id, round _goAge, count _members]] call AIC_fnc_log;
            }; };
        } else {
            _breakOff = false;
            _cmd set ["adviceAbortTime", time];
            _cmd set ["adviceAbort", [time, _id]];
            _advice set ["abort", _id];
            ["%1: assault on '%2' called off on the staff's advice, %3 groups regroup", [_side, _id, count _members]] call AIC_fnc_log;
        };
        _obj deleteAt "attackBoost";
        {
            ([_x] call _fnc_regroupDest) params ["_dPos", "_dId"];
            [_cmd, _x get "group", "DEFEND", _dPos, _dId, true] call AIC_fnc_issueOrder;
        } forEach _attacking;
        {
            ([_x] call _fnc_regroupDest) params ["_dPos", "_dId"];
            private _airborneRide = (_x getOrDefault ["paraStarted", false]) isEqualTo true
                || { (_x getOrDefault ["aborting", false]) isEqualTo true };
            if (!_airborneRide && { "airlift" in _x }) then {
                private _lift = (_cmd getOrDefault ["airlifts", createHashMap]) getOrDefault [_x get "airlift", createHashMap];
                _airborneRide = _lift isEqualType createHashMap && {(_lift getOrDefault ["phase", "LOAD"]) isNotEqualTo "LOAD"};
            };
            if (!_airborneRide) then {
                private _tVeh = _x getOrDefault ["transportVeh", objNull];
                if (!(_tVeh isEqualType objNull) || {isNull _tVeh}) then {
                    private _tGrp = _x getOrDefault ["transport", grpNull];
                    if (_tGrp isEqualType grpNull && {!isNull _tGrp}) then {
                        private _tRec = _groupData getOrDefault [hashValue _tGrp, createHashMap];
                        _tVeh = _tRec getOrDefault ["transportVeh", objNull];
                    };
                };
                if (_tVeh isEqualType objNull && {!isNull _tVeh} && {alive _tVeh}
                    && {_tVeh isKindOf "Air"} && {!([_tVeh] call AIC_fnc_isLanded)}) then {
                    _airborneRide = (_x getOrDefault ["transportPhase", ""]) isEqualTo "RIDE"
                        || { ((units (_x get "group")) findIf { alive _x && { (objectParent _x) isEqualTo _tVeh } }) >= 0 };
                };
            };
            if (_airborneRide) then {
                // already aloft on an airlift or air transport (or under chute / aborting airborne): let airliftCycle/transportCycle put them down, then DEFEND home
                _x set ["taskPos", +_dPos];
                _x set ["objective", _dId];
                private _final = _x getOrDefault ["final", createHashMap];
                if (_final isEqualType createHashMap) then {
                    _final set ["task", "DEFEND"];
                    _final set ["pos", +_dPos];
                    _final set ["objective", _dId];
                };
            } else {
                // abort the ride instead of flying/driving to the aborted stage first
                [_cmd, _x get "group", "DEFEND", _dPos, _dId, true] call AIC_fnc_issueOrder;
            };
        } forEach _riding;
        _assaults deleteAt _id;
        continue;
    };

    // (the machine-gun team on overwatch is not the infantry in the assault)
    private _roles = _assault getOrDefault ["roles", createHashMap];
    if !(_roles isEqualType createHashMap) then {_roles = createHashMap};
    private _hasInf = (_members findIf {
        (_x getOrDefault ["type", ""]) isEqualTo "INF" && {!(([_roles, _x] call _fnc_role) isEqualTo "SBF")}
    }) >= 0;
    private _objRadius = _obj getOrDefault ["radius", 300];
    if !(_objRadius isEqualType 0) then {_objRadius = 300};

    if ((_assault get "state") isEqualTo "STAGE") then {
        private _power = 0;
        private _ready = 0;
        private _infTotal = 0;
        private _infReady = 0;
        // the same as the planner counts them
        private _suit = _suits select ((_assault getOrDefault ["urban", false]) isEqualTo true);
        private _effAll = 0;
        private _effReady = 0;
        private _hitPower = 0; // (in place and shot at)
        private _onFoot = false; // (a squad in place, not one that still sits in its helicopter)
        // squads that wait aboard their helicopters for the hour, fly in or have just landed
        private _key = _assault getOrDefault ["key", "-"];
        private _air = if (_hHour) then {_members select {(_x getOrDefault ["airAssault", ""]) isEqualTo _key}} else {[]};
        // a group still on its way that is getting somewhere (moved within
        // AIC_STUCK_TIMEOUT s); orders still queued are on their way too
        private _progressing = _pending isNotEqualTo [];
        private _ways = []; // [s until it is there, rides, waited for whatever the s say, a squad on foot]
        private _away = []; // (not in place, for the log)
        {
            private _p = _x getOrDefault ["power", 0];
            if !(_p isEqualType 0) then {_p = 0};
            private _mIsInf = (_x getOrDefault ["type", ""]) isEqualTo "INF";
            private _eff = _p * (_suit getOrDefault [_x getOrDefault ["type", ""], 0.8]);
            _power = _power + _p;
            _effAll = _effAll + _eff;
            if (_mIsInf) then { _infTotal = _infTotal + _p; };
            private _stagePos = _x getOrDefault ["stagePos", []];
            private _gl = [_x get "group"] call AIC_fnc_groupLeader;
            private _lpos = if (isNull _gl) then { [1e9, 1e9, 0] } else { getPosATL _gl };
            // waiting at the assembly area, or already inside the objective
            if (
                !isNull _gl && { (_hHour && { (_x getOrDefault ["airAssault", ""]) isEqualTo _key }) || { (_x getOrDefault ["task", ""]) isEqualTo "ATTACK" && {
                    ((_x getOrDefault ["staged", false]) isEqualTo true && {_stagePos isEqualType []} && {count _stagePos >= 2} && {(_lpos distance2D _stagePos) < 120})
                    || {(_lpos distance2D (_assault get "pos")) < _objRadius}
                } } }
            ) then {
                _ready = _ready + _p;
                _effReady = _effReady + _eff;
                if (_mIsInf) then { _infReady = _infReady + _p; };
                if (_mIsInf && {(_x getOrDefault ["task", ""]) isEqualTo "ATTACK"}) then {_onFoot = true};
                // under fire (record "lastHit": Hit / FiredNear / UnitKilled),
                // not merely in sight of the defenders
                // (nor a squad that still waits in its helicopter)
                private _hit = _x getOrDefault ["lastHit", -1e6];
                if (_hit isEqualType 0 && {(time - _hit) < 30} && {(_x getOrDefault ["task", ""]) isEqualTo "ATTACK"}) then {_hitPower = _hitPower + _p};
            } else {
                _away pushBack _x;
                private _moved = _x getOrDefault ["lastMoveTime", -1e6];
                if (_moved isEqualType 0 && {(time - _moved) < AIC_STUCK_TIMEOUT}) then {_progressing = true};
                if (_waitRest && {!isNull _gl}) then {
                    private _to = [_assault getOrDefault ["stage", []], _stagePos] select (_stagePos isEqualType [] && {count _stagePos >= 2});
                    if (count _to < 2) then {_to = _assault get "pos"};
                    private _aboard = (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED";
                    // (it marches, and a truck drives after it: AIC_fnc_sendAfter)
                    private _meets = !_aboard && {"rideMeet" in _x};
                    // (its lorry is still on the way to it, or has just left: AIC_fnc_transportCycle
                    // ends a ride that never comes)
                    private _sure = _aboard && {(_x getOrDefault ["transportPhase", ""]) isNotEqualTo "RIDE" || {(time - (_x getOrDefault ["phaseTime", -1e6])) < AIC_ASSAULT_COMING}};
                    private _eta = [_x, _lpos, _to, _key] call _fnc_eta;
                    if (_meets) then {_eta = _eta min ([_x, _to] call AIC_fnc_arrivalTime)};
                    _ways pushBack [_eta, _aboard || _meets, _sure, _mIsInf];
                };
            };
        } forEach _members;
        // groups whose order is still on its way are part of the force too
        {
            private _p = _x getOrDefault ["power", 0];
            if (_p isEqualType 0) then {
                _power = _power + _p;
                _effAll = _effAll + _p * (_suit getOrDefault [_x getOrDefault ["type", ""], 0.8]);
                if ((_x getOrDefault ["type", ""]) isEqualTo "INF") then { _infTotal = _infTotal + _p; };
            };
        } forEach _pending;
        // the force is under fire when a good part of those in place is shot at: of 47 groups there is always
        // one, and it would send in a third of them. Then it stays so while half that share is: squads are hit
        // in turns, and the time under fire must not start anew with each of them
        private _underFire = _hitPower > 0 && {
            _hitPower >= AIC_ASSAULT_FIRE_SHARE * _ready * ([1, 0.5] select ((_assault getOrDefault ["underFireSince", -1]) >= 0))
        };
        private _infOk = !_hasInf || { _infTotal <= 0 }
            || { _infReady >= ([0.01, 0.5 * _infTotal] select ((_assault getOrDefault ["urban", false]) isEqualTo true)) };

        if (_ready > 0 && {(_assault get "firstArrive") < 0}) then {_assault set ["firstArrive", time]};
        _assault set ["inPlace", _ready / (_power max 0.01)]; // (AIC_fnc_jevState)
        private _first = _assault get "firstArrive";

        // the enemy is where the force was to assemble, and nobody is there yet:
        // another assembly area (none to be had: it stays as it is)
        private _oldStage = _assault getOrDefault ["stage", []];
        private _moves = _assault getOrDefault ["stageMoves", 0];
        if (_marchEarly && {_first < 0} && {_moves < AIC_STAGE_MOVES} && {_attacking isNotEqualTo []} && {_oldStage isNotEqualTo []}
            && {([_cmd, _oldStage, AIC_STAGE_CLEAR] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {
            _assaults deleteAt _id;
            private _new = [_cmd, (_attacking select 0) get "group", _assault get "pos", _id] call AIC_fnc_assaultFor;
            if ((_new getOrDefault ["stage", []]) isEqualTo []) then {
                _assaults set [_id, _assault];
                _assault set ["stageMoves", AIC_STAGE_MOVES];
            } else {
                _new set ["stageMoves", _moves + 1];
                // (the same assault for who broke in it: AIC_fnc_allocateForces)
                _new set ["was", (_assault getOrDefault ["was", []]) + [_assault getOrDefault ["key", ""]]];
                {if (_x in _assault) then {_new set [_x, _assault get _x]}} forEach ["time", "weakSince", "shortSince", "hReady", "help", "fell"]; // (help for a lost place stays that: AIC_fnc_helpCycle)
                ["%1: the enemy is at the assembly area for '%2', the force assembles elsewhere", [_side, _id]] call AIC_fnc_log;
                {
                    [_cmd, _x get "group", "ATTACK", _assault get "pos", _id, true] call AIC_fnc_issueOrder;
                } forEach _attacking;
                continue;
            };
        };

        // the waits below run from the first squad on foot (setting "waitForRest"): an armed car is there ten
        // minutes before the squads that march, and every limit would be over before they come. So the clock
        // stands still (assault "footLag", s) while only vehicles are in place, or squads aboard their helicopters, and a squad will be there,
        // AIC_WAVE_STAGE_WAIT s after the first arrival at the latest
        if (_first >= 0 && {_waitRest} && {!_onFoot} && {(time - _first) < AIC_WAVE_STAGE_WAIT} && {
            (_pending findIf {(_x getOrDefault ["type", ""]) isEqualTo "INF"}) >= 0
            || {(_ways findIf {
                _x params ["_eta", "", "_sure", "_foot"];
                _foot && {_sure || {_eta <= _first + AIC_WAVE_STAGE_WAIT - time}}
            }) >= 0}
        }) then {_assault set ["footLag", time - _first]};
        private _clock = [-1, _first + (_assault getOrDefault ["footLag", 0])] select (_first >= 0);

        private _advGo = _attackNow && {_id isEqualTo _adviceAssault};
        // what the force has to be worth: enough for what is known of the enemy by
        // now (and half of what the planner asked for, however little is known; not the
        // help for a place of ours: AIC_fnc_helpCycle says what that needs)
        private _needAll = if (_checkStrength) then {
            (_obj getOrDefault ["attackNeed", 0]) max ([0, AIC_ASSAULT_LEAST * (_obj getOrDefault ["attackAsk", 0])] select (_waitRest && {!((_assault getOrDefault ["help", false]) isEqualTo true)} && {!_oursYet}))
        } else {0};
        // for the log: who is not in place yet, and what that is made of (AIC_fnc_needNote)
        private _fnc_sayNeed = {
            params ["_what"];
            _assault set ["needSaid", time];
            if (_away isNotEqualTo []) then {
                private _names = _away apply {
                    // (without "staged" its "stagePos" may be that of an earlier attack)
                    private _to = _x getOrDefault ["stagePos", []];
                    private _has = (_x getOrDefault ["staged", false]) isEqualTo true && {_to isEqualType []} && {count _to >= 2};
                    private _l = [_x get "group"] call AIC_fnc_groupLeader;
                    format ["%1 (%2, %3 m from %4)", groupId (_x get "group"), _x getOrDefault ["task", ""],
                        if (isNull _l) then {-1} else {round (_l distance2D (if (_has) then {_to} else {_assault get "pos"}))},
                        ["the middle", "its place"] select _has]
                };
                // (a long line is cut off in the log)
                for "_i" from 0 to (count _names - 1) step 10 do {
                    ["%1: '%2' %3, not in place: %4", [_side, _id, _what, (_names select [_i, 10]) joinString ", "]] call AIC_fnc_log;
                };
            };
            private _made = [_cmd, _obj] call AIC_fnc_needNote;
            if (_made isEqualTo "") exitWith {};
            ["%1: '%2' %3: %4%5", [_side, _id, _what, _made, ["", format ["; %1 as part of what was asked for", round _needAll]] select (_needAll > (_obj getOrDefault ["attackNeed", 0]))]] call AIC_fnc_log;
        };
        // the staff says attack now: those in place go without waiting for the
        // rest. Not one squad ahead of all others: half of the force, and by
        // itself strong enough
        private _early = _advGo && {_ready > 0} && {_infOk} && {!_underFire}
            && {_ready >= (AIC_ADVICE_READY * _power)}
            && {_effReady >= (AIC_ASSAULT_ENOUGH * _needAll)};
        private _maxStageOver = (time - (_assault get "time")) > (AIC_ASSAULT_MAX_TOTAL + AIC_NIGHT_WAIT_MAX);
        // a town is taken in the dark: wait for the night when it is close
        // (not with squads that see nothing then)
        private _nightWait = _nightAssaults && {(_assault getOrDefault ["urban", false]) isEqualTo true}
            && {!_early} && {!_underFire}
            && {!_maxStageOver}
            && {
                if (_toNight < 0) then {_toNight = [] call AIC_fnc_timeToNight};
                _toNight > 0 && {_toNight < AIC_NIGHT_WAIT_MAX}
            }
            && {
                private _see = [(_members select {(_x getOrDefault ["type", ""]) isEqualTo "INF"}) apply {_x get "group"}] call AIC_fnc_nightVisionShare;
                _see < 0 || {_see >= 0.5}
            };
        if (_nightWait isNotEqualTo ((_assault getOrDefault ["nightHold", false]) isEqualTo true)) then {
            _assault set ["nightHold", _nightWait];
            if (_nightWait) then {
                ["%1: assault on '%2' waits for the night (%3 s)", [_side, _id, round _toNight]] call AIC_fnc_log;
            };
        };
        // the scout has not reported yet: nobody goes in blind, for
        // AIC_ASSAULT_SCOUT_WAIT s from the first arrival (not under fire)
        private _scoutOut = _id in _scouted && {!_underFire} && {!_early} && {!_maxStageOver}
            && {_first < 0 || {(time - _first) < AIC_ASSAULT_SCOUT_WAIT}}
            // (a base just lost: the wait of its counter-attack is over, AIC_fnc_allocateForces)
            && {
                private _until = _obj getOrDefault ["scoutWait", []];
                _until isEqualTo [] || {(_until select 0) isNotEqualTo (_obj getOrDefault ["lostTime", -1])} || {time < (_until select 1)}
            };
        // preparatory fire (own artillery only, setting "useArtillery"): once
        // AIC_PREP_FIRE_READY of the force is at the assembly area, strong enough
        // and not waiting for its rest (below, where that is known), the guns take
        // the objective ("prepTarget", AIC_fnc_supportCycle), and the assault goes in AIC_PREP_FIRE_DELAY s after the fire was called.
        // A fire older than AIC_PREP_FIRE_TIME + AIC_PREP_FIRE_DELAY (the
        // force had to wait for more, or for the night) is called again once
        // the force can go, not before: every fire warns the defenders.
        private _objPos2D = [(_assault get "pos") select 0, (_assault get "pos") select 1, 0];
        private _artyReady = _artyGuns isNotEqualTo [] && {
            (_artyGuns findIf {
                private _veh = _x select 0;
                ((_x select 1) findIf {
                    _objPos2D inRangeOfArtillery [[_veh], _x]
                    && {
                        private _eta = _veh getArtilleryETA [_objPos2D, _x];
                        _eta isEqualType 0 && { _eta >= 0 }
                    }
                }) >= 0
            }) >= 0
        };
        // (its guns are being carried just now: they count if some reached this place before)
        if (_artyReady) then {
            _assault set ["artyCould", true];
        } else {
            if (_artyCarried) then {_artyReady = (_assault getOrDefault ["artyCould", false]) isEqualTo true} else {_assault deleteAt "artyCould"};
        };
        private _prepTime = _assault getOrDefault ["prepTime", -1];
        if !(_prepTime isEqualType 0) then {_prepTime = -1};
        private _prepFresh = _prepTime >= 0 && {(time - _prepTime) <= (AIC_PREP_FIRE_TIME + AIC_PREP_FIRE_DELAY)};
        // it starts together with others, or with squads that come by air
        private _joint = _hHour && {"hHour" in _assault || {_air isNotEqualTo []} || {_id in _opIds && {(_opIds findIf {
            _x isNotEqualTo _id && {((_assaults getOrDefault [_x, createHashMap]) getOrDefault ["state", ""]) isEqualTo "STAGE"}
        }) >= 0}}};
        private _fnc_prepFire = {
            // the guns are for the main attack that starts with this one: half of
            // the batteries, or none of a side that fires with one at a time
            private _share = 1;
            if (_joint && {_id isNotEqualTo _opMain}) then {
                private _m = _assaults getOrDefault [_opMain, createHashMap];
                if ((_m getOrDefault ["state", ""]) isEqualTo "STAGE" && {"hHour" in _m}) then {_share = [0, 0.5] select (([_cmd, "firePlan"] call AIC_fnc_getSetting) isEqualTo true)};
            };
            if (_share == 0) exitWith {};
            // the guns are busy with another assault's preparation: go without
            // (the main attack comes before a supporting one)
            private _slot = _cmd getOrDefault ["prepTarget", []];
            if (count _slot >= 2 && {(time - (_slot select 1)) <= AIC_PREP_FIRE_TIME} && {((_slot select 0) distance2D (_assault get "pos")) > 50}
                && {!(_joint && {_id isEqualTo _opMain} && {(_slot param [2, 1]) < 1})}) exitWith {};
            _prepTime = time;
            _prepFresh = true;
            _assault set ["prepTime", time];
            _cmd set ["prepTarget", [_assault get "pos", time, _share]];
            ["%1: preparatory fire on '%2' before the assault", [_side, _id]] call AIC_fnc_log;
        };
        // the clocks run from the first arrival, not from the planning: a
        // long ride does not make the assault go with nobody in place; and
        // while members still ride there the short wait holds. The total cap
        // counts from the planning, but from the first arrival while groups
        // are still getting closer (a long march on foot). Whatever the
        // progress, the stage ends AIC_ASSAULT_MAX_TOTAL + AIC_NIGHT_WAIT_MAX
        // s after the planning (a stuck group is re-issued by
        // AIC_fnc_monitorOrders and so always looks as if it moved): it goes
        // with whoever is there, and the GO clocks end it if nobody gets in
        private _totalFrom = [_assault get "time", _first] select _progressing;
        // one squad shot at in the assembly area does not commit the force:
        // under fire the assault goes once half its power is in place, or
        // once the fire has lasted AIC_ASSAULT_WAIT s (assault
        // "underFireSince"); the groups there fight back where they stand
        private _goFire = false;
        if (_underFire) then {
            private _since = _assault getOrDefault ["underFireSince", -1];
            if (!(_since isEqualType 0) || {_since < 0}) then {_since = time; _assault set ["underFireSince", time]};
            _goFire = (_ready >= (0.5 * _power)) || {(time - _since) > AIC_ASSAULT_WAIT};
        } else {
            _assault set ["underFireSince", -1];
        };
        // more than enough in place for the garrison to be expected there: a
        // big force arrives by lorry in waves for half an hour, and the first
        // ones would wait for a share of all of them. Whoever comes later follows
        // (in a town half of those who go are infantry)
        private _full = _obj getOrDefault ["attackFull", 0];
        private _enough = _checkStrength && {_full > 0} && {(_obj getOrDefault ["attackNeed", 0]) > 0}
            && {_clock >= 0} && {(time - _clock) > AIC_ASSAULT_WAIT}
            && {_effReady >= (AIC_ASSAULT_SURE * _full)}
            && {!((_assault getOrDefault ["urban", false]) isEqualTo true) || {_infReady >= (0.5 * _ready)}};
        // who is still to come: riding, his order on its way, or (setting
        // "waitForRest") on foot or driving and there within AIC_ASSAULT_COMING s;
        // with less than AIC_ASSAULT_FEW of the force in place: before the wait is
        // over. A lorry that has been under way for that long and will not be there
        // before the wait is over is not waited for any more either
        private _onRoad = _riding isNotEqualTo [] || {_pending isNotEqualTo []} || {(_attacking findIf {"rideMeet" in _x}) >= 0};
        private _coming = _onRoad;
        // the longest wait: longer with less than half in place. (A supporting attack
        // waits that long for rides only: it would come long after the main one)
        private _few = _ready < (0.5 * _power);
        private _long = _few && {_coming};
        if (_waitRest && {_first >= 0}) then {
            private _besides = _id in (_opIds - [_opMain]);
            private _left = _clock + ([AIC_ASSAULT_MAX_WAIT, AIC_WAVE_STAGE_WAIT] select _few) - time;
            private _leftFoot = _clock + ([AIC_ASSAULT_MAX_WAIT, AIC_WAVE_STAGE_WAIT] select (_few && {!_besides})) - time;
            private _within = [AIC_ASSAULT_COMING min _leftFoot, _leftFoot] select (_ready < (AIC_ASSAULT_FEW * _power));
            private _late = _ways select {
                _x params ["_eta", "_rides", "_sure"];
                _sure || {_eta <= ([_within, _left] select _rides)}
            };
            _coming = _pending isNotEqualTo [] || {_late isNotEqualTo []};
            _long = _few && {_coming} && {!_besides || {_pending isNotEqualTo []} || {(_late findIf {_x select 1}) >= 0}};
            if (_coming && {!_onRoad} && {(time - _clock) > AIC_ASSAULT_WAIT} && {!("restSince" in _assault)}) then {
                _assault set ["restSince", time];
                ["%1: assault on '%2' waits for %3 groups on foot or driving, the first there in %4 s: %5 of %6 power in place", [
                    _side, _id, count _late, round (selectMin (_late apply {_x select 0})), round _ready, round _power
                ]] call AIC_fnc_log;
            };
        };
        // (not with a third of the force while more are nearly there: what is known of the enemy in a large
        // town is the smaller part of him)
        if (_few && {_coming}) then {_enough = false};
        // (until then it may wait for its rest: the others of the operation wait with it, AIC_fnc_hHour)
        if (_waitRest && {_coming} && {_first >= 0}) then {
            _assault set ["restUntil", _clock + ([AIC_ASSAULT_MAX_WAIT, AIC_WAVE_STAGE_WAIT] select _long)];
        } else {_assault deleteAt "restUntil"};
        // a truck brings ammunition to a squad that has little: within the same limit
        // as the wait for the rest, and by itself only (nobody else waits for that)
        private _ammoHold = _ammoFirst && {!_underFire} && {!_early} && {!_maxStageOver} && {!_joint} && {!("hHour" in _assault)} && {_prepTime < 0}
            && {_clock >= 0} && {(time - _clock) < AIC_ASSAULT_MAX_WAIT}
            && {(_attacking findIf {[_x] call _fnc_dry && {(_x getOrDefault ["ammoDue", 1e9]) < _clock + AIC_ASSAULT_MAX_WAIT}}) >= 0};
        private _goNow = !_nightWait && {!_scoutOut} && {
            _goFire
            || {_enough}
            || {_maxStageOver}
            || {_ready > 0 && {_infOk} && {_ready >= (AIC_ASSAULT_READY * _power)}}
            || {_clock >= 0 && {(time - _clock) > AIC_ASSAULT_WAIT} && {!_coming}}
            // (not with less than half the force while the next wave is on its way)
            || {_clock >= 0 && {(time - _clock) > ([AIC_ASSAULT_MAX_WAIT, AIC_WAVE_STAGE_WAIT] select _long)}}
            || {_totalFrom >= 0 && {(time - _totalFrom) > AIC_ASSAULT_MAX_TOTAL}}
            || {_early}
        };
        // (its hour is set: nobody asks again whether all are there)
        if ("hHour" in _assault && {_ready > 0} && {!_nightWait} && {!_scoutOut}) then {_goNow = true};
        // strong enough for what is known of the enemy by now (objective
        // "attackNeed", AIC_fnc_buildTargets)? If not, the force waits for more:
        // the planner sends whoever can be spared as long as the assault is
        // there. All together too weak for AIC_ASSAULT_WEAK_WAIT s, or shot at in
        // the assembly area for AIC_ASSAULT_WAIT s: it is called off and
        // everybody turns round (above, next cycle)
        private _tooWeak = false;
        private _need = [_needAll, 0] select (_maxStageOver || {_nightWait});
        // (a night it had to wait for does not count)
        if (_nightWait) then {_assault deleteAt "shortSince"; _assault set ["weakSince", -1]};
        // the first fire: not for a force that still waits for its rest or is not strong
        // enough yet, it would warn the defenders minutes before anybody comes
        if (_artyReady && {_prepTime < 0} && {!_joint} && {!_nightWait} && {!_scoutOut} && {!_underFire}
            && {_ready > 0} && {_infOk} && {_ready >= (AIC_PREP_FIRE_READY * _power)} && {!_ammoHold}
            && {time >= (_assault getOrDefault ["restUntil", -1])} && {_effReady >= (AIC_ASSAULT_ENOUGH * _need)}) then {call _fnc_prepFire};
        if (_need > 0) then {
            private _allEnough = _effAll >= (AIC_ASSAULT_ENOUGH * _need);
            private _least = _effReady >= (AIC_ASSAULT_LEAST * _need);
            if (_effReady >= (AIC_ASSAULT_ENOUGH * _need)) then {_assault deleteAt "shortSince"};
            if (_allEnough && {!_goNow || {_effReady >= (AIC_ASSAULT_ENOUGH * _need)}}) then {
                _assault set ["weakSince", -1];
            } else {
                private _since = _assault getOrDefault ["weakSince", -1];
                if (_since < 0) then {
                    _since = time;
                    _assault set ["weakSince", time];
                    if !("shortSince" in _assault) then {
                        ["%1: assault on '%2' is not strong enough yet: %3 in place, %4 with those on their way, %5 needed", [
                            _side, _id, round _effReady, round _effAll, round _need
                        ]] call AIC_fnc_log;
                        ["too weak"] call _fnc_sayNeed;
                    };
                };
                // (enough all together, too little in place: that time goes on when one more squad sets out and
                // is waited for, or each one the planner sends would start it anew)
                if (_allEnough) then {_since = _assault getOrDefault ["shortSince", _since, true]};
                private _long = (time - _since) > ([AIC_ASSAULT_WEAK_WAIT, AIC_WAVE_STAGE_WAIT] select _allEnough);
                private _fireLong = _underFire && {(time - (_assault get "underFireSince")) > AIC_ASSAULT_WAIT};
                // (squads that have taken off for its hour would land there alone)
                private _flying = (_air findIf {
                    (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {(_x getOrDefault ["transportPhase", ""]) isEqualTo "RIDE"}
                    && {"airGone" in (_groupData getOrDefault [hashValue (_x getOrDefault ["transport", grpNull]), createHashMap])}
                }) >= 0;
                // (enough all together, but shot at, or the rest does not get there:
                // with those who are there)
                if (_goNow && {!(_allEnough && {_least} && {_underFire || {_long} || {_flying}})}) then {
                    _goNow = false;
                    _tooWeak = true;
                };
                if (!_goNow && {if (_allEnough) then {_long && {!_least}} else {_long || {_fireLong}}}) then {
                    _assault set ["callOff", true];
                    _assault set ["callOffWhy", "strong"];
                    ["%1: '%2' is held too strongly: %3 of %4 needed, no more to come, the force turns round", [
                        _side, _id, round _effAll, round _need
                    ]] call AIC_fnc_log;
                };
            };
        };
        // ready but for the ammunition
        _ammoHold = _goNow && {_ammoHold};
        if (_ammoHold) then {
            _goNow = false;
            if !("ammoWait" in _assault) then {
                _assault set ["ammoWait", time];
                ["%1: assault on '%2' waits for the ammunition truck, %3 s at most", [_side, _id, round (_clock + AIC_ASSAULT_MAX_WAIT - time)]] call AIC_fnc_log;
            };
        };
        // its hour is off when it cannot go after all: the guns do not wait for it, and
        // the supporting attacks do not go in alone (AIC_fnc_hHour: all of them ask again)
        if ("hHour" in _assault && {_tooWeak || {_nightWait} || {_scoutOut}}) then {
            {
                private _a = _assaults getOrDefault [_x, createHashMap];
                // (and wait for each other again as long as the first time)
                if ((_a getOrDefault ["state", ""]) isEqualTo "STAGE") then {_a deleteAt "hHour"; _a deleteAt "hReady"};
            } forEach ([_id] + ([[], _opIds] select (_id isEqualTo _opMain)));
            _assault deleteAt "hSeen";
            ["%1: the hour of the assault on '%2' is off, it has to wait (%3)", [
                _side, _id, [["scouts", "night"] select _nightWait, "too weak"] select _tooWeak
            ]] call AIC_fnc_log;
        };
        // the attacks of an operation start together, and when the helicopters are there
        private _hourWait = false;
        if (_goNow && {_joint} && {!_goFire} && {!_maxStageOver}) then {
            private _lead = if (_artyReady && {!_prepFresh}) then {AIC_PREP_FIRE_DELAY + 10} else {0};
            {
                private _tr = _groupData getOrDefault [hashValue (_x getOrDefault ["transport", grpNull]), createHashMap];
                if ((_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {!("airGone" in _tr)}) then {_lead = _lead max ((_tr getOrDefault ["airFlight", 0]) + AIC_AIR_EARLY + 10)};
            } forEach _air;
            private _go = [_cmd, _assault, _lead] call AIC_fnc_hHour;
            // (the helicopters are late: a moment more)
            if (_go && {time < (_assault getOrDefault ["hHour", 0]) + AIC_AIR_LATE} && {(_air findIf {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}) >= 0}) then {_go = false};
            if (!_go) then {_goNow = false; _hourWait = true};
            // the guns fire just before the hour
            if (_hourWait && {_artyReady} && {!_prepFresh} && {!_underFire} && {time >= (_assault getOrDefault ["hHour", 1e9]) - AIC_PREP_FIRE_DELAY - 10}) then {call _fnc_prepFire};
        };
        // the guns get their time first (not under fire, not on the staff's go,
        // and never past the absolute stage ceiling)
        private _prepWait = false;
        (_cmd getOrDefault ["prepFired", [[0, 0, 0], -1e6, 0]]) params ["_firedAt", "_shot", "_lands"];
        private _fired = _prepTime >= 0 && {_shot >= _prepTime} && {(_firedAt distance2D (_assault get "pos")) < 50};
        // (shells in the air are waited for whatever has become of the guns: carried away, hit, out of shells)
        if (_goNow && {_artyReady || _fired} && {!_underFire} && {!_early} && {!_maxStageOver}) then {
            if (_artyReady && {!_prepFresh}) then {call _fnc_prepFire; _fired = false};
            if (_prepTime >= 0) then {
                private _until = _prepTime + AIC_PREP_FIRE_DELAY;
                // (once it has been fired, until it has landed)
                if (_fired) then {_until = (_shot + _lands + 5) min (_until + 60)};
                if (time < _until) then {_goNow = false; _prepWait = true};
            };
        };
        // why the stage still waits (AIC_fnc_jevState reports it): "night",
        // "prep fire", "riding" (members riding or orders queued),
        // "approaching" (nobody at the assembly area yet), "too weak", "scouts"
        // (their report is awaited), "h-hour" (the others or its hour are
        // awaited), "forming"
        _assault set ["stagingReason", switch (true) do {
            case (_goNow): {""};
            case (_nightWait): {"night"};
            case (_tooWeak): {"too weak"};
            case (_prepWait): {"prep fire"};
            case (_ammoHold): {"ammunition"};
            case (_hourWait): {"h-hour"};
            case (_onRoad): {"riding"};
            case (_ready <= 0): {"approaching"};
            case (_scoutOut): {"scouts"};
            default {"forming"};
        }];
        if (_goNow) then {
            _assault set ["state", "GO"];
            // (armour alone takes up overwatch and waits for infantry)
            _assault set ["hasInf", _hasInf || {_withInf && {(_assault getOrDefault ["urban", false]) isEqualTo true}}];
            _assault set ["goTime", time];
            {_x deleteAt "airAssault"} forEach _air;
            // no preparatory fire before (no artillery): the guns and aircraft
            // take the objective's defenders now, while the assault goes in
            // (AIC_fnc_supportCycle)
            if (!_prepFresh) then {
                private _slot = _cmd getOrDefault ["prepTarget", []];
                if (count _slot < 2 || {(time - (_slot select 1)) > AIC_PREP_FIRE_TIME} || {((_slot select 0) distance2D (_assault get "pos")) <= 50}) then {
                    _cmd set ["prepTarget", [_assault get "pos", time]];
                };
            };
            _started = _started + 1;
            // support by fire, assault and reserve
            [_assault, _attacking, _objRadius] call _fnc_assignRoles;
            if (_hasInf) then {[_assault, _objRadius] call _fnc_requestSmoke};
            private _note = switch (true) do {
                case (_goFire): {format [" (under fire: %1 of those in place)", round _hitPower]};
                case (_early && {_ready < (AIC_ASSAULT_READY * _power)}): {" (early, on the staff's advice)"};
                case (_enough && {_ready < (AIC_ASSAULT_READY * _power)}): {" (enough for this place, the others follow)"};
                default {""};
            };
            ["%1: assault on '%2' starts, %3 groups, %4 of %5 power in place%6", [
                _side, _id, count _members, round _ready, round _power, _note
            ]] call AIC_fnc_log;
            [format ["start with %1", round _effReady]] call _fnc_sayNeed;
            {
                [_cmd, _x get "group", "ATTACK", _assault get "pos", _id, true] call AIC_fnc_issueOrder;
            } forEach _attacking;
        };
    } else {
        // an assault planned straight in GO (AIC_fnc_assaultFor found no
        // assembly spot) gets its roles on its first cycle, and its groups
        // the orders that go with them
        if !("needSaid" in _assault) then {
            _assault set ["needSaid", time];
            private _made = [_cmd, _obj] call AIC_fnc_needNote;
            if (_made isNotEqualTo "") then {["%1: '%2' start at once: %3", [_side, _id, _made]] call AIC_fnc_log};
        };
        if (_hasInf && {!("roles" in _assault)} && {!("rolesTried" in _assault)}
            && {(_attacking findIf {(_x getOrDefault ["type", ""]) isEqualTo "INF"}) >= 0}) then {
            _assault set ["rolesTried", true];
            _assault set ["hasInf", true];
            [_assault, _attacking, _objRadius] call _fnc_assignRoles;
            [_assault, _objRadius] call _fnc_requestSmoke;
            _roles = _assault getOrDefault ["roles", createHashMap];
            {
                [_cmd, _x get "group", "ATTACK", _assault get "pos", _id, true] call AIC_fnc_issueOrder;
            } forEach _attacking;
        };
        // the clocks start with the first group going in near the objective
        if (_contact < 0 && {(_attacking findIf {
            !(([_roles, _x] call _fnc_role) in ["SBF", "RESERVE"])
            && { private _gl = [_x get "group"] call AIC_fnc_groupLeader; !isNull _gl && { (_gl distance2D (_assault get "pos")) < (_objRadius + AIC_ASSAULT_CONTACT) } }
        }) >= 0}) then {
            _assault set ["contactTime", time];
            _goAge = 0;
            // (what was seen on the way there is not held against what is seen now)
            _assault deleteAt "look";
        };
        // support by fire that fires: the groups on overwatch suppress the
        // defenders while the infantry goes in (AIC_fnc_suppressFor)
        [_cmd, _assault, _attacking, _obj] call AIC_fnc_suppressFor;
        // a large town: block by block
        [_cmd, _assault, _attacking] call AIC_fnc_sweepBlocks;
        // vehicles behind the squads
        [_cmd, _assault, _attacking] call AIC_fnc_closeSupport;
        // reserve may already have been committed above; vehicles on overwatch wait until a later cycle
        // the reserve goes in: the assault at the objective's edge (exploit),
        // the assault bleeding, on the staff's advice, or no capture after a
        // long while
        if ((_assault getOrDefault ["reserveCommitted", -1]) < 0 && {[_assault, _attacking] call _fnc_reserveWaits}) then {
            private _goPower = _assault getOrDefault ["goPower", 0];
            if !(_goPower isEqualType 0) then {_goPower = 0};
            private _nowPower = [_roles, _attacking] call _fnc_assaultPower;
            // (groups that were inside already at GO do not count)
            private _insideAtGo = _assault getOrDefault ["insideAtGo", []];
            private _atEdge = (_attacking findIf {
                !(([_roles, _x] call _fnc_role) in ["SBF", "RESERVE"])
                && {!((hashValue (_x get "group")) in _insideAtGo)}
                && { private _gl = [_x get "group"] call AIC_fnc_groupLeader; !isNull _gl && { (_gl distance2D (_assault get "pos")) < _objRadius } }
            }) >= 0;
            private _byAdvice = _commitAdvice && {_adviceAssault isEqualTo "" || {_adviceAssault isEqualTo _id}};
            private _why = switch (true) do {
                case (_goPower > 0 && {_nowPower < (AIC_RESERVE_POWER_FRACTION * _goPower)}): {
                    format ["assault power down to %1 of %2", round _nowPower, round _goPower]
                };
                // (block by block: once there is room for it to follow into)
                case (_atEdge && {(_assault getOrDefault ["blocks", []]) isEqualTo [] || {count (_assault getOrDefault ["cleared", []]) >= AIC_SWEEP_BLOCKS_IN}}): {
                    "the assault has reached the objective"
                };
                case (_byAdvice): {"on the staff's advice"};
                case (_goAge > AIC_RESERVE_COMMIT_TIME): {format ["no capture after %1 s", round _goAge]};
                default {""};
            };
            if (_why isNotEqualTo "") then {
                private _n = [_assault, _attacking, _why] call _fnc_commitReserve;
                _reserveCommittedNow = true;
                // AIC_fnc_report: only a commitment that moved groups is announced
                if (_byAdvice && {_n > 0}) then {
                    _advice set ["commit", true];
                    _assault set ["reserveAdvice", true];
                };
            };
        };
        // into a town the vehicles are pushed only with a squad to go in with
        private _onFoot = !(_withInf && {(_assault getOrDefault ["urban", false]) isEqualTo true}) || {[_roles, _attacking] call _fnc_onFoot};
        // stalled: ask for more force, fire on it again, reserve or vehicles in (once)
        if (_goAge > AIC_ASSAULT_STALL && {!((_assault getOrDefault ["escalated", false]) isEqualTo true)}) then {
            _assault set ["escalated", true];
            _obj set ["attackBoost", AIC_ASSAULT_BOOST];
            _cmd set ["prepTarget", [_assault get "pos", time]];
            if (_hasInf) then {[_assault, _objRadius] call _fnc_requestSmoke};
            ["%1: assault on '%2' is stalling after %3 s, more force and fire asked for", [_side, _id, round _goAge]] call AIC_fnc_log;
            if ([_assault, _attacking] call _fnc_reserveWaits) then {
                [_assault, _attacking, "the assault is stalling"] call _fnc_commitReserve;
                _reserveCommittedNow = true;
            } else {
                if (!_reserveCommittedNow && {(_assault get "hasInf")} && {_onFoot} && {(_attacking findIf {(_x getOrDefault ["overwatch", false]) isEqualTo true}) >= 0}) then {
                    _assault set ["hasInf", false];
                    [_assault, _attacking] call _fnc_pushOverwatch;
                };
            };
        };
        // the infantry has swept the place without taking it (every assaulting
        // infantry group's waypoints done), or the assault has run twice the
        // push time: the reserve, then the vehicles on overwatch go in to tip it
        private _assaultInf = _attacking select {
            (_x getOrDefault ["type", ""]) isEqualTo "INF"
            && {!(([_roles, _x] call _fnc_role) in ["SBF", "RESERVE"])}
        };
        // (a sweep by blocks is done with its waypoints on every block)
        private _infDone = _assaultInf isNotEqualTo []
            && {count (_assault getOrDefault ["cleared", []]) >= count (_assault getOrDefault ["blocks", []])} && {
            (_assaultInf findIf {
                (currentWaypoint (_x get "group")) < (count waypoints (_x get "group"))
            }) < 0
        };
        if ((_assault get "hasInf") && {_hasInf} && {_onFoot}
            && {(_goAge > AIC_ASSAULT_PUSH && {_infDone}) || {_goAge > 2 * AIC_ASSAULT_PUSH}}) then {
            if ([_assault, _attacking] call _fnc_reserveWaits) then {
                [_assault, _attacking, "the assault has stalled"] call _fnc_commitReserve;
                _reserveCommittedNow = true;
            } else {
                if (!_reserveCommittedNow && {(_attacking findIf {(_x getOrDefault ["overwatch", false]) isEqualTo true}) >= 0}) then {
                    _assault set ["hasInf", false];
                    ["%1: assault on '%2' has stalled, the vehicles go in", [_side, _id]] call AIC_fnc_log;
                    [_assault, _attacking] call _fnc_pushOverwatch;
                };
            };
        };
        if (_hasInf) then {_assault deleteAt "armourAlone"};
        // the infantry is gone: the vehicles have to go in themselves, but not
        // into a town that is still held while the commander has other infantry
        if (!_reserveCommittedNow && {(_assault get "hasInf")} && {!_hasInf}) then {
            private _in = !(_withInf && {(_assault getOrDefault ["urban", false]) isEqualTo true});
            if (!_in) then {
                private _since = _assault getOrDefault ["armourAlone", -1];
                if (_since < 0) then {
                    _since = time;
                    _assault set ["armourAlone", time];
                    _obj set ["attackBoost", AIC_ASSAULT_BOOST];
                    ["%1: no infantry left in the assault on '%2', the vehicles stay outside until more comes", [_side, _id]] call AIC_fnc_log;
                };
                private _seen = (_cmd getOrDefault ["knownEnemies", []]) findIf {
                    _x isEqualType createHashMap && {(time - (_x getOrDefault ["lastSeen", -1e6])) < AIC_ARMOUR_CLEAR}
                    && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D (_assault get "pos")) < _objRadius}
                };
                _in = _seen < 0 && {(time - _since) > AIC_ARMOUR_CLEAR};
                if (!_in && {(time - _since) > AIC_ARMOUR_WAIT}) then {_assault set ["callOff", true]};
            };
            if (_in) then {
                _assault set ["hasInf", false];
                [_assault, _attacking] call _fnc_pushOverwatch;
            };
        };
    };
// (the main attack of the operation first: if it is too weak after all in the very cycle in which the hour of a
// supporting one has come, that one stays. The order of the keys is chance)
} forEach (([_opMain] select {_x in _assaults}) + ((keys _assaults) - [_opMain]));

_started
