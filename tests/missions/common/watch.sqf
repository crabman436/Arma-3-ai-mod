/*
    AIC battle watcher (server): runs beside a battle and stops it at the first sign of trouble, so
    that nobody has to wait 40 minutes and then read the log. Used by t_play, t_battle and t_close;
    its own test is aic_regression.VR/tests/t_watch.sqf. Needs harness.sqf (AIC_T_why).

        call compile preprocessFileLineNumbers "watch.sqf";
        private _watch = [_commanders] call AIC_T_watch;          // or [_commanders, _options]
        while { !(_watch get "stopped") && { ... } } do { ... };   // ask this in the test's own loop
        _watch call AIC_T_watchStop;                               // always, when the test is done

    It says one line and then nothing more:

        AIC_TEST|WATCH|ALARM|<kind>|<s since the start>|<what, who, where, numbers>    a fault: the run is not OK
        AIC_TEST|WATCH|END|nothing|<s>|<what>                                          an end, not a fault

    followed by AIC_TEST|WATCH|STATE lines and AIC_T_why for the sides concerned, and sets "stopped",
    "kind" and "text". Script errors cannot be seen from inside; tests/server.py reads them in the log.

    Kinds:
      noorders  a side with squads to spare and places to take gives no attack order
      quiet     nobody shoots, attacks or moves up although there is something left to win
      boom      a man dies or a vehicle or gun is wrecked "by itself" just after the start
      stuck     most of a side's squads with somewhere to go have not moved and do not fight
      noplan    a commander's planning cycle has stopped running
      slow      the server's frames stay low
      nothing   a side has nobody left (END)

    A watcher that cries wolf gets switched off: every limit is set so that it is rather a minute late
    than wrong. Times are from the small Stratis battle (play-3, play-4) and from older logs of the big
    ones (close, final-long, battle-final, kavala-size: 27 to 50 min each).
*/

AIC_T_watchDefaults = createHashMapFromArray [
    // the word after AIC_TEST|WATCH| for a fault. t_watch says "TRIAL", which no reader of logs takes for an alarm
    ["say", "ALARM"],
    ["kinds", ["noorders", "quiet", "boom", "stuck", "noplan", "slow", "nothing"]],
    ["every", 5],               // s between two looks
    ["why", true],              // STATE and AIC_T_why lines after an alarm

    // noorders (F35). An army that attacks gave its first order at once or, waiting for a scout, after
    // at most 307 s (battle-final). The mod lets a supporting attack wait for the main attack's scout
    // for 300 s (AIC_MAIN_SCOUT_WAIT). 7 minutes is past both, and F35 gave none at all
    ["noOrdersAfter", 420],
    // a side below this aggression is meant to defend and may hold for ever (t_close's independents
    // have 0.3, t_battle's 0; the sides of the small battle have 0.5 and 0.8)
    ["aggressionFrom", 0.45],
    // squads fit to go that a side needs before it must attack (with two it may well keep both at home), and men
    // in a squad that counts (the small battle's sides have three squads of 6 to 8)
    ["squadsToSpare", 3],
    ["menLeast", 3],
    ["fightFor", 120],          // s after a shot in which a side or squad still counts as fighting

    // quiet (F38). In the big battles up to 373 s passed without a man killed by the enemy (close-base),
    // and up to 537 s before the first, in the approach; but shots and moving attackers break those gaps.
    // After a success the holders wait 180 s (worn: 420) and the next operation 300 s (not counted here
    // while every squad or every side still waits). play-4 falls silent after about 6 min 20 s
    ["quietAfter", 300],
    // m an attacking squad has to get further to count as moving up (at a walk about a minute)
    ["moveStep", 50],
    // a scout on its way counts as movement this long after its order (AIC_MAIN_SCOUT_WAIT). In play-4 one
    // walked for 14 min while nothing else happened
    ["reconFor", 300],

    // boom (F37). Guns and vehicles that blew up did so 5 to 55 s after the start (play-3, play-4,
    // kavala-size). No enemy is near anybody that early in any of the battles
    ["boomWithin", 60],

    // stuck. A squad that walks does 25 m in well under a minute; 5 minutes leaves room for a driver who
    // turns round and a squad that waits for its truck. t_play allows one squad 7 minutes on its own
    ["stuckAfter", 300],
    ["stuckShare", 0.5],        // more than this share of the squads with somewhere to go ...
    ["stuckLeast", 2],          // ... and at least this many (one of one says little)
    ["stuckStep", 25],          // m that count as having moved

    // noplan. A cycle every loopInterval (30 s) that takes some seconds, with 100 groups up to half a
    // minute: four intervals and never under 150 s (t_play allows a longest gap of 120 s)
    ["planIntervals", 4],
    ["planLeast", 150],

    // slow. The small battle runs at 27 to 29 frames, the big one at 23 at least; under 15 for a whole
    // minute the AI reacts late enough to spoil what the battle shows
    ["fpsUnder", 15],
    ["slowFor", 60]
];

// [commanders, options] -> the watch (HashMap): "stopped", "kind", "text", "start"
AIC_T_watch = {
    params ["_cmds", ["_options", createHashMap]];
    private _o = +AIC_T_watchDefaults;
    _o merge [_options, true];
    private _w = createHashMapFromArray [["options", _o], ["commanders", _cmds apply { _x }], ["start", time], ["stopped", false], ["off", false],
        ["kind", ""], ["text", ""], ["shots", createHashMap], ["deaths", []]];
    // who shot last (side and group), for "fighting"
    _w set ["ehShot", addMissionEventHandler ["ProjectileCreated", {
        params ["_shot"];
        (getShotParents _shot) params [["_from", objNull], ["_by", objNull]];
        if (isNull _by) then { _by = _from };
        if (isNull _by) exitWith {};
        private _g = group _by;
        if (isNull _g) exitWith {};
        _g setVariable ["AIC_T_shot", time];
        (_thisArgs select 0) set [str side _g, time];
    }, [_w get "shots"]]];
    // who died by itself, and when somebody was last killed by another side (as in AIC_T_killLog)
    _w set ["ehKill", addMissionEventHandler ["EntityKilled", {
        params ["_dead", "_killer", "_by"];
        _thisArgs params ["_deaths", "_shots"];
        private _man = _dead isKindOf "CAManBase";
        if !(_man || {_dead isKindOf "LandVehicle"} || {_dead isKindOf "Air"}) exitWith {};
        private _side = if (_man) then { side group _dead } else { _dead getVariable ["AIC_side", sideUnknown] };
        if (_side isEqualTo civilian) exitWith {};
        private _src = if (isNull _by) then { _killer } else { _by };
        if (isNull _src || { (vehicle _src) isEqualTo (vehicle _dead) }) then {
            _deaths pushBack [time, format ["%1 %2 at grid %3%4", _side, typeOf _dead, mapGridPosition _dead,
                if (_man && { !isNull objectParent _dead }) then { " in " + typeOf objectParent _dead } else { "" }]];
        } else {
            if ((side group _src) isNotEqualTo _side) then { _shots set ["kill", time] };
        };
    }, [_w get "deaths", _w get "shots"]]];
    _w set ["handle", [_w] spawn AIC_T_watchRun];
    _w
};

AIC_T_watchStop = {
    private _w = _this;
    _w set ["off", true];
    if ((_w getOrDefault ["ehShot", -1]) >= 0) then { removeMissionEventHandler ["ProjectileCreated", _w get "ehShot"] };
    if ((_w getOrDefault ["ehKill", -1]) >= 0) then { removeMissionEventHandler ["EntityKilled", _w get "ehKill"] };
    _w set ["ehShot", -1];
    _w set ["ehKill", -1];
};

// the squads of a commander that can attack: [[record, group, men], ...]. Men stored as data count
AIC_T_watchSquads = {
    params ["_c"];
    private _out = [];
    {
        private _g = _y getOrDefault ["group", grpNull];
        if (isNull _g || { !((_y getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]) }
            || { (_y getOrDefault ["transportOnly", false]) isEqualTo true } || { (_y getOrDefault ["antiAir", false]) isEqualTo true }) then { continue };
        private _n = ({ alive _x } count units _g) + count (_y getOrDefault ["cache", []]);
        if (_n > 0) then { _out pushBack [_y, _g, _n] };
    } forEach (_c getOrDefault ["groupData", createHashMap]);
    _out
};

// what a record does, a ride counted as what it rides to: [task, objective id]
AIC_T_watchTask = {
    params ["_r"];
    private _task = _r getOrDefault ["task", "IDLE"];
    if (_task isEqualTo "TRANSPORTED") exitWith {
        private _f = _r getOrDefault ["final", createHashMap];
        [_f getOrDefault ["task", ""], _f getOrDefault ["objective", ""]]
    };
    [_task, _r getOrDefault ["objective", ""]]
};

// men of a side: alive on the map and stored as data
AIC_T_watchMen = {
    params ["_c"];
    private _side = _c get "side";
    private _n = 0;
    { _n = _n + count (_x getOrDefault ["cache", []]) } forEach values (_c getOrDefault ["groupData", createHashMap]);
    _n + ({ alive _x && { side group _x isEqualTo _side } } count allUnits)
};

// [watch, kind, what, commanders concerned]: the one line, then what helps to look for the cause
AIC_T_watchSay = {
    params ["_w", "_kind", "_what", "_about"];
    private _o = _w get "options";
    private _s = round (time - (_w get "start"));
    private _word = [_o get "say", "END"] select (_kind isEqualTo "nothing");
    // (a line of the RPT holds about 1000 characters)
    if (count _what > 800) then { _what = (_what select [0, 800]) + "..." };
    diag_log text format ["AIC_TEST|WATCH|%1|%2|%3|%4", _word, _kind, _s, _what];
    if (_o get "why") then {
        private _shots = _w get "shots";
        {
            private _c = _x;
            private _side = _c get "side";
            private _places = (_c getOrDefault ["objectives", []]) select { (_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side };
            private _tasks = createHashMap;
            { private _t = _y getOrDefault ["task", "IDLE"]; _tasks set [_t, (_tasks getOrDefault [_t, 0]) + 1] } forEach (_c getOrDefault ["groupData", createHashMap]);
            diag_log text format ["AIC_TEST|WATCH|STATE|%1|%2|%3 men, stance %4, aggression %5, %6 places not its own (%7), last shot %8, last plan %9 s ago, tasks %10",
                _kind, _side, [_c] call AIC_T_watchMen, _c getOrDefault ["stance", ""], [_c, "aggression"] call AIC_fnc_getSetting, count _places,
                (_places select [0, 8]) apply { _x getOrDefault ["name", ""] },
                if ((str _side) in _shots) then { format ["%1 s ago", round (time - (_shots get str _side))] } else { "never" },
                round (time - ((_c getOrDefault ["lastPlanTime", -1]) max (_w get "start"))), _tasks toArray false];
            [_c, format ["watch %1", _kind]] call AIC_T_why;
        } forEach _about;
    };
    _w set ["kind", _kind];
    _w set ["text", _what];
    _w set ["stopped", true];
};

// the looking. Every check says at most once, the first one ends it
AIC_T_watchRun = {
    params ["_w"];
    private _o = _w get "options";
    private _kinds = _o get "kinds";
    private _cmds = _w get "commanders";
    private _start = _w get "start";
    private _shots = _w get "shots";
    private _every = _o get "every";

    private _lastAct = time;                        // quiet: the last thing that happened
    private _owners = createHashMap;                // quiet: place -> owner
    private _orders = createHashMap;                // quiet: group -> the attack order it has
    private _ref = createHashMap;                   // quiet: group -> where it last counted as moving
    private _still = createHashMap;                 // stuck: group -> [where, since when, order time]
    private _ready = _cmds apply { -1 };            // noorders: since when a side could attack
    private _attacked = _cmds apply { _start };     // noorders: when it last had a squad attacking
    private _had = _cmds apply { false };           // nothing: has had men
    private _gone = _cmds apply { 0 };
    private _slowSince = -1;

    private _fnc_name = {
        params ["_c", "_id"];
        private _i = (_c get "objectives") findIf { (_x getOrDefault ["id", ""]) isEqualTo _id };
        if (_i < 0) exitWith { _id };
        ((_c get "objectives") select _i) getOrDefault ["name", _id]
    };

    while { !(_w get "off") && { !(_w get "stopped") } } do {
        // (the commanders of a test that has ended are switched off: nothing to watch)
        if ((_cmds findIf { (_x getOrDefault ["enabled", false]) isEqualTo true }) < 0) exitWith {};
        private _now = time;
        private _found = [];    // [kind, what, commanders]

        // --- boom ----------------------------------------------------------------------------
        if ("boom" in _kinds) then {
            private _early = (_w get "deaths") select { (_x select 0) - _start <= (_o get "boomWithin") };
            if (_early isNotEqualTo []) then {
                _found = ["boom", format ["%1 died or wrecked by itself in the first %2 s, the first after %3 s: %4", count _early, _o get "boomWithin",
                    round (((_early select 0) select 0) - _start), ((_early select [0, 8]) apply { _x select 1 }) joinString "; "], _cmds];
            };
        };

        // --- nothing -------------------------------------------------------------------------
        if (_found isEqualTo [] && { "nothing" in _kinds }) then {
            private _men = _cmds apply { [_x] call AIC_T_watchMen };
            {
                private _i = _forEachIndex;
                if ((_men select _i) > 0) then { _had set [_i, true]; _gone set [_i, 0] } else {
                    if (_had select _i) then { _gone set [_i, (_gone select _i) + 1] };
                };
                if ((_gone select _i) >= 2) exitWith {
                    private _rest = [];
                    { _rest pushBack format ["%1 %2 men", _x get "side", _men select _forEachIndex] } forEach _cmds;
                    _found = ["nothing", format ["%1 has nobody left (%2): the battle is over", _x get "side", _rest joinString ", "], [_x]];
                };
            } forEach _cmds;
        };

        // --- noplan --------------------------------------------------------------------------
        if (_found isEqualTo [] && { "noplan" in _kinds }) then {
            {
                if ((_x getOrDefault ["enabled", false]) isNotEqualTo true) then { continue };
                private _interval = [_x, "loopInterval"] call AIC_fnc_getSetting;
                private _limit = (_o get "planLeast") max ((_o get "planIntervals") * _interval);
                private _age = _now - ((_x getOrDefault ["lastPlanTime", -1e6]) max _start);
                if (_age > _limit) exitWith {
                    private _h = _x getOrDefault ["loopHandle", scriptNull];
                    _found = ["noplan", format ["%1: no planning cycle for %2 s (interval %3 s, %4 cycles due); its loop script %5", _x get "side", round _age, _interval,
                        floor (_age / (_interval max 1)), ["still runs", "has ended"] select (scriptDone _h)], [_x]];
                };
            } forEach _cmds;
        };

        // --- slow ----------------------------------------------------------------------------
        if (_found isEqualTo [] && { "slow" in _kinds }) then {
            if (diag_fps >= (_o get "fpsUnder")) then { _slowSince = -1 } else {
                if (_slowSince < 0) then { _slowSince = _now };
                if (_now - _slowSince >= (_o get "slowFor")) then {
                    _found = ["slow", format ["the server has run under %1 frames for %2 s (now %3, %4 units, %5 groups, %6 scripts)", _o get "fpsUnder", round (_now - _slowSince),
                        round diag_fps, count allUnits, count allGroups, diag_activeScripts select 0], []];
                };
            };
        };

        // --- what the squads do: stuck, noorders, quiet ---------------------------------------
        private _armed = false;     // some side that should attack still can, and has a place to take
        private _waiting = true;    // every such side draws breath or holds what it has just taken
        {
            private _c = _x;
            private _ci = _forEachIndex;
            private _side = _c get "side";
            private _objs = createHashMap;
            {
                private _id = _x getOrDefault ["id", ""];
                _objs set [_id, _x];
                private _key = format ["%1 %2", _ci, _id];
                private _owner = _x getOrDefault ["owner", sideUnknown];
                if (_key in _owners && { (_owners get _key) isNotEqualTo _owner }) then { _lastAct = _now };
                _owners set [_key, _owner];
            } forEach (_c getOrDefault ["objectives", []]);
            private _toTake = (values _objs) select { (_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side };
            private _fit = [];
            private _free = [];     // of the fit ones: not holding a place just taken
            private _going = 0;
            private _stuck = [];
            {
                _x params ["_r", "_g", "_men"];
                private _leader = leader _g;
                private _at = getPosATL _leader;
                private _hv = hashValue _g;
                ([_r] call AIC_T_watchTask) params ["_task", "_objId"];
                private _ours = ((_objs getOrDefault [_objId, createHashMap]) getOrDefault ["owner", sideUnknown]) isEqualTo _side;
                private _holds = ((_r getOrDefault ["consolidateUntil", -1]) max (_r getOrDefault ["settles", -1]) max (_r getOrDefault ["rests", -1])) > _now;
                if (_men >= (_o get "menLeast") && { (_r getOrDefault ["morale", 1]) >= 0.6 } && { (_r getOrDefault ["brokenUntil", -1]) <= _now }
                    && { count (_r getOrDefault ["recover", createHashMap]) == 0 } && { (_r getOrDefault ["task", ""]) isNotEqualTo "RETREAT" }) then {
                    _fit pushBack _r;
                    if (!_holds) then { _free pushBack _r };
                };

                // quiet and noorders: attack orders and attackers that get on
                private _attacks = _task in ["ATTACK", "SUPPORT"] && { !_ours };
                if (_task isEqualTo "ATTACK" && { !_ours }) then { _attacked set [_ci, _now] };
                private _order = if (_attacks) then { format ["%1 %2", _task, _objId] } else { "" };
                if (_attacks && { (_orders getOrDefault [_hv, ""]) isNotEqualTo _order }) then { _lastAct = _now };
                _orders set [_hv, _order];
                private _scouts = _task isEqualTo "RECON" && { _now - ((_r getOrDefault ["taskTime", _now]) max _start) < (_o get "reconFor") };
                if (_attacks || _scouts) then {
                    if !(_hv in _ref) then { _ref set [_hv, _at] };
                    if ((_at distance2D (_ref get _hv)) >= (_o get "moveStep")) then { _lastAct = _now; _ref set [_hv, _at] };
                } else { _ref deleteAt _hv };

                // stuck: has somewhere to go, has not moved, does not fight
                private _to = if (_task isEqualTo "RECON") then { _r getOrDefault ["reconPos", _r getOrDefault ["taskPos", []]] } else { _r getOrDefault ["taskPos", []] };
                private _goes = _task in ["ATTACK", "REINFORCE", "RECON", "SUPPORT", "RETREAT"] && { _to isEqualType [] } && { count _to >= 2 } && { (_to distance2D _at) > 200 }
                    && { (_r getOrDefault ["cache", []]) isEqualTo [] }
                    && { !((_r getOrDefault ["staged", false]) isEqualTo true) } && { !((_r getOrDefault ["overwatch", false]) isEqualTo true) }
                    && { !(_task isEqualTo "RECON" && { (_r getOrDefault ["reconArrive", -1]) >= 0 }) }
                    && { !_holds }
                    // (waiting on foot for a ride: the truck may take a while)
                    && { !((_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { isNull objectParent _leader }) };
                if (!_goes) then { _still deleteAt _hv; continue };
                _going = _going + 1;
                private _mark = _still getOrDefault [_hv, [_at, _now, _r getOrDefault ["taskTime", 0]]];
                if ((_at distance2D (_mark select 0)) > (_o get "stuckStep") || { (_mark select 2) isNotEqualTo (_r getOrDefault ["taskTime", 0]) }
                    || { _now - (_g getVariable ["AIC_T_shot", -1e6]) < (_o get "fightFor") }) then {
                    _mark = [_at, _now, _r getOrDefault ["taskTime", 0]];
                };
                _still set [_hv, _mark];
                if (_now - (_mark select 1) >= (_o get "stuckAfter")) then {
                    _stuck pushBack format ["%1 %2 %3 men, %4 %5, at %6, %7 m to go, %8 s, %9%10", groupId _g, _r getOrDefault ["type", ""], _men, _task, [_c, _objId] call _fnc_name,
                        mapGridPosition _leader, round (_to distance2D _at), round (_now - (_mark select 1)), behaviour _leader,
                        if (isNull objectParent _leader) then { "" } else { " in " + typeOf objectParent _leader }];
                };
            } forEach ([_c] call AIC_T_watchSquads);

            if (_found isEqualTo [] && { "stuck" in _kinds } && { count _stuck >= (_o get "stuckLeast") } && { count _stuck > (_o get "stuckShare") * _going }) then {
                _found = ["stuck", format ["%1: %2 of %3 squads with somewhere to go have not moved and do not fight: %4", _side, count _stuck, _going, _stuck joinString "; "], [_c]];
            };

            if (([_c, "aggression"] call AIC_fnc_getSetting) < (_o get "aggressionFrom")) then { continue };
            private _paused = (_c getOrDefault ["operationPause", -1]) > _now;
            if (_fit isNotEqualTo [] && { _toTake isNotEqualTo [] }) then {
                _armed = true;
                if (!_paused && { _free isNotEqualTo [] }) then { _waiting = false };
            };
            private _can = count _fit >= (_o get "squadsToSpare") && { _toTake isNotEqualTo [] } && { !_paused }
                && { (_c getOrDefault ["stance", ""]) isNotEqualTo "DEFENSIVE" };
            if (!_can) then { _ready set [_ci, -1] } else { if ((_ready select _ci) < 0) then { _ready set [_ci, _now] } };
            if (_found isEqualTo [] && { "noorders" in _kinds } && { _can }) then {
                private _since = _now - ((_ready select _ci) max (_attacked select _ci));
                if (_since >= (_o get "noOrdersAfter") && { _now - (_shots getOrDefault [str _side, -1e6]) >= (_o get "fightFor") }) then {
                    _found = ["noorders", format ["%1 has had no squad attacking for %2 s: %3 squads fit to go, stance %4, %5 places to take (%6)", _side, round _since, count _fit,
                        _c getOrDefault ["stance", ""], count _toTake, (_toTake select [0, 6]) apply { _x getOrDefault ["name", ""] }], [_c]];
                };
            };
        } forEach _cmds;

        // (shots and kills of anybody break the silence; nothing left to win, or a pause the mod means, too)
        { _lastAct = _lastAct max _y } forEach _shots;
        if (!_armed || _waiting) then { _lastAct = _now };
        if (_found isEqualTo [] && { "quiet" in _kinds } && { _now - _lastAct >= (_o get "quietAfter") }) then {
            private _rows = _cmds apply {
                private _c = _x;
                format ["%1 %2 men, %3, squads: %4", _c get "side", [_c] call AIC_T_watchMen, _c getOrDefault ["stance", ""],
                    (([_c] call AIC_T_watchSquads) apply {
                        _x params ["_r", "_g", "_men"];
                        ([_r] call AIC_T_watchTask) params ["_task", "_objId"];
                        format ["%1 %2 %3 %4 at %5", groupId _g, _men, _task, [_c, _objId] call _fnc_name, mapGridPosition leader _g]
                    }) joinString ", "]
            };
            _found = ["quiet", format ["nobody has shot, attacked or moved up for %1 s. %2", round (_now - _lastAct), _rows joinString ". "], _cmds];
        };

        if (_found isNotEqualTo [] && { !(_w get "off") }) exitWith { [_w, _found select 0, _found select 1, _found select 2] call AIC_T_watchSay };
        sleep _every;
    };
};
