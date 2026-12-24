/*
 * Name: AIC_fnc_settleIn
 * Description:
 *   A place just taken gets its garrison at once (setting "settleIn", needs "manageGarrisons"): whole
 *   squads on foot of those already in it are named, everybody else is free for the next attack from the
 *   first minute. Each commander cycle, right after AIC_fnc_updateObjectives, for each place of ours
 *   taken less than AIC_SETTLE_TIME s ago that is not dug in yet (with half of the garrison at its posts):
 *     - The garrison: what the place wants by its size (as in AIC_fnc_garrisonStatus), AIC_SETTLE_MORE of
 *       it more when a place of the enemy is within AIC_SETTLE_NEXT m (whether anybody has been seen there
 *       or not: he comes from next door), at least AIC_SETTLE_LEAST squads (one for a village with no
 *       enemy next door), at most AIC_SETTLE_MOST. The worn ones that are still fit first, then the fresh
 *       ones, the nearest first; both halves of a squad together. They get DEFEND at once, so that they
 *       have the first choice of guns and posts, and stay: record "settles" (until when) and "settlesAt"
 *       (objective id). Nobody takes them away or splits them meanwhile (AIC_fnc_availableGroups,
 *       AIC_fnc_canLeaveGarrison, ambushes, lookouts, search, relief, off duty).
 *       More are named while fewer than it wants are there in the first AIC_SETTLE_JOIN s, and later when
 *       less than AIC_SETTLE_KEEP of its power is left.
 *     - All others who have to do with the place are free, also those still on their way in: record "rests"
 *       (until when, AIC_SETTLE_REST s after the capture) and "restsAt". Without another job they wait in
 *       the place on DEFEND, but take no posts (AIC_fnc_monitorOrders) and no guns (AIC_fnc_manGun). Worn
 *       ones (AIC_CONSOLIDATE_WORN_AT) are not sent on before AIC_CONSOLIDATE_WORN s ("consolidateUntil").
 *     - When the enemy attacks it (an alarm with enemies of AIC_BRIEF_ENEMY power near it, not one man left
 *       behind in a house; posture "HOLD", or AIC_fnc_briefHolders says so) those who are
 *       still there take posts like the garrison and stay as long as the attack lasts (AIC_BRIEF_ON s at a
 *       time, until AIC_CONSOLIDATE_WORN s after the capture at most).
 *   Objective keys: "settle" = [time of the capture, power wanted, most power it had, least share of that
 *   since, s after the capture when half of its men were at their posts (-1 not yet), squads named that are
 *   still there ([group, name] each), s after the capture when it was dug in (-1 not yet)], for
 *   AIC_SETTLE_TIME s; "settleFree" (true while the others may go: AIC_fnc_garrisonStatus then wants no
 *   more than the garrison named). The log says who is named, who leaves and why, when half of them are at
 *   their posts, and at the end how it went.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - squads named in this call
 *
 * Example:
 *   [_cmd] call AIC_fnc_settleIn;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _on = ([_cmd, "settleIn"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _fnc_forget = {params ["_from", "_keys"]; {_from deleteAt _x} forEach _keys};
private _fnc_power = {private _sum = 0; {_sum = _sum + ((_groupData getOrDefault [_x, createHashMap]) getOrDefault ["power", 0])} forEach _this; _sum};

// why a squad that was named is no longer part of the garrison, "" = it is
private _fnc_gone = {
    params ["_g", "_id"];
    if (isNull _g) exitWith {"it is gone (its men are dead or have joined another squad)"};
    private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
    if (([_rec] call AIC_fnc_squadSize) == 0) exitWith {"its men are dead"};
    if ((_rec getOrDefault ["brokenUntil", -1]) > _now) exitWith {"it is broken"};
    if (count (_rec getOrDefault ["recover", createHashMap]) > 0) exitWith {"it goes back for new men"};
    if ((_rec getOrDefault ["townJob", []]) isNotEqualTo []) exitWith {""};
    private _task = _rec getOrDefault ["task", ""];
    private _at = _rec getOrDefault ["objective", ""];
    if (_at isEqualTo "") then {_at = _rec getOrDefault ["home", ""]};
    if (_at isEqualTo _id && {_task in ["DEFEND", "PATROL", "IDLE", "SEARCH", "PURSUE", "CLEAR"]}) exitWith {""};
    format ["order %1 at '%2'", _task, _at]
};

// ------------------------------------------------------------ the places
private _places = createHashMap; // objective id -> [objective, settlers, the others] (hash values of groups)
{
    if !(_x isEqualType createHashMap) then {continue};
    private _obj = _x;
    private _id = _obj getOrDefault ["id", ""];
    private _name = _obj getOrDefault ["name", ""];
    private _taken = _obj getOrDefault ["takenTime", -1e6];
    private _ago = round (_now - _taken);
    private _held = (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side && {(_obj getOrDefault ["givenUntil", -1]) <= _now};
    private _settle = _obj getOrDefault ["settle", []];
    // (a place with little to build is done at once: not before half of the garrison is at its posts)
    private _dug = ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["done", false]) isEqualTo true && {(_settle param [4, -1]) >= 0 || {_ago > AIC_SETTLE_REST}};
    private _live = _on && {_held} && {(_now - _taken) < AIC_SETTLE_TIME} && {count (_obj getOrDefault ["pos", []]) >= 2};
    if (_settle isNotEqualTo []) then {
        // who has left?
        _settle set [5, (_settle select 5) select {
            _x params ["_g", "_called"];
            private _why = [_g, _id] call _fnc_gone;
            if (_why isNotEqualTo "") then {
                ["%1: '%2': named group %3 leaves after %4 s: %5", [_side, _name, _called, round (_now - (_settle select 0)), _why]] call AIC_fnc_log;
            };
            _why isEqualTo ""
        }];
        private _have = ((_settle select 5) apply {hashValue (_x select 0)}) call _fnc_power;
        if ((_settle select 2) > 0) then {_settle set [3, (_settle select 3) min (_have / (_settle select 2))]};
        if (_dug && {(_settle select 6) < 0}) then {
            _settle set [6, _ago];
            ["%1: '%2' is dug in %3 s after its capture, its garrison need not stay any more", [_side, _name, _ago]] call AIC_fnc_log;
        };
        if (!_live || {(_settle select 0) isNotEqualTo _taken}) then {
            ["%1: '%2' %3 %4 s after its capture: its garrison never had less than %5 percent of its power, half of its men at posts %6, dug in %7", [
                _side, _name, ["is no longer held", "is an ordinary place again"] select _held, round (_now - (_settle select 0)), round (100 * (_settle select 3)),
                if ((_settle select 4) < 0) then {"never"} else {format ["after %1 s", _settle select 4]},
                if ((_settle select 6) < 0) then {"not yet"} else {format ["after %1 s", _settle select 6]}
            ]] call AIC_fnc_log;
            [_obj, ["settle", "settleFree"]] call _fnc_forget;
        };
    };
    if (_live && {!_dug}) then {_places set [_id, [_obj, [], []]]} else {_obj deleteAt "settleFree"};
} forEach (_cmd getOrDefault ["objectives", []]);

// ------------------------------------------------------------ the squads
if (count _places == 0 && {!(_cmd getOrDefault ["settling", false])}) exitWith {0};
_cmd set ["settling", count _places > 0]; // (once more after the last one, to clear the marks)
{
    private _rec = _y;
    // (vehicles that stay with the garrison: AIC_fnc_settleArmour)
    if (!(_rec isEqualType createHashMap) || {"settlesArmour" in _rec}) then {continue};
    private _task = _rec getOrDefault ["task", ""];
    private _id = _rec getOrDefault ["objective", ""];
    if (_id isEqualTo "" && {_task isEqualTo "IDLE"}) then {_id = _rec getOrDefault ["home", ""]};
    if ("settles" in _rec && {!(_id in _places) || {(_rec get "settlesAt") isNotEqualTo _id} || {([_rec getOrDefault ["group", grpNull], _id] call _fnc_gone) isNotEqualTo ""}}) then {
        [_rec, ["settles", "settlesAt"]] call _fnc_forget;
    };
    if ("rests" in _rec && {!(_id in _places) || {(_rec get "restsAt") isNotEqualTo _id}}) then {[_rec, ["rests", "restsAt"]] call _fnc_forget};
    if (!(_id in _places) || {!(_task in ["ATTACK", "DEFEND", "PATROL", "IDLE", "SEARCH", "PURSUE", "CLEAR"])} || {!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"])}
        || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true} || {(_rec getOrDefault ["antiAir", false]) isEqualTo true}
        || {isNull ([_rec getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader)}) then {continue};
    ((_places get _id) select ([2, 1] select ("settles" in _rec))) pushBack _x;
} forEach _groupData;
if (count _places == 0) exitWith {0};

private _his = [_cmd, 0] call AIC_fnc_enemyPlaces;
private _queued = [_cmd] call AIC_fnc_queuedGroups;
private _perPriority = ([_cmd, "garrisonPerPriority"] call AIC_fnc_getSetting) max 0;
private _press = ([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true;
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
// his men on the ground seen lately: [position, power]
private _seen = [];
{
    if (!(_x isEqualType createHashMap) || {(_now - (_x getOrDefault ["lastSeen", -1e6])) >= AIC_BRIEF_CALM} || {(_x getOrDefault ["airborne", false]) isEqualTo true}
        || {count (_x getOrDefault ["pos", []]) < 2}) then {continue};
    _seen pushBack [_x get "pos", _x getOrDefault ["power", 0]];
} forEach (_cmd getOrDefault ["knownEnemies", []]);
private _fnc_spirit = {(_this getOrDefault ["strength", 1]) min ([1, _this getOrDefault ["morale", 1]] select _useMorale)};
private _told = 0;
{
    private _id = _x;
    _y params ["_obj", "_stay", "_rest"];
    private _pos = _obj get "pos";
    private _name = _obj getOrDefault ["name", ""];
    private _radius = _obj getOrDefault ["radius", 300];
    private _taken = _obj get "takenTime";
    private _alarm = _obj getOrDefault ["alarmTime", -1e6];
    private _near = 0;
    {if (((_x select 0) distance2D _pos) < _radius + AIC_OBJ_THREAT_RANGE) then {_near = _near + (_x select 1)}} forEach _seen;
    private _attacked = (_alarm > _taken && {(_now - _alarm) < AIC_BRIEF_CALM} && {_near >= AIC_BRIEF_ENEMY}) || {(_obj getOrDefault ["posture", ""]) isEqualTo "HOLD"}
        || {(_obj getOrDefault ["briefWaits", -1]) isEqualTo _taken};
    private _next = (_his findIf {((_x select 0) distance2D _pos) < AIC_SETTLE_NEXT}) >= 0;
    private _priority = _obj getOrDefault ["priority", 1];
    private _settle = _obj getOrDefault ["settle", []];
    private _first = _settle isEqualTo [];
    if (_first) then {
        private _own = _obj getOrDefault ["garrison", 0];
        private _size = if (_own > 0) then {_own} else {_perPriority * ([_priority, 2] select ((_obj getOrDefault ["isBase", false]) isEqualTo true))};
        _settle = [_taken, _size * ([1, 1 + AIC_SETTLE_MORE] select _next), 0, 1, -1, [], -1];
    };
    _settle params ["", "_wants", "_most"];

    // ------------------------------------------------------------ who stays
    private _have = _stay call _fnc_power;
    private _early = _first || {(_now - _taken) < AIC_SETTLE_JOIN};
    if (_first || {_early && {_have < _wants}} || {_have < AIC_SETTLE_KEEP * _most}) then {
        // [told to hold it 0 / fit 1 / fresh 2 / unfit 3, m, hash value]
        private _order = [];
        {
            private _rec = _groupData get _x;
            private _g = _rec get "group";
            private _d = ([_g] call AIC_fnc_groupLeader) distance2D _pos;
            if ((_rec get "type") isNotEqualTo "INF" || {_d > _radius} || {_x in _queued} || {(_rec get "task") isEqualTo "SEARCH"} || {(_rec getOrDefault ["brokenUntil", -1]) > _now}
                || {(_rec getOrDefault ["opReserve", false]) isEqualTo true} || {(_rec getOrDefault ["role", ""]) isNotEqualTo ""} || {(_rec getOrDefault ["helpFor", ""]) isNotEqualTo ""}
                || {count (_rec getOrDefault ["recover", createHashMap]) > 0} || {"holdOut" in _rec} || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []}
                || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
            private _spirit = _rec call _fnc_spirit;
            private _fit = _spirit >= AIC_RELIEF_STRENGTH && {([_rec] call AIC_fnc_squadSize) >= AIC_SETTLE_MEN} && {(_rec getOrDefault ["ammo", 1]) >= AIC_AMMO_OUT};
            _order pushBack [
                switch (true) do {
                    case (_g getVariable ["AIC_hold", false]): {0};
                    case (!_fit): {3};
                    case (_spirit < AIC_CONSOLIDATE_WORN_AT): {1};
                    default {2};
                },
                _d, _x
            ];
        } forEach _rest;
        _order sort true;
        _order = _order apply {_x select 2};
        private _least = [1, AIC_SETTLE_LEAST] select (_next || {_priority > 1});
        private _goal = [_most, _wants max _most] select _early;
        // (the halves of one squad count as one)
        private _squads = []; // a team id, or -1
        private _fnc_count = {
            private _t = (_groupData get _this) getOrDefault ["teamId", 0];
            if (_t > 0) then {_squads pushBackUnique _t} else {_squads pushBack -1};
            _t
        };
        {_x call _fnc_count} forEach _stay;
        private _new = [];
        {
            if (_x in _new) then {continue};
            if (count _squads >= AIC_SETTLE_MOST || {_have >= _goal && {!_early || {count _squads >= _least}}}) then {break};
            private _team = _x call _fnc_count;
            private _both = if (_team > 0) then {_order select {((_groupData get _x) getOrDefault ["teamId", 0]) == _team}} else {[_x]};
            _new append _both;
            _have = _have + (_both call _fnc_power);
        } forEach _order;
        private _men = 0;
        {
            private _rec = _groupData get _x;
            private _g = _rec get "group";
            [_rec, ["rests", "restsAt", "briefed", "passes", "consolidateUntil"]] call _fnc_forget;
            if ((_rec get "task") isNotEqualTo "DEFEND" || {(_rec getOrDefault ["objective", ""]) isNotEqualTo _id}) then {
                [_rec] call AIC_fnc_setIdle;
                [_cmd, _g, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder;
            };
            {_rec set _x} forEach [["home", _id], ["homeTime", _now], ["settles", _taken + AIC_SETTLE_TIME], ["settlesAt", _id]];
            (_settle select 5) pushBack [_g, groupId _g];
            _men = _men + ([_rec] call AIC_fnc_squadSize);
        } forEach _new;
        _stay append _new;
        _rest = _rest - _new;
        _told = _told + count _new;
        if (_new isNotEqualTo []) then {
            private _names = _new apply {groupId ((_groupData get _x) get "group")};
            [["%1: '%2', more named for its garrison: %3 (%4 men)", "%1: '%2' taken, garrison named: %3 (%4 men)"] select _first, [_side, _name, _names, _men]] call AIC_fnc_log;
            ["%1: '%2', %3 s after its capture: power %4 of %5 wanted stays, %6 others are free", [_side, _name, round (_now - _taken), round _have, round _wants, count _rest]] call AIC_fnc_log;
        };
    };
    if (_stay isEqualTo []) then {
        // (nobody is inside yet, or all are gone: as without this setting)
        _obj deleteAt "settleFree";
        {[_groupData get _x, ["rests", "restsAt"]] call _fnc_forget} forEach _rest;
        continue;
    };
    _settle set [2, _most max _have];
    _obj set ["settle", _settle];

    // ------------------------------------------------------------ is it at its posts?
    if ((_settle select 4) < 0) then {
        private _men = [];
        {_men append ((units ((_groupData get _x) get "group")) select {alive _x})} forEach _stay;
        private _guns = {(objectParent _x) isKindOf "StaticWeapon"} count _men;
        private _at = _guns + ({isNull objectParent _x && {(_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo []}} count _men);
        if (_men isNotEqualTo [] && {_at >= (count _men) / 2}) then {
            _settle set [4, round (_now - _taken)];
            ["%1: '%2': %3 of the %4 men of its garrison are at their posts %5 s after its capture, %6 of them at guns", [_side, _name, _at, count _men, round (_now - _taken), _guns]] call AIC_fnc_log;
        };
    };

    // ------------------------------------------------------------ the others
    if (_attacked) then {_obj deleteAt "settleFree"} else {_obj set ["settleFree", true]};
    private _until = _taken + AIC_SETTLE_REST;
    // (the other half of a squad that is named comes in as always and joins it, AIC_fnc_teamCycle: it is not
    // free, or it would be sent on alone)
    private _teams = (_stay apply {(_groupData get _x) getOrDefault ["teamId", 0]}) - [0];
    {
        private _rec = _groupData get _x;
        private _g = _rec get "group";
        if (_attacked || {_until <= _now} || {_g getVariable ["AIC_hold", false]}) then {
            [_rec, ["rests", "restsAt"]] call _fnc_forget;
            // (called back: who is still there stays while it lasts)
            if (_attacked && {(_rec get "task") isEqualTo "DEFEND"} && {!((_rec getOrDefault ["opReserve", false]) isEqualTo true)} && {!(_x in _queued)}
                && {(([_g] call AIC_fnc_groupLeader) distance2D _pos) < _radius * 1.5}) then {
                private _to = (_now + AIC_BRIEF_ON) min (_taken + AIC_CONSOLIDATE_WORN);
                if (_to > _now) then {_rec set ["consolidateUntil", (_rec getOrDefault ["consolidateUntil", -1]) max _to]};
            };
            continue;
        };
        if ((_rec getOrDefault ["teamId", 0]) in _teams) then {
            [_rec, ["rests", "restsAt"]] call _fnc_forget;
            continue;
        };
        // (who has posts already keeps them until he goes)
        if (!("rests" in _rec) && {([_rec] call AIC_fnc_postsHeld) > 0}) then {continue};
        _rec set ["rests", _until];
        _rec set ["restsAt", _id];
        // (a worn one gets its breath back, unless it is still far out: as in AIC_fnc_monitorOrders)
        if ((_rec call _fnc_spirit) < AIC_CONSOLIDATE_WORN_AT && {!_press || {(([_g] call AIC_fnc_groupLeader) distance2D _pos) < AIC_CONSOLIDATE_RANGE}}) then {_rec set ["consolidateUntil", (_rec getOrDefault ["consolidateUntil", -1]) max (_taken + AIC_CONSOLIDATE_WORN)]};
    } forEach _rest;
} forEach _places;

_told
