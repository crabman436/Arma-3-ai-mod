/*
 * Name: AIC_fnc_allocateForces
 * Description:
 *   The commander's "brain": turns stance, scored objectives and threat
 *   clusters into a plan of group assignments. Greedy, but with sanity rules:
 *
 *   1. Damaged groups (strength <= retreatThreshold, or already RETREATing)
 *      get RETREAT to their rally point (AIC_fnc_rallyPoint: the nearest
 *      held, uncontested place behind them, else HQ; sticky while the
 *      group retreats, record "rallyObj" / "rallyHq"); aircraft RETREAT to
 *      HQ. A ground group DEFENDs its rally objective instead once near it
 *      (or already DEFENDing it) - "rallyObj" is only read while the task
 *      is RETREAT - and a damaged group that is not retreating DEFENDs the
 *      held place it stands in (within its radius, not the HQ's place);
 *      either only while that place is ours and no threat cluster is within
 *      its radius + AIC_OBJ_THREAT_RANGE (AIC_fnc_rallyPoint's test). Near
 *      the HQ (250 m ground, 400 m heli, 1500 m plane; aircraft also near
 *      any owned base) - or already DEFENDing it - they DEFEND the HQ, but
 *      a RETREAT counts as "at the HQ" only when the HQ is where it goes
 *      (record "rallyHq", or its task position near the HQ): a group that
 *      broke next to the HQ and was sent to a rally point elsewhere
 *      (AIC_fnc_updateGroups) is not turned round into the HQ garrison. "HQ" is the commander's "hq", which
 *      AIC_fnc_updateObjectives moves to the nearest owned base while
 *      "BASE_HQ" is held by the enemy; its objective id is then that base.
 *      Air (HELI/PLANE) is never tasked here except for retreating
 *      damaged aircraft - air is left to the support subsystem. STATIC,
 *      ARTY and NAVAL groups are never tasked here.
 *   2. Pool = AIC_fnc_availableGroups minus HELI/PLANE/NAVAL and groups on
 *      a SUPPORT or RECON task. A scout whose RECON order still waits in
 *      the commander's "orderQueue" (AIC_fnc_queueOrder) is planned on it
 *      again, so the queued order keeps its due time.
 *   3. Targets are built:
 *        - HQ (objective "", or "BASE_HQ" when garrisons are managed) as
 *          DEFEND target if threats are within 1000 m
 *        - own objectives with threats near them -> DEFEND targets
 *        - own objectives that became contested (owner sideUnknown,
 *          "prevOwner" the own side) -> DEFEND targets in every stance, so
 *          the garrison inside holds on and is reinforced (never an ATTACK
 *          that would send it out to an assembly area)
 *        - OFFENSIVE/BALANCED: enemy-held / contested / unowned objectives
 *          -> ATTACK targets, ordered by "score"; an own base ("BASE"
 *          source, "BASE_HQ" included) taken by the enemy also in DEFENSIVE
 *        - DEFENSIVE: no other objective attacks; only weak fresh ground
 *          threat clusters (not air-only, err <= 500 m, age <= AIC_EST_FRESH)
 *          close to HQ/own objectives are counter-attacked (ATTACK,
 *          objective "").
 *      Local threat of an objective: the threat clusters within its radius
 *      plus AIC_OBJ_THREAT_RANGE, but at least the objective's slowly
 *      decaying enemy estimate "estPower" (AIC_fnc_updateObjectives); an
 *      enemy-held objective nobody has looked at for AIC_EST_HALF_LIFE s
 *      ("ownerTime") is assumed to hold at least AIC_EST_PRIOR_SHARE x
 *      priority x "garrisonPerPriority" ("looked at": max("ownerTime",
 *      "reconTime") where a lost scout with "reconContacts" -1 does not
 *      count as confirmation; after a look the estimate stands alone, so a
 *      recon that saw nothing lowers the attack's size). So an attack is
 *      not sized down, or released and re-staffed, just because contacts
 *      expired.
 *      Required power: ATTACK AIC_ATTACK_RATIO (2x) local threat (floor
 *      AIC_ATTACK_MIN_FORCE + 2*min(priority, 3) for enemy-held,
 *      AIC_ATTACK_MIN_FORCE otherwise), times the objective's "attackBoost"
 *      (set by AIC_fnc_assaultCycle when an assault stalls; it only raises
 *      what new staffing aims at, target key "requiredBase" is the
 *      unboosted need the hysteresis below uses); DEFENSIVE counter-attacks
 *      1.5x cluster power (floor 3); DEFEND 1.2x local threat (floor 3). An
 *      objective whose assault failed or was called off (objective
 *      "failedUntil" in the future) gets no new attack. An objective with an
 *      assault under way (commander "assaults") stays an ATTACK target in
 *      every stance.
 *      Number of ATTACK objectives staffed at once is capped by stance:
 *      AIC_ATTACKS_OFFENSIVE, AIC_ATTACKS_BALANCED, 1 in DEFENSIVE (lost
 *      bases, assaults under way); a target with groups riding there or a
 *      queued wave counts toward the cap and keeps its slot. The attack
 *      force (pool and riding power, less the share kept back:
 *      AIC_KEEP_SHARE_LOW at aggression 0 to AIC_KEEP_SHARE_HIGH at 1, with
 *      setting "spareTroopsAttack" not more than AIC_SPARE_CAUTION less the
 *      aggression x what the places held or fought over want as garrison (the
 *      most "desired" of the last AIC_SPARE_MEMORY s, commander "wantsMost":
 *      objective id -> [power, time]), but AIC_SPARE_LEAST_LOW (aggression 0)
 *      to AIC_SPARE_LEAST_HIGH (1) of that share at least; with
 *      garrisons off the reserve's share) raises the cap to one attack per
 *      AIC_ATTACK_FORCE_PER power, at
 *      most AIC_ATTACKS_MAX. At OFFENSIVE a new attack is also launched
 *      below its required power, down to even strength at aggression 1
 *      (target "requiredMin").
 *      Walk-ins (target "walkIn"; no squad on foot goes to one that lies behind
 *      places the enemy holds, AIC_fnc_footWay, and none sets out past another one
 *      that nobody has looked at): a place nobody holds and nobody was seen
 *      at (of AIC_RECON_MIN_PRIORITY or more: looked at lately) gets one
 *      squad (AIC_WALKIN_FORCE), without recon, assembly area or attack
 *      slot, one per AIC_WALKIN_PER attack force at once.
 *   4. Stable assignments: a pool group whose record task/objective matches
 *      a current target and was issued < 300 s ago keeps it (its power counts
 *      toward the target); so does a group on ATTACK of an objective with
 *      an assault under way, whatever the age of its order, and a group
 *      whose ATTACK / REINFORCE / DEFEND order for the target still waits
 *      in the order queue (AIC_fnc_queuedGroups; it is planned on the same
 *      order again, which keeps its due time). Groups already on a target
 *      (or ordered there) are also strongly preferred when re-staffing it,
 *      so orders do not thrash.
 *      Setting "wholeSquads": for an attack a squad on foot of AIC_HALF_SQUAD men
 *      or fewer that was bigger once (split or losses) and is not on it yet costs
 *      AIC_HALF_SQUAD_COST times as much, so full squads go and weak ones stay.
 *      Teams of one squad ("teamId", AIC_fnc_splitGroup) that are both free and
 *      within AIC_TEAM_TOGETHER m count as the squad they are, and when one is
 *      taken, for an attack or the operation's reserve, the other goes too. When
 *      their garrison can spare only one of them, both stay. A team whose other
 *      half is dead, away or busy is not kept waiting.
 *   5. Reserve: reserveRatio of pool power (x0.75 OFFENSIVE, x1.5 DEFENSIVE,
 *      max 0.6) DEFENDs HQ or the most threatened own objective. Formed when
 *      the pool has >= 3 groups (>= 1 in DEFENSIVE). Infantry/motorised and
 *      close groups are preferred; groups that would massively overshoot the
 *      remaining need are taken last. Groups still DEFENDing the reserve spot
 *      stay in it (stable), unless an order of theirs is queued.
 *   6. Greedy staffing per target (highest score first): candidates sorted
 *      once per target (re-sorted once when the first infantry joins an
 *      urban attack) by travel cost / type suitability (armour/mech for open ground,
 *      infantry for towns, infantry best for defence; vehicles travel
 *      faster). A target is only staffed if the whole remaining pool could
 *      reach its required power - lone weak groups are never thrown at
 *      strong clusters. An attack that is already being fought for (stable
 *      members, any candidate on the target whatever the age of its order,
 *      groups riding there, a queued wave, or an assault under way) keeps
 *      its slot and only needs 75% of the unboosted requirement reachable;
 *      below that it is released - except an attack with an assault under
 *      way, which AIC_fnc_assaultCycle alone ends (escalation, abort with
 *      "failedUntil" and a report). Each objective attack is sized at
 *      AIC_ATTACK_RATIO (2x) the known threat and at least
 *      AIC_ATTACK_MIN_FORCE power (+ 2*min(priority, 3) when enemy-held);
 *      DEFENSIVE counter-attacks are sized at 1.5x cluster power (floor 3).
 *      A new attack (nobody on it or riding there) passes, in this order:
 *      the failure / advice-abort cooldowns, the cap, the recon step (see
 *      below), the Jev hold, the feasibility test. A queued wave of a
 *      target stopped by a cooldown or the hold is released (no plan
 *      entry: AIC_fnc_drainOrders drops its orders).
 *      Members of objective-less targets that are already on the job
 *      (same task, taskPos within 400 m) are emitted with their current
 *      taskPos so drifting cluster centres do not cause re-issues.
 *      DEFEND targets far away get REINFORCE for the farther groups (not
 *      their home defenders, which stay DEFEND).
 *      Operations (setting "operations", AIC_fnc_operationCycle): a new
 *      attack is launched only on an objective of the commander's
 *      "operation", none while it pauses ("operationPause"); walk-ins and a
 *      lost base are exempt. A walk-in that meets an enemy (objective
 *      "walkInContact") does not become an attack beside the operation: the
 *      squad is released, an assault with it gets "callOff" ("held").
 *      A village lost meanwhile and retaken by the help that was on its way
 *      (assault "help", AIC_fnc_helpCycle) is no attack of the operation: no
 *      slot, no more than its "attackNeed", nothing in 7b, and nobody new
 *      while the next attack gathers. A place that is fought over and will
 *      not hold (target "helpNeed") gets all that retaking it takes if it
 *      can be spared. A place in alarm gets what the enemy seen there will be
 *      with all his men (target "alarmNeed", AIC_fnc_buildTargets) if 0.6 of it
 *      can be had, its own garrison counted, else the usual help.
 *      7b. Garrisons on, OFFENSIVE: the rest of the attack force joins the
 *      staffed attacks, also one whose groups all still ride or wait for
 *      their ride, AIC_MASS_PER_CYCLE new groups a cycle
 *      (AIC_MASS_OPENING in the opening plan): up to
 *      AIC_ATTACK_MASS times the required power each, the main effort (the
 *      attack that requires the most) without limit. Garrisons still keep
 *      their desired power (AIC_fnc_canLeaveGarrison). With an operation the
 *      main effort is its main attack and AIC_OP_RESERVE_SHARE of the attack
 *      force is held back: groups with record "opReserve" DEFEND the held
 *      place nearest to the main attack ("place"; not counted in its
 *      garrison), help only there (setting "nearReserve": also another place
 *      within AIC_QRF_RANGE m of it that will not hold, without the mark from
 *      then on), and join the attack "reserveTo" once the
 *      operation names it. While the operation knows its next aim ("next",
 *      setting "keepPressure") the reserve grows to what that one needs (at
 *      most AIC_NEXT_SHARE of the attack force) and a scout looks at it. The
 *      next operation (key "gather") waits until enough for its main attack
 *      are free, AIC_NEXT_GATHER s at most, and sets out as one force ("left");
 *      until its assault starts others follow in waves ("wave") of
 *      AIC_NEXT_WAVE of it, or all AIC_NEXT_GATHER s.
 *   7. Leftovers: in OFFENSIVE they join the nearest staffed ATTACK target
 *      (not a shaky group, see morale below, nor one that waits for a repair,
 *      which counts as shaky here: AIC_fnc_repairFirst); otherwise they PATROL the
 *      nearest own objective (sticky), or HQ.
 *
 *   Reconnaissance (setting "useRecon"): before a NEW attack (no member, no
 *   group riding there, no queued wave) on an objective of priority >=
 *   AIC_RECON_MIN_PRIORITY (any priority under the Jev hold "intel too
 *   old") that nobody has looked at for AIC_RECON_MAX_AGE s - the latest of
 *   "ownerTime" (AIC_fnc_updateObjectives), "reconTime"
 *   (AIC_fnc_monitorOrders), "reconSeen" (AIC_fnc_gatherIntel) and the
 *   "lastSeen" of a known contact within its radius + AIC_OBJ_THREAT_RANGE -
 *   a RECON assignment is emitted instead of the attack. This runs before
 *   the Jev hold and the feasibility test: a held or (by its assumed
 *   garrison) infeasible target is still scouted. The scout is the
 *   cheapest suitable group (within AIC_RECON_SCOUT_RANGE first, then
 *   server-local before HC, then MOTOR before INF, then lowest power, then
 *   nearest) on IDLE / PATROL / DEFEND,
 *   not shaky, that may leave its post
 *   (AIC_fnc_canLeaveGarrison for a garrison), at most AIC_RECON_MAX_JOBS
 *   new jobs per cycle; the objective's "reconGroup" holds its hashValue.
 *   While a scout is on the job (record task RECON, or a RECON order queued)
 *   the attack waits; the attack is planned on a later cycle once the
 *   objective has been looked at. Without any suitable group the attack goes
 *   ahead unscouted. A scout that is gone ("reconGroup" names a group with
 *   no living record: killed on the job) marks the objective scouted
 *   ("reconTime" now, "reconContacts" -1), so the next scout is not sent
 *   into the same fire at once; a scout taken off the job (no RECON task
 *   or queued RECON) just clears "reconGroup". A place no scout reaches
 *   (AIC_RECON_MAX_FAILS timed-out recons, objective "reconFails" /
 *   "reconFailTime" from AIC_fnc_monitorOrders) needs no recon for
 *   AIC_RECON_MAX_AGE / 2 s after the last timeout: the attack goes ahead
 *   unscouted (the Jev hold "intel too old" still holds it), and it is tried
 *   again at most once per such window. A base just lost (setting
 *   "carefulCounters") waits for no scout when an enemy was seen in it within
 *   AIC_LOST_BASE_SEEN s, else at most AIC_LOST_BASE_WAIT s (objective "scoutWait");
 *   with too little power for what is assumed in it a scout goes all the same.
 *
 *   Morale (setting "useMorale"): a group whose record "morale" is below
 *   AIC_MORALE_SHAKY joins no attack it is not already on.
 *
 *   Quick-reaction forces (settings "useQRF" and "manageGarrisons"; record
 *   "role" "QRF", "qrfBase", AIC_fnc_garrisonCycle): a QRF is in the pool
 *   (AIC_fnc_availableGroups with QRFs) but is only staffed onto DEFEND
 *   targets within AIC_QRF_RANGE of its base, never onto an attack, a recon
 *   or a patrol, whatever its garrison's surplus; it stays at its own
 *   threatened base when unguarded ("present" <= 0), is the cheapest
 *   candidate there (cost x 0.2) and goes as REINFORCE to any target but its
 *   own base. A QRF still on such a job when the target is no longer
 *   threatened keeps its order (AIC_fnc_monitorOrders sends it home
 *   AIC_QRF_RELEASE s later).
 *
 *   Logistics extension:
 *   - Groups on a TRANSPORT, TRANSPORTED or RTB task (or active "recover"
 *     state, AIC_fnc_recoverCycle) are never planned (the transport /
 *     recovery system owns them). TRANSPORTED groups count toward the
 *     target of their "final" order, so the planner does not send a second
 *     wave while the first one is still riding.
 *   - When setting "manageGarrisons" is on:
 *       - the garrison status is worked out afresh (AIC_fnc_garrisonStatus);
 *       - a group settled in a garrison (task DEFEND/PATROL/IDLE, home
 *         garrisoned) may only be staffed onto a target that is not its own
 *         home if AIC_fnc_canLeaveGarrison allows it (asked only when the
 *         group is actually taken, since that call reserves surplus). Groups
 *         already on the target keep it (stable assignments);
 *       - the HQ reserve (5./6.) is skipped, BASE_HQ's garrison covers it;
 *       - leftovers are left out of the plan, the garrison system owns them,
 *         except leftovers still on ATTACK / REINFORCE: they get
 *         DEFEND at the owned objective they were attacking (just
 *         captured) or reinforcing, else at their home, else at BASE_HQ
 *         (so they never keep a dead task);
 *       - the HQ threat target uses objective id "BASE_HQ" (it replaces
 *         BASE_HQ's own objective DEFEND target), so garrison groups
 *         defending BASE_HQ count as already on it;
 *       - damaged groups still RETREAT; once at HQ they DEFEND it with
 *         objective "BASE_HQ" (or the owned base the HQ moved to), so the
 *         garrison system adopts them;
 *       - a group left at the post the mission maker placed it on (record
 *         "outpost", AIC_fnc_garrisonCycle) is taken for DEFEND /
 *         REINFORCE targets within AIC_THREAT_RADIUS of that post, and
 *         for attacks on objectives while none of those still needs
 *         anybody (neither with "AIC_hold");
 *       - a group with variable "AIC_hold" true joins no attack or recon
 *         and is not moved to another garrison. With garrisons off it
 *         defends where it stands and gets no other job.
 *
 *   Jev advice (commander "advice", AIC_fnc_jevAdvisor; "jevWeight" 0 = off):
 *   - commit_reserve p > 0.5: when reserveRatio > 0 it is multiplied by
 *     1 - w (p - 0.5) 2 x 0.75 (never below 0.05; 0 stays 0); with garrisons
 *     on, the bases' desired garrison in "garrisons" shrinks by the same share
 *     for this step, so AIC_fnc_canLeaveGarrison lets the guard go. "advice"
 *     "commit" is NOT set here (AIC_fnc_assaultCycle sets it when an
 *     assault reserve actually went in).
 *   - attack_now p < AIC_ADVICE_NO, intel_stale p > AIC_ADVICE_YES, or risk
 *     >= AIC_ADVICE_RISKY (each with confidence >= AIC_ADVICE_SURE): no NEW
 *     attack target (objective or counter-attack) is staffed this cycle; targets
 *     already being fought for continue, scouts still go out (the recon
 *     step runs first), and under "intel too old" an objective looked at
 *     within AIC_RECON_MAX_AGE is not held (the scout's report is the
 *     fresh intel). When an attack was held back,
 *     "advice" "hold_reason" / "hold_target" are set for AIC_fnc_report.
 *     A hold ends: "jevHoldMax" s after the first attack was held back
 *     (commander "adviceHoldSince"; 0 = never) the advice does not count for
 *     AIC_ADVICE_HOLD_FREE s, the planner's own checks alone decide. Then, or
 *     once the staff no longer says hold, a new count begins.
 *   - an objective whose assault AIC_fnc_assaultCycle called off on advice
 *     (commander "adviceAbort" [time, id]) gets no new attack for
 *     AIC_ADVICE_ABORT_COOLDOWN s.
 *
 *   The plan is stored in the commander under "plan" and returned.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - plan: assignment records, HashMaps with keys
 *           "group" (GROUP), "task" (STRING), "pos" (ARRAY), "objective" (STRING)
 *
 * Example:
 *   private _plan = [_commander] call AIC_fnc_allocateForces;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0) exitWith {[]};

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------
private _side = _cmd getOrDefault ["side", sideUnknown];
private _stance = _cmd getOrDefault ["stance", "BALANCED"];
if !(_stance in ["OFFENSIVE", "BALANCED", "DEFENSIVE"]) then {_stance = "BALANCED"};

private _hq = _cmd getOrDefault ["hq", [0, 0, 0]];
if (!(_hq isEqualType []) || {count _hq < 2}) then {_hq = [0, 0, 0]};
_hq = +_hq;
if (count _hq == 2) then {_hq pushBack 0};

private _groups = _cmd getOrDefault ["groups", []];
if !(_groups isEqualType []) then {_groups = []};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then {_groupData = createHashMap};

private _objectives = _cmd getOrDefault ["objectives", []];
if !(_objectives isEqualType []) then {_objectives = []};
_objectives = _objectives select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["pos", []]) isEqualType []}
    && {count (_x getOrDefault ["pos", []]) >= 2}
};

private _threats = _cmd getOrDefault ["threats", []];
if !(_threats isEqualType []) then {_threats = []};
_threats = _threats select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["pos", []]) isEqualType []}
    && {count (_x getOrDefault ["pos", []]) >= 2}
};
private _threatSig = _threats apply {[+(_x get "pos"), _x getOrDefault ["power", 0], _x getOrDefault ["armorPower", 0]]};

private _retreatThreshold = [_cmd, "retreatThreshold"] call AIC_fnc_getSetting;
private _reserveRatio = (([_cmd, "reserveRatio"] call AIC_fnc_getSetting) max 0) min 1;

private _ownPower = _cmd getOrDefault ["ownPower", 0];
if !(_ownPower isEqualType 0) then {_ownPower = 0};
_ownPower = _ownPower max 1;

private _now = time;
private _stableWindow = 300;
private _manageGarrisons = ([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true;
private _logisticsTasks = ["TRANSPORT", "TRANSPORTED", "RTB", "RESUPPLY", "TOW", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"];

private _perPriority = ([_cmd, "garrisonPerPriority"] call AIC_fnc_getSetting) max 0;
private _useRecon = ([_cmd, "useRecon"] call AIC_fnc_getSetting) isEqualTo true;
// the attackers set out while the scout looks (they wait for him short of the place)
private _marchEarly = _useRecon && {([_cmd, "marchWhileScouting"] call AIC_fnc_getSetting) isEqualTo true}
    && {([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isEqualTo true};
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
private _keepPosts = ([_cmd, "keepPosts"] call AIC_fnc_getSetting) isEqualTo true;
// quick-reaction forces exist only with the garrison system (AIC_fnc_garrisonCycle)
private _useQRF = _manageGarrisons && {([_cmd, "useQRF"] call AIC_fnc_getSetting) isEqualTo true};

// orders still on their way (AIC_fnc_queueOrder): hashValue group -> queue entry
private _queuedMap = [_cmd] call AIC_fnc_queuedGroups;

// fresh garrison status (also used by AIC_fnc_canLeaveGarrison)
private _garrisons = createHashMap;
if (_manageGarrisons) then {
    _garrisons = [_cmd] call AIC_fnc_garrisonStatus;
    if (isNil "_garrisons" || {!(_garrisons isEqualType createHashMap)}) then {_garrisons = createHashMap};
};

// HQ objective id and ownership (computed unconditionally so Strategy-A2 prevents
// duplicate HQ DEFEND targets when manageGarrisons is off and never defends an enemy-held sole BASE_HQ)
private _hqObjId = "";
private _hqOwned = true;
private _hqRec = [_cmd, AIC_BASE_ID] call AIC_fnc_getObjective;
if (count _hqRec > 0) then {
    private _hOwner = _hqRec getOrDefault ["owner", sideUnknown];
    private _hContested = _hOwner isEqualTo sideUnknown && { (_hqRec getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side };
    if (_hOwner isEqualTo _side || { _hContested }) then {
        _hqOwned = true;
        _hqObjId = AIC_BASE_ID;
    } else {
        _hqOwned = false;
        private _bestD = 1e12;
        {
            private _o = _x;
            private _oo = _o getOrDefault ["owner", sideUnknown];
            private _oc = _oo isEqualTo sideUnknown && { (_o getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side };
            if (_oo isEqualTo _side || { _oc }) then {
                private _p = _o getOrDefault ["pos", []];
                private _r = _o getOrDefault ["radius", 300];
                if !(_r isEqualType 0) then { _r = 300; };
                if (count _p >= 2 && { (_p distance2D _hq) <= (_r max 50) } && { (_p distance2D _hq) < _bestD }) then {
                    _bestD = _p distance2D _hq;
                    _hqObjId = _o getOrDefault ["id", ""];
                    _hqOwned = true;
                };
            };
        } forEach _objectives;
    };
} else {
    if (_manageGarrisons) then {
        private _bestD = 1e12;
        {
            private _o = [_cmd, _x] call AIC_fnc_getObjective;
            private _p = _o getOrDefault ["pos", []];
            private _r = _o getOrDefault ["radius", 300];
            if !(_r isEqualType 0) then { _r = 300; };
            if (count _p >= 2 && { (_p distance2D _hq) <= (_r max 50) } && { (_p distance2D _hq) < _bestD }) then {
                _bestD = _p distance2D _hq;
                _hqObjId = _x;
            };
        } forEach (keys _garrisons);
    };
};

// owned bases: aircraft count as home at any of them
private _ownBasePositions = (_objectives select {
    (_x getOrDefault ["isBase", false]) isEqualTo true && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
}) apply {_x get "pos"};

// assaults under way (AIC_fnc_assaultFor / AIC_fnc_assaultCycle): objective id -> record
private _liveAssaults = _cmd getOrDefault ["assaults", createHashMap];
if !(_liveAssaults isEqualType createHashMap) then {_liveAssaults = createHashMap};
private _threatCentres = _threats apply {_x get "pos"};

// ---------------------------------------------------------------------------
// Jev advice (AIC_fnc_jevAdvisor), weight 0 = ignore
// ---------------------------------------------------------------------------
private _advice = _cmd getOrDefault ["advice", createHashMap];
if !(_advice isEqualType createHashMap) then {_advice = createHashMap};
private _jevWeight = (([_cmd, "jevWeight"] call AIC_fnc_getSetting) max 0) min 1;
private _fnc_adviceValue = {
    params ["_qid", "_default"];
    private _rec = _advice getOrDefault [_qid, createHashMap];
    if !(_rec isEqualType createHashMap) exitWith {_default};
    private _v = _rec getOrDefault ["value", _default];
    if !(_v isEqualType _default) exitWith {_default};
    _v
};
private _fnc_adviceConf = {
    params ["_qid"];
    private _rec = _advice getOrDefault [_qid, createHashMap];
    if !(_rec isEqualType createHashMap) exitWith {0};
    private _c = _rec getOrDefault ["confidence", 0];
    if !(_c isEqualType 0) then {_c = 0};
    _c
};
private _holdReason = "";
private _heldTarget = "";
private _intelHoldText = "intel too old";
if (_jevWeight > 0 && {count _advice > 0}) then {
    // commit the reserve only on confident advice while an assault is live
    private _pCommit = ["commit_reserve", 0.5] call _fnc_adviceValue;
    if (_pCommit > AIC_ADVICE_YES && { (["commit_reserve"] call _fnc_adviceConf) >= AIC_ADVICE_SURE } && { count _liveAssaults > 0 }) then {
        private _cut = (_jevWeight * (_pCommit - 0.5) * 2 * 0.75) min 0.95;
        if (_reserveRatio > 0) then {
            _reserveRatio = (_reserveRatio * (1 - _cut)) max 0.05;
        };
        {
            private _entry = _y;
            if !(_entry isEqualType createHashMap) then {continue};
            private _objRec = [_cmd, _x] call AIC_fnc_getObjective;
            if (_x == AIC_BASE_ID || {(_objRec getOrDefault ["isBase", false]) isEqualTo true}) then {
                private _desired = _entry getOrDefault ["desired", 0];
                if !(_desired isEqualType 0) then {_desired = 0};
                private _surplus = _entry getOrDefault ["surplus", 0];
                if !(_surplus isEqualType 0) then {_surplus = 0};
                _entry set ["desired", _desired * (1 - _cut)];
                _entry set ["surplus", _surplus + _desired * _cut];
            };
        } forEach _garrisons;
        // ("advice" "commit" is AIC_fnc_assaultCycle's: set only when a
        // reserve was actually sent in, so the report never claims a
        // commitment that did not happen)
    };

    // no new attack this cycle on bad confident advice; attacks already running go on
    _holdReason = switch (true) do {
        case ((["attack_now", 1] call _fnc_adviceValue) < AIC_ADVICE_NO && {(["attack_now"] call _fnc_adviceConf) >= AIC_ADVICE_SURE}): {
            "the staff advises against attacking now"
        };
        case ((["intel_stale", 0] call _fnc_adviceValue) > AIC_ADVICE_YES && {(["intel_stale"] call _fnc_adviceConf) >= AIC_ADVICE_SURE}): {
            _intelHoldText
        };
        case ((["risk", 0] call _fnc_adviceValue) >= AIC_ADVICE_RISKY && {(["risk"] call _fnc_adviceConf) >= AIC_ADVICE_SURE}): {
            "the plan is too risky"
        };
        default {""};
    };
};
// a hold has an end: advice that says no every time would keep the army
// standing for the whole battle. The planner's own checks decide for a while
private _holdMax = [_cmd, "jevHoldMax"] call AIC_fnc_getSetting;
private _heldFor = _now - (_cmd getOrDefault ["adviceHoldSince", _now]);
if (_holdReason == "" || {_holdMax > 0 && {_heldFor > (_holdMax + AIC_ADVICE_HOLD_FREE)}}) then {
    _cmd deleteAt "adviceHoldSince";
    _cmd deleteAt "adviceHoldOver";
} else {
    if (_holdMax > 0 && {_heldFor > _holdMax}) then {
        _holdReason = "";
        if !("adviceHoldOver" in _cmd) then {
            _cmd set ["adviceHoldOver", true];
            ["%1 plan: the staff has advised against new attacks for %2 min, the general decides without it for now", [_side, round (_heldFor / 60)]] call AIC_fnc_log;
        };
    };
};
// an assault the staff called off (AIC_fnc_assaultCycle) is not restarted within the cooldown
private _abortedId = "";
private _abort = _cmd getOrDefault ["adviceAbort", []];
if (_abort isEqualType [] && {count _abort >= 2} && {(_abort select 0) isEqualType 0}
    && {(_now - (_abort select 0)) < AIC_ADVICE_ABORT_COOLDOWN} && {(_abort select 1) isEqualType ""}) then {
    _abortedId = _abort select 1;
};

// the commander's operation (AIC_fnc_operationCycle)
private _useOps = ([_cmd, "operations"] call AIC_fnc_getSetting) isEqualTo true;
private _op = _cmd getOrDefault ["operation", createHashMap];
if (!_useOps || {!(_op isEqualType createHashMap)}) then {_op = createHashMap};
private _opMain = _op getOrDefault ["main", ""];
private _opIds = [_opMain] + (_op getOrDefault ["supports", []]);
private _opTo = _op getOrDefault ["reserveTo", ""];
private _opNext = _op getOrDefault ["next", ""];
private _opGather = _op getOrDefault ["gather", -1];
// (nothing planned and no pause: nothing to keep to)
private _opGate = _useOps && {count _op > 0 || {time < (_cmd getOrDefault ["operationPause", -1])}};
private _opPlace = [_cmd, _op getOrDefault ["place", ""]] call AIC_fnc_getObjective;
// (fought over is not lost: the reserve defends it)
if (count _opPlace > 0 && {(_opPlace getOrDefault ["owner", sideUnknown]) isNotEqualTo _side}
    && {(_opPlace getOrDefault ["owner", sideUnknown]) isNotEqualTo sideUnknown || {(_opPlace getOrDefault ["prevOwner", sideUnknown]) isNotEqualTo _side}}) then {_opPlace = createHashMap};

private _plan = [];
private _handled = createHashMap; // hashValue group -> true
// counter-attacks inside a town belong to AIC_fnc_townDefence, squads that hold
// out in their houses to AIC_fnc_holdOut
{
    if (_y isEqualType createHashMap && {(_y getOrDefault ["townJob", []]) isNotEqualTo [] || {"holdOut" in _y}}) then {_handled set [_x, true]};
} forEach (_cmd getOrDefault ["groupData", createHashMap]);

// ---------------------------------------------------------------------------
// Helpers (called with 'call' -> see the locals above via dynamic scope)
// ---------------------------------------------------------------------------
private _fnc_assign = {
    params ["_grp", "_task", "_tpos", "_objId"];
    _plan pushBack createHashMapFromArray [
        ["group", _grp],
        ["task", _task],
        ["pos", +_tpos],
        ["objective", _objId]
    ];
    _handled set [hashValue _grp, true];
};

private _fnc_threatAt = {
    params ["_p", "_r"];
    private _sum = 0;
    {
        if (((_x get "pos") distance2D _p) <= _r) then {
            private _pw = _x getOrDefault ["power", 0];
            if (_pw isEqualType 0) then {_sum = _sum + _pw};
        };
    } forEach _threats;
    _sum
};

// Type suitability tables
private _suitOpen   = createHashMapFromArray [["INF", 0.8], ["MOTOR", 1.0], ["MECH", 1.2], ["ARMOR", 1.3]];
private _suitUrban  = createHashMapFromArray [["INF", 1.3], ["MOTOR", 0.9], ["MECH", 1.0], ["ARMOR", 0.7]];
private _suitDefend = createHashMapFromArray [["INF", 1.2], ["MOTOR", 1.0], ["MECH", 1.1], ["ARMOR", 1.0]];
// Travel cost multiplier (vehicles cover ground faster)
private _travelMult = createHashMapFromArray [["INF", 1.0], ["MOTOR", 0.35], ["MECH", 0.45], ["ARMOR", 0.5]];

private _fnc_suit = {
    params ["_type", "_task", "_urban"];
    private _table = if (_task == "DEFEND") then {
        _suitDefend
    } else {
        if (_urban) then {_suitUrban} else {_suitOpen}
    };
    _table getOrDefault [_type, 0.8]
};

// cost of sending a group (info hashmap) to a target hashmap; lower = better
private _fnc_cost = {
    params ["_info", "_target", ["_urbanWait", false, [false]]];
    private _type = _info get "type";
    private _suit = [_type, _target get "task", _target get "urban"] call _fnc_suit;
    private _dist = (_info get "pos") distance2D (_target get "pos");
    private _effDist = _dist max 200;
    private _cost = (_effDist * (_travelMult getOrDefault [_type, 1])) / ((_suit * _suit) max 0.1);
    // continuity bonus: already working on this target, or ordered there
    if ([_info, _target] call _fnc_onTarget || {[_info, _target] call _fnc_onTargetQ}) then {_cost = _cost * 0.5};
    // (what is left of a squad, or half of one, holds a place while whole squads attack)
    if (_whole && {(_target get "task") == "ATTACK"} && {_info getOrDefault ["half", false]}
        && {!([_info, _target] call _fnc_onTarget)} && {!([_info, _target] call _fnc_onTargetQ)}) then {_cost = _cost * AIC_HALF_SQUAD_COST};
    // a base's quick-reaction force answers first (only DEFEND targets reach here)
    if ((_info get "qrfBase") != "") then {_cost = _cost * 0.2};
    // a town is taken by infantry: vehicles wait until infantry joins and stay secondary
    if ((_target get "task") == "ATTACK" && { _target get "urban" } && { _type != "INF" }) then {
        _cost = _cost * ([1.8, 3] select _urbanWait);
    };
    // combined-arms anti-armor matching
    private _armorThreat = _target getOrDefault ["armorThreat", 0];
    if (_armorThreat > 0 && { (_target getOrDefault ["antiArmor", 0]) < (ceil (_armorThreat / 6)) }) then {
        if ((_info getOrDefault ["antiArmor", 0]) > 0) then {
            _cost = _cost * 0.55;
        } else {
            _cost = _cost * 1.4;
        };
    };
    _cost
};

// two teams of one squad, near each other (setting "wholeSquads")
private _fnc_together = {
    params ["_a", "_b"];
    (_a get "team") > 0 && {(_a get "team") == (_b get "team")} && {((_a get "pos") distance2D (_b get "pos")) < AIC_TEAM_TOGETHER}
};

// the other teams of its squad near by that have nothing to do in this plan yet
private _byTeam = createHashMap; // team id -> array of info hashmaps
private _fnc_mates = {
    params ["_info"];
    (_byTeam getOrDefault [_info get "team", []]) select {
        (_x get "hv") != (_info get "hv") && {!((_x get "hv") in _handled)} && {[_info, _x] call _fnc_together}
    }
};

// an attack takes both teams of a squad from a garrison or none: can it spare all of them?
private _fnc_pairSpared = {
    params ["_info", "_target"];
    if ((_target get "task") != "ATTACK") exitWith {true};
    private _mates = [_info] call _fnc_mates;
    if (_mates isEqualTo []) exitWith {true};
    private _home = [_info, _target] call _fnc_surplusHome;
    if (_home == "") exitWith {true};
    private _need = _info get "rawPower";
    {
        // (one that cannot go anyway keeps nobody waiting)
        if (!(_x get "shaky") && {!(_x get "hold")} && {!((_target get "id") in (_x get "shut"))} && {!([_x, _target] call _fnc_walkShut)} && {([_x, _target] call _fnc_surplusHome) == _home}) then {_need = _need + (_x get "rawPower")};
    } forEach _mates;
    ([_home] call _fnc_homeSpare) >= _need
};

// what these groups cost for the target; teams that stand together cost the same for an
// attack, what the cheaper one does, so that they come one after the other
private _fnc_costs = {
    params ["_infos", "_target", ["_urbanWait", false, [false]]];
    private _costs = _infos apply {[_x, _target, _urbanWait] call _fnc_cost};
    if (!_whole || {(_target get "task") != "ATTACK"}) exitWith {_costs};
    private _own = +_costs;
    // (only teams of one squad are compared, not every team with every group)
    private _rows = createHashMap; // team id -> indices into _infos
    {if ((_x get "team") > 0) then {(_rows getOrDefault [_x get "team", [], true]) pushBack _forEachIndex}} forEach _infos;
    {
        private _same = _y;
        {
            private _i = _x;
            {
                if (_x != _i && {[_infos select _i, _infos select _x] call _fnc_together}) then {_costs set [_i, (_costs select _i) min (_own select _x)]};
            } forEach _same;
        } forEach _same;
    } forEach _rows;
    _costs
};

// does the group's current record point at this target?
private _fnc_onTarget = {
    params ["_info", "_target"];
    private _id = _target get "id";
    private _recObj = _info get "objective";
    // the HQ target (id "BASE_HQ" with garrisons on) also matches HQ
    // defenders whose order still has no objective id
    if (_id != "" && {(_target getOrDefault ["kind", ""]) == "HQ"} && {_recObj == ""}) exitWith {
        ((_info get "taskPos") isEqualType []) && {count (_info get "taskPos") >= 2}
        && {((_info get "taskPos") distance2D (_target get "pos")) < AIC_REISSUE_TOL_MOVING}
    };
    if (_id != "") then {
        _recObj == _id
    } else {
        _recObj == "" && {((_info get "taskPos") isEqualType [])}
        && {count (_info get "taskPos") >= 2}
        && {((_info get "taskPos") distance2D (_target get "pos")) < AIC_REISSUE_TOL_MOVING}
    }
};

// task family compatibility
private _fnc_taskFits = {
    params ["_recTask", "_targetTask"];
    if (_targetTask == "ATTACK") then {_recTask == "ATTACK"} else {_recTask in ["DEFEND", "REINFORCE"]}
};

// is the group's queued order (AIC_fnc_queueOrder, still on its way) for this target?
private _fnc_onTargetQ = {
    params ["_info", "_target"];
    private _qTask = _info get "qTask";
    private _tId = _target get "id";
    private _qObj = _info get "qObj";
    _qTask != "" && {[_qTask, _target get "task"] call _fnc_taskFits} && {
        if (_tId != "" && {(_target getOrDefault ["kind", ""]) == "HQ"} && {_qObj == ""}) then {
            count (_info get "qPos") >= 2
            && {((_info get "qPos") distance2D (_target get "pos")) < AIC_REISSUE_TOL_MOVING}
        } else {
            if (_tId != "") then {
                _qObj == _tId
            } else {
                _qObj == "" && {count (_info get "qPos") >= 2}
                && {((_info get "qPos") distance2D (_target get "pos")) < AIC_REISSUE_TOL_MOVING}
            }
        }
    }
};

// is the target the group's own garrison (staying there never leaves it)?
private _fnc_isHome = {
    params ["_info", "_target"];
    private _home = _info get "home";
    private _id = _target get "id";
    (_id != "" && {_home == _id}) || {(_target getOrDefault ["kind", ""]) == "HQ" && {_hqObjId != ""} && {_home == _hqObjId}}
};

// a group on the post it was placed on defends only close by; it joins an
// attack on an objective like any other, but not while a place close by still
// needs help: that would have to come from squads much farther away. Told to
// hold it does neither
private _fnc_outpostOk = {
    params ["_info", "_target"];
    if (_info get "hold") exitWith {false};
    private _post = _info get "outpost";
    if ((_target get "task") == "ATTACK") exitWith {
        (_target get "kind") == "OBJ" && {(_targets findIf {
            (_x get "task") == "DEFEND" && {(_x get "threat") > 0} && {(_x get "committed") < (_x get "required")}
                && {(_post distance2D (_x get "pos")) < AIC_THREAT_RADIUS}
        }) < 0}
    };
    (_post distance2D (_target get "pos")) < AIC_THREAT_RADIUS
};

// a quick-reaction force answers DEFEND targets near its base, nothing else
// (and stays at its own base when nobody else guards it: no squad, no reserve of an
// operation, which counts nothing in "present")
private _fnc_qrfOk = {
    params ["_info", "_target"];
    if ((_target get "task") != "DEFEND") exitWith {false};
    if (((_info get "qrfPos") distance2D (_target get "pos")) > AIC_QRF_RANGE) exitWith {false};
    private _base = _info get "qrfBase";
    if ((_target get "id") == _base) exitWith {true};
    private _gEntry = _garrisons getOrDefault [_base, createHashMap];
    if (count _gEntry > 0 && {(_gEntry getOrDefault ["present", 0]) <= 0}
        && {(_gEntry getOrDefault ["threat", 0]) > 0
            || {(_targets findIf {(_x get "task") == "DEFEND" && {(_x get "id") == _base}}) >= 0}
            || {((_gEntry getOrDefault ["groups", []]) findIf {((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["opReserve", false]) isEqualTo true}) < 0}}) exitWith {false};
    true
};

// the operation's reserve: the attack it is sent to, and the place it waits at
private _nearReserve = _manageGarrisons && {([_cmd, "nearReserve"] call AIC_fnc_getSetting) isEqualTo true};
private _fnc_opReserveOk = {
    params ["_info", "_target"];
    private _id = _target get "id";
    if ((_target get "task") == "ATTACK") exitWith {_opTo != "" && {_id == _opTo}};
    // (behind the front without an operation: AIC_fnc_nearReserve sends it in)
    if (_nearReserve && {count _op == 0}) exitWith {false};
    // (on the defensive, or without a place to wait at: for every place of ours)
    if (_stance == "DEFENSIVE" || {count _opPlace == 0}) exitWith {true};
    if (_id != "" && {_id == (_opPlace getOrDefault ["id", ""])}) exitWith {true};
    // (a place near by that will not hold)
    if (!_nearReserve || {_id == ""} || {((_target get "pos") distance2D (_opPlace get "pos")) > AIC_QRF_RANGE}) exitWith {false};
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    (_obj getOrDefault ["posture", ""]) == "HOLD" || {(_obj getOrDefault ["helpNeed", 0]) > 0}
};

// the home whose surplus a group draws on when it leaves for this target,
// or "" when no surplus check applies (same gates as _fnc_mayLeave)
private _fnc_surplusHome = {
    params ["_info", "_target"];
    if ((_info get "qrfBase") != "" || {_info get "opReserve"}) exitWith {""};
    if ((_info get "outpost") isNotEqualTo []) exitWith {""};
    if (!_manageGarrisons || {!(_info get "garrisoned")}) exitWith {""};
    if ([_info, _target] call _fnc_isHome) exitWith {""};
    private _entry = _garrisons getOrDefault [_info get "home", createHashMap];
    if (count _entry == 0) exitWith {""};
    private _released = _entry getOrDefault ["released", createHashMap];
    if (_released isEqualType createHashMap && {(_info get "hv") in _released}) exitWith {""};
    _info get "home"
};

// running released power per garrison base id (kept in sync with "released")
private _releasedPower = createHashMap;
if (_manageGarrisons) then {
    {
        private _rel = _y getOrDefault ["released", createHashMap];
        private _sum = 0;
        if (_rel isEqualType createHashMap) then {{_sum = _sum + _y} forEach _rel};
        _releasedPower set [_x, _sum];
    } forEach _garrisons;
};

// surplus a garrison can still spare this cycle (surplus minus released)
private _fnc_homeSpare = {
    params ["_home"];
    private _entry = _garrisons getOrDefault [_home, createHashMap];
    private _surplus = _entry getOrDefault ["surplus", 0];
    if !(_surplus isEqualType 0) then {_surplus = 0};
    _surplus - (_releasedPower getOrDefault [_home, 0])
};

// a squad alone does not go to a place thought empty when places the enemy holds
// lie in front of it and no way leads round them (setting "carefulWalkIns"). One
// already on its way there comes back when that turns out (below: "dropped by the
// planner"). Squads that stand together share the answer. With setting "walkRound"
// off they walk straight on, so a way round is none.
// Asked anew from where a squad is on its way the answer may be none, at home there
// is one again: it would go to and fro without end. So one that is walking round
// these very places (AIC_fnc_walkRound) keeps its way, and where one found none on
// its way nobody is sent round for AIC_EST_HALF_LIFE s, unless other places are held
// by then (objective "walkShut" = [time, places]). One with nothing in its way may go.
// And nobody sets out past a place thought empty that nobody has looked at yet: the squad
// that walks in there sees who holds it. (A lorry with a squad for the next place drove
// through such a town, and it was held.) A place holds others up for AIC_EST_HALF_LIFE s
// at most (objective "unseenSince"), and only where the way there passes within
// AIC_UNSEEN_STANDOFF m of its edge
private _unseen = []; // [[id, middle, how far from it a way has to stay]], filled when the first walk-in needs it
private _fnc_pastUnseen = {
    params ["_from", "_target"];
    if (_unseen isEqualTo []) then {
        private _list = [];
        {
            if (!(_x getOrDefault ["walkIn", false]) || {(_x getOrDefault ["cooldown", false]) isEqualTo true}) then {continue};
            private _obj = [_cmd, _x get "id"] call AIC_fnc_getObjective;
            if (count _obj == 0 || {(_now - ([_obj] call _fnc_lookedAt)) <= AIC_RECON_MAX_AGE}
                || {(_now - (_obj getOrDefault ["unseenSince", _now, true])) > AIC_EST_HALF_LIFE}) then {continue};
            _list pushBack [_x get "id", _x get "pos", (_x get "radius") + AIC_UNSEEN_STANDOFF];
        } forEach _targets;
        _unseen pushBack _list;
    };
    private _to = _target get "pos";
    private _length = (_from distance2D _to) max 1;
    private _dx = ((_to select 0) - (_from select 0)) / _length;
    private _dy = ((_to select 1) - (_from select 1)) / _length;
    ((_unseen select 0) findIf {
        _x params ["_id", "_p", "_off"];
        private _ax = (_p select 0) - (_from select 0);
        private _ay = (_p select 1) - (_from select 1);
        private _along = _ax * _dx + _ay * _dy;
        // (only the nearer one of two holds the other up, or two side by side would wait for each other)
        _id != (_target get "id") && {_along > 0} && {(_from distance2D _p) < _length} && {abs (_ax * _dy - _ay * _dx) < _off}
    }) >= 0
};
private _careful = ([_cmd, "carefulWalkIns"] call AIC_fnc_getSetting) isEqualTo true;
private _walkRound = ([_cmd, "walkRound"] call AIC_fnc_getSetting) isEqualTo true;
private _footWays = createHashMap;
private _heldPlaces = []; // [AIC_fnc_enemyPlaces, their positions], asked for when the first walk-in needs it
private _fnc_walkShut = {
    params ["_info", "_target"];
    if (!_careful || {!(_target getOrDefault ["walkIn", false])} || {(_info get "type") != "INF"}) exitWith {false};
    if (_heldPlaces isEqualTo []) then {
        private _places = [_cmd, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces;
        _heldPlaces append [_places, _places apply {_x select 0}];
    };
    private _held = _heldPlaces select 1;
    private _onWay = (_info get "task") == "ATTACK" && {[_info, _target] call _fnc_onTarget};
    ((_groupData getOrDefault [_info get "hv", createHashMap]) getOrDefault ["walkRound", []]) params [["_token", -1], "", ["_point", []], "", ["_past", []]];
    if (_onWay && {_walkRound} && {_point isNotEqualTo []} && {_past isEqualTo _held}
        && {_token isEqualTo ((_info get "group") getVariable ["AIC_orderToken", 0])}) exitWith {false};
    if (!_onWay && {[_info get "pos", _target] call _fnc_pastUnseen}) exitWith {true};
    private _obj = [_cmd, _target get "id"] call AIC_fnc_getObjective;
    (_obj getOrDefault ["walkShut", []]) params [["_shutAt", -1e6], ["_shutBy", []]];
    private _triedNow = !_onWay && {(_now - _shutAt) < AIC_EST_HALF_LIFE} && {_shutBy isEqualTo _held};
    private _from = _info get "pos";
    private _at = [_target get "id", round ((_from select 0) / AIC_WALKIN_CELL), round ((_from select 1) / AIC_WALKIN_CELL)];
    private _way = _footWays getOrDefault [_at, ""];
    if (_way isEqualTo "") then {
        _way = ([_cmd, _from, _target get "pos", _target get "id", _heldPlaces] call AIC_fnc_footWay) select 0;
        _footWays set [_at, _way];
    };
    private _shut = _way isEqualTo "NONE" || {_way isEqualTo "ROUND" && {!_walkRound || _triedNow}};
    if (_shut && {_onWay} && {count _obj > 0}) then {_obj set ["walkShut", [_now, _held]]};
    _shut
};

// side-effect free estimate of AIC_fnc_canLeaveGarrison (feasibility / candidate lists)
private _fnc_mayLeave = {
    params ["_info", "_target"];
    if ([_info, _target] call _fnc_walkShut) exitWith {false};
    // (every road there leads past the enemy, AIC_fnc_safeRoads)
    if ((_target get "task") == "ATTACK" && {(_target get "id") in (_info get "shut")}) exitWith {false};
    if (_info get "opReserve") exitWith {[_info, _target] call _fnc_opReserveOk};
    // (group variable "AIC_hold": nothing but its own garrison)
    if (_info get "hold") exitWith {(_target get "task") != "ATTACK" && {[_info, _target] call _fnc_isHome}};
    if ((_info get "qrfBase") != "") exitWith {[_info, _target] call _fnc_qrfOk};
    if ((_info get "outpost") isNotEqualTo []) exitWith {[_info, _target] call _fnc_outpostOk};
    private _home = [_info, _target] call _fnc_surplusHome;
    _home == "" || {([_home] call _fnc_homeSpare) >= (_info get "rawPower")}
};

// setting "keepPosts": the squads of one place change places in an order made with _fnc_cost, so that
// those without posts go first and those at its static weapons last (AIC_fnc_postsHeld). Which place gives how
// many squads stays as it is, and so does who is on that target already; who has an order there in the
// queue comes first. A squad still on its way to the place is not compared with those who hold it. With
// _own also the squads of the target's own place (the reserve of an operation that waits there). Each row
// of the order ends with the index into _infos; changed in place
private _fnc_postsLast = {
    params ["_order", "_infos", "_target", ["_own", false, [false]]];
    if (!_keepPosts) exitWith {};
    private _places = createHashMap; // home -> [middle, how far from it its squads can be]
    private _byHome = createHashMap; // home, with launchers or without -> [rows of the order, [what they hold, turn, index]]
    private _armor = (_target getOrDefault ["armorThreat", 0]) > 0;
    {
        // (the other half of the squad taken last stays in front)
        if (_whole && {(_x select 0) == -1}) then {continue};
        private _i = _x select (count _x - 1);
        private _info = _infos select _i;
        if ((_info get "type") != "INF") then {continue};
        private _stays = _own && {_info get "garrisoned"} && {(_info get "home") == (_target get "id")};
        if (!_stays && {[_info, _target] call _fnc_onTarget}) then {continue};
        private _home = if (_stays) then {_info get "home"} else {[_info, _target] call _fnc_surplusHome};
        if (_home == "") then {continue};
        private _place = _places get _home;
        if (isNil "_place") then {
            private _obj = [_cmd, _home] call AIC_fnc_getObjective;
            _place = [_obj getOrDefault ["pos", [0, 0, 0]], (_obj getOrDefault ["radius", 250]) + 200];
            _places set [_home, _place];
        };
        if (((_info get "pos") distance2D (_place select 0)) > (_place select 1)) then {continue};
        // (asked once in a plan)
        if !("held" in _info) then {_info set ["held", [_groupData getOrDefault [_info get "hv", createHashMap]] call AIC_fnc_postsHeld]};
        // (a full squad does not change places with half of one, setting "wholeSquads": that one goes last for an attack)
        private _half = (_target getOrDefault ["task", ""]) == "ATTACK" && {_info getOrDefault ["half", false]};
        private _e = _byHome getOrDefault [[_home, _armor && {(_info get "antiArmor") > 0}, _half], [[], []], true];
        (_e select 0) pushBack _forEachIndex;
        (_e select 1) pushBack [if (!_stays && {[_info, _target] call _fnc_onTargetQ}) then {-1} else {_info get "held"}, _forEachIndex, _i];
    } forEach _order;
    {
        _y params ["_rows", "_squads"];
        _squads sort true;
        {
            private _row = _order select _x;
            _row set [count _row - 1, (_squads select _forEachIndex) select 2];
        } forEach _rows;
    } forEach _byHome;
    // (setting "wholeSquads": the other half of a squad comes right behind it, wherever the change has put it)
    if (_whole) then {
        private _i = 0;
        while {_i < count _order - 1} do {
            private _row = _order select _i;
            private _info = _infos select (_row select (count _row - 1));
            private _to = _i + 1;
            if ((_info get "team") > 0 && {count (_byTeam getOrDefault [_info get "team", []]) > 1}) then {
                for "_j" from _i + 1 to count _order - 1 do {
                    _row = _order select _j;
                    if ([_info, _infos select (_row select (count _row - 1))] call _fnc_together) then {
                        if (_j > _to) then {_order deleteAt _j; _order insert [_to, [_row]]};
                        _to = _to + 1;
                    };
                };
            };
            _i = _to;
        };
    };
};

// commit-time check: asks AIC_fnc_canLeaveGarrison (reserves the surplus)
private _fnc_takeFromGarrison = {
    params ["_info", "_target"];
    if (_info get "hold") exitWith {(_target get "task") != "ATTACK" && {[_info, _target] call _fnc_isHome}};
    if (_info get "opReserve") exitWith {[_info, _target] call _fnc_opReserveOk};
    if ((_info get "qrfBase") != "") exitWith {[_info, _target] call _fnc_qrfOk};
    if ((_info get "outpost") isNotEqualTo []) exitWith {[_info, _target] call _fnc_outpostOk};
    if (!_manageGarrisons || {!(_info get "garrisoned")}) exitWith {true};
    if ([_info, _target] call _fnc_isHome) exitWith {true};
    private _resHome = [_info, _target] call _fnc_surplusHome;
    if !(([_cmd, _info get "group"] call AIC_fnc_canLeaveGarrison) isEqualTo true) exitWith {false};
    if (_resHome != "") then {
        private _rel = (_garrisons getOrDefault [_resHome, createHashMap]) getOrDefault ["released", createHashMap];
        if (_rel isEqualType createHashMap) then {
            _releasedPower set [_resHome, (_releasedPower getOrDefault [_resHome, 0]) + (_rel getOrDefault [_info get "hv", 0])];
        };
    };
    true
};

// what these groups can bring to an attack together (a garrison spares no more
// than its surplus, however many of its groups could go one by one)
private _fnc_freePower = {
    params ["_target", "_infos"];
    private _sum = 0;
    private _perHome = createHashMap;
    {
        if (!(_x get "shaky") && {[_x, _target] call _fnc_mayLeave}) then {
            private _eff = (_x get "power") * ([_x get "type", "ATTACK", _target get "urban"] call _fnc_suit);
            private _home = [_x, _target] call _fnc_surplusHome;
            if (_home == "") then {_sum = _sum + _eff} else {_perHome set [_home, (_perHome getOrDefault [_home, 0]) + _eff]};
        };
    } forEach _infos;
    {_sum = _sum + (_y min (([_x] call _fnc_homeSpare) max 0))} forEach _perHome;
    _sum
};

// a place lost lately that is not attacked because there is too little for it: one line for
// each loss, so that the log tells why no counter-attack came. The operation does not wait for
// it then ("tooWeak", AIC_fnc_operationCycle)
private _fnc_tooWeak = {
    params ["_target", "_free"];
    if ((_target get "task") != "ATTACK") exitWith {};
    private _obj = [_cmd, _target get "id"] call AIC_fnc_getObjective;
    private _lost = _obj getOrDefault ["lostTime", -1e6];
    if ((_now - _lost) < AIC_LOST_TO_TIME) then {_obj set ["tooWeak", true]};
    if ((_now - _lost) > AIC_LOST_LATELY || {(_obj getOrDefault ["weakSaid", -1]) isEqualTo _lost}) exitWith {};
    _obj set ["weakSaid", _lost];
    ["%1 plan: no counter-attack on '%2' yet, too weak: %3 of %4 power free, %5 of the enemy thought to be there, lost %6 s ago", [
        _side, _target get "id", round _free, round (_target get "required"), round (_target getOrDefault ["threat", 0]), round (_now - _lost)
    ]] call AIC_fnc_log;
};

// those who follow an attack that set out as one force come in waves, not one
// squad after the other: each of them would keep its assault waiting. Not once
// it goes in, nor when it is too weak and waits for help
private _fnc_waveWaits = {
    params ["_target", "_infos"];
    private _left = _op getOrDefault ["left", -1];
    if (_left < 0 || {_left >= _now} || {(_target get "id") != _opMain}) exitWith {false};
    private _assault = _liveAssaults getOrDefault [_opMain, createHashMap];
    if ((_assault getOrDefault ["state", "STAGE"]) != "STAGE" || {(_assault getOrDefault ["weakSince", -1]) >= 0}) exitWith {false};
    if ((_now - (_op getOrDefault ["wave", _left])) >= AIC_NEXT_GATHER) exitWith {false};
    ([_target, _infos select {!([_x, _target] call _fnc_onTarget)}] call _fnc_freePower) < (AIC_NEXT_WAVE * (_target get "committed"))
};

// ---------------------------------------------------------------------------
// 1. Retreat damaged groups (extracted to AIC_fnc_allocateRetreats)
// ---------------------------------------------------------------------------
[_cmd, _groups, _groupData, _objectives, _threatCentres, _hq, _hqObjId, _hqOwned, _ownBasePositions, _retreatThreshold, _logisticsTasks, _plan, _handled] call AIC_fnc_allocateRetreats;

// ---------------------------------------------------------------------------
// 2. Pool of manoeuvre groups
// ---------------------------------------------------------------------------
private _available = [_cmd, [], true] call AIC_fnc_availableGroups;
if (isNil "_available" || {!(_available isEqualType [])}) then {_available = []};

private _whole = ([_cmd, "wholeSquads"] call AIC_fnc_getSetting) isEqualTo true;
private _pool = []; // array of info hashmaps
private _poolByObj = createHashMap; // objective id -> array of info hashmaps
private _hasReconPool = false;
{
    private _grp = _x;
    if (isNull _grp) then {continue};
    private _hv = hashValue _grp;
    if (_hv in _handled) then {continue};
    private _rec = _groupData getOrDefault [_hv, createHashMap];
    if (count _rec == 0) then {continue};
    private _type = _rec getOrDefault ["type", "INF"];
    if (_type in ["HELI", "PLANE", "NAVAL", "STATIC", "ARTY"]) then {continue};
    private _task = _rec getOrDefault ["task", "IDLE"];
    if (_task in ["SUPPORT", "RETREAT", "RECON"]) then {continue};
    if (_task in _logisticsTasks) then {continue};

    private _power = _rec getOrDefault ["power", 0];
    if !(_power isEqualType 0) then {_power = 0};
    private _home = _rec getOrDefault ["home", ""];
    if !(_home isEqualType "") then {_home = ""};
    // settled in (or heading to) a garrison the garrison system manages
    // (not one that is fit again at its rally spot: AIC_fnc_backToFight)
    private _garrisoned = _manageGarrisons && {_home != ""} && {_home in _garrisons} && {!("recover" in _rec)}
        && {_task in ["DEFEND", "PATROL", "IDLE"]};
    private _taskPos = _rec getOrDefault ["taskPos", []];
    if !(_taskPos isEqualType []) then {_taskPos = []};
    private _recObj = _rec getOrDefault ["objective", ""];
    if !(_recObj isEqualType "") then {_recObj = ""};
    private _taskTime = _rec getOrDefault ["taskTime", -1e6];
    if !(_taskTime isEqualType 0) then {_taskTime = -1e6};
    // holding the post the mission maker placed it on (AIC_fnc_garrisonCycle)
    private _outpost = _rec getOrDefault ["outpost", []];
    if (!(_outpost isEqualType []) || {count _outpost < 2} || {_home != ""}) then {_outpost = []};
    // shaken (AIC_fnc_updateGroups): no new attack
    private _morale = _rec getOrDefault ["morale", 1];
    if !(_morale isEqualType 0) then {_morale = 1};
    // a base's quick-reaction force (AIC_fnc_garrisonCycle), while it holds the base
    private _qrfBase = "";
    private _qrfPos = [];
    if (_useQRF && {(_rec getOrDefault ["role", ""]) isEqualTo "QRF"}) then {
        private _base = [_cmd, _rec getOrDefault ["qrfBase", ""]] call AIC_fnc_getObjective;
        private _bPos = _base getOrDefault ["pos", []];
        if ((_base getOrDefault ["owner", sideUnknown]) isEqualTo _side && {_bPos isEqualType []} && {count _bPos >= 2}) then {
            _qrfBase = _base get "id";
            _qrfPos = [_bPos select 0, _bPos select 1, 0];
        };
    };

    // an order to a target still on its way (AIC_fnc_queueOrder): the group
    // is already promised to that target
    private _qTask = "";
    private _qObj = "";
    private _qPos = [];
    private _q = _queuedMap getOrDefault [_hv, []];
    if (count _q >= 5 && {(_q select 2) in ["ATTACK", "REINFORCE", "DEFEND"]}
        && {(_q select 3) isEqualType []} && {(_q select 4) isEqualType ""}) then {
        _qTask = _q select 2;
        _qPos = _q select 3;
        _qObj = _q select 4;
    };

    // (nor one that has a vehicle to be repaired first: AIC_fnc_repairFirst)
    private _shaky = (_useMorale && {_morale < AIC_MORALE_SHAKY}) || {_qTask isNotEqualTo "ATTACK" && {[_cmd, _rec] call AIC_fnc_repairFirst}};
    private _antiArmor = _rec getOrDefault ["antiArmor", 0];
    if (!(_antiArmor isEqualType 0) || {_antiArmor < 0}) then {_antiArmor = 0};
    if (_type in ["MOTOR", "INF"] && {!_shaky} && {_task in ["IDLE", "PATROL", "DEFEND"]}) then {
        _hasReconPool = true;
    };

    // (attacks it has no safe road to, AIC_fnc_safeRoads. The reserve is sent
    // to one of them: it stays behind, free for something else)
    private _shut = [_cmd, _rec] call AIC_fnc_roadShut;
    // (nor to the assault it broke in, as long as that one goes on: AIC_fnc_backToFight)
    {
        _x params ["_id", "_assault"];
        private _live = _liveAssaults getOrDefault [_id, createHashMap];
        // ("was": its keys before the force chose another assembly area, AIC_fnc_assaultCycle)
        if (_assault isNotEqualTo "" && {_assault in ([_live getOrDefault ["key", ""]] + (_live getOrDefault ["was", []]))}) then {_shut pushBackUnique _id};
    } forEach (((_rec getOrDefault ["recover", createHashMap]) getOrDefault ["from", []]) + (_rec getOrDefault ["brokeIn", []]));
    if (_opTo in _shut) then {_rec deleteAt "opReserve"};

    private _info = createHashMapFromArray [
        ["group", _grp],
        ["hv", _hv],
        ["type", _type],
        ["power", _power max 0.5],
        ["rawPower", _power max 0],
        ["antiArmor", _antiArmor],
        ["home", _home],
        ["garrisoned", _garrisoned],
        ["pos", getPosATL ([_grp] call AIC_fnc_groupLeader)],
        ["task", _task],
        ["objective", _recObj],
        ["taskPos", _taskPos],
        ["taskTime", _taskTime],
        ["outpost", _outpost],
        ["hold", (_grp getVariable ["AIC_hold", false]) isEqualTo true],
        ["shaky", _shaky],
        ["shut", _shut],
        ["team", if (_whole && {_type isEqualTo "INF"}) then {_rec getOrDefault ["teamId", 0]} else {0}],
        ["men", if (_whole && {_type isEqualTo "INF"}) then {[_rec] call AIC_fnc_squadSize} else {0}],
        ["shrunk", "lastSplit" in _rec || {(_rec getOrDefault ["initialSize", 0]) > AIC_HALF_SQUAD}],
        ["opReserve", (_rec getOrDefault ["opReserve", false]) isEqualTo true],
        ["qrfBase", _qrfBase],
        ["qrfPos", _qrfPos],
        ["qTask", _qTask],
        ["qObj", _qObj],
        ["qPos", _qPos]
    ];
    // told to hold, and no garrison system that keeps it there: it defends where
    // it stands, no reserve, patrol or reinforcement
    if (!_manageGarrisons && {_info get "hold"}) then {
        private _keeps = _task isEqualTo "DEFEND" && {_recObj isEqualTo ""} && {count _taskPos >= 2};
        private _post = [_cmd, _grp, _rec] call AIC_fnc_holdPost;
        if (_post isEqualTo []) then {_post = [_info get "pos", _taskPos] select _keeps};
        [_grp, "DEFEND", _post, ""] call _fnc_assign;
        continue;
    };
    _pool pushBack _info;
    private _bucket = _poolByObj get _recObj;
    if (isNil "_bucket") then {
        _poolByObj set [_recObj, [_info]];
    } else {
        _bucket pushBack _info;
    };
} forEach _available;

private _poolPower = 0;
{_poolPower = _poolPower + (_x get "power")} forEach _pool;

// a weak squad ("half", setting "wholeSquads"): few men on foot, those of its other teams near by
// counted, and more of them once
if (_whole) then {
    {
        if ((_x get "team") > 0) then {(_byTeam getOrDefault [_x get "team", [], true]) pushBack _x};
    } forEach _pool;
    {
        private _men = _x get "men";
        {_men = _men + (_x get "men")} forEach ([_x] call _fnc_mates);
        _x set ["half", (_x get "men") > 0 && {_men <= AIC_HALF_SQUAD} && {_x get "shrunk"}];
    } forEach _pool;
};

private _fnc_remaining = {
    _pool select {!((_x get "hv") in _handled)}
};

// ---------------------------------------------------------------------------
// Reconnaissance in progress: objective id -> true while a scout is on it
// (record task RECON) or its RECON order still waits in the order queue
// ---------------------------------------------------------------------------
private _reconBusy = createHashMap;
private _reconNew = 0;
if (_useRecon) then {
    {
        private _rec = _y;
        if (_rec isEqualType createHashMap && {(_rec getOrDefault ["task", ""]) isEqualTo "RECON"}) then {
            private _g = _rec getOrDefault ["group", grpNull];
            if (_g isEqualType grpNull && {!isNull _g} && {({alive _x} count (units _g)) > 0}) then {
                _reconBusy set [_rec getOrDefault ["objective", ""], true];
            };
        };
    } forEach _groupData;
    {
        private _qe = _y;
        if ((_qe select 2) isEqualTo "RECON") then {
            _qe params ["", "_g", "", "_qPos", "_qObj"];
            private _hv = _x;
            // the queued scout is planned on the same job again (the queued
            // order keeps its due time); it is out of the pool for the rest
            private _qRec = if (_qObj isEqualType "") then {[_cmd, _qObj] call AIC_fnc_getObjective} else {createHashMap};
            if (!(_hv in _handled) && {count _qRec > 0}
                && {!((_qRec getOrDefault ["owner", sideUnknown]) isEqualTo _side)}
                && {(_pool findIf {(_x get "hv") == _hv}) >= 0}) then {
                [_g, "RECON", _qPos, _qObj] call _fnc_assign;
                _reconBusy set [_qObj, true];
            };
        };
    } forEach _queuedMap;
    // a scout that is gone: killed on the job (nothing but its death came
    // back: the place counts as scouted, "reconContacts" -1, so the next
    // scout is not sent into the same fire at once) or taken off the job
    {
        private _obj = _x;
        private _hv = _obj getOrDefault ["reconGroup", ""];
        if (!(_hv isEqualType "") || {_hv == ""}) then {continue};
        private _sRec = _groupData getOrDefault [_hv, createHashMap];
        private _sGrp = _sRec getOrDefault ["group", grpNull];
        private _alive = _sGrp isEqualType grpNull && {!isNull _sGrp} && {({alive _x} count (units _sGrp)) > 0}
            && {!((_sRec getOrDefault ["removed", false]) isEqualTo true)};
        if (!_alive) then {
            _obj set ["reconGroup", ""];
            _obj set ["reconTime", _now];
            _obj set ["reconContacts", -1];
            continue;
        };
        private _oid = _obj getOrDefault ["id", ""];
        private _qe = _queuedMap getOrDefault [_hv, []];
        private _onJob = (
            (_sRec getOrDefault ["task", ""]) isEqualTo "RECON"
            && {(_sRec getOrDefault ["objective", ""]) isEqualTo _oid}
        ) || {
            (_qe param [2, ""]) isEqualTo "RECON"
            && {(_qe param [4, ""]) isEqualTo _oid}
        };
        if (!_onJob) then {_obj set ["reconGroup", ""]};
    } forEach _objectives;
};

// last time anyone looked at the objective: an own leader close by
// ("ownerTime"), a recon ("reconTime"), contacts a scout reported
// ("reconSeen"), or a contact of ours seen around it (knownEnemies "lastSeen")
private _enemies = _cmd getOrDefault ["knownEnemies", []];
if !(_enemies isEqualType []) then {_enemies = []};
_enemies = _enemies select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["pos", []]) isEqualType []}
    && {count (_x getOrDefault ["pos", []]) >= 2}
};
private _lookedAtCache = createHashMap;
private _fnc_lookedAt = {
    params ["_obj"];
    private _oid = _obj getOrDefault ["id", ""];
    if (_oid isEqualType "" && {_oid != ""} && {_oid in _lookedAtCache}) exitWith {_lookedAtCache get _oid};
    private _t = -1e6;
    {
        private _v = _obj getOrDefault [_x, -1e6];
        if (_v isEqualType 0) then {_t = _t max _v};
    } forEach ["ownerTime", "reconTime", "reconSeen"];
    private _p = _obj getOrDefault ["pos", []];
    private _r = _obj getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then {_r = 300};
    if (count _p >= 2 && {_enemies isNotEqualTo []}) then {
        private _range = _r + AIC_OBJ_THREAT_RANGE;
        {
            private _seen = _x getOrDefault ["lastSeen", -1e6];
            if (_seen isEqualType 0 && {_seen > _t} && {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _p) <= _range}) then {
                _t = _seen;
            };
        } forEach _enemies;
    };
    if (_oid isEqualType "" && {_oid != ""}) then {_lookedAtCache set [_oid, _t]};
    _t
};

// does a new attack on this target wait for a recon first? (under the Jev
// hold "intel too old" any objective does, whatever its priority). _look: would a scout be
// of use, though the attack does not wait for him (a base just lost)?
private _fnc_needsRecon = {
    params ["_target", ["_look", false]];
    if (!_useRecon || {(_target get "id") == ""}) exitWith {false};
    private _obj = [_cmd, _target get "id"] call AIC_fnc_getObjective;
    if (count _obj == 0) exitWith {false};
    private _priority = _obj getOrDefault ["priority", 1];
    if !(_priority isEqualType 0) then {_priority = 1};
    // (a place lost lately, setting "carefulCounters": whatever its priority, and what the men
    // who were driven out saw is no report; until then AIC_fnc_lostTo says who holds it)
    private _lostAt = _obj getOrDefault ["lostTime", -1e6];
    private _justLost = (_now - _lostAt) < AIC_LOST_TO_TIME && {(_obj getOrDefault ["reconTime", -1e6]) < _lostAt}
        && {([_cmd, "carefulCounters"] call AIC_fnc_getSetting) isEqualTo true};
    // (a base cannot wait: an enemy seen in it lately is report enough, and nobody waits long for a scout)
    private _baseWait = [];
    private _seenThere = false;
    if (_justLost && {(_obj getOrDefault ["source", ""]) isEqualTo "BASE" || {(_obj getOrDefault ["isBase", false]) isEqualTo true}}) then {
        _baseWait = _obj getOrDefault ["scoutWait", []];
        if ((_baseWait param [0, -1]) isNotEqualTo _lostAt) then {_baseWait = [_lostAt, _now + AIC_LOST_BASE_WAIT]};
        private _bPos = _obj getOrDefault ["pos", []];
        private _bR = _obj getOrDefault ["radius", 300];
        if !(_bR isEqualType 0) then {_bR = 300};
        _seenThere = count _bPos >= 2 && {(_enemies findIf {
            private _seen = _x getOrDefault ["lastSeen", -1e6];
            _seen isEqualType 0 && {(_now - _seen) <= AIC_LOST_BASE_SEEN} && {!((_x getOrDefault ["airborne", false]) isEqualTo true)}
                && {((_x get "pos") distance2D _bPos) <= _bR}
        }) >= 0};
        if (_seenThere) then {_baseWait set [1, (_baseWait select 1) min _now]};
        _obj set ["scoutWait", _baseWait];
    };
    if (!_look && {_baseWait isNotEqualTo []} && {_now >= (_baseWait select 1)} && {_seenThere || {_holdReason != _intelHoldText}}) exitWith {false};
    if (_priority < AIC_RECON_MIN_PRIORITY && {!_justLost} && {_holdReason != _intelHoldText}) exitWith {false};
    // no scout got there AIC_RECON_MAX_FAILS times (AIC_fnc_monitorOrders):
    // not scouted again for AIC_RECON_MAX_AGE / 2 s after the last timeout
    private _failAt = _obj getOrDefault ["reconFailTime", -1e6];
    if (_failAt isEqualType 0 && {(_now - _failAt) <= (AIC_RECON_MAX_AGE / 2)}) exitWith {false};
    _justLost || {(_now - ([_obj] call _fnc_lookedAt)) > AIC_RECON_MAX_AGE}
};

// the scout: the cheapest group that may go (within AIC_RECON_SCOUT_RANGE,
// server-local before HC, MOTOR first, then INF; lowest power, then nearest);
// a garrison is asked only for the one it is given
private _fnc_reconScout = {
    params ["_target"];
    private _order = [];
    {
        private _info = _x;
        if !((_info get "hv") in _handled) then {
            private _type = _info get "type";
            if (_type in ["MOTOR", "INF"]
                && {!(_info get "shaky")}
                && {(_info get "task") in ["IDLE", "PATROL", "DEFEND"]}
                && {[_info, _target] call _fnc_mayLeave}) then {
                private _d = (_info get "pos") distance2D (_target get "pos");
                private _sGrp = _info get "group";
                private _isRemote = !local _sGrp || { (_sGrp getVariable ["AIC_hc", []]) isNotEqualTo [] };
                _order pushBack [
                    // close scouts first: a far one on foot takes too long
                    (parseNumber (_d > AIC_RECON_SCOUT_RANGE)),
                    // prefer server-local scouts so gatherIntel keeps recon-objective priority
                    (parseNumber _isRemote),
                    (parseNumber (_type == "INF")),
                    _info get "rawPower",
                    _d,
                    _forEachIndex
                ];
            };
        };
    } forEach _pool;
    _order sort true;
    private _scout = objNull;
    {
        private _info = _pool select (_x select 5);
        if ([_info, _target] call _fnc_takeFromGarrison) exitWith {_scout = _info};
    } forEach _order;
    _scout
};

// sends one: "sent", "wait" (one is on his way, or as many as allowed are out),
// "" (nobody to send)
private _fnc_sendScout = {
    params ["_target"];
    private _sid = _target get "id";
    if (_sid in _reconBusy) exitWith {"wait"};
    if (_reconNew >= AIC_RECON_MAX_JOBS) exitWith {"wait"};
    if (!_hasReconPool) exitWith {""};
    private _scout = [_target] call _fnc_reconScout;
    if (_scout isEqualType objNull) exitWith {""};
    [_scout get "group", "RECON", _target get "pos", _sid] call _fnc_assign;
    ([_cmd, _sid] call AIC_fnc_getObjective) set ["reconGroup", _scout get "hv"];
    _reconBusy set [_sid, true];
    _reconNew = _reconNew + 1;
    "sent"
};

// a long way for most of those who are free: they set out at once
private _fnc_marchNow = {
    params ["_target"];
    if (!_marchEarly) exitWith {false};
    private _free = call _fnc_remaining;
    private _tPos = _target get "pos";
    (2 * ({((_x get "pos") distance2D _tPos) > AIC_MARCH_EARLY_MIN} count _free)) > (count _free)
};

// ---------------------------------------------------------------------------
// 3. Build targets (extracted to AIC_fnc_buildTargets)
// ---------------------------------------------------------------------------
([_cmd, _objectives, _threats, _threatSig, _liveAssaults, _hq, _hqObjId, _hqOwned, _stance, _ownPower, _perPriority] call AIC_fnc_buildTargets) params ["_targets", "_hqThreat", "_threatAtObj"];

// groups riding a transport count toward the target of their final order
{
    private _rec = _y;
    call {
        if !(_rec isEqualType createHashMap) exitWith {};
        if ((_rec getOrDefault ["task", ""]) != "TRANSPORTED") exitWith {};
        private _grp = _rec getOrDefault ["group", grpNull];
        if (!(_grp isEqualType grpNull) || {isNull _grp}) exitWith {};
        if (({alive _x} count (units _grp)) == 0) exitWith {};
        private _final = _rec getOrDefault ["final", createHashMap];
        if (!(_final isEqualType createHashMap) || {count _final == 0}) exitWith {};
        private _fTask = _final getOrDefault ["task", ""];
        private _fObj = _final getOrDefault ["objective", ""];
        private _fPos = _final getOrDefault ["pos", []];
        if (!(_fTask isEqualType "") || {!(_fObj isEqualType "")}) exitWith {};
        if (!(_fPos isEqualType []) || {count _fPos < 2}) exitWith {};
        private _ti = _targets findIf {
            [_fTask, _x get "task"] call _fnc_taskFits
            && {
                private _tid = _x get "id";
                if (_tid != "" && {(_x getOrDefault ["kind", ""]) == "HQ"} && {_fObj == ""}) then {
                    (_fPos distance2D (_x get "pos")) < AIC_REISSUE_TOL_MOVING
                } else {
                    if (_tid != "") then {
                        _fObj == _tid
                    } else {
                        _fObj == "" && {(_fPos distance2D (_x get "pos")) < AIC_REISSUE_TOL_MOVING}
                    }
                }
            }
        };
        if (_ti < 0) exitWith {};
        private _target = _targets select _ti;
        private _power = _rec getOrDefault ["power", 0];
        if !(_power isEqualType 0) then {_power = 0};
        private _eff = (_power max 0.5) * ([_rec getOrDefault ["type", "INF"], _target get "task", _target get "urban"] call _fnc_suit);
        _target set ["committed", (_target get "committed") + _eff];
        _target set ["riders", (_target getOrDefault ["riders", 0]) + 1];
    };
} forEach _groupData;
// and so does help that gathers outside a place of ours that is fought over
// (AIC_fnc_helpCycle): nobody else is sent in its stead
{
    private _for = if (_y isEqualType createHashMap) then {_y getOrDefault ["helpFor", ""]} else {""};
    if (_for isEqualTo "") then {continue};
    private _ti = _targets findIf {(_x get "id") isEqualTo _for && {(_x get "task") isEqualTo "DEFEND"}};
    if (_ti < 0) then {continue};
    private _target = _targets select _ti;
    private _eff = (_y getOrDefault ["power", 0]) * ([_y getOrDefault ["type", "INF"], "DEFEND", _target get "urban"] call _fnc_suit);
    _target set ["committed", (_target get "committed") + _eff];
} forEach _groupData;

// ---------------------------------------------------------------------------
// 4. Reserve location (HQ or most threatened own objective)
// ---------------------------------------------------------------------------
private _reservePos = _hq;
private _reserveId = if (_hqOwned) then {_hqObjId} else {""};
private _reserveRadius = 200;
private _reserveThreat = if (_hqOwned) then {_hqThreat} else {-1};
if (!_manageGarrisons) then {
    {
        if ((_x getOrDefault ["owner", sideUnknown]) isEqualTo _side) then {
            private _id = _x getOrDefault ["id", ""];
            private _r = _x getOrDefault ["radius", 300];
            if (!(_r isEqualType 0) || {_r <= 0}) then {_r = 300};
            private _t = if (_id isEqualType "" && {_id != ""} && {_id in _threatAtObj}) then {
                _threatAtObj get _id
            } else {
                [_x get "pos", _r + AIC_OBJ_THREAT_RANGE] call _fnc_threatAt
            };
            if (_t > _reserveThreat && {_id isEqualType ""} && {_id != ""}) then {
                _reserveThreat = _t;
                _reservePos = _x get "pos";
                _reserveId = _id;
                _reserveRadius = _r;
            };
        };
    } forEach _objectives;
};
private _hasReserveLoc = _hqOwned || {_reserveId != ""};
if (_reserveThreat < 0) then {_reserveThreat = 0};

// same shape as the planner targets (_fnc_newTarget), so every helper can read it
private _reserveTarget = createHashMapFromArray [
    ["id", _reserveId], ["name", "reserve"], ["pos", _reservePos], ["task", "DEFEND"], ["urban", false],
    ["radius", _reserveRadius], ["kind", ["OBJ", "HQ"] select (_reserveId == "" || {_reserveId == _hqObjId})],
    ["members", []], ["committed", 0], ["threat", _reserveThreat]
];

private _ratio = _reserveRatio * (switch (_stance) do {
    case "OFFENSIVE": {0.75};
    case "DEFENSIVE": {1.5};
    default {1};
});
_ratio = _ratio min 0.6;
// with garrisons on, BASE_HQ's garrison replaces the HQ reserve
private _reserveNeed = if (_manageGarrisons) then {0} else {_poolPower * _ratio};
private _formReserve = !_manageGarrisons && {_hasReserveLoc} && {_reserveNeed > 0} && {(count _pool >= 3) || {_stance == "DEFENSIVE" && {count _pool >= 1}}};
private _reservePower = 0;

// 4a. stable reserve
if (_formReserve) then {
    {
        if (_reservePower >= _reserveNeed) exitWith {};
        private _info = _x;
        if ((_info get "hv") in _handled) then {continue};
        // an order still on its way is the group's job (step 5 keeps it)
        if ((_info get "qTask") != "") then {continue};
        if ((_info get "task") == "DEFEND"
            && {(_now - (_info get "taskTime")) < _stableWindow}
            && {[_info, _reserveTarget] call _fnc_onTarget}) then {
            [_info get "group", "DEFEND", _reservePos, _reserveId] call _fnc_assign;
            _reservePower = _reservePower + (_info get "power");
        };
    } forEach _pool;
};

// ---------------------------------------------------------------------------
// 5. Stable target assignments
// ---------------------------------------------------------------------------
{
    private _info = _x;
    if ((_info get "hv") in _handled) then {continue};
    // an order still on its way counts as the group's job (it is fresh)
    private _queued = (_info get "qTask") != "";
    private _recTask = [_info get "task", _info get "qTask"] select _queued;
    if !(_recTask in ["ATTACK", "DEFEND", "REINFORCE"]) then {continue};
    // members of an assault under way stay with it, whatever the age of
    // their order (they may wait at the assembly area for a long time)
    private _inAssault = !_queued && {_recTask == "ATTACK"} && {(_info get "objective") in _liveAssaults};
    if (!_queued && {!_inAssault} && {(_now - (_info get "taskTime")) >= _stableWindow}) then {continue};

    private _ti = _targets findIf {
        [_recTask, _x get "task"] call _fnc_taskFits
        && {[[_info, _x] call _fnc_onTarget, [_info, _x] call _fnc_onTargetQ] select _queued}
    };
    if (_ti < 0) then {continue};
    private _target = _targets select _ti;
    // nobody goes on alone to a place thought empty when the way there has closed since
    if ([_info, _target] call _fnc_walkShut) then {continue};

    private _eff = (_info get "power") * ([_info get "type", _target get "task", _target get "urban"] call _fnc_suit);
    _target set ["committed", (_target get "committed") + _eff];
    _target set ["antiArmor", (_target getOrDefault ["antiArmor", 0]) + (_info getOrDefault ["antiArmor", 0])];
    // [info, task, queued, effective power]
    (_target get "members") pushBack [_info, _recTask, _queued, _eff];
    _handled set [_info get "hv", true];
} forEach _pool;

// ---------------------------------------------------------------------------
// 6. Fill the reserve
// ---------------------------------------------------------------------------
if (_formReserve) then {
    private _guard = 0;
    while {_reservePower < _reserveNeed && {_guard < 200}} do {
        _guard = _guard + 1;
        private _cands = call _fnc_remaining;
        if (_cands isEqualTo []) exitWith {};
        // never put the very last free group into the reserve outside DEFENSIVE
        if (_stance != "DEFENSIVE" && {count _cands <= 1} && {_reservePower > 0}) exitWith {};

        private _left = _reserveNeed - _reservePower;
        private _best = objNull;
        private _bestKey = 1e12;
        {
            private _info = _x;
            private _overshoot = if ((_info get "power") > (_left * 1.5) max 2) then {1} else {0};
            private _key = _overshoot * 1e9 + ([_info, _reserveTarget] call _fnc_cost);
            if (_key < _bestKey) then {_bestKey = _key; _best = _info};
        } forEach _cands;
        if (_best isEqualType objNull) exitWith {};

        [_best get "group", "DEFEND", _reservePos, _reserveId] call _fnc_assign;
        _reservePower = _reservePower + (_best get "power");
    };

    // reserve sitting on a DEFEND target counts toward it
    private _ri = _targets findIf {
        (_x get "task") == "DEFEND"
        && {(_x get "id") == _reserveId || {_reserveId == "" && {(_x get "kind") == "HQ"}}}
        && {((_x get "pos") distance2D _reservePos) < 50}
    };
    if (_ri >= 0) then {
        private _rt = _targets select _ri;
        _rt set ["committed", (_rt get "committed") + _reservePower * 1.1];
    };
};

// ---------------------------------------------------------------------------
// 7. Greedy staffing
// ---------------------------------------------------------------------------
// few attacks, each heavy: the pool is concentrated on the best targets
private _attackCap = switch (_stance) do {
    case "OFFENSIVE": {AIC_ATTACKS_OFFENSIVE};
    case "BALANCED": {AIC_ATTACKS_BALANCED};
    default {1};
};
// the attack force: what the garrisons and the reserve do not keep back. A
// large one attacks more places at once
private _aggression = (([_cmd, "aggression"] call AIC_fnc_getSetting) max 0) min 1;
private _attackForce = 0;
if (_stance != "DEFENSIVE") then {
    private _riding = 0;
    {
        if (_y isEqualType createHashMap && {(_y getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}) then {
            private _p = _y getOrDefault ["power", 0];
            if (_p isEqualType 0) then {_riding = _riding + _p};
        };
    } forEach _groupData;
    private _keep = if (_manageGarrisons) then {
        AIC_KEEP_SHARE_LOW + (AIC_KEEP_SHARE_HIGH - AIC_KEEP_SHARE_LOW) * _aggression
    } else {_ratio};
    private _kept = (_poolPower + _riding) * _keep;
    // (what no place wants as garrison need not stand about; more is kept where the enemy
    // threatens a place: it wants more then)
    if (_manageGarrisons && {([_cmd, "spareTroopsAttack"] call AIC_fnc_getSetting) isEqualTo true}) then {
        // (the most of the last minutes: who has left does not come back when the enemy shows up again)
        private _most = _cmd getOrDefault ["wantsMost", createHashMap, true];
        {
            if !(_y isEqualType createHashMap) then {continue};
            private _want = (_y getOrDefault ["desired", 0]) max 0;
            (_most getOrDefault [_x, [0, -1e6]]) params ["_high", "_at"];
            private _given = (([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["givenUntil", -1]) > time;
            if (_given || {_want >= _high} || {(time - _at) > AIC_SPARE_MEMORY}) then {_most set [_x, [_want, time]]};
        } forEach _garrisons;
        private _wanted = 0;
        {
            // (a place that is fought over has no owner and no garrison entry: it wants what it wanted)
            private _obj = [_cmd, _x] call AIC_fnc_getObjective;
            if (_x in _garrisons || {
                (_obj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side} && {(_obj getOrDefault ["givenUntil", -1]) <= time}
            }) then {_wanted = _wanted + ((_most get _x) select 0)} else {_most deleteAt _x};
        } forEach (keys _most);
        private _least = AIC_SPARE_LEAST_LOW + (AIC_SPARE_LEAST_HIGH - AIC_SPARE_LEAST_LOW) * _aggression;
        _kept = (_kept * _least) max (_kept min (_wanted * (AIC_SPARE_CAUTION - _aggression)));
    };
    _attackForce = _poolPower + _riding - _kept;
    _attackCap = _attackCap max ((floor (_attackForce / AIC_ATTACK_FORCE_PER)) min AIC_ATTACKS_MAX);
};
// places nobody holds do not use up an attack: a squad each (target "walkIn")
private _walkCap = (1 + floor (_attackForce / AIC_WALKIN_PER)) min AIC_WALKINS_MAX;
private _walks = 0;
private _attacksStaffed = 0;
private _staffedAttackTargets = [];
private _riddenTo = []; // attacks all of whose groups are still on a ride, or wait for it
private _forMain = 0; // power the operation's main attack wants while it waits for its scout, or for men
private _mainShort = false; // for men
// a small army whose main attack has too few, but would have enough with everybody: nobody is
// sent anywhere else (one by one they were gone, and it never had its men), and after a while
// the bases give theirs (AIC_fnc_garrisonStatus). Not while the enemy known is half as strong as
// we are. (Called in the loop over the targets, for the one at hand)
private _fnc_lacksMen = {
    if (_ownPower > AIC_SMALL_ARMY || {_stance == "DEFENSIVE"}) exitWith {};
    private _all = 0;
    {
        if (_x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]}
            && {!((_x getOrDefault ["transportOnly", false]) isEqualTo true)} && {(_x getOrDefault ["brokenUntil", -1]) <= _now}
            && {count (_x getOrDefault ["recover", createHashMap]) == 0}) then {_all = _all + (_x getOrDefault ["power", 0])};
    } forEach (values _groupData);
    private _known = 0;
    {_known = _known + (_x getOrDefault ["power", 0])} forEach _threats;
    if (_all < _required || {_known >= 0.5 * _all}) exitWith {};
    _forMain = _required - _committed;
    _mainShort = true;
    if !("shortSince" in _op) then {
        _op set ["shortSince", _now];
        ["%1 plan: the attack on '%2' lacks men (%3 of %4 power there or free), nobody is sent anywhere else", [
            _side, _tid, round (_committed + ([_target, _cands] call _fnc_freePower)), round _required
        ]] call AIC_fnc_log;
    };
    private _since = _op get "shortSince";
    if ((_now - _since) >= AIC_OP_SHORT_WAIT && {!("baseGives" in _op)}) then {
        _op set ["baseGives", true];
        ["%1 plan: the attack on '%2' still lacks men, the base gives its guard for it", [_side, _tid]] call AIC_fnc_log;
    };
};
// running attacks (members or queued wave on it, riders, a live assault, or
// >300 s bucket-held groups) keep their slots: a new attack scored above them
// may not take one first and exceed _attackCap
private _fnc_hasOnBucket = {
    params ["_target"];
    private _tid = _target get "id";
    private _task = _target get "task";
    ((_poolByObj getOrDefault [_tid, []]) findIf {
        !((_x get "hv") in _handled)
        && {[_x get "task", _task] call _fnc_taskFits}
        && {[_x, _target] call _fnc_onTarget}
        && {[_x, _target] call _fnc_mayLeave}
    }) >= 0
};
// a village lost while an operation runs is retaken beside it by those who were
// on their way there (assault "help", AIC_fnc_helpCycle): it takes no attack slot,
// gets what it needs and no more, and nobody new while the next attack gathers
private _fnc_beside = {
    params ["_tid"];
    _opGate && {!(_tid in _opIds)} && {((_liveAssaults getOrDefault [_tid, createHashMap]) getOrDefault ["help", false]) isEqualTo true}
        && {(([_cmd, _tid] call AIC_fnc_getObjective) getOrDefault ["source", ""]) isNotEqualTo "BASE"}
};
private _fnc_gathers = {_opGather >= 0 && {(_now - _opGather) < AIC_NEXT_GATHER}};
private _runningLeft = createHashMap;
{
    if ((_x get "task") == "ATTACK" && {(_x get "kind") == "OBJ"} && {!(_x getOrDefault ["walkIn", false])} && {!([_x get "id"] call _fnc_beside)} && {
        (_x get "members") isNotEqualTo []
        || {(_x getOrDefault ["riders", 0]) > 0}
        || {(_x get "id") in _liveAssaults}
        || {[_x] call _fnc_hasOnBucket}
    }) then {
        _runningLeft set [_x get "id", true];
    };
} forEach _targets;

// drops members of a target (all, or only those whose order is still
// queued): they become leftovers, and AIC_fnc_drainOrders drops a queued
// order that has no plan entry any more
private _fnc_release = {
    params ["_target", "_onlyQueued"];
    private _keep = [];
    {
        if (_onlyQueued && {!(_x param [2, false])}) then {
            _keep pushBack _x;
        } else {
            _handled deleteAt ((_x select 0) get "hv");
            _target set ["committed", (_target get "committed") - (_x param [3, 0])];
            _target set ["antiArmor", ((_target getOrDefault ["antiArmor", 0]) - ((_x select 0) getOrDefault ["antiArmor", 0])) max 0];
        };
    } forEach (_target get "members");
    _target set ["members", _keep];
};

{
    private _target = _x;
    private _tid = _target get "id";
    private _task = _target get "task";
    private _required = _target get "required";
    private _members = _target get "members";
    private _isObjAttack = _task == "ATTACK" && {(_target get "kind") == "OBJ"};
    private _walkIn = _target getOrDefault ["walkIn", false];
    private _liveAssault = _isObjAttack && {_tid in _liveAssaults};
    private _beside = _liveAssault && {[_tid] call _fnc_beside};
    if (_beside) then {
        private _need = ([_cmd, _tid] call AIC_fnc_getObjective) getOrDefault ["attackNeed", 0];
        if (_need > 0) then {_required = _required min _need};
    };
    if (_isObjAttack) then {_runningLeft deleteAt _tid};

    // already being fought for: members by their record, groups on it
    // whatever the age of their order, groups riding there, or an assault
    // under way; the attack keeps its slot and its hysteresis for the fight
    private _holdingReal = false;
    private _queuedOn = false;
    private _holding = false;
    if (_task == "ATTACK") then {
        _holdingReal = (_members findIf {!(_x param [2, false])}) >= 0
            || {(_target getOrDefault ["riders", 0]) > 0}
            || {_liveAssault};
        if (!_holdingReal) then {
            _holdingReal = [_target] call _fnc_hasOnBucket;
        };
        // ordered there, the orders still on their way (a wave in the queue)
        _queuedOn = (_members findIf {_x param [2, false]}) >= 0;
        _holding = _holdingReal || {_queuedOn};
    };

    // a place beside the operation where the squad that was to walk in met an
    // enemy is no attack of its own: the squad comes back and nobody follows it
    // in, one squad after the other ("walkInContact": setting "carefulWalkIns")
    if (_isObjAttack && {_holding} && {!_walkIn} && {_opGate} && {!(_tid in _opIds)}) then {
        private _place = [_cmd, _tid] call AIC_fnc_getObjective;
        private _assault = _liveAssaults getOrDefault [_tid, createHashMap];
        if ((_place getOrDefault ["walkInContact", -1e6]) >= (_op getOrDefault ["start", 0])
            && {(_place getOrDefault ["source", ""]) isNotEqualTo "BASE"} && {(_assault getOrDefault ["state", ""]) isNotEqualTo "GO"}) then {
            [_target, false] call _fnc_release;
            if (_liveAssault) then {
                _assault set ["callOff", true];
                _assault set ["callOffWhy", "held"];
            };
            if ((_now - (_place getOrDefault ["walkInBack", -1e6])) > 120) then {
                ["%1: '%2' is held and not part of the operation, the squad sent there comes back", [_side, _tid]] call AIC_fnc_log;
            };
            _place set ["walkInBack", _now];
            _holding = false;
        };
    };
    if (_isObjAttack && {!_holding} && {_holdingReal || {_queuedOn}}) then {continue};

    // gates for a NEW attack (none of ours on it or riding there yet; a
    // wave still in the queue is not yet an attack and is checked again)
    if (_task == "ATTACK" && {!_holdingReal}) then {
        // the last assault on it failed or was called off
        if (_isObjAttack && {
            (_abortedId != "" && {_tid == _abortedId})
            || {(_target getOrDefault ["cooldown", false]) isEqualTo true}
        }) then {
            [_target, true] call _fnc_release;
            continue;
        };
        // the next aim: a scout looks at it, attacked when the main attack is through
        if (_isObjAttack && {!_queuedOn} && {_opNext != ""} && {_tid == _opNext}) then {
            if ([_target] call _fnc_needsRecon) then {[_target] call _fnc_sendScout};
            continue;
        };
        // one operation at a time: nothing else is attacked anew
        if (_opGate && {_isObjAttack} && {!_queuedOn} && {!_walkIn} && {!(_tid in _opIds)}
            && {!((([_cmd, _tid] call AIC_fnc_getObjective) getOrDefault ["source", ""]) isEqualTo "BASE")}) then {continue};
        // attack cap (a wave in the queue keeps its slot)
        if (_isObjAttack && {!_queuedOn} && {
            if (_walkIn) then {_walks >= _walkCap} else {(_attacksStaffed + count _runningLeft) >= _attackCap}
        }) then {continue};
        // a small army: the squads the main attack will need are not sent off to
        // another place in the minutes its scout is out, nor while it has too few
        // (then none walks into an empty place either)
        if (_forMain > 0 && {_isObjAttack} && {!_queuedOn} && {!_walkIn || {_mainShort}}
            && {([_target, call _fnc_remaining] call _fnc_freePower) < (_forMain + _required)}) then {
            if (!_mainShort) then {
                ["%1 plan: the attack on '%2' waits, its squads are for '%3' until the scout there reports", [_side, _tid, _opMain]] call AIC_fnc_log;
            };
            continue;
        };
        // reconnaissance first: a new attack on an important objective nobody
        // has looked at lately waits for a scout (none to spare: it goes
        // ahead). Before the Jev hold and the feasibility test: scouting is
        // how the staff gets fresh intel and learns that a feared garrison
        // is smaller than assumed. A long way off the force marches meanwhile
        // and waits for the report at its assembly area (AIC_fnc_assaultCycle)
        if (_isObjAttack && {!_queuedOn} && {!_walkIn} && {[_target] call _fnc_needsRecon}) then {
            private _reconStep = [_target] call _fnc_sendScout;
            if (_reconStep != "" && {!([_target] call _fnc_marchNow)}) then {
                if (_tid == _opMain && {(_now - (_op getOrDefault ["start", _now])) < AIC_MAIN_SCOUT_WAIT}) then {_forMain = _required};
                if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
                    ["%1 plan: attack on %2 waits for a recon (%3)", [_side, _target get "name", _reconStep]] call AIC_fnc_log;
                };
                continue;
            };
        };
        // (too weak for what is assumed in a lost base: a scout looks all the same, nobody waits for him)
        if (_isObjAttack && {!_queuedOn} && {!_walkIn} && {!(_tid in _reconBusy)}
            && {([_target, call _fnc_remaining] call _fnc_freePower) < _required} && {[_target, true] call _fnc_needsRecon}) then {
            [_target] call _fnc_sendScout;
        };
        // Jev advice: no new attack while the staff says hold. "Intel too
        // old" means "scout first": an objective looked at within
        // AIC_RECON_MAX_AGE (ownerTime, a recon, a sighting) is not held
        if (_holdReason != "" && {
            !(_holdReason == _intelHoldText && {_isObjAttack}
                && {(_now - ([[_cmd, _tid] call AIC_fnc_getObjective] call _fnc_lookedAt)) <= AIC_RECON_MAX_AGE})
        }) then {
            // the first objective held back names the report; counter-attacks are held quietly
            if (_isObjAttack && {_heldTarget == ""}) then {_heldTarget = _target get "name"};
            [_target, true] call _fnc_release;
            continue;
        };
        // the next attack sets out as one force (operation "gather"), its
        // supporting attacks after it
        if (_isObjAttack && {!_queuedOn} && {call _fnc_gathers} && {_tid in _opIds}) then {
            private _free = [_target, call _fnc_remaining] call _fnc_freePower;
            if (_tid != _opMain || {_free < _required}) then {
                if (_tid == _opMain) then {
                    ["%1 plan: the attack on '%2' gathers, %3 of %4 power free", [_side, _tid, round _free, round _required]] call AIC_fnc_log;
                };
                continue;
            };
        };
    };
    // already marching, and nobody is out there looking (all scouts were
    // busy, or he did not get there): another one, as long as nobody goes in
    if (_marchEarly && {_isObjAttack} && {_holding} && {!_walkIn}
        && {((_liveAssaults getOrDefault [_tid, createHashMap]) getOrDefault ["state", "STAGE"]) isEqualTo "STAGE"}
        && {!(_tid in _reconBusy)} && {[_target] call _fnc_needsRecon}) then {
        [_target] call _fnc_sendScout;
    };

    private _cands = (call _fnc_remaining) select {[_x, _target] call _fnc_mayLeave && {[_x, _target] call _fnc_pairSpared}};
    // a shaken group joins no attack it is not already on
    if (_task == "ATTACK") then {
        _cands = _cands select {!(_x get "shaky") || {[_x, _target] call _fnc_onTarget} || {[_x, _target] call _fnc_onTargetQ}};
    };
    // (nor does it take anybody from the force that gathers, or once it is called off)
    if (_beside && {call _fnc_gathers || {((_liveAssaults get _tid) getOrDefault ["callOff", false]) isEqualTo true}}) then {
        _cands = _cands select {[_x, _target] call _fnc_onTarget || {[_x, _target] call _fnc_onTargetQ}};
    };

    private _committed = _target get "committed";
    private _needFeasible = _committed < _required && {!_liveAssault} && {
        _task == "ATTACK" || {(_target get "kind") != "HQ" && {!_formReserve || {_reserveId == ""} || {_tid != _reserveId}}}
    };

    // feasibility (skipped when already >= required, live assault, or HQ/reserve DEFEND)
    private _feasible = true;
    if (_needFeasible) then {
        _feasible = [
            _target, _cands, _holding, _garrisons, _releasedPower,
            _manageGarrisons, _hqObjId, _fnc_suit
        ] call AIC_fnc_checkAttackFeasibility;
    };

    if (_isObjAttack && {_tid == _opMain} && {_feasible}) then {
        // one that is under way is not given up for having too few (it waits, AIC_fnc_assaultCycle), but
        // it lacks men like one that has not set out: a squad lost on the way is made up for
        private _assault = _liveAssaults getOrDefault [_tid, createHashMap];
        if (_liveAssault && {!_walkIn} && {_committed < _required} && {(_assault getOrDefault ["state", ""]) isEqualTo "STAGE"}
            && {!((_assault getOrDefault ["callOff", false]) isEqualTo true)}
            && {!([_target, _cands, false, _garrisons, _releasedPower, _manageGarrisons, _hqObjId, _fnc_suit] call AIC_fnc_checkAttackFeasibility)}
        ) then {call _fnc_lacksMen} else {_op deleteAt "shortSince"};
    };
    if (!_feasible) then {
        if (!_holding) then {[_target, [_target, _cands] call _fnc_freePower] call _fnc_tooWeak};
        if (!_holding && {_isObjAttack} && {!_walkIn} && {_tid == _opMain}) then {call _fnc_lacksMen};
        // release the members of an attack that cannot be supported
        if (_task == "ATTACK") then {[_target, false] call _fnc_release};
        // stable defenders stay on an unholdable defend (they are there already)
        continue;
    };

    // a place of ours that will not hold: whoever is late gathers outside, and
    // then it takes what an assault takes ("helpNeed", AIC_fnc_helpCycle). All of
    // that, if it can be spared, or the usual help
    private _helpNeed = if (_task == "DEFEND" && {!(call _fnc_gathers)}) then {_target getOrDefault ["helpNeed", 0]} else {0};
    if (_helpNeed > (_required max _committed)) then {
        // (a DEFEND is feasible with 0.6 of what it requires)
        _target set ["required", _helpNeed / 0.6];
        private _all = [
            _target, _cands, _holding, _garrisons, _releasedPower,
            _manageGarrisons, _hqObjId, _fnc_suit
        ] call AIC_fnc_checkAttackFeasibility;
        _target set ["required", _required];
        if (_all) then {
            ["%1 plan: '%2' will not hold until its help is there: %3 power goes there to retake it if need be, not %4 (%5 on their way)", [
                _side, _tid, round _helpNeed, round _required, round _committed
            ]] call AIC_fnc_log;
            _required = _helpNeed;
        };
    };
    // a place in alarm: help sets out for the squads that gather there, not for the few men
    // seen so far ("alarmNeed", AIC_fnc_buildTargets), or for those if there is not enough
    private _alarmNeed = if (_task == "DEFEND" && {!(call _fnc_gathers)}) then {_target getOrDefault ["alarmNeed", 0]} else {0};
    if (_alarmNeed > (_required max _committed)) then {
        _target set ["required", _alarmNeed];
        private _enough = [
            _target, _cands, _holding, _garrisons, _releasedPower,
            _manageGarrisons, _hqObjId, _fnc_suit
        ] call AIC_fnc_checkAttackFeasibility;
        _target set ["required", _required];
        if (_enough) then {_required = _alarmNeed};
    };

    // greedy fill: the candidates are sorted by cost once per target. Cost
    // terms that flip during the fill (vehicles waiting for infantry on an
    // urban attack, anti-armor matching until armorThreat is covered) re-sort
    // the rest once each when satisfied. Whether a garrison may still let a
    // group go changes as groups are taken, so that is checked per pick.
    private _reserved = []; // [home id, hv] newly released by a garrison in this fill
    if (_committed < _required && {_cands isNotEqualTo []} && {!([_target, _cands] call _fnc_waveWaits)}) then {
        private _blocked = createHashMap; // hashValue -> true: garrison refused to let it go
        private _urbanWait = _task == "ATTACK" && {_target get "urban"}
            && {((_target get "members") findIf {((_x select 0) get "type") == "INF"}) < 0};
        private _armorNeed = if ((_target getOrDefault ["armorThreat", 0]) > 0) then {ceil ((_target get "armorThreat") / 6)} else {0};
        private _needAt = _armorNeed > 0 && {(_target getOrDefault ["antiArmor", 0]) < _armorNeed};
        private _list = [];
        private _order = [];
        private _fnc_sortCands = {
            _list = _cands select {!((_x get "hv") in _handled) && {!((_x get "hv") in _blocked)}};
            _order = [];
            private _costs = [_list, _target, _urbanWait] call _fnc_costs;
            // (the other half of the squad taken last comes next)
            {_order pushBack [[_costs select _forEachIndex, -1] select (_x call _fnc_mate), _x get "team", _forEachIndex]} forEach _list;
            _order sort true;
            [_order, _list, _target] call _fnc_postsLast;
        };
        // (the squad taken last for an attack; is this the other half of it?)
        private _last = createHashMap;
        private _fnc_mate = {count _last > 0 && {[_last, _this] call _fnc_together}};
        call _fnc_sortCands;
        private _i = 0;
        while {_i < count _order && {(_target get "committed") < _required || {(_list select ((_order select _i) select 2)) call _fnc_mate}}} do {
            private _best = _list select ((_order select _i) select 2);
            _i = _i + 1;
            if ((_best get "hv") in _handled) then {continue};
            if (!([_best, _target] call _fnc_mayLeave) || {!([_best, _target] call _fnc_pairSpared)}) then {continue};
            // a reservation made here is undone if the attack cannot be staffed
            private _resHome = [_best, _target] call _fnc_surplusHome;
            if !([_best, _target] call _fnc_takeFromGarrison) then {
                _blocked set [_best get "hv", true];
                continue;
            };
            if (_resHome != "") then {_reserved pushBack [_resHome, _best get "hv"]};

            private _gTask = _task;
            if (_task == "DEFEND" && {(_target get "threat") > 0} && {!([_best, _target] call _fnc_isHome)}) then {
                private _d = (_best get "pos") distance2D (_target get "pos");
                if (_d > ((_target get "radius") * 2) max 600) then {_gTask = "REINFORCE"};
            };
            // the QRF reinforces and keeps its base (it comes back afterwards)
            if ((_best get "qrfBase") != "" && {!([_best, _target] call _fnc_isHome)}) then {_gTask = "REINFORCE"};
            private _eff = (_best get "power") * ([_best get "type", _task, _target get "urban"] call _fnc_suit);
            _target set ["committed", (_target get "committed") + _eff];
            private _newAa = (_target getOrDefault ["antiArmor", 0]) + (_best getOrDefault ["antiArmor", 0]);
            _target set ["antiArmor", _newAa];
            (_target get "members") pushBack [_best, _gTask, false, _eff];
            _handled set [_best get "hv", true];
            if (_task == "ATTACK") then {_last = _best};
            private _resort = false;
            if (_urbanWait && {(_best get "type") == "INF"}) then {
                _urbanWait = false;
                _resort = true;
            };
            if (_needAt && {_newAa >= _armorNeed}) then {
                _needAt = false;
                _resort = true;
            };
            if (_resort) then {
                call _fnc_sortCands;
                _i = 0;
            };
        };
    };

    // a NEW attack the fill could not staff to its required power is not
    // launched: its members go back to the pool and the garrison surplus
    // they reserved is freed for the targets after it. Attacks already
    // under way keep their hysteresis above.
    if (_task == "ATTACK" && {!_holding} && {(_target get "committed") < (_required min (_target getOrDefault ["requiredMin", _required]))}
        && {(_target get "members") isNotEqualTo []}) then {
        private _staffed = _target get "committed";
        [_target, false] call _fnc_release;
        {
            _x params ["_home", "_hv"];
            private _rel = (_garrisons getOrDefault [_home, createHashMap]) getOrDefault ["released", createHashMap];
            if (_rel isEqualType createHashMap && {_hv in _rel}) then {
                _releasedPower set [_home, ((_releasedPower getOrDefault [_home, 0]) - (_rel get _hv)) max 0];
                _rel deleteAt _hv;
            };
        } forEach _reserved;
        if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
            ["%1 plan: attack on %2 not launched, only %3 of %4 power free", [_side, _target get "name", _staffed, _required]] call AIC_fnc_log;
        };
        [_target, _staffed] call _fnc_tooWeak;
        continue;
    };

    // a wave riding there or still in the queue counts toward the cap too
    if ((_target get "members") isNotEqualTo [] || {(_target getOrDefault ["riders", 0]) > 0}) then {
        if (_isObjAttack) then {
            if (_walkIn) then {_walks = _walks + 1} else {if (!_beside) then {_attacksStaffed = _attacksStaffed + 1}};
        };
        if (_task == "ATTACK" && {!_beside} && {(_target get "members") isNotEqualTo []}) then {_staffedAttackTargets pushBack _target};
        // (not one that failed or was called off while they rode, nor a place the operation does not go for)
        if (_isObjAttack && {!_beside} && {(_target get "members") isEqualTo []} && {!((_target getOrDefault ["cooldown", false]) isEqualTo true)}
            && {_abortedId == "" || {_tid != _abortedId}} && {!_opGate || {_tid in _opIds}}) then {_riddenTo pushBack _target};
        // the force of the next attack is on its way
        if (_opGather >= 0 && {_isObjAttack} && {_tid == _opMain}) then {
            _opGather = -1;
            _op deleteAt "gather";
            _op set ["left", _now];
        };
    };
} forEach _targets;

// ---------------------------------------------------------------------------
// 7b. The rest of the attack force joins the attacks (garrisons on, OFFENSIVE)
// ---------------------------------------------------------------------------
// The main effort, the attack that needs the most, takes all that is left;
// the others up to AIC_ATTACK_MASS times what they need. A few groups per
// cycle, so they set out one after another. Nobody joins while the army
// draws breath after an operation. In BALANCED only the operation's reserve
// goes, once it is sent in (AIC_fnc_operationCycle, "reserveTo")
if (_manageGarrisons && {_stance == "OFFENSIVE" || {_stance == "BALANCED" && {_opTo != ""}}} && {_attackForce > 0} && {_holdReason == ""} && {!_opGate || {count _op > 0}}) then {
    // (nobody waits until the first of them gets off. But riders to a supporting
    // attack do not make that the main effort while the main one still gathers)
    if (_opMain != "" && {((_staffedAttackTargets + _riddenTo) findIf {(_x get "id") == _opMain}) < 0}) then {_riddenTo = []};
    private _attacks = (_staffedAttackTargets + _riddenTo) select {(_x get "kind") == "OBJ" && {!(_x getOrDefault ["walkIn", false])}};
    if (_attacks isEqualTo []) exitWith {};
    // all power attacking or on its way there
    private _out = 0;
    {
        if ((_x get "task") == "ATTACK") then {
            {_out = _out + ((_x select 0) get "rawPower")} forEach (_x get "members");
        };
    } forEach _targets;
    {
        if (_y isEqualType createHashMap && {(_y getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}
            && {((_y getOrDefault ["final", createHashMap]) getOrDefault ["task", ""]) isEqualTo "ATTACK"}) then {
            private _p = _y getOrDefault ["power", 0];
            if (_p isEqualType 0) then {_out = _out + _p};
        };
    } forEach _groupData;

    private _byNeed = [];
    {_byNeed pushBack [_x get "required", _x get "score", _forEachIndex]} forEach _attacks;
    _byNeed sort false;
    private _main = _attacks select ((_byNeed select 0) select 2);
    private _mi = _attacks findIf {(_x get "id") == _opMain};
    if (_mi >= 0) then {_main = _attacks select _mi};
    // what the operation holds back does not join (until it is sent in)
    private _force = _attackForce;
    private _holdBack = if (_mi >= 0 && {_opTo == ""} && {count _opPlace > 0}) then {_attackForce * AIC_OP_RESERVE_SHARE} else {0};
    // (more of it once the next aim is known: enough for that one)
    private _ni = if (_holdBack > 0 && {_opNext != ""}) then {_targets findIf {(_x get "id") == _opNext}} else {-1};
    if (_ni >= 0) then {_holdBack = _holdBack max (((_targets select _ni) get "required") min (_attackForce * AIC_NEXT_SHARE))};
    _force = _force - _holdBack;
    private _mainId = _main get "id";
    // (the opening plan at once, if there is an operation: a reserve is kept then)
    private _perCycle = [AIC_MASS_PER_CYCLE, AIC_MASS_OPENING] select ((_cmd getOrDefault ["opening", false]) isEqualTo true && {_mi >= 0 || {!_useOps}});
    private _new = 0;
    // the others first (their share is small), the main effort takes the rest
    {
        private _target = _x;
        private _limit = if ((_target get "id") == _mainId) then {1e9} else {(_target get "required") * ([AIC_ATTACK_MASS, AIC_OP_SUPPORT_MASS] select (_mi >= 0))};
        private _order = [];
        private _cands = (call _fnc_remaining) select {!(_x get "shaky") && {[_x, _target] call _fnc_mayLeave} && {[_x, _target] call _fnc_pairSpared}};
        // (those already on it first: they are not swapped for others)
        // (the reserve goes in all at once, before the others)
        private _costs = [_cands, _target] call _fnc_costs;
        {_order pushBack [parseNumber !([_x, _target] call _fnc_onTarget), (_costs select _forEachIndex) - ([0, 1e9] select (_x get "opReserve")), _forEachIndex]} forEach _cands;
        if ([_target, _cands] call _fnc_waveWaits) then {_order = _order select {(_x select 0) == 0 || {(_cands select (_x select 2)) get "opReserve"}}};
        _order sort true;
        [_order, _cands, _target] call _fnc_postsLast;
        private _last = createHashMap;
        {
            private _info = _cands select (_x select 2);
            // (the other half of the squad that has just joined goes with it, like the reserve)
            private _res = (_info get "opReserve") || {_stance == "OFFENSIVE" && {count _last > 0} && {[_last, _info] call _fnc_together}};
            // (the reserve comes after those already on it: go on until it had its turn)
            if (!_res && {_stance != "OFFENSIVE" || {_out >= _force} || {_new >= _perCycle} || {(_target get "committed") >= _limit}}) then {continue};
            private _raw = _info get "rawPower";
            // (only what still fits in the attack force; the reserve was kept out of it)
            if (!_res && {(_out + _raw) > (_force * 1.05)}) then {continue};
            if (!([_info, _target] call _fnc_mayLeave) || {!([_info, _target] call _fnc_pairSpared)}) then {continue};
            if !([_info, _target] call _fnc_takeFromGarrison) then {continue};
            private _eff = (_info get "power") * ([_info get "type", "ATTACK", _target get "urban"] call _fnc_suit);
            _target set ["committed", (_target get "committed") + _eff];
            (_target get "members") pushBack [_info, "ATTACK", false, _eff];
            _handled set [_info get "hv", true];
            _out = _out + _raw;
            _new = _new + (_x select 0);
            _last = _info;
            if (_res) then {
                private _rec = _groupData get (_info get "hv");
                _rec deleteAt "opReserve";
            };
        } forEach _order;
    } forEach ((_attacks select {(_x get "id") != _mainId}) + [_main]);
    // the reserve itself: groups that can be spared, the nearest first, a few
    // per cycle; they wait at the held place nearest to the main attack
    if (_holdBack > 0) then {
        private _wait = createHashMapFromArray [
            ["id", _opPlace get "id"], ["name", "reserve"], ["pos", _opPlace get "pos"], ["radius", _opPlace getOrDefault ["radius", 300]],
            ["task", "DEFEND"], ["urban", false], ["kind", "OBJ"], ["members", []], ["committed", 0], ["threat", 0]
        ];
        private _held = 0;
        private _rest = call _fnc_remaining;
        {
            if (_x get "opReserve") then {[_x get "group", "DEFEND", _wait get "pos", _wait get "id"] call _fnc_assign};
        } forEach _rest;
        // (all of it counts, also who has something to do in this plan: a few enemies near
        // the place where it waits, say, a ride there, or men stored as data. Else a second one
        // would form. Not who has gone back for new men, is broken or on the run: nobody can send them)
        {
            if (_y isEqualType createHashMap && {(_y getOrDefault ["opReserve", false]) isEqualTo true}
                && {private _way = _y getOrDefault ["recover", createHashMap]; count _way == 0 || {"fit" in _way}}
                && {(_y getOrDefault ["brokenUntil", -1]) <= time} && {(_y getOrDefault ["task", ""]) isNotEqualTo "RETREAT"}
                && {((units (_y getOrDefault ["group", grpNull])) findIf {alive _x}) >= 0 || {(_y getOrDefault ["cache", []]) isNotEqualTo []}}) then {_held = _held + ((_y getOrDefault ["power", 0]) max 0)};
        } forEach _groupData;
        private _order = [];
        {
            // (not one that has no safe road to the main attack)
            if (!(_x get "opReserve") && {!(_x get "shaky")} && {!(_x get "hold")} && {!(_opMain in (_x get "shut"))} && {(_x get "qrfBase") == ""} && {(_x get "outpost") isEqualTo []}
                && {(_x get "task") in ["DEFEND", "PATROL", "IDLE"]}) then {_order pushBack [[_x, _wait] call _fnc_cost, _forEachIndex]};
        } forEach _rest;
        _order sort true;
        [_order, _rest, _wait, true] call _fnc_postsLast;
        private _able = _order apply {(_rest select (_x select 1)) get "hv"};
        private _picked = 0;
        {
            if (_held >= _holdBack || {_picked >= _perCycle}) exitWith {};
            private _info = _rest select (_x select 1);
            if ((_info get "hv") in _handled) then {continue};
            // (the teams of one squad that stand together all join or none: with the mark on one of
            // them they could not merge any more, setting "wholeSquads")
            private _squad = [_info] + (([_info] call _fnc_mates) select {!(_x get "opReserve")});
            if ((_squad findIf {!((_x get "hv") in _able)}) >= 0) then {continue};
            private _raw = 0;
            {_raw = _raw + (_x get "rawPower")} forEach _squad;
            if ((_held + _raw) > (_holdBack * 1.25)) then {continue};
            // (its garrison has to be able to spare it, also the reserve's own place)
            private _asked = []; // ["released" of its home, hv] let go for this
            private _spared = true;
            {
                private _rel = (_garrisons getOrDefault [_x get "home", createHashMap]) getOrDefault ["released", createHashMap];
                private _was = (_x get "hv") in _rel;
                if !(([_cmd, _x get "group"] call AIC_fnc_canLeaveGarrison) isEqualTo true) exitWith {_spared = false};
                if (!_was) then {_asked pushBack [_rel, _x get "hv"]};
            } forEach _squad;
            if (!_spared) then {
                {(_x select 0) deleteAt (_x select 1)} forEach _asked;
                continue;
            };
            {
                [_x get "group", "DEFEND", _wait get "pos", _wait get "id"] call _fnc_assign;
                (_groupData get (_x get "hv")) set ["opReserve", true];
            } forEach _squad;
            _held = _held + _raw;
            _picked = _picked + count _squad;
        } forEach _order;
        if (_picked > 0) then {
            ["%1 plan: %2 groups form the reserve at '%3', %4 of %5 power", [_side, _picked, _wait get "id", round _held, round _holdBack]] call AIC_fnc_log;
        };
    };
    if ((_op getOrDefault ["left", -1]) == _now && {_mi >= 0}) then {
        ["%1 plan: the attack on '%2' sets out, %3 groups together", [_side, _opMain, count (_main get "members")]] call AIC_fnc_log;
    };
    if (_new > 0) then {
        ["%1 plan: %2 more groups for the attacks (main effort %3), %4 of %5 attack force out", [
            _side, _new, _main get "name", round _out, round _attackForce
        ]] call AIC_fnc_log;
    };
};

// an attack was actually held back on advice: AIC_fnc_report tells the players
if (_heldTarget != "") then {
    _advice set ["hold_reason", _holdReason];
    _advice set ["hold_target", _heldTarget];
    if !("adviceHoldSince" in _cmd) then {_cmd set ["adviceHoldSince", _now]};
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["%1 plan: new attack on %2 held back, %3", [_side, _heldTarget, _holdReason]] call AIC_fnc_log;
    };
};

// emit target assignments
{
    private _target = _x;
    {
        _x params ["_info", "_gTask"];
        // Objective-less targets (HQ, counter-attack clusters) drift every
        // cycle. A member already on this job (same task, taskPos within
        // 400 m - see _fnc_onTarget) keeps its existing taskPos so
        // AIC_fnc_issueOrder recognises the order as unchanged.
        private _emitPos = _target get "pos";
        if ((_target get "id") == "" && {(_info get "task") == _gTask} && {[_info, _target] call _fnc_onTarget}) then {
            _emitPos = _info get "taskPos";
        };
        // (an order still queued: the same order again, so it keeps its due time)
        if ((_target get "id") == "" && {(_info get "qTask") == _gTask} && {[_info, _target] call _fnc_onTargetQ}) then {
            _emitPos = _info get "qPos";
        };
        [_info get "group", _gTask, _emitPos, _target get "id"] call _fnc_assign;
        // (sent to help another place than the one it waits at: help like any other, AIC_fnc_helpCycle)
        if (_nearReserve && {_gTask != "ATTACK"} && {_info get "opReserve"} && {count _op > 0} && {(_target get "id") != (_op getOrDefault ["place", ""])}) then {
            (_groupData get (_info get "hv")) deleteAt "opReserve";
        };
        if (_gTask == "ATTACK") then {
            if (_info get "opReserve") then {(_groupData get (_info get "hv")) deleteAt "opReserve"};
            if ("left" in _op && {(_target get "id") == _opMain} && {(_info get "task") != "ATTACK"} && {(_info get "qTask") != "ATTACK"}) then {_op set ["wave", _now]};
        };
    } forEach (_target get "members");
} forEach _targets;

// ---------------------------------------------------------------------------
// 8. Leftovers (left to the garrison system when it is on)
// ---------------------------------------------------------------------------
private _ownObjectives = _objectives select {
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side
    && {(_x getOrDefault ["id", ""]) isEqualType ""}
    && {(_x getOrDefault ["id", ""]) != ""}
};
private _ownIds = _ownObjectives apply {_x get "id"};

{
    private _info = _x;
    private _grp = _info get "group";
    private _gpos = _info get "pos";

    // OFFENSIVE: pile onto the nearest staffed attack
    if (_stance == "OFFENSIVE" && {_staffedAttackTargets isNotEqualTo []} && {!(_info get "shaky")} && {(_info get "qrfBase") == ""}) then {
        private _bestT = objNull;
        private _bestD = 1e12;
        {
            if ((_x get "id") in (_info get "shut")) then {continue};
            private _d = _gpos distance2D (_x get "pos");
            if (_d < _bestD) then {_bestD = _d; _bestT = _x};
        } forEach _staffedAttackTargets;
        if !(_bestT isEqualType objNull) then {
            [_grp, "ATTACK", _bestT get "pos", _bestT get "id"] call _fnc_assign;
            continue;
        };
    };

    // sticky patrol
    if ((_info get "task") == "PATROL") then {
        private _cur = _info get "objective";
        private _ci = _ownIds find _cur;
        if (_ci >= 0) exitWith {
            [_grp, "PATROL", (_ownObjectives select _ci) get "pos", _cur] call _fnc_assign;
        };
        if (_cur == "" && {_ownObjectives isEqualTo []}) then {
            [_grp, "PATROL", _hq, ""] call _fnc_assign;
        };
    };
    if ((_info get "hv") in _handled) then {continue};

    if (_ownObjectives isEqualTo []) then {
        [_grp, "PATROL", _hq, ""] call _fnc_assign;
    } else {
        private _bestO = _ownObjectives select 0;
        private _bestD = 1e12;
        {
            private _d = _gpos distance2D (_x get "pos");
            if (_d < _bestD) then {_bestD = _d; _bestO = _x};
        } forEach _ownObjectives;
        [_grp, "PATROL", _bestO get "pos", _bestO get "id"] call _fnc_assign;
    };
} forEach (if (_manageGarrisons) then {[]} else {call _fnc_remaining});

// Garrisons on: groups dropped by the planner that are still on an
// offensive task (ATTACK on an objective that is no longer a target or was
// released as infeasible, REINFORCE of a target that is gone) would keep
// that task forever - monitorOrders only ends ATTACK on capture and the
// garrison system only handles IDLE/DEFEND/PATROL. Send them to DEFEND:
// a reinforcement the owned objective it was heading to, everything else
// its home garrison (BASE_HQ / HQ without one).
if (_manageGarrisons) then {
    {
        private _info = _x;
        private _recTask = _info get "task";
        if !(_recTask in ["ATTACK", "REINFORCE"]) then {continue};
        private _recObj = _info get "objective";
        // a QRF whose target is quiet now stays until AIC_fnc_monitorOrders
        // sends it home (AIC_QRF_RELEASE); the same order is skipped by issueOrder
        if ((_info get "qrfBase") != "" && {_recTask == "REINFORCE"}
            && {(_info get "taskPos") isEqualType []} && {count (_info get "taskPos") >= 2}) then {
            [_info get "group", _recTask, _info get "taskPos", _recObj] call _fnc_assign;
            continue;
        };
        private _home = _info get "home";
        private _dest = call {
            // an objective it reinforced, or just captured (updateObjectives
            // runs first, so a captured ATTACK target is an owned garrison
            // now): stay and hold it instead of marching back home
            if (_recTask in ["ATTACK", "REINFORCE"] && {_recObj != ""} && {_recObj in _garrisons}) exitWith {_recObj};
            if (_home != "" && {_home in _garrisons}) exitWith {_home};
            _hqObjId
        };
        private _dpos = _hq;
        if (_dest != "") then {
            private _destRec = [_cmd, _dest] call AIC_fnc_getObjective;
            if (count _destRec > 0) then {_dpos = _destRec getOrDefault ["pos", _hq]};
        };
        [_info get "group", "DEFEND", _dpos, _dest] call _fnc_assign;
    } forEach (call _fnc_remaining);
};

// ---------------------------------------------------------------------------
// Store & report
// ---------------------------------------------------------------------------
_cmd set ["plan", _plan];

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    private _counts = createHashMap;
    {
        private _t = _x get "task";
        _counts set [_t, (_counts getOrDefault [_t, 0]) + 1];
    } forEach _plan;
    ["%1 plan (%2): %3 assignments %4, reserve %5/%6 at %7, %8 targets",
        [_side, _stance, count _plan, _counts, round _reservePower, round _reserveNeed,
         if (_reserveId == "") then {"HQ"} else {_reserveId}, count _targets]] call AIC_fnc_log;
};

_plan
