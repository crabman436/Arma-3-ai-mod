/*
    Function: AIC_fnc_garrisonCycle

    Description:
        Distributes the commander's ground groups between the objectives it
        owns and its bases (runs only if setting "manageGarrisons" is true).
        Garrison groups are what the dynamic-simulation system parks, so a
        large army can sit in towns and bases without costing server time
        and be pulled out when needed.
          1. Homes. Ground groups (not HELI / PLANE / NAVAL) with task
             IDLE / DEFEND / PATROL. Homes are the objectives the side
             holds, "BASE_HQ" only while it holds it; the base of last
             resort ("BASE_HQ", or with it lost the owned base nearest to
             the commander's "hq", see AIC_fnc_updateObjectives) is called
             the HQ base below:
               - a home that is lost to another side or no longer exists is
                 cleared (contested objectives keep their garrison);
               - a group DEFENDing an owned objective that is not its home
                 (e.g. sent there by AIC_fnc_allocateForces) now belongs to
                 that objective;
               - on the very first run (commander key "homesAssigned" not
                 yet set) an INF / MOTOR / MECH / ARMOR group (not a
                 transport-only crew) with no owned objective within 1000 m
                 holds where the mission maker placed it: record "outpost"
                 (its position), home "", DEFEND there with objective "" once
                 IDLE. It keeps that post while it is at it (leader or task
                 position within AIC_OUTPOST_RANGE); a group that has gone
                 elsewhere loses the post and is treated as below;
               - a group told to hold (variable "AIC_hold") gets such a post
                 in any run and also near an owned objective, unless it
                 stands inside one: then it belongs to the garrison there. A
                 truck told to hold is not sent to a base either;
               - a group without home gets the nearest owned objective or
                 base within 1000 m of its leader, else the HQ base;
               - an IDLE group away from its home (e.g. after an attack)
                 joins an owned objective within 1000 m;
               - an IDLE INF / MOTOR / MECH / ARMOR group that (still) is
                 not at its home is sent there (DEFEND), so it never idles
                 next to a town while the town's garrison counts it as
                 "incoming";
               - transport-only crews always have a base as home: the one
                 the planner sent them to, else the nearest. They are sent
                 there, whatever their settled task, after AIC_DEPOT_DELAY s
                 and never with another group's troops aboard.
               - a base's quick-reaction force (record "role" "QRF", see
                 2a) keeps the base as home: it never joins another
                 garrison while idle elsewhere, nor adopts an objective it
                 defends, it is sent back to the base instead.
          2. AIC_fnc_garrisonStatus is recomputed.
          2a. Quick-reaction forces (setting "useQRF"; delegated to
             AIC_fnc_garrisonQrf). Refreshes garrisonStatus whenever a QRF is
             assigned or cleared.
          3. Transfers. Objectives whose deficit (desired - present -
             incoming) is more than 2 power for AIC_DEFICIT_CYCLES cycles in
             a row (objective key "deficitCycles") are served first by
             deficit * priority (x 1.35 for threatened or frontline objectives
             within 2500 m of a hostile objective). What a place wants
             because the one before it was lost (status "secondLine") is sent at
             once, and only from the rear: from bases and from places
             farther than AIC_SECOND_LINE_RANGE m from the lost one. Donors: INF / MOTOR / MECH
             / ARMOR groups, settled, not QRF/transport-only/AA/recovering/
             queued/on a post of its own ("outpost"), home not threatened, canLeaveGarrison true. Bases are
             stripped first, then largest surplus, then role match (ARMOR/MECH
             vs enemy armor or open terrain, INF for urban), then distance.
          4. Groups at their home with task IDLE get DEFEND there, or PATROL
             when enough groups hold it already (setting "garrisonPatrols",
             AIC_fnc_mayPatrol; not QRF, transport-only, AA, threatened, or
             shaken, nor infantry while only vehicles hold the place).
          5 & 6. Stand-to (including awake calm INF sector shifts) and night
             sentries (delegated to AIC_fnc_garrisonStandTo).

        With the optional homes-only flag only step 1 (without orders) runs:
        AIC_fnc_commanderCycle uses it right before AIC_fnc_allocateForces,
        which computes the garrison status itself, so even on the very first
        cycle every group already belongs to a garrison and the planner does
        not strip towns that have not been assigned yet.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) homes only: assign homes, recompute the
                     garrison status, issue no orders. Default false

    Returns:
        NUMBER - number of garrison transfers ordered this cycle (0 with
                 homes only)

    Example:
        [_cmd] call AIC_fnc_garrisonCycle;
        [_cmd, true] call AIC_fnc_garrisonCycle; // homes only
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_homesOnly", false, [false]]
];

if (!isServer) exitWith { 0 };
if (count _cmd == 0) exitWith { 0 };
if !(([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true) exitWith { 0 };

private _side = _cmd getOrDefault ["side", sideUnknown];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith { 0 };

private _maxMoves = round (([_cmd, "garrisonMovesPerCycle"] call AIC_fnc_getSetting) max 0);
private _threshold = [_cmd, "retreatThreshold"] call AIC_fnc_getSetting;

private _objectives = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap
    && { (_x getOrDefault ["id", ""]) isNotEqualTo "" }
    && { count (_x getOrDefault ["pos", []]) >= 2 }
};

// id -> objective record, for all objectives
private _objById = createHashMap;
{ _objById set [_x get "id", _x]; } forEach _objectives;

// owned objectives and bases a group may call home ("BASE_HQ" only while held)
private _homes = _objectives select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side };
// (not a place just given up, AIC_fnc_frontPostures, unless it is all there is)
private _keptHomes = _homes select { (_x getOrDefault ["givenUntil", -1]) <= time };
if (_keptHomes isNotEqualTo []) then { _homes = _keptHomes; };
if (_homes isEqualTo []) exitWith {
    if (!_homesOnly) then { [_cmd] call AIC_fnc_garrisonStatus; };
    0
};
private _homeIds = _homes apply { _x get "id" };
// the home of last resort: BASE_HQ, or with it lost the owned base the HQ
// moved to (AIC_fnc_updateObjectives), else the owned objective nearest the HQ
private _hqId = AIC_BASE_ID;
if !(AIC_BASE_ID in _homeIds) then {
    private _hqPos = _cmd getOrDefault ["hq", []];
    if (!(_hqPos isEqualType []) || { count _hqPos < 2 }) then { _hqPos = (_homes select 0) get "pos"; };
    _hqId = [_cmd, _hqPos] call AIC_fnc_nearestBase;
    if (_hqId isEqualTo "") then {
        private _bestD = 1e12;
        {
            private _d = _hqPos distance2D (_x get "pos");
            if (_d < _bestD) then { _bestD = _d; _hqId = _x get "id"; };
        } forEach _homes;
    };
};
// the first run leaves groups far from every garrison where they were placed
private _firstRun = !((_cmd getOrDefault ["homesAssigned", false]) isEqualTo true);

private _settleTasks = ["IDLE", "DEFEND", "PATROL"];
private _COOLDOWN = 600; // s a group must stay at a new home before it can be moved again
private _donorTypes = ["INF", "MOTOR", "MECH", "ARMOR"];
private _useQRF = ([_cmd, "useQRF"] call AIC_fnc_getSetting) isEqualTo true;
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
private _keepPosts = ([_cmd, "keepPosts"] call AIC_fnc_getSetting) isEqualTo true;
// groups with an order waiting in the queue (realism D) are spoken for
private _queued = [_cmd] call AIC_fnc_queuedGroups;
if !(_queued isEqualType createHashMap) then { _queued = createHashMap; };

// a base's quick-reaction force (2a)
private _fnc_isQrf = {
    params ["_rec"];
    _useQRF && { (_rec getOrDefault ["role", ""]) isEqualTo "QRF" }
};

// broken or shaky (setting "useMorale"): no patrols
private _fnc_shaken = {
    params ["_rec"];
    if (!_useMorale) exitWith { false };
    private _until = _rec getOrDefault ["brokenUntil", -1];
    private _morale = _rec getOrDefault ["morale", 1];
    (_until isEqualType 0 && { _until > time })
    || { _morale isEqualType 0 && { _morale < AIC_MORALE_SHAKY } }
};

// radius helper
private _fnc_radius = {
    params [["_obj", createHashMap, [createHashMap]]];
    private _r = _obj getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then { _r = 300; };
    _r
};

// is a threat cluster close enough for this garrison to stand to? An alert
// is held AIC_STANDTO_HOLD s (objective "alertTime", stamped here) so a
// cluster flickering in and out of sight does not flip the garrison
private _fnc_alert = {
    params ["_obj", "_entry"];
    private _alert = (_entry getOrDefault ["threatDist", 1e6]) <= (([_obj] call _fnc_radius) + AIC_STANDTO_RANGE)
        // or the sentries have raised the alarm (AIC_fnc_sentryWatch)
        || { (time - (_obj getOrDefault ["alarmTime", -1e6])) < AIC_ALARM_TIME };
    if (_alert) then { _obj set ["alertTime", time]; };
    _alert || { (time - (_obj getOrDefault ["alertTime", -1e6])) < AIC_STANDTO_HOLD }
};

// leader inside radius * 1.5 of an objective record
private _fnc_atObjective = {
    params ["_grp", "_obj"];
    private _l = [_grp] call AIC_fnc_groupLeader;
    !isNull _l && { alive _l } && { ((getPosATL _l) distance2D (_obj get "pos")) <= (([_obj] call _fnc_radius) * 1.5) }
};

// does this group's vehicle carry somebody else's troops?
private _fnc_carrying = {
    params ["_grp"];
    private _l = [_grp] call AIC_fnc_groupLeader;
    private _v = if (!isNull _l && { alive _l }) then { objectParent _l } else { objNull };
    !isNull _v && { ((crew _v) findIf { alive _x && { (group _x) isNotEqualTo _grp } }) >= 0 }
};

// nearest home within 1000 m of a position, or "" if none
private _fnc_nearestHome = {
    params ["_pos"];
    private _best = "";
    private _bestDist = 1000;
    {
        private _d = _pos distance2D (_x get "pos");
        if (_d <= _bestDist) then { _bestDist = _d; _best = _x get "id"; };
    } forEach _homes;
    _best
};

// live ground groups under command with their records
private _entries = [];
{
    private _rec = _y;
    if (_rec isEqualType createHashMap) then {
        private _grp = _rec getOrDefault ["group", grpNull];
        if (
            !isNull _grp
            && { ({ alive _x } count (units _grp)) > 0 }
            && { !((_rec getOrDefault ["type", "INF"]) in ["HELI", "PLANE", "NAVAL"]) }
        ) then {
            if !("home" in _rec) then { _rec set ["home", ""]; };
            _entries pushBack [_grp, _rec];
        };
    };
} forEach _groupData;

if (_entries isEqualTo []) exitWith {
    if (!_homesOnly) then { [_cmd] call AIC_fnc_garrisonStatus; };
    0
};

// ------------------------------------------------------------ 1. homes
private _sentHome = 0;
{
    _x params ["_grp", "_rec"];
    private _task = _rec getOrDefault ["task", "IDLE"];
    // a broken group gathering and being taken home (AIC_fnc_recoverCycle) is sent nowhere,
    // nor is one that holds out in its houses (AIC_fnc_holdOut)
    if (_task in _settleTasks && { count (_rec getOrDefault ["recover", createHashMap]) == 0 } && { !("holdOut" in _rec) }) then {
        private _home = _rec getOrDefault ["home", ""];
        if !(_home isEqualType "") then { _home = ""; };
        private _leader = [_grp] call AIC_fnc_groupLeader;
        if (isNull _leader || { !alive _leader }) then { continue };
        private _leaderPos = getPosATL _leader;
        // trucks and other transport-only crews live at a base, not in a town (but for
        // one or two near the front: AIC_fnc_frontTrucks)
        private _depot = (_rec getOrDefault ["transportOnly", false]) isEqualTo true;
        private _ownVehs = _rec getOrDefault ["ownVehicles", []];
        private _supplyTruck = _depot && {
            (!isNull objectParent _leader && { ([objectParent _leader] call AIC_fnc_supplyRoles) isNotEqualTo [] })
            || { (_ownVehs findIf { !isNull _x && { ([_x] call AIC_fnc_supplyRoles) isNotEqualTo [] } }) >= 0 }
        };

        // a post the mission maker placed the group on, away from every
        // garrison: it holds there instead of marching to the HQ base
        // (told to hold: also close to a garrison, unless it stands right in one, and whenever it came)
        private _held = (_grp getVariable ["AIC_hold", false]) isEqualTo true;
        // (it fell back or was sent off its post, and can go back: AIC_fnc_holdPost)
        private _keep = [_cmd, _grp, _rec] call AIC_fnc_holdPost;
        if (_keep isNotEqualTo [] && { !_homesOnly } && { (_leaderPos distance2D _keep) > AIC_OUTPOST_RANGE }
            && { _task isEqualTo "IDLE" || { private _tp = _rec getOrDefault ["taskPos", []]; count _tp < 2 || { (_tp distance2D _keep) > 1 } } }) then {
            private _in = [_keep] call _fnc_nearestHome;
            if (_in isNotEqualTo "" && { private _o = _objById get _in; (_keep distance2D (_o get "pos")) > ([_o] call _fnc_radius) }) then { _in = ""; };
            if ([_cmd, _grp, "DEFEND", _keep, _in, true] call AIC_fnc_issueOrder) then {
                _rec set ["home", _in];
                _rec set ["outpost", [[], +_keep] select (_in isEqualTo "")];
                _sentHome = _sentHome + 1;
                ["garrisonCycle: %1 group %2 goes back to the post it was told to hold, %3 m", [_side, groupId _grp, round (_leaderPos distance2D _keep)]] call AIC_fnc_log;
                continue;
            };
        };
        private _outpost = _rec getOrDefault ["outpost", []];
        if (!(_outpost isEqualType []) || { count _outpost < 2 }) then { _outpost = []; };
        if (
            (_firstRun || { _held }) && { _outpost isEqualTo [] } && { _home isEqualTo "" } && { !_depot }
            && { (_rec getOrDefault ["type", ""]) in _donorTypes }
            && {
                private _near = [_leaderPos] call _fnc_nearestHome;
                _near isEqualTo "" || { _held && { private _o = _objById get _near; (_leaderPos distance2D (_o get "pos")) > ([_o] call _fnc_radius) } }
            }
        ) then {
            _outpost = [_leaderPos select 0, _leaderPos select 1, 0];
            _rec set ["outpost", _outpost];
            ["garrisonCycle: %1 group %2 holds its post at %3 (%4)", [_side, groupId _grp, _outpost apply { round _x }, ["no garrison within 1000 m", "told to hold"] select _held]] call AIC_fnc_log;
        };
        if (_outpost isNotEqualTo [] && { _home isEqualTo "" }) then {
            private _tp = _rec getOrDefault ["taskPos", []];
            private _atPost = (_leaderPos distance2D _outpost) <= AIC_OUTPOST_RANGE
                || { _task isNotEqualTo "IDLE" && { _tp isEqualType [] } && { count _tp >= 2 } && { (_tp distance2D _outpost) <= AIC_OUTPOST_RANGE } };
            if (_atPost) then {
                if (!_homesOnly && { _task isEqualTo "IDLE" }) then {
                    [_cmd, _grp, "DEFEND", _outpost, ""] call AIC_fnc_issueOrder;
                };
                continue;
            };
            // it has been sent elsewhere: no post any more, a home as usual
            _rec deleteAt "outpost";
        };

        // lost to another side or removed -> homeless (contested keeps it)
        if (_home isNotEqualTo "" && { !(_home in _homeIds) }) then {
            private _homeObj = _objById getOrDefault [_home, createHashMap];
            if (count _homeObj == 0 || { (_homeObj getOrDefault ["owner", sideUnknown]) isNotEqualTo sideUnknown }) then {
                _home = "";
            };
        };

        // DEFENDing an owned objective (allocateForces, transport drop) -> it
        // is now home (a QRF's home stays its base)
        private _qrf = [_rec] call _fnc_isQrf;
        private _curObj = _rec getOrDefault ["objective", ""];
        if (!_depot && { !_qrf } && { _task isEqualTo "DEFEND" } && { _curObj isEqualType "" } && { _curObj in _homeIds } && { _curObj isNotEqualTo _home }) then {
            if (_home isNotEqualTo "") then { _rec set ["homeTime", time]; };
            _home = _curObj;
        };

        if (_depot) then {
            // sent to a base by the planner (a damaged truck retreating to HQ): that base is home
            if (_task isEqualTo "DEFEND" && { _curObj in _homeIds } && { ((_objById getOrDefault [_curObj, createHashMap]) getOrDefault ["isBase", false]) isEqualTo true }) then {
                _home = _curObj;
            };
            if !((((_objById getOrDefault [_home, createHashMap]) getOrDefault ["isBase", false]) isEqualTo true) && { _home in _homeIds }) then {
                _home = [_cmd, _leaderPos] call AIC_fnc_nearestBase;
                if (_home isEqualTo "") then { _home = _hqId; };
            };
            private _front = _rec getOrDefault ["frontHome", ""];
            if (_front in _homeIds) then { _home = _front; };
        } else {
            if (_home isEqualTo "") then {
                _home = [_leaderPos] call _fnc_nearestHome;
                if (_home isEqualTo "") then { _home = _hqId; };
            } else {
                // idle away from home: join a local garrison
                if (_task isEqualTo "IDLE" && { !_qrf } && { _home in _homeIds } && { !([_grp, _objById get _home] call _fnc_atObjective) }) then {
                    private _local = [_leaderPos] call _fnc_nearestHome;
                    if (_local isNotEqualTo "") then { _home = _local; };
                };
            };
        };

        // idle but not at its (final) home: walk there. Otherwise dynamic
        // simulation parks it where it stands, and garrisonStatus counts it
        // as "incoming" for good, masking the home's deficit.
        if (
            !_homesOnly
            // a troop transport first gives squads near it the chance to ask for a ride,
            // and never leaves with somebody else's troops aboard; supply trucks go straight home
            && { if (_depot) then {
                !_held && { _supplyTruck || { (time - (_rec getOrDefault ["taskTime", 0])) > AIC_DEPOT_DELAY } } && { !([_grp] call _fnc_carrying) }
            } else {
                _task isEqualTo "IDLE"
            } }
            // groups that can walk (static weapons / artillery stay put)
            && { (_rec getOrDefault ["type", ""]) in _donorTypes }
            && { _home in _homeIds }
            && { !((hashValue _grp) in _queued) }
            && { !([_grp, _objById get _home] call _fnc_atObjective) }
        ) then {
            if ([_cmd, _grp, "DEFEND", (_objById get _home) get "pos", _home] call AIC_fnc_issueOrder) then {
                _sentHome = _sentHome + 1;
            };
        };

        if (_home isNotEqualTo (_rec getOrDefault ["home", ""])) then {
            _rec set ["home", _home];
            if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
                ["garrisonCycle: %1 group %2 home -> '%3'", [_side, groupId _grp, _home]] call AIC_fnc_log;
            };
        };
    };
} forEach _entries;
_cmd set ["homesAssigned", true];

// ------------------------------------------------------------ 2. status
// (homes only: AIC_fnc_allocateForces computes it right after this)
if (_homesOnly) exitWith { 0 };
private _status = [_cmd] call AIC_fnc_garrisonStatus;

// ------------------------------------------------------------ 2a. quick-reaction forces
private _qrfChanged = [_cmd, _entries, _homes, _objById, _side, _useQRF, _useMorale, _settleTasks, _queued] call AIC_fnc_garrisonQrf;
// a QRF assigned or cleared changes guard surpluses: refresh status
if (_qrfChanged > 0) then { _status = [_cmd] call AIC_fnc_garrisonStatus; };

// ------------------------------------------------------------ 3. transfers
private _moves = 0;

// hostile objective positions for frontline priority weighting (leaves garrisonStatus unchanged)
private _hostileObjPos = [];
{
    private _o = _x getOrDefault ["owner", sideUnknown];
    if (_o in [west, east, independent, civilian] && { _o isNotEqualTo _side } && { (_side getFriend _o) < AIC_HOSTILE_FRIEND }) then {
        _hostileObjPos pushBack (_x get "pos");
    };
} forEach (_objectives + ([_cmd] call AIC_fnc_enemyBases));
private _threats = (_cmd getOrDefault ["threats", []]) select {
    _x isEqualType createHashMap && { (_x getOrDefault ["pos", []]) isEqualType [] } && { count (_x get "pos") >= 2 }
};

// a place that is not ours now starts its count afresh when it is ours again
{
    if (!(_x in _status) && { ((_objById get _x) getOrDefault ["deficitCycles", 0]) > 0 }) then { (_objById get _x) set ["deficitCycles", 0]; };
} forEach (keys _objById);
// deficits: [-(deficit * priority), id, need, how much of it only the rear sends]
// (sort ascending = largest first)
private _deficits = [];
{
    private _need = (_y get "desired") - (_y get "present") - (_y getOrDefault ["incoming", 0]);
    private _obj = _objById getOrDefault [_x, createHashMap];
    // a deficit must last a few cycles before groups are moved for it
    // (what it wants because of a loss near by is no question of cycles)
    private _line = _y getOrDefault ["secondLine", 0];
    private _cycles = if (_need - _line > 2) then { (_obj getOrDefault ["deficitCycles", 0]) + 1 } else { 0 };
    if (count _obj > 0) then { _obj set ["deficitCycles", _cycles]; };
    if (_cycles >= AIC_DEFICIT_CYCLES || { _line > 0 && { _need > 2 } }) then {
        private _prio = _obj getOrDefault ["priority", 1];
        if !(_prio isEqualType 0) then { _prio = 1; };
        private _oPos = _obj getOrDefault ["pos", []];
        private _frontline = ((_y getOrDefault ["threat", 0]) > 0)
            || { _oPos isEqualType [] && { count _oPos >= 2 } && { (_hostileObjPos findIf { (_x distance2D _oPos) <= 2500 }) >= 0 } };
        private _effPrio = (_prio max 0.1) * ([1, 1.35] select _frontline);
        _deficits pushBack [-(_need * _effPrio), _x, _need, [_need, _line] select (_cycles >= AIC_DEFICIT_CYCLES)];
    };
} forEach _status;
_deficits sort true;

if (_maxMoves > 0 && { _deficits isNotEqualTo [] }) then {
    // donor candidates (static part of the filter)
    private _donors = _entries select {
        _x params ["_grp", "_rec"];
        private _home = _rec getOrDefault ["home", ""];
        private _homeEntry = _status getOrDefault [_home, createHashMap];
        (_rec getOrDefault ["type", ""]) in _donorTypes
        && { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }
        && { !((_rec getOrDefault ["antiAir", false]) isEqualTo true) }
        // a post the mission maker gave it, away from every garrison, stays manned
        && { (_rec getOrDefault ["outpost", []]) isEqualTo [] }
        // a base's quick-reaction force stays where it is
        && { !([_rec] call _fnc_isQrf) }
        // so does the reserve of an operation
        && { !((_rec getOrDefault ["opReserve", false]) isEqualTo true) }
        // the planner has already taken it (its order still in the queue)
        && { !((hashValue _grp) in _queued) }
        && { (_rec getOrDefault ["task", "IDLE"]) in _settleTasks }
        && { (_rec getOrDefault ["strength", 1]) > _threshold }
        // a broken group gathering or on its way home (AIC_fnc_recoverCycle), or holding out
        && { count (_rec getOrDefault ["recover", createHashMap]) == 0 && { !("holdOut" in _rec) } }
        // transfer cooldown: a group that changed home recently stays put
        && { (time - (_rec getOrDefault ["homeTime", -1e6])) >= _COOLDOWN }
        // settled: a home-less group or one physically at its home
        && { _home isEqualTo "" || { !(_home in _objById) } || { [_grp, _objById get _home] call _fnc_atObjective } }
        // never strip a threatened garrison
        && { count _homeEntry == 0 || { (_homeEntry getOrDefault ["threat", 0]) <= 0 } }
    };

    {
        if (_moves >= _maxMoves) exitWith {};
        _x params ["", "_targetId", "_need", "_fromRear"];
        private _target = _objById get _targetId;
        private _lostAt = (_status get _targetId) getOrDefault ["lostAt", []];
        private _targetPos = _target get "pos";
        private _isUrban = (_target getOrDefault ["urban", false]) isEqualTo true;
        private _enemyArmor = (_threats findIf {
            ((_x get "pos") distance2D _targetPos) <= AIC_THREAT_RADIUS
            && { (_x getOrDefault ["armorPower", 0]) > 0 }
        }) >= 0;

        // rank donors for this target: [baseRank, -surplus, roleRank, distance, index]
        private _ranked = [];
        {
            _x params ["_grp", "_rec"];
            private _home = _rec getOrDefault ["home", ""];
            if (_home isNotEqualTo _targetId && { (_rec getOrDefault ["objective", ""]) isNotEqualTo _targetId }) then {
                private _homeObj = _objById getOrDefault [_home, createHashMap];
                private _homeEntry = _status getOrDefault [_home, createHashMap];
                private _baseRank = if ((_homeObj getOrDefault ["isBase", false]) isEqualTo true) then { 0 } else { 1 };
                private _surplus = if (count _homeEntry > 0) then { _homeEntry getOrDefault ["surplus", 0] } else { 1e6 };
                private _dType = _rec getOrDefault ["type", "INF"];
                private _roleRank = call {
                    if (_enemyArmor) exitWith {
                        if (_dType in ["ARMOR", "MECH"]) exitWith { 0 };
                        if (_dType isEqualTo "MOTOR") exitWith { 1 };
                        2
                    };
                    if (_isUrban) exitWith {
                        if (_dType isEqualTo "INF") exitWith { 0 };
                        if (_dType in ["MECH", "MOTOR"]) exitWith { 1 };
                        2
                    };
                    if (_dType in ["ARMOR", "MECH"]) exitWith { 0 };
                    1
                };
                private _dLeader = [_grp] call AIC_fnc_groupLeader;
                if (!isNull _dLeader && { alive _dLeader }) then {
                    // (is it behind the front? the towns beside the lost one keep their squads)
                    private _rear = _baseRank == 0 || { count _homeObj == 0 }
                        || { (_lostAt findIf { (_x distance2D (_homeObj get "pos")) <= AIC_SECOND_LINE_RANGE }) < 0 };
                    // (setting "keepPosts": of the squads of a place one without posts first, one at a static weapon last, then the nearest)
                    private _held = if (_keepPosts) then { [_rec] call AIC_fnc_postsHeld } else { 0 };
                    _ranked pushBack [_baseRank, -_surplus, _roleRank, 1e5 * _held + ((getPosATL _dLeader) distance2D _targetPos), _forEachIndex, _rear];
                };
            };
        } forEach _donors;
        _ranked sort true;

        {
            if (_moves >= _maxMoves || { _need <= 2 }) exitWith {};
            if (_need <= _fromRear && { !(_x select 5) }) then { continue };
            private _entry = _donors select (_x select 4);
            _entry params ["_grp", "_rec"];
            private _power = _rec getOrDefault ["power", 0];
            if !(_power isEqualType 0) then { _power = 0; };

            // still eligible (an earlier transfer this cycle may have used it)
            // and the home surplus covers this group (hysteresis)
            if (
                _power > 0
                && { (_rec getOrDefault ["task", "IDLE"]) in _settleTasks }
                && { (_rec getOrDefault ["home", ""]) isNotEqualTo _targetId }
                // (a vehicle that would only wait for a safe road there)
                && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" || { !([_cmd, _rec, _targetPos] call AIC_fnc_roadClosed) } }
                && { [_cmd, _grp] call AIC_fnc_canLeaveGarrison }
            ) then {
                private _oldHome = _rec getOrDefault ["home", ""];
                if ([_cmd, _grp, "DEFEND", _targetPos, _targetId] call AIC_fnc_issueOrder) then {
                    _rec set ["home", _targetId];
                    _rec set ["homeTime", time];
                    _moves = _moves + 1;
                    _need = _need - _power;

                    // keep this cycle's bookkeeping consistent
                    private _oldEntry = _status getOrDefault [_oldHome, createHashMap];
                    if (count _oldEntry > 0) then {
                        _oldEntry set ["present", (_oldEntry get "present") - _power];
                        _oldEntry set ["surplus", (_oldEntry get "surplus") - _power];
                        (_oldEntry get "released") deleteAt (hashValue _grp);
                        private _gIdx = (_oldEntry get "groups") find _grp;
                        if (_gIdx >= 0) then { (_oldEntry get "groups") deleteAt _gIdx; };
                    };
                    private _newEntry = _status get _targetId;
                    _newEntry set ["incoming", (_newEntry getOrDefault ["incoming", 0]) + _power];

                    ["garrisonCycle: %1 moves group %2 (%3, power %4) from '%5' to '%6' (deficit %7)", [
                        _side, groupId _grp, _rec getOrDefault ["type", ""], _power,
                        _oldHome, _targetId, round (_need + _power)
                    ]] call AIC_fnc_log;
                } else {
                    // order not issued: give the reserved surplus back
                    private _oldEntry = _status getOrDefault [_oldHome, createHashMap];
                    if (count _oldEntry > 0) then {
                        (_oldEntry getOrDefault ["released", createHashMap]) deleteAt (hashValue _grp);
                    };
                };
            };
        } forEach _ranked;
    } forEach _deficits;
};

// ------------------------------------------------------------ 4. idle at home
// per home: [defenders, patrols, car groups, those of them on patrol, infantry among the defenders] already there
private _mix = createHashMap;
private _oldPatrols = ([_cmd, "garrisonPatrols"] call AIC_fnc_getSetting) <= 0;
private _postsFixed = ([_cmd, "vehiclePostsFixed"] call AIC_fnc_getSetting) isEqualTo true
    && { ([_cmd, "garrisonVehiclePosts"] call AIC_fnc_getSetting) isEqualTo true };
{
    _x params ["_grp", "_rec"];
    private _home = _rec getOrDefault ["home", ""];
    private _task = _rec getOrDefault ["task", "IDLE"];
    if (
        _home in _objById
        && { _task in ["DEFEND", "PATROL"] }
        && { (_rec getOrDefault ["objective", ""]) isEqualTo _home }
        && { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }
    ) then {
        private _m = _mix getOrDefault [_home, [0, 0, 0, 0, 0]];
        if (_task isEqualTo "DEFEND") then { _m set [0, (_m select 0) + 1]; } else { _m set [1, (_m select 1) + 1]; };
        if (_task isEqualTo "DEFEND" && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" }) then { _m set [4, (_m select 4) + 1]; };
        if ((_rec getOrDefault ["type", ""]) isEqualTo "MOTOR") then {
            _m set [2, (_m select 2) + 1];
            if (_task isEqualTo "PATROL") then { _m set [3, (_m select 3) + 1]; };
        };
        _mix set [_home, _m];
    };
} forEach _entries;

private _fnc_idle = {
    params ["_grp", "_rec"];
    private _home = _rec getOrDefault ["home", ""];
    if (
        (_rec getOrDefault ["task", "IDLE"]) isEqualTo "IDLE"
        && { (_rec getOrDefault ["type", ""]) in _donorTypes }
        && { count (_rec getOrDefault ["recover", createHashMap]) == 0 }
        && { _home in _homeIds }
        && { !((hashValue _grp) in _queued) }
        && { [_grp, _objById get _home] call _fnc_atObjective }
    ) then {
        private _homeObj = _objById get _home;
        private _m = _mix getOrDefault [_home, [0, 0, 0, 0, 0]];
        private _car = (_rec getOrDefault ["type", ""]) isEqualTo "MOTOR";
        private _foot = (_rec getOrDefault ["type", ""]) isEqualTo "INF";
        // transport-only crews (trucks) wait at home for rides instead of
        // patrolling, and nobody starts a patrol into a coming attack
        // (setting "garrisonPatrols"; posts and guns are for infantry: one squad of it at least holds the place)
        private _patrol = ([_cmd, _m select 0, _m select 1] call AIC_fnc_mayPatrol)
            && { !_foot || { _oldPatrols } || { (_m select 4) > 0 } }
            // infantry and armed cars patrol, tanks and APCs stand ready
            && { (_rec getOrDefault ["type", ""]) in ["INF", "MOTOR"] }
            && { !((_rec getOrDefault ["antiAir", false]) isEqualTo true) }
            && { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }
            // (told to stay: it goes to its post, AIC_fnc_holdPost)
            && { [_grp] call AIC_fnc_mayTake }
            // the quick-reaction force stands ready, it does not patrol
            && { !([_rec] call _fnc_isQrf) }
            // nor does a broken or shaky group (drainOrders agrees)
            && { !([_rec] call _fnc_shaken) }
            && { !([_homeObj, _status getOrDefault [_home, createHashMap]] call _fnc_alert) }
            // in a large place most cars stand in their posts before anything happens:
            // one in AIC_CAR_PATROLS (and one at least) drives round it
            && { !_car || { !_postsFixed } || { (_m select 3) < 1 max floor (((_m select 2) + 1) / AIC_CAR_PATROLS) }
                || { !(([_homeObj] call AIC_fnc_garrisonLayout) getOrDefault ["large", false]) } };
        private _task = if (_patrol) then { "PATROL" } else { "DEFEND" };
        if ([_cmd, _grp, _task, _homeObj get "pos", _home] call AIC_fnc_issueOrder) then {
            // (a truck crew does not hold the place, as in the count above)
            if (_task isEqualTo "DEFEND") then {
                if (_oldPatrols || { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }) then { _m set [0, (_m select 0) + 1]; };
            } else { _m set [1, (_m select 1) + 1]; };
            if (_foot && { _task isEqualTo "DEFEND" }) then { _m set [4, (_m select 4) + 1]; };
            if (_car) then {
                _m set [2, (_m select 2) + 1];
                if (_patrol) then { _m set [3, (_m select 3) + 1]; };
            };
            _mix set [_home, _m];
        };
    };
};
// first those who never patrol, then infantry, then cars: else the last ones of a place may be tanks, all others hold it
// by then, and nobody patrols (setting "garrisonPatrols"; with the old rule in any order)
private _deal = _entries;
if (!_oldPatrols) then {
    private _fnc_rank = {
        params ["", "_r"];
        private _t = _r getOrDefault ["type", ""];
        if (!(_t in ["INF", "MOTOR"]) || { (_r getOrDefault ["antiAir", false]) isEqualTo true } || { [_r] call _fnc_isQrf }) exitWith { 0 };
        [2, 1] select (_t isEqualTo "INF")
    };
    private _ranks = _entries apply { _x call _fnc_rank };
    _deal = [];
    {
        private _n = _x;
        { if ((_ranks select _forEachIndex) == _n) then { _deal pushBack _x; }; } forEach _entries;
    } forEach [0, 1, 2];
};
// (in the opening nearly every group gets its order here: as many in one go as fit into "openingSlice", one
// at least, with a frame between them. All of a large army in one frame would stop the server for a second or more)
private _slice = if (canSuspend && { (_cmd getOrDefault ["opening", false]) isEqualTo true }) then { [_cmd, "openingSlice"] call AIC_fnc_getSetting } else { 0 };
if (_slice > 0) then {
    private _i = 0;
    while { _i < count _deal } do {
        isNil {
            private _end = diag_tickTime + _slice;
            while { _i < count _deal } do {
                (_deal select _i) call _fnc_idle;
                _i = _i + 1;
                if (diag_tickTime >= _end) then { break };
            };
        };
        sleep 0.001;
    };
} else {
    { _x call _fnc_idle; } forEach _deal;
};

// ------------------------------------------------------------ 4a. the posts before the patrols
// those who held a place have gone and its patrols still walk round it: one squad a cycle comes in
// (setting "keepPosts"), until as many hold it as patrol
if (_keepPosts) then {
    private _foot = createHashMap; // home -> [squads on DEFEND, squads on PATROL as [distance, index]]
    {
        _x params ["_grp", "_rec"];
        private _home = _rec getOrDefault ["home", ""];
        private _task = _rec getOrDefault ["task", ""];
        if (
            !(_home in _homeIds)
            || { (_rec getOrDefault ["type", ""]) isNotEqualTo "INF" }
            || { !(_task in ["DEFEND", "PATROL"]) }
            || { (_rec getOrDefault ["objective", ""]) isNotEqualTo _home }
            || { count (_rec getOrDefault ["recover", createHashMap]) > 0 }
        ) then { continue };
        private _f = _foot getOrDefault [_home, [0, []], true];
        if (_task isEqualTo "DEFEND") then { _f set [0, (_f select 0) + 1]; } else {
            (_f select 1) pushBack [([_grp] call AIC_fnc_groupLeader) distance2D ((_objById get _home) get "pos"), _forEachIndex];
        };
    } forEach _entries;
    {
        _y params ["_hold", "_patrols"];
        if (count _patrols <= _hold) then { continue };
        _patrols sort true;
        private _home = _x;
        {
            (_entries select (_x select 1)) params ["_grp", "_rec"];
            // (not one with an order on its way, nor one in a fight)
            if ((hashValue _grp) in _queued || { (time - (_rec getOrDefault ["lastEngaged", -1e6])) < 60 }) then { continue };
            if ([_cmd, _grp, "DEFEND", (_objById get _home) get "pos", _home] call AIC_fnc_issueOrder) exitWith {
                ["garrisonCycle: %1 patrol %2 takes over posts at '%3', %4 squads hold it and %5 patrol", [_side, groupId _grp, _home, _hold, count _patrols]] call AIC_fnc_log;
            };
        } forEach _patrols;
    } forEach _foot;
};

// ------------------------------------------------------------ 5 & 6. stand-to & night sentries
// (one that waits to set out to an attack is still here and stands to with the others: AIC_fnc_setOutLater)
[_cmd, _entries, _status, _objById, [_cmd, true] call AIC_fnc_queuedGroups, _side, _donorTypes, _useMorale] call AIC_fnc_garrisonStandTo;

if (_moves > 0 || { _sentHome > 0 }) then {
    ["garrisonCycle: %1 ordered %2 garrison transfers, %3 groups sent home", [_side, _moves, _sentHome]] call AIC_fnc_log;
};

_moves
