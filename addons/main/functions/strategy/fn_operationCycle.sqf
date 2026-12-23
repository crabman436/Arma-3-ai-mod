/*
 * Name: AIC_fnc_operationCycle
 * Description:
 *   The commander's operation (setting "operations"): one plan that lasts,
 *   instead of the best targets picked afresh every cycle. Runs after
 *   AIC_fnc_scoreObjectives and before AIC_fnc_allocateForces, which reads it.
 *   The commander key "operation" (HashMap, empty = none) holds:
 *     "n"         - number of the operation
 *     "main"      - objective of the main attack, "supports" - objectives of
 *                   the supporting attacks, best first (within
 *                   AIC_OP_SUPPORT_RANGE of the main attack; as many are
 *                   staffed as the planner has attacks to give)
 *     "place"     - held objective nearest to the main attack ("" = none):
 *                   the reserve waits there. While that place is fought over
 *                   it stays and is not sent in; lost, or given up
 *                   (AIC_fnc_frontPostures, "givenUntil"): the next one
 *     "start"     - time it was planned
 *     "men"       - objective id -> men sent into that attack so far
 *     "reserveTo" - attack the reserve goes to ("" = still held back)
 *   While an operation runs only its objectives are attacked anew (places
 *   nobody holds are still walked into, a lost base is still retaken), and
 *   the main attack is staffed first (its "score" is raised above the other
 *   attacks', the supports follow).
 *   Which place comes first: the one with the best score; an attack already
 *   under way before that. With setting "frontTownsFirst" a place that lies
 *   behind another one the enemy holds, seen from the nearest place of ours
 *   (AIC_OP_BEHIND), comes after all others: every road to it leads past
 *   that one. It can be a supporting attack, but that does not become the
 *   main one before those in front. Not once the attack on it has met the
 *   enemy, and a lost base is never put off. And an attack on a place whose
 *   holder nobody knows (a squad that was to walk in, say) is under way only
 *   once it has gone in.
 *   A place he was asked to attack next (commander key "wish",
 *   AIC_fnc_attackNext) comes before all others but a lost base; an
 *   operation nobody has set out for ends for it.
 *   Reserve: goes in where it goes well (a group inside the place or a block
 *   cleared, with few losses in that attack), else to the main attack
 *   AIC_OP_RESERVE_WAIT s after its first contact; not once losses near the
 *   limit: then it stays and covers the others.
 *   The next aim (setting "keepPressure"): once it goes well at the main
 *   attack and no supporting attack is under way, the place attacked next is
 *   chosen ("next") and the reserve is kept for it. AIC_fnc_allocateForces
 *   adds fresh squads to the reserve and has a scout look at the place. The
 *   reserve goes into the main attack after all when that makes no headway
 *   for AIC_NEXT_HOLD s, costs half of what the operation may cost (both also
 *   when the attackers were thrown out again), or AIC_OP_RESERVE_WAIT s after
 *   contact; a second one forms ("reserveSent") once that attack gets on
 *   again. As long as somebody is in the place that has no upper limit, else
 *   the one above. There is no next aim while a lost base (source "BASE") can
 *   be attacked: its counter-attack comes first and needs the men.
 *   Each group of the reserve is told which attack it is kept for (record
 *   "readyFor" = [objective id, time it was told]): the order for that one is
 *   only a signal then, AIC_fnc_queueOrder counts its delay from that time.
 *   Those who hold the place just taken are told of the operation as well
 *   (AIC_fnc_briefHolders, setting "briefWhileHolding").
 *   When the place is taken the next operation starts at once with
 *     "gather"    - time it was planned: nobody sets out before enough for the
 *                   place are free, AIC_NEXT_GATHER s at most
 *     "left"      - time the force set out, "wave" - the last ones to follow it
 *   and the reserve goes along ("reserveAlong"), unless the enemy is attacking
 *   the place it waits at: then it stays there and fights, and goes later like
 *   any reserve.
 *   The operation ends when
 *     "taken"   - the main objective is ours,
 *     "losses"  - the share of its men lost passes AIC_OP_LOSS_LOW (aggression
 *                 0) to AIC_OP_LOSS_HIGH (1), with AIC_OP_LOSS_MEN or more
 *                 sent: its assaults are called off (assault "callOff",
 *                 AIC_fnc_assaultCycle),
 *     "failed"  - the main attack failed (AIC_fnc_assaultCycle) and no
 *                 supporting attack goes well; one that does becomes the main
 *                 attack instead,
 *     "stalled" - nobody set out for the main attack in AIC_OP_STALE s (too
 *                 strong for us, say), not counting the time a scout is on
 *                 his way there, an order to attack it is still on its way
 *                 to a group, nor before AIC_OP_STALE_REST s after those who
 *                 took the last place have held it (record
 *                 "consolidateUntil"): that objective is passed
 *                 over for twice as long, and a supporting attack under way
 *                 becomes the main one instead, if there is one. At once with
 *                 setting "carefulCounters" when the planner has too little for
 *                 the counter-attack on a place lost lately (objective
 *                 "tooWeak", AIC_fnc_allocateForces), nobody holds or scouts
 *                 for it any more and there is another aim: the rest of the
 *                 war does not wait for it. Not for a lost base,
 *     "defence" - the stance is DEFENSIVE and nothing is being assaulted.
 *   Then the army draws breath (commander "operationPause", no new attack
 *   until then: AIC_OP_PAUSE_WON s after a success, or AIC_OP_PAUSE_PRESS s
 *   with setting "keepPressure" and few losses (none if the next aim is
 *   known), AIC_OP_PAUSE_LOST s after a
 *   failure, none after "stalled", "strong" and "roads": no road there but
 *   past another enemy place) and the reserve is an ordinary force
 *   again (record "opReserve"). "operationEnd" keeps [time, main, reason].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   HASHMAP - the operation, empty when there is none
 *
 * Example:
 *   [_cmd] call AIC_fnc_operationCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {createHashMap};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _op = _cmd getOrDefault ["operation", createHashMap];
if !(_op isEqualType createHashMap) then {_op = createHashMap};

private _fnc_end = {
    params ["_reason", "_pause", ["_keepReserve", false]];
    ["%1: operation %2 against '%3' ends: %4", [_side, _op get "n", _op get "main", _reason]] call AIC_fnc_log;
    _cmd set ["operationEnd", [time, _op get "main", _reason]];
    _cmd set ["operationPause", time + _pause];
    if (!_keepReserve) then {
        {
            if (_y isEqualType createHashMap) then {_y deleteAt "opReserve"; _y deleteAt "readyFor"};
        } forEach _groupData;
    };
    _op = createHashMap;
    _cmd set ["operation", _op];
};

if !(([_cmd, "operations"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    if (count _op > 0) then {["switched off", 0] call _fnc_end};
    _cmd deleteAt "operationPause";
    createHashMap
};

private _objectives = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2} && {(_x getOrDefault ["id", ""]) isNotEqualTo ""}
};
private _byId = createHashMap;
{_byId set [_x get "id", _x]} forEach _objectives;
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
private _stance = _cmd getOrDefault ["stance", "BALANCED"];
private _aggression = (([_cmd, "aggression"] call AIC_fnc_getSetting) max 0) min 1;
private _lossLimit = linearConversion [0, 1, _aggression, AIC_OP_LOSS_LOW, AIC_OP_LOSS_HIGH, true];
private _press = ([_cmd, "keepPressure"] call AIC_fnc_getSetting) isEqualTo true;

private _fnc_ours = {
    params ["_id"];
    ((_byId getOrDefault [_id, createHashMap]) getOrDefault ["owner", sideUnknown]) isEqualTo _side
};
// the place he was asked to attack next (AIC_fnc_attackNext), until it is his
private _wish = _cmd getOrDefault ["wish", ""];
if (_wish isNotEqualTo "" && {!(_wish in _byId) || {[_wish] call _fnc_ours}}) then {
    _cmd deleteAt "wish";
    _wish = "";
};
private _fnc_cooling = {
    params ["_obj"];
    private _until = _obj getOrDefault ["failedUntil", -1];
    _until isEqualType 0 && {_until > time}
};
// a place that can be attacked: held by an enemy, or by nobody
private _fnc_open = {
    params ["_obj"];
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    if (_owner isEqualTo _side) exitWith {false};
    if (_owner isEqualTo sideUnknown) exitWith {(_obj getOrDefault ["prevOwner", sideUnknown]) isNotEqualTo _side};
    (_side getFriend _owner) < AIC_HOSTILE_FRIEND
};

// given up as hopeless (AIC_fnc_frontPostures): everybody was called out of it
private _fnc_given = {
    params ["_id"];
    ((_byId getOrDefault [_id, createHashMap]) getOrDefault ["givenUntil", -1]) > time
};
// a place of ours the enemy fights us for (nobody's now, ours before), and we for it
private _fnc_fought = {
    params ["_id"];
    private _obj = _byId getOrDefault [_id, createHashMap];
    count _obj > 0 && {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown} && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}
    && {!([_id] call _fnc_given)}
};
// a base of ours that was lost and can be attacked: that comes first
private _fnc_baseLost = {
    params ["_without"];
    (_objectives findIf {
        (_x getOrDefault ["source", ""]) isEqualTo "BASE" && {(_x get "id") isNotEqualTo _without}
        && {[_x] call _fnc_open} && {!([_x] call _fnc_cooling)} && {(_x getOrDefault ["opSkipUntil", -1]) < time}
    }) >= 0
};

// the place he was asked for can be the main attack now (a lost base comes first)
private _fnc_wishNow = {
    _wish isNotEqualTo "" && {
        private _obj = _byId get _wish;
        [_obj] call _fnc_open && {!([_obj] call _fnc_cooling)} && {(_obj getOrDefault ["opSkipUntil", -1]) < time} && {!([_wish] call _fnc_baseLost)}
    }
};

// how an attack goes: [progress 0..1, share of its men lost, somebody is in]
private _fnc_state = {
    params ["_id"];
    private _men = (_op get "men") getOrDefault [_id, []];
    private _lost = if (_men isEqualTo []) then {0} else {({!alive _x || {_x getVariable ["AIC_prisoner", false]}} count _men) / (count _men)};
    private _obj = _byId getOrDefault [_id, createHashMap];
    if (count _obj == 0) exitWith {[0, _lost, false]};
    if ([_id] call _fnc_ours) exitWith {[1, _lost, true]};
    private _assault = _assaults getOrDefault [_id, createHashMap];
    if ((_assault getOrDefault ["state", ""]) isNotEqualTo "GO") exitWith {[0, _lost, false]};
    private _blocks = count (_assault getOrDefault ["blocks", []]);
    private _cleared = count (_assault getOrDefault ["cleared", []]);
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _alive = _men select {alive _x};
    private _in = {(_x distance2D _pos) < _radius} count _alive;
    private _share = if (_alive isEqualTo []) then {0} else {_in / (count _alive)};
    private _progress = if (_blocks > 0) then {(_cleared / _blocks) max (_share * 0.3)} else {_share * 0.7};
    [_progress, _lost, _cleared > 0 || {_in >= 4}]
};

// (the same squads as AIC_fnc_allocateForces counts: not who is broken, on the run or gone back
// for new men. Nobody can send them, and one of them would keep a new reserve from forming)
private _fnc_reserveCount = {
    {_x isEqualType createHashMap && {(_x getOrDefault ["opReserve", false]) isEqualTo true} && {count (_x getOrDefault ["recover", createHashMap]) == 0}
        && {(_x getOrDefault ["brokenUntil", -1]) <= time} && {(_x getOrDefault ["task", ""]) isNotEqualTo "RETREAT"}} count (values _groupData)
};

// setting "frontTownsFirst": this place lies behind another one the enemy holds,
// seen from the nearest place of ours (the one given counts as ours: it falls
// next), and nobody of ours is fighting for it yet
private _frontFirst = ([_cmd, "frontTownsFirst"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_putOff = {
    params ["_obj", ["_falls", ""]];
    if (!_frontFirst || {(_obj getOrDefault ["source", ""]) isEqualTo "BASE"}) exitWith {false};
    if (((_assaults getOrDefault [_obj get "id", createHashMap]) getOrDefault ["contactTime", -1]) >= 0) exitWith {false};
    private _to = _obj get "pos";
    private _from = [];
    private _held = [];
    {
        if ((_x get "id") isEqualTo _falls || {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {
            if (_from isEqualTo [] || {((_x get "pos") distance2D _to) < (_from distance2D _to)}) then {_from = _x get "pos"};
        } else {
            if ((_x get "id") isNotEqualTo (_obj get "id") && {(_x getOrDefault ["owner", sideUnknown]) isNotEqualTo sideUnknown} && {[_x] call _fnc_open}) then {_held pushBack (_x get "pos")};
        };
    } forEach _objectives;
    if (_from isEqualTo []) exitWith {false};
    private _length = (_from distance2D _to) max 1;
    private _dx = ((_to select 0) - (_from select 0)) / _length;
    private _dy = ((_to select 1) - (_from select 1)) / _length;
    (_held findIf {
        private _ax = (_x select 0) - (_from select 0);
        private _ay = (_x select 1) - (_from select 1);
        private _along = _ax * _dx + _ay * _dy;
        _along > 0 && {_along < _length} && {abs (_ax * _dy - _ay * _dx) < AIC_OP_BEHIND}
    }) >= 0
};

// the places an operation can go for, best first: [under assault 1/0, score,
// objective], without the one given
private _fnc_aims = {
    params ["_without"];
    // a place for one squad to walk into (AIC_fnc_buildTargets). In the first
    // cycle the planner has not judged yet: nobody holds it, nobody was seen
    // there and it is not important
    private _seenThere = (_cmd getOrDefault ["objThreats", []]) param [2, createHashMap];
    private _fnc_walkIn = {
        params ["_obj"];
        if ("walkIn" in _obj) exitWith {(_obj get "walkIn") isEqualTo true};
        (_obj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown
            && {(_obj getOrDefault ["priority", 1]) < AIC_RECON_MIN_PRIORITY}
            && {(_obj getOrDefault ["estPower", 0]) <= 0}
            && {((_seenThere getOrDefault [_obj get "id", []]) param [2, 0]) <= 0}
    };
    private _open = _objectives select {
        (_x get "id") isNotEqualTo _without
        && {[_x] call _fnc_open} && {!([_x] call _fnc_cooling)} && {(_x getOrDefault ["opSkipUntil", -1]) < time}
        && {(_x get "id") isEqualTo _wish || {
            (_x getOrDefault ["score", 0]) > 0
            // (nobody there: a squad walks in, that takes no operation)
            && {!([_x] call _fnc_walkIn) || {(_x get "id") in _assaults}}
        }}
    };
    // an assault already under way is part of it, the best one its main attack.
    // (Not the retaking of a village just lost, assault "help", AIC_fnc_helpCycle:
    // that is chosen only if it would be without it)
    private _fnc_rank = {
        params ["_obj", "_underWay"];
        if ((_obj get "id") isEqualTo _wish && {!([_wish] call _fnc_baseLost)}) exitWith {4};
        if (!_frontFirst) exitWith {parseNumber _underWay};
        if ([_obj, _without] call _fnc_putOff) exitWith {0};
        if (_underWay && {((_assaults get (_obj get "id")) getOrDefault ["state", ""]) isEqualTo "GO"}) exitWith {3};
        [1, 2] select (_underWay && {(_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo sideUnknown})
    };
    private _order = [];
    {
        private _underWay = (_x get "id") in _assaults && {
            !(((_assaults get (_x get "id")) getOrDefault ["help", false]) isEqualTo true) || {(_x getOrDefault ["source", ""]) isEqualTo "BASE"}
        };
        _order pushBack [[_x, _underWay] call _fnc_rank, _x getOrDefault ["score", 0], _forEachIndex, parseNumber _underWay];
    } forEach _open;
    _order sort false;
    _order apply {[_x select 3, _x select 1, _open select (_x select 2)]}
};

// another objective of the operation is the main attack now: what was planned
// around the old one goes
private _fnc_shift = {
    params ["_to"];
    // (whoever still has the mark, broken or not: he would be tied to the old place)
    if ((_op get "reserveTo") isEqualTo (_op get "main")
        && {((values _groupData) findIf {_x isEqualType createHashMap && {(_x getOrDefault ["opReserve", false]) isEqualTo true}}) >= 0}) then {_op set ["reserveTo", ""]};
    _op set ["supports", (_op get "supports") - [_to]];
    _op set ["main", _to];
    (_byId get _to) deleteAt "tooWeak";
    {_op deleteAt _x} forEach ["next", "headway", "reserveSent", "reserveAlong", "gather", "left", "wave"];
};

// the reserve waits at the held place nearest to the main attack
private _fnc_waitAt = {
    params ["_mainPos"];
    private _place = "";
    private _bestD = 1e12;
    {
        private _d = (_x get "pos") distance2D _mainPos;
        if ((_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {_d < _bestD} && {!([_x get "id"] call _fnc_given)}) then {_bestD = _d; _place = _x get "id"};
    } forEach _objectives;
    _place
};

private _nextMain = ""; // the last operation reached its aim, this one was next
private _stays = ""; // its reserve waits at a place that is being fought over

// ---------------------------------------------------------------------------
// the running operation
// ---------------------------------------------------------------------------
if (count _op > 0) then {
    private _main = _op get "main";
    private _supports = (_op get "supports") select {_x in _byId};
    private _ids = [_main] + _supports;
    if (!_press) then {{_op deleteAt _x} forEach ["next", "headway", "gather", "left", "wave"]};

    // the men sent into its attacks (riding there counts)
    private _men = _op get "men";
    private _n = _op get "n";
    private _out = false; // somebody is on his way or there
    {
        private _rec = _y;
        if !(_rec isEqualType createHashMap) then {continue};
        private _grp = _rec getOrDefault ["group", grpNull];
        if (isNull _grp) then {continue};
        private _task = _rec getOrDefault ["task", ""];
        private _obj = _rec getOrDefault ["objective", ""];
        if (_task isEqualTo "TRANSPORTED") then {
            private _final = _rec getOrDefault ["final", createHashMap];
            _task = _final getOrDefault ["task", ""];
            _obj = _final getOrDefault ["objective", ""];
        };
        if (_task isNotEqualTo "ATTACK" || {!(_obj in _ids)}) then {continue};
        _out = true;
        private _list = _men getOrDefault [_obj, [], true];
        {
            if (alive _x && {(_x getVariable ["AIC_operation", -1]) != _n}) then {
                _x setVariable ["AIC_operation", _n];
                _list pushBack _x;
            };
        } forEach (units _grp);
    } forEach _groupData;
    private _sent = 0;
    private _dead = 0;
    {
        _sent = _sent + count _y;
        _dead = _dead + ({!alive _x || {_x getVariable ["AIC_prisoner", false]}} count _y);
    } forEach _men;
    private _lossShare = if (_sent < AIC_OP_LOSS_MEN) then {0} else {_dead / _sent};
    _op set ["lossShare", _lossShare];
    // (also one that was its main attack before)
    private _live = (_ids + ((keys _men) - _ids)) select {_x in _assaults};

    private _done = call {
        if !(_main in _byId) exitWith {["gone", 0] call _fnc_end; true};
        if ([_main] call _fnc_ours) exitWith {
            private _fresh = _press && {_lossShare < (_lossLimit * AIC_OP_PRESS_LOSS)};
            // a supporting attack still under way is the main attack now: the
            // whole force and a new reserve go there, nobody waits
            private _next = "";
            private _nextP = -1;
            if (_fresh) then {
                {
                    ([_x] call _fnc_state) params ["_p", "_l"];
                    if (_x in _assaults && {!([_x] call _fnc_ours)} && {!([_byId get _x] call _fnc_cooling)} && {!([_byId get _x] call _fnc_putOff)}
                        && {_l < (_lossLimit * 0.6)} && {_p > _nextP}) then {_next = _x; _nextP = _p};
                } forEach _supports;
            };
            if (_next isEqualTo "") exitWith {
                // the aim that was chosen while it was being cleared: at once
                private _ready = _op getOrDefault ["next", ""];
                private _obj = _byId getOrDefault [_ready, createHashMap];
                if (_fresh && {count _obj > 0} && {[_obj] call _fnc_open} && {!([_obj] call _fnc_cooling)} && {!([_main] call _fnc_baseLost)}) then {
                    _nextMain = _ready;
                    if ((call _fnc_reserveCount) > 0 && {[_op get "place"] call _fnc_fought}) then {_stays = _op get "place"};
                };
                ["taken", [[AIC_OP_PAUSE_WON, AIC_OP_PAUSE_PRESS] select _fresh, 0] select (_nextMain isNotEqualTo ""), _nextMain isNotEqualTo ""] call _fnc_end;
                true
            };
            ["%1: operation %2: '%3' is taken, '%4' becomes the main attack", [_side, _n, _main, _next]] call AIC_fnc_log;
            // (the reserve that was kept for the next aim goes along)
            // (not out of a place the enemy attacks. Without anybody there a new one waits elsewhere)
            private _defends = (call _fnc_reserveCount) > 0 && {[_op get "place"] call _fnc_fought};
            private _along = !_defends && {(_op getOrDefault ["next", ""]) isNotEqualTo ""} && {(call _fnc_reserveCount) > 0};
            _op set ["supports", _supports];
            [_next] call _fnc_shift;
            if (!_defends) then {_op set ["place", [(_byId get _next) get "pos"] call _fnc_waitAt]};
            _op set ["reserveTo", ["", _next] select _along];
            _op set ["reserveWhy", ["", "it was kept ready for this"] select _along];
            if (_along) then {_op set ["reserveAlong", true]};
            false
        };
        if (_lossShare > _lossLimit) exitWith {
            {(_assaults get _x) set ["callOff", true]} forEach _live;
            ["%1: operation %2 has lost %3 of %4 men, it is called off", [_side, _n, _dead, _sent]] call AIC_fnc_log;
            ["losses", AIC_OP_PAUSE_LOST] call _fnc_end;
            true
        };
        if (_stance == "DEFENSIVE" && {_live isEqualTo []}) exitWith {["defence", 0] call _fnc_end; true};
        if ([_byId get _main] call _fnc_cooling) exitWith {
            // a supporting attack that goes well becomes the main attack
            private _best = "";
            private _bestP = 0;
            {
                ([_x] call _fnc_state) params ["_p", "_l", "_in"];
                if (_in && {!([_x] call _fnc_ours)} && {_l < (_lossLimit * 0.6)} && {_p > _bestP}) then {_best = _x; _bestP = _p};
            } forEach _supports;
            if (_best isEqualTo "") exitWith {
                // (turned round before it began: nobody is beaten, the next aim at once)
                private _why = (_byId get _main) getOrDefault ["failReason", ""];
                private _turned = _why in ["strong", "roads"];
                [["failed", _why] select _turned, [AIC_OP_PAUSE_LOST, 0] select _turned] call _fnc_end;
                true
            };
            ["%1: operation %2: the main attack on '%3' failed, '%4' becomes the main attack", [_side, _n, _main, _best]] call AIC_fnc_log;
            _op set ["supports", _supports];
            [_best] call _fnc_shift;
            false
        };
        private _busy = false;
        // asked for another place, and nobody has set out yet: that one now
        if (!_out && {_live isEqualTo []} && {_wish isNotEqualTo _main} && {call _fnc_wishNow}) exitWith {["asked for another aim", 0] call _fnc_end; true};
        // (the planner waits for the scout it sent there: that is no delay of ours)
        private _recs = (values _groupData) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
        if ((_recs findIf {(_x getOrDefault ["task", ""]) isEqualTo "RECON" && {(_x getOrDefault ["objective", ""]) isEqualTo _main}}) >= 0
            || {((values ([_cmd] call AIC_fnc_queuedGroups)) findIf {(_x select 4) isEqualTo _main && {(_x select 2) in ["ATTACK", "RECON"]}}) >= 0}) then {_op set ["waitFrom", time]; _busy = true};
        // (nor are the minutes in which those who took the last place, or one of
        // this operation, hold it: they may set out in the first ones after that)
        if ((_recs findIf {
            (_x getOrDefault ["consolidateUntil", -1]) > time && {
                private _held = _x getOrDefault ["objective", ""];
                _held in _supports || {((_byId getOrDefault [_held, createHashMap]) getOrDefault ["takenTime", -1e6]) <= (_op get "start")}
            }
        }) >= 0) then {_op set ["waitFrom", (_op getOrDefault ["waitFrom", -1e9]) max (time - AIC_OP_STALE + AIC_OP_STALE_REST)]; _busy = true};
        // (or all who did are dead and no staged assault, which would fail, tells us so)
        private _sentThere = _men getOrDefault [_main, []];
        // too weak for the counter-attack, and the planner has seen everybody it can have: something else, if there is any
        private _mainObj = _byId get _main;
        private _weak = false;
        if (_busy) then {_op set ["busy", true]} else {
            if ("busy" in _op) then {_op deleteAt "busy"; _mainObj deleteAt "tooWeak"} else {
                _weak = _sentThere isEqualTo [] && {(_mainObj getOrDefault ["tooWeak", false]) isEqualTo true} && {(_mainObj getOrDefault ["source", ""]) isNotEqualTo "BASE"}
                    && {([_cmd, "carefulCounters"] call AIC_fnc_getSetting) isEqualTo true} && {([_main] call _fnc_aims) isNotEqualTo []};
            };
        };
        if (_weak) then {["%1: operation %2: too weak for the counter-attack on '%3', it does not hold up the rest", [_side, _n, _main]] call AIC_fnc_log};
        if (_weak || {(_sentThere isEqualTo [] || {!(_main in _assaults) && {(_sentThere findIf {alive _x}) < 0}}) && {(time - ((_op get "start") max (_op getOrDefault ["waitFrom", -1e9]))) > AIC_OP_STALE}}) exitWith {
            _mainObj set ["opSkipUntil", time + 2 * AIC_OP_STALE];
            // (one of the supporting attacks under way: that is the main attack then)
            private _on = _supports select {(_men getOrDefault [_x, []]) isNotEqualTo [] && {!([_x] call _fnc_ours)}};
            if (_on isEqualTo []) exitWith {["stalled", 0] call _fnc_end; true};
            _on = (_on select {!([_byId get _x] call _fnc_putOff)}) + (_on select {[_byId get _x] call _fnc_putOff});
            ["%1: operation %2: nobody can be spared for '%3', '%4' becomes the main attack", [_side, _n, _main, _on select 0]] call AIC_fnc_log;
            _op set ["supports", _supports];
            [_on select 0] call _fnc_shift;
            false
        };
        false
    };

    // the place where the reserve waits was lost (not while it is fought over:
    // the reserve does not walk out of a town the enemy attacks), or given up: it was
    // called out of there with the garrison and does not go back alone
    private _fought = !_done && {[_op get "place"] call _fnc_fought};
    if (!_done && {!_fought} && {(_op get "reserveTo") isEqualTo ""} && {!([_op get "place"] call _fnc_ours) || {[_op get "place"] call _fnc_given}}) then {
        _op set ["place", [(_byId get (_op get "main")) get "pos"] call _fnc_waitAt];
    };

    // the reserve that was sent in has joined: a new one can form, for the next
    // attack once this one gets on again (or behind this one, if the first
    // reserve set out with it)
    if (!_done && {_press} && {(_op get "reserveTo") isNotEqualTo ""} && {(_op getOrDefault ["next", ""]) isNotEqualTo "" || {"reserveAlong" in _op}}
        && {"reserveAlong" in _op || {(time - ((_op getOrDefault ["headway", [0, -1e6]]) select 1)) < AIC_NEXT_HOLD}}
        && {(call _fnc_reserveCount) == 0}) then {
        if ("reserveAlong" in _op) then {_op deleteAt "reserveAlong"} else {_op set ["reserveSent", time]};
        _op set ["reserveTo", ""];
        _op set ["reserveWhy", ""];
    };

    // the next aim, while the main attack goes well
    if (!_done && {_press}) then {
        _main = _op get "main";
        private _next = _op getOrDefault ["next", ""];
        private _obj = _byId getOrDefault [_next, createHashMap];
        private _baseLost = [_main] call _fnc_baseLost;
        if (_next isNotEqualTo "" && {_baseLost || {count _obj == 0} || {_next isEqualTo _main} || {!([_obj] call _fnc_open)} || {[_obj] call _fnc_cooling}}) then {
            if (_baseLost) then {["%1: operation %2: a base is lost, '%3' is not next any more", [_side, _n, _next]] call AIC_fnc_log};
            _next = "";
            _op deleteAt "next";
        };
        ([_main] call _fnc_state) params ["_p", "_l", "_in"];
        // (a supporting attack under way becomes the main one: that is the next aim.
        // Not one behind another place he holds)
        if (_next isEqualTo "" && {!_baseLost} && {_in} && {_l < (_lossLimit * 0.6)}
            && {((_op get "supports") findIf {_x in _assaults && {_x in _byId} && {!([_x] call _fnc_ours)} && {!([_byId get _x, _main] call _fnc_putOff)}}) < 0}) then {
            private _aims = [_main] call _fnc_aims;
            if (_aims isEqualTo []) exitWith {};
            _next = ((_aims select 0) select 2) get "id";
            _op set ["next", _next];
            _op set ["headway", [_p, time]];
            ["%1: operation %2: it goes well at '%3', '%4' is next, the reserve (%5 groups) is kept for it", [_side, _n, _main, _next, call _fnc_reserveCount]] call AIC_fnc_log;
        };
        private _head = _op getOrDefault ["headway", [0, time]];
        if (_next isNotEqualTo "" && {_p > (_head select 0)}) then {_op set ["headway", [_p, time]]};
    };

    // the reserve goes where it goes well. (One kept for the next aim may come
    // late: as long as somebody is in the place it is never too late for it)
    private _kept = !_done && {(_op getOrDefault ["next", ""]) isNotEqualTo ""};
    if (!_done && {!_fought} && {(_op get "reserveTo") isEqualTo ""}
        && {_lossShare < (_lossLimit * 0.75) || {_kept && {([_op get "main"] call _fnc_state) select 2}}}
        && {(time - (_op getOrDefault ["reserveSent", -1e6])) > AIC_OP_RESERVE_WAIT}) then {
        _main = _op get "main";
        private _to = "";
        private _why = "";
        private _bestV = -1;
        {
            ([_x] call _fnc_state) params ["_p", "_l", "_in"];
            private _v = _p - _l;
            if (_in && {!([_x] call _fnc_ours)} && {_l < (_lossLimit * 0.6)} && {_v > _bestV}) then {_to = _x; _bestV = _v; _why = "it goes well there"};
        } forEach ([_main] + (_op get "supports"));
        // (kept for the next aim as long as the main attack gets on without it. That
        // is asked also when nobody is in the place any more or many have fallen)
        if (_kept && {_to in ["", _main]}) then {
            private _slow = (time - ((_op getOrDefault ["headway", [0, time]]) select 1)) > AIC_NEXT_HOLD;
            _to = ["", _main] select (_slow || {_lossShare > (_lossLimit * 0.5)});
            _why = ["it costs too much there without it", "it does not get on there without it"] select _slow;
        };
        if (_to isEqualTo "") then {
            private _contact = (_assaults getOrDefault [_main, createHashMap]) getOrDefault ["contactTime", -1];
            if (_contact isEqualType 0 && {_contact >= 0} && {(time - _contact) > AIC_OP_RESERVE_WAIT}) then {_to = _main; _why = "the main attack needs it"};
        };
        if (_to isNotEqualTo "") then {
            _op set ["reserveTo", _to];
            _op set ["reserveWhy", _why];
            ["%1: operation %2: the reserve (%3 groups) goes to '%4', %5", [_side, _n, call _fnc_reserveCount, _to, _why]] call AIC_fnc_log;
        };
    };
};

// ---------------------------------------------------------------------------
// a new one
// ---------------------------------------------------------------------------
if (count _op == 0 && {_stance != "DEFENSIVE"} && {time >= (_cmd getOrDefault ["operationPause", -1])}) then {
    private _aims = [""] call _fnc_aims;
    private _mainObj = _byId getOrDefault [_nextMain, createHashMap];
    if (count _mainObj == 0) then {
        if (_aims isNotEqualTo []) then {_mainObj = (_aims select 0) select 2};
    };
    if (count _mainObj == 0) exitWith {};
    private _mainPos = _mainObj get "pos";
    private _supports = [];
    {
        _x params ["_underWay", "", "_o"];
        if ((_o get "id") isNotEqualTo (_mainObj get "id") && {_underWay > 0 || {((_o get "pos") distance2D _mainPos) < AIC_OP_SUPPORT_RANGE}}) then {_supports pushBack (_o get "id")};
    } forEach _aims;
    if (count _supports > AIC_ATTACKS_MAX) then {_supports resize AIC_ATTACKS_MAX};
    private _place = [[_mainPos] call _fnc_waitAt, _stays] select (_stays isNotEqualTo "");
    private _n = (_cmd getOrDefault ["operationCount", 0]) + 1;
    _cmd set ["operationCount", _n];
    _mainObj deleteAt "tooWeak";
    _op = createHashMapFromArray [
        ["n", _n], ["main", _mainObj get "id"], ["supports", _supports], ["place", _place],
        ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
    ];
    _cmd set ["operation", _op];
    ["%1: operation %2: main attack on '%3', supporting attacks %4, reserve at '%5'", [_side, _n, _op get "main", _supports, _place]] call AIC_fnc_log;
    if (_nextMain isNotEqualTo "") then {
        _op set ["gather", time];
        private _k = call _fnc_reserveCount;
        if (_k > 0 && {_stays isEqualTo ""}) then {
            // (it waits where it is until it sets out)
            _op set ["reserveAlong", true];
            _op set ["reserveTo", _nextMain];
            _op set ["reserveWhy", "it was kept ready for this"];
            ["%1: operation %2: the reserve (%3 groups) goes to '%4', it was kept ready for this", [_side, _n, _k, _nextMain]] call AIC_fnc_log;
        };
    };
};

// (on the defensive all of a sudden: nobody waits for an attack that does not come)
if (_nextMain isNotEqualTo "" && {count _op == 0}) then {
    {
        if (_y isEqualType createHashMap) then {_y deleteAt "opReserve"};
    } forEach _groupData;
};

// the reserve knows which attack it is kept for, or was sent into just now, and
// makes ready for it. (Not the one that has to stay and fight where it waits)
private _aim = "";
if (_press && {count _op > 0}) then {
    _aim = _op get "reserveTo";
    if (_aim isEqualTo "") then {_aim = _op getOrDefault ["next", ""]};
};
{
    if !(_y isEqualType createHashMap) then {continue};
    if (_aim isEqualTo "" || {!((_y getOrDefault ["opReserve", false]) isEqualTo true)}) then {
        _y deleteAt "readyFor";
    } else {
        if (((_y getOrDefault ["readyFor", []]) param [0, ""]) isNotEqualTo _aim) then {_y set ["readyFor", [_aim, time]]};
    };
} forEach _groupData;
// (and those who hold the place they have just taken of what comes next)
[_cmd] call AIC_fnc_briefHolders;

// the planner staffs by score: the main attack first, then the supports
if (count _op > 0) then {
    private _top = 0;
    {
        if ([_x] call _fnc_open) then {_top = _top max (_x getOrDefault ["score", 0])};
    } forEach _objectives;
    private _ids = [_op get "main"] + (_op get "supports");
    private _k = count _ids;
    {
        private _obj = _byId getOrDefault [_x, createHashMap];
        if (count _obj > 0 && {[_obj] call _fnc_open}) then {_obj set ["score", _top + 0.1 * (_k - _forEachIndex)]};
    } forEach _ids;
};

_op
