/*
 * Name: AIC_fnc_frontPostures
 * Description:
 *   Each part of the front decides for itself (server; setting
 *   "frontPostures"), whatever the stance of the whole army is. Runs once
 *   per commander cycle, after AIC_fnc_scoreObjectives. Sets the objective
 *   key "posture":
 *     "ATTACK" - held by an enemy; the groups of ours within
 *                AIC_FRONT_RANGE that hold no threatened place are
 *                AIC_FRONT_ATTACK times as strong as what is known there
 *                (without anti-air crews, which never attack), and somebody
 *                has looked at it within AIC_RECON_MAX_AGE s.
 *                AIC_fnc_buildTargets makes it a target also when the
 *                stance is DEFENSIVE.
 *     "HOLD"   - ours, and the enemies seen there in the last
 *                AIC_EST_FRESH s are stronger than its defenders:
 *                nobody leaves its garrison for another job
 *                (AIC_fnc_canLeaveGarrison).
 *     "GIVE"   - ours, no base, and hopeless: for AIC_FRONT_GIVE_TIME s the
 *                enemies there have been AIC_FRONT_GIVE_LOW (aggression 0)
 *                to AIC_FRONT_GIVE_HIGH (1) times as strong as its
 *                defenders and everybody on the way to help them, and the
 *                defenders have taken losses. The garrison pulls back, under
 *                smoke, to the nearest place of ours that lies away from the
 *                enemy and is not in the same trouble (none: it holds). For
 *                AIC_FRONT_GIVEN_TIME s nobody is sent there as defender
 *                (objective key "givenUntil"; AIC_fnc_garrisonStatus,
 *                AIC_fnc_garrisonCycle, AIC_fnc_buildTargets). Taking it
 *                back is an attack like any other.
 *     ""       - nothing special.
 *   The reserve that waits behind a place (AIC_fnc_nearReserve) counts for
 *   GIVE and the planned withdrawal, not for HOLD: that is what it goes in for.
 *   Planned withdrawal (setting "plannedWithdrawal"): while the stance is
 *   DEFENSIVE a place that is no base is given up the same way before the
 *   enemy is there: for AIC_FRONT_GIVE_TIME s the enemies between it and
 *   AIC_FRONT_COMING m, none of them nearer than its radius + 400 m, have
 *   been that many times as strong as its defenders, and there is a place
 *   behind it to go to. Nobody smokes; its strongest infantry group stays as
 *   the rear guard (task "COVER", record "cover" = [until, from, to]) and
 *   follows after AIC_FRONT_COVER s or when the enemy gets there.
 *   The commander key "gaveUp" keeps [time, objective, place they go to] of
 *   the last one for AIC_fnc_report (a fourth element true: planned).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups pulled back
 *
 * Example:
 *   [_cmd] call AIC_fnc_frontPostures;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _objectives = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2} && {(_x getOrDefault ["id", ""]) isNotEqualTo ""}
};
if !(([_cmd, "frontPostures"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    {_x deleteAt "posture"; _x deleteAt "givenUntil"; _x deleteAt "giveSince"; _x deleteAt "leaveSince"} forEach _objectives;
    // (a rear guard is an ordinary group again)
    {
        if (_y isEqualType createHashMap && {(_y getOrDefault ["task", ""]) isEqualTo "COVER"}) then {[_y] call AIC_fnc_setIdle; _y deleteAt "cover"};
    } forEach (_cmd getOrDefault ["groupData", createHashMap]);
    0
};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _aggression = (([_cmd, "aggression"] call AIC_fnc_getSetting) max 0) min 1;
private _giveRatio = linearConversion [0, 1, _aggression, AIC_FRONT_GIVE_LOW, AIC_FRONT_GIVE_HIGH, true];

// the enemies on the ground seen lately: [position, power]
private _enemies = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _p = _x getOrDefault ["pos", []];
    private _pw = _x getOrDefault ["power", 0];
    if (count _p >= 2 && {_pw > 0} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_EST_FRESH}
        && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}) then {
        _enemies pushBack [[_p select 0, _p select 1, 0], _pw];
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
private _fnc_enemyAt = {
    params ["_p", "_r"];
    private _sum = 0;
    {if (((_x select 0) distance2D _p) < _r) then {_sum = _sum + (_x select 1)}} forEach _enemies;
    _sum
};

// a man throws smoke: the one nearest to a position (the enemy), or anybody
private _fnc_smoke = {
    params ["_g", ["_at", []]];
    private _men = ((units _g) select {alive _x && {!isPlayer _x} && {isNull objectParent _x} && {"SmokeShell" in (magazines _x)}})
        apply {[if (_at isEqualTo []) then {0} else {_x distance2D _at}, _x]};
    if (_men isEqualTo []) exitWith {};
    private _nearest = selectMin (_men apply {_x select 0});
    private _u = (_men select (_men findIf {(_x select 0) == _nearest})) select 1;
    [_u, "forceWeaponFire", ["SmokeShellMuzzle", "SmokeShellMuzzle"]] call AIC_fnc_do;
};

// the own groups that fight on the ground: [group, record, position, power, task, objective]
private _own = [];
{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"])}
        || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l) then {continue};
    private _pw = _rec getOrDefault ["power", 0];
    if !(_pw isEqualType 0) then {continue};
    private _task = _rec getOrDefault ["task", ""];
    private _obj = _rec getOrDefault ["objective", ""];
    if (_task isEqualTo "TRANSPORTED") then {
        private _final = _rec getOrDefault ["final", createHashMap];
        _task = _final getOrDefault ["task", ""];
        _obj = _final getOrDefault ["objective", ""];
    };
    _own pushBack [_g, _rec, getPosATL _l, _pw, _task, _obj];
} forEach _groupData;

// ---------------------------------------------------------------------------
// rear guards that have covered long enough
// ---------------------------------------------------------------------------
{
    _x params ["_g", "_rec", "_p"];
    private _cover = _rec getOrDefault ["cover", []];
    if (_cover isEqualTo []) then {continue};
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "COVER") then {_rec deleteAt "cover"; continue};
    _cover params ["_until", "_from", "_to"];
    private _toObj = [_cmd, _to] call AIC_fnc_getObjective;
    private _fromObj = [_cmd, _from] call AIC_fnc_getObjective;
    if (_now < _until && {count _fromObj > 0} && {([_p, 500] call _fnc_enemyAt) <= 0}) then {continue};
    _rec deleteAt "cover";
    [_g] call _fnc_smoke;
    if (count _toObj == 0) then {[_rec, true] call AIC_fnc_setIdle; continue};
    [_cmd, _g, "DEFEND", _toObj get "pos", _to, true] call AIC_fnc_issueOrder;
    [_g, "setSpeedMode", "FULL"] call AIC_fnc_do;
    ["%1: the rear guard %2 leaves '%3'", [_side, groupId _g, _from]] call AIC_fnc_log;
} forEach _own;

// ---------------------------------------------------------------------------
// the places we hold
// ---------------------------------------------------------------------------
private _planned = ([_cmd, "plannedWithdrawal"] call AIC_fnc_getSetting) isEqualTo true && {(_cmd getOrDefault ["stance", ""]) isEqualTo "DEFENSIVE"};
private _theirs = (_objectives + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
};
private _hopeless = [];
private _pressed = createHashMap; // id -> enemies there
// the reserve close behind the place in front (AIC_fnc_nearReserve): [id, power]
private _behind = ["", 0];
private _wait = _cmd getOrDefault ["nearReserve", createHashMap];
if (count (_wait getOrDefault ["pos", []]) >= 2) then {
    private _sum = 0;
    {
        _x params ["", "_rec", "_p", "_pw"];
        if ((_rec getOrDefault ["opReserve", false]) isEqualTo true && {(_p distance2D (_wait get "pos")) < 2 * AIC_NEAR_SAME}) then {_sum = _sum + _pw};
    } forEach _own;
    _behind = [_wait getOrDefault ["place", ""], _sum];
};
{
    private _obj = _x;
    private _id = _obj get "id";
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    private _ours = _owner isEqualTo _side || {_owner isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}};
    // (also a place that is nobody's by now: the "ATTACK" from when an enemy held it is over)
    _obj set ["posture", ""];
    if (!_ours) then {
        _obj deleteAt "giveSince";
        continue;
    };
    private _pos = _obj get "pos";
    private _reach = (_obj getOrDefault ["radius", 300]) + 400;
    private _e = [_pos, _reach] call _fnc_enemyAt;
    if (_e <= 0) then {
        _obj deleteAt "giveSince";
        if ((_obj getOrDefault ["givenUntil", -1]) > _now) then {_obj set ["posture", "GIVE"]; continue};
        // not there yet, but coming, and far too strong
        // (not those in a place their own side holds: a garrison stays where it is)
        private _coming = 0;
        if (_planned && {!(_obj getOrDefault ["isBase", false])}) then {
            {
                _x params ["_ep", "_epw"];
                if ((_ep distance2D _pos) < AIC_FRONT_COMING && {(_theirs findIf {((_x get "pos") distance2D _ep) < (_x getOrDefault ["radius", 300])}) < 0}) then {_coming = _coming + _epw};
            } forEach _enemies;
        };
        private _def = 0;
        if (_coming > 0) then {
            {
                _x params ["", "", "_p", "_pw", "_task", "_to"];
                if ((_p distance2D _pos) < _reach || {_to isEqualTo _id && {_task in ["DEFEND", "REINFORCE"]}}) then {_def = _def + _pw};
            } forEach _own;
        };
        if (_def > 0 && {_id isEqualTo (_behind select 0)}) then {_def = _def + (_behind select 1)};
        if (_def <= 0 || {_coming < _giveRatio * _def}) then {_obj deleteAt "leaveSince"; continue};
        private _since = _obj getOrDefault ["leaveSince", _now, true];
        if (_now - _since >= AIC_FRONT_GIVE_TIME) then {_hopeless pushBack [_obj, _coming, _def, true]};
        continue;
    };
    _obj deleteAt "leaveSince";
    _pressed set [_id, _e];
    // its defenders, and whoever is on the way to help them
    private _d = 0;
    private _hurt = false;
    {
        _x params ["", "_rec", "_p", "_pw", "_task", "_to"];
        if ((_p distance2D _pos) < _reach || {_to isEqualTo _id && {_task in ["DEFEND", "REINFORCE", "ATTACK"]}}) then {
            _d = _d + _pw;
            if ((_now - (_rec getOrDefault ["lastHit", -1e6])) < 120) then {_hurt = true};
        };
    } forEach _own;
    if (_e > _d) then {_obj set ["posture", "HOLD"]};
    if (_id isEqualTo (_behind select 0)) then {_d = _d + (_behind select 1)};
    if ((_obj getOrDefault ["givenUntil", -1]) > _now) then {_obj set ["posture", "GIVE"]; continue};
    if ((_obj getOrDefault ["isBase", false]) isEqualTo true || {!_hurt} || {_e < _giveRatio * (_d max 0.1)}) then {_obj deleteAt "giveSince"; continue};
    private _since = _obj getOrDefault ["giveSince", _now, true];
    if (_now - _since >= AIC_FRONT_GIVE_TIME) then {_hopeless pushBack [_obj, _e, _d]};
} forEach _objectives;

private _pulled = 0;
{
    _x params ["_obj", "_e", "_d", ["_inTime", false]];
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    // the middle of the enemies there: the way out leads away from it
    private _mid = [0, 0, 0];
    private _sum = 0;
    {
        if (((_x select 0) distance2D _pos) < ([1500, AIC_FRONT_COMING] select _inTime)) then {
            _mid = _mid vectorAdd ((_x select 0) vectorMultiply (_x select 1));
            _sum = _sum + (_x select 1);
        };
    } forEach _enemies;
    _mid = _mid vectorMultiply (1 / (_sum max 0.01));
    private _to = createHashMap;
    private _bestD = 1e12;
    {
        private _oid = _x get "id";
        private _p = _x get "pos";
        // (away from the enemy: not nearer to it, and not past it)
        private _angle = abs (((_pos getDir _p) - (_pos getDir _mid) + 540) % 360 - 180);
        if (_oid isEqualTo _id || {(_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side} || {(_x getOrDefault ["givenUntil", -1]) > _now}
            || {(_x getOrDefault ["posture", ""]) isEqualTo "HOLD"} || {(_p distance2D _mid) < ((_pos distance2D _mid) + 200)}
            || {_angle < 75 && {(_pos distance2D _mid) > 50}}) then {continue};
        private _dist = _p distance2D _pos;
        if (_dist < _bestD) then {_bestD = _dist; _to = _x};
    } forEach _objectives;
    if (count _to == 0) then {continue};
    private _toId = _to get "id";
    private _toPos = _to get "pos";
    _obj set ["givenUntil", _now + AIC_FRONT_GIVEN_TIME];
    _obj set ["posture", "GIVE"];
    _obj deleteAt "giveSince";
    _obj deleteAt "leaveSince";
    // the rear guard of a planned withdrawal: the strongest infantry group there
    private _guard = grpNull;
    if (_inTime) then {
        private _most = 0;
        private _squads = 0;
        {
            _x params ["_g", "_rec", "_p", "_pw", "_task"];
            if ((_rec getOrDefault ["type", ""]) isNotEqualTo "INF" || {!(_task in ["DEFEND", "PATROL", "IDLE"])}
                || {(_p distance2D _pos) > (_obj getOrDefault ["radius", 300])} || {(_rec getOrDefault ["brokenUntil", -1]) > _now}) then {continue};
            _squads = _squads + 1;
            if (_pw > _most) then {_most = _pw; _guard = _g};
        } forEach _own;
        if (_squads < 2) then {_guard = grpNull};
    };
    private _n = 0;
    {
        _x params ["_g", "_rec", "_p", "", "_task", "_on"];
        // on a ride there: in the air he is set down as planned, then on to the new
        // place; any other ride ends at once (as in AIC_fnc_assaultCycle)
        if ((_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {_on isEqualTo _id} && {_task in ["DEFEND", "REINFORCE"]}) then {
            private _inAir = (_rec getOrDefault ["paraStarted", false]) isEqualTo true || {(_rec getOrDefault ["ropeBusy", false]) isEqualTo true}
                || {(((_cmd getOrDefault ["airlifts", createHashMap]) getOrDefault [_rec getOrDefault ["airlift", ""], createHashMap]) getOrDefault ["phase", "LOAD"]) isNotEqualTo "LOAD"}
                || {((units _g) findIf {private _v = objectParent _x; alive _x && {!isNull _v} && {_v isKindOf "Air"} && {!([_v] call AIC_fnc_isLanded)}}) >= 0};
            if (_inAir) then {
                _rec set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +_toPos], ["objective", _toId]]];
                {_rec set _x} forEach [["taskPos", +_toPos], ["objective", _toId]];
            } else {
                [_cmd, _g, "DEFEND", _toPos, _toId, true] call AIC_fnc_issueOrder;
            };
            {_rec set _x} forEach [["home", _toId], ["homeTime", _now]];
            continue;
        };
        // (also those counter-attacking in the town, AIC_fnc_townDefence)
        private _fights = ((_rec getOrDefault ["townJob", []]) param [1, ""]) isEqualTo _id;
        private _there = _fights || {(_rec getOrDefault ["home", ""]) isEqualTo _id} || {_on isEqualTo _id};
        if (!_there || {!_fights && {!(_task in ["DEFEND", "PATROL", "IDLE", "REINFORCE"])}} || {(_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}
            || {_g getVariable ["AIC_hold", false]}
            // (one that holds out in the houses of a town goes when its way out is free)
            || {"holdOut" in _rec && {(([_obj] call AIC_fnc_garrisonLayout) getOrDefault ["blocks", []]) isNotEqualTo []}}) then {continue};
        _rec deleteAt "townJob";
        if (_g isEqualTo _guard) then {
            // stays where it stands, nobody gives it another job
            [_cmd, _g, false] call AIC_fnc_setGroupSim;
            {_rec set _x} forEach [["task", "COVER"], ["taskTime", _now], ["cover", [_now + AIC_FRONT_COVER, _id, _toId]], ["home", _toId], ["homeTime", _now]];
            continue;
        };
        // the man nearest to the enemy covers it with smoke
        if (!_inTime && {(_p distance2D _pos) < ((_obj getOrDefault ["radius", 300]) + 400)}) then {[_g, _mid] call _fnc_smoke};
        if ([_cmd, _g, "DEFEND", _toPos, _toId, true] call AIC_fnc_issueOrder) then {
            _rec set ["home", _toId];
            _rec set ["homeTime", _now];
            [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
            [_g, "setSpeedMode", "FULL"] call AIC_fnc_do;
            _n = _n + 1;
        };
    } forEach _own;
    _pulled = _pulled + _n;
    _cmd set ["gaveUp", [_now, _id, _toId, _inTime]];
    ["%1: '%2' cannot be held (%3 against %4): %5 groups pull back to '%6'%7", [_side, _id, _d toFixed 0, _e toFixed 0, _n, _toId,
        if (_inTime) then {" before the enemy is there" + (["", format [", %1 covers them", groupId _guard]] select (!isNull _guard))} else {""}]] call AIC_fnc_log;
} forEach _hopeless;

// ---------------------------------------------------------------------------
// the places an enemy holds
// ---------------------------------------------------------------------------
{
    private _obj = _x;
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    if (_owner isEqualTo _side || {_owner isEqualTo sideUnknown} || {(_side getFriend _owner) >= AIC_HOSTILE_FRIEND}) then {continue};
    _obj set ["posture", ""];
    private _seen = (_obj getOrDefault ["ownerTime", -1e6]) max (_obj getOrDefault ["reconTime", -1e6]);
    if ((_now - _seen) > AIC_RECON_MAX_AGE) then {continue};
    private _pos = _obj get "pos";
    private _known = ([_pos, (_obj getOrDefault ["radius", 300]) + AIC_OBJ_THREAT_RANGE] call _fnc_enemyAt) max (_obj getOrDefault ["estPower", 0]);
    private _mine = 0;
    {
        _x params ["", "_rec", "_p", "_pw", "_task"];
        if ((_p distance2D _pos) < AIC_FRONT_RANGE && {_task in ["DEFEND", "PATROL", "IDLE", "ATTACK"]}
            && {!((_rec getOrDefault ["home", ""]) in _pressed)}
            // (the planner sends them to no attack: AIC_fnc_availableGroups)
            && {!((_rec getOrDefault ["antiAir", false]) isEqualTo true)}) then {_mine = _mine + _pw};
    } forEach _own;
    if (_mine >= AIC_ATTACK_MIN_FORCE && {_mine >= AIC_FRONT_ATTACK * _known}) then {_obj set ["posture", "ATTACK"]};
} forEach _objectives;

_pulled
