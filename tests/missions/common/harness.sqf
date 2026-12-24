/*
    AIC regression harness (server), shared by the test missions; copied into
    each mission by tests/run-arma-tests.sh. Results go to the RPT:

        AIC_TEST|<id>|PASS|<what>      AIC_TEST|<id>|FAIL|<what>
        AIC_TEST|<id>|SKIP|<why>       AIC_TEST|SUMMARY|<pass>|<fail>
        AIC_TEST|DONE

    Each mission's initServer.sqf compiles this and calls
    [[test files...]] call AIC_T_run.
*/

AIC_T_pass = 0;
AIC_T_fail = 0;
AIC_T_ctr = [worldSize / 2, worldSize / 2, 0];

AIC_T_check = {
    params ["_id", "_ok", "_msg"];
    if (_ok isEqualTo true) then { AIC_T_pass = AIC_T_pass + 1 } else { AIC_T_fail = AIC_T_fail + 1 };
    diag_log text format ["AIC_TEST|%1|%2|%3", _id, ["FAIL", "PASS"] select (_ok isEqualTo true), _msg];
};

// position relative to the map centre
AIC_T_at = { params ["_dx", "_dy"]; AIC_T_ctr vectorAdd [_dx, _dy, 0] };

AIC_T_squad = {
    params ["_side", "_pos", "_n"];
    private _sIdx = [west, east, independent, civilian] find _side;
    private _cls = if (_sIdx >= 0) then { ["B_Soldier_F", "O_Soldier_F", "I_soldier_F", "C_man_1"] select _sIdx } else { "B_Soldier_F" };
    private _g = createGroup [_side, true];
    for "_i" from 1 to _n do { _g createUnit [_cls, _pos, [], 5, "FORM"]; };
    _g
};

// a squad as the game has it, for the battles (AIC_T_squad's men have rifles only, so nobody in
// them can do anything about a vehicle): leaders, machine gunner, marksman, light AT, ammo bearer,
// medic; from 9 men on a heavy AT man too
AIC_T_realSquad = {
    params ["_side", "_pos", "_n"];
    private _pre = ["B", "O", "I"] select (([west, east, independent] find _side) max 0);
    private _g = createGroup [_side, true];
    private _kinds = ["Soldier_SL", "Soldier", "Soldier_LAT", "medic", "Soldier_AR", "Soldier_TL", "Soldier_A", "soldier_M", "Soldier_AT", "Soldier_GL"];
    for "_i" from 0 to (_n - 1) do { _g createUnit [format ["%1_%2_F", _pre, _kinds select (_i % count _kinds)], _pos, [], 5, "FORM"]; };
    _g
};

// puts a group on foot down round a place, [group, place, m between the men (4)], and sees to it that
// they stay there: a man on his way somewhere now and then stands at his old place again a moment
// after setPosATL. Takes a second; returns how many had to be put there twice
AIC_T_put = {
    params ["_g", "_at", ["_gap", 4]];
    private _men = (units _g) select { alive _x && { isNull objectParent _x } };
    private _spots = _men apply {
        private _i = _men find _x;
        private _p = if (_i == 0) then { _at } else { _at getPos [_gap * ceil (_i / 6), 60 * _i] };
        private _free = _p findEmptyPosition [0, 25, typeOf _x];
        if (_free isEqualTo []) then { _free = _p };
        [_free select 0, _free select 1, 0]
    };
    { _x setPosATL (_spots select _forEachIndex) } forEach _men;
    private _again = 0;
    for "_try" from 1 to 4 do {
        sleep 0.25;
        { if ((_x distance2D (_spots select _forEachIndex)) > 15) then { _again = _again + 1; _x setPosATL (_spots select _forEachIndex) } } forEach _men;
    };
    _again
};

// spares a test the long march: [group, where it goes, m, m, s] waits until the group has gone 40 m by itself (at
// most the seconds of the last one), then puts it down so many m short of the place, on the line it
// comes by. Returns whether it had set out by itself: check that
AIC_T_shortcut = {
    params ["_g", "_to", ["_left", 150], ["_go", 40], ["_most", 90]];
    private _from = getPosATL leader _g;
    private _t = time;
    waitUntil { sleep 1; isNull _g || { ((leader _g) distance2D _from) >= _go } || { time - _t > _most } };
    private _went = !isNull _g && { ((leader _g) distance2D _from) >= _go };
    if (!isNull _g && { ((leader _g) distance2D _to) > _left + 30 }) then { [_g, _to getPos [_left, _to getDir (leader _g)]] call AIC_T_put };
    _went
};

// a function of the mod with one of its waits shortened, for a wait that cannot be put into the past
// (a time before the mission start means "not yet" there): [path in the PBO, text, new text], both
// texts as they are with the constants filled in. {} if the text is not there exactly once: then
// the test has to wait as long as the mod does
AIC_T_quickFnc = {
    params ["_path", "_was", "_new"];
    private _src = preprocessFileLineNumbers _path;
    private _i = _src find _was;
    if (_i < 0 || { ((_src select [_i + 1]) find _was) >= 0 }) exitWith { {} };
    compile ((_src select [0, _i]) + _new + (_src select [_i + count _was]))
};

// m by road for a vehicle ("car", "tank") from each place to one: [places, to, kind], 1e9 for no way.
// Takes a few seconds
AIC_T_roadWay = {
    params ["_froms", "_to", ["_kind", "wheeled_APC"]];
    private _out = _froms apply { [1e9] };
    {
        private _a = calculatePath [_kind, "safe", _x, _to];
        if (isNull _a) then { continue };
        _a setVariable ["AIC_T_way", _out select _forEachIndex];
        _a addEventHandler ["PathCalculated", {
            params ["_agent", "_path"];
            private _r = _agent getVariable ["AIC_T_way", [0]];
            if (count _path < 4) exitWith {};
            private _len = 0;
            for "_i" from 1 to (count _path) - 1 do { _len = _len + ((_path select _i) distance2D (_path select (_i - 1))) };
            _r set [0, _len];
        }];
    } forEach _froms;
    private _t = time;
    waitUntil { sleep 0.5; (_out findIf { (_x select 0) >= 1e9 }) < 0 || { time - _t > 15 } };
    _out apply { _x select 0 }
};

AIC_T_veh = {
    params ["_cls", "_pos"];
    private _v = createVehicle [_cls, _pos, [], 0, "NONE"];
    private _g = createVehicleCrew _v;
    [_v, _g]
};

// how long an army stands still after a success, for the long battles: [commander, log] call every
// few seconds. The log (HashMap) gets "taken" [[objective id, time]] and "goes" [[objective id,
// time its assault went in]]; AIC_T_standstillText: "<place> taken at <s>: next assault on <place>
// after <s>", counted from the time given
AIC_T_standstill = {
    params ["_c", "_log"];
    private _taken = _log getOrDefault ["taken", [], true];
    private _goes = _log getOrDefault ["goes", [], true];
    {
        private _at = _x getOrDefault ["takenTime", -1];
        if (_at >= 0 && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo (_c get "side") }) then { _taken pushBackUnique [_x get "id", _at] };
    } forEach (_c get "objectives");
    {
        private _at = _y getOrDefault ["goTime", _y getOrDefault ["time", -1]];
        if ((_y getOrDefault ["state", ""]) isEqualTo "GO" && { _at >= 0 }) then { _goes pushBackUnique [_x, _at] };
    } forEach (_c getOrDefault ["assaults", createHashMap]);
};
AIC_T_standstillText = {
    params ["_c", "_log", "_from"];
    private _fnc_name = { ([_c, _this] call AIC_fnc_getObjective) getOrDefault ["name", _this] };
    private _taken = +(_log getOrDefault ["taken", []]);
    _taken = _taken apply { [_x select 1, _x select 0] };
    _taken sort true;
    if (_taken isEqualTo []) exitWith { "nothing taken" };
    (_taken apply {
        _x params ["_at", "_place"];
        private _after = ((_log getOrDefault ["goes", []]) select { (_x select 1) > _at }) apply { [_x select 1, _x select 0] };
        _after sort true;
        if (_after isEqualTo []) then {
            format ["%1 taken at %2: no assault in the %3 s since", _place call _fnc_name, round (_at - _from), round (time - _at)]
        } else {
            format ["%1 taken at %2: next assault on %3 after %4", _place call _fnc_name, round (_at - _from), ((_after select 0) select 1) call _fnc_name, round (((_after select 0) select 0) - _at)]
        }
    }) joinString "; "
};

// who died where and of what, for the long battles: one line per man and vehicle,
// AIC_TEST|KILL|<s>|<side>|<class>|<grid>|<vehicle he sat in, or "on foot">|<by whom>|<m>
// ("by itself": a crash, a fall, a burning vehicle, or a mine without an owner)
// and for each aircraft there at the start who shot it down, from where, whether its commander knew of him and since when:
// AIC_TEST|AIRLOSS|<s>|<side>|<class>|<group, its task>|<where, m up>|<by whom, where, m>|<what its commander knew of him>|<the last hit>
AIC_T_killLog = {
    // (since when each commander knows each enemy group; what he has forgotten begins anew)
    AIC_T_knownSince = createHashMap;
    0 spawn {
        while { AIC_T_knownSince isEqualType createHashMap } do {
            {
                private _was = AIC_T_knownSince getOrDefault [_x, createHashMap];
                private _is = createHashMap;
                {
                    private _k = hashValue (_x getOrDefault ["group", grpNull]);
                    _is set [_k, _was getOrDefault [_k, time]];
                } forEach (_y getOrDefault ["knownEnemies", []]);
                AIC_T_knownSince set [_x, _is];
            } forEach (AIC_ns getOrDefault ["commanders", createHashMap]);
            sleep 5;
        };
    };
    {
        if (_x isKindOf "Air") then {
            _x addEventHandler ["Hit", {
                params ["_v", "_source", "", "_by"];
                private _s = if (isNull _by) then {_source} else {_by};
                // (the crash that follows is a hit too, by nobody or by itself)
                if (isNull _s || {(vehicle _s) isEqualTo _v}) exitWith {};
                _v setVariable ["AIC_T_hit", [time, _s, group (driver _v)]];
            }];
        };
    } forEach vehicles;
    addMissionEventHandler ["EntityKilled", {
        params ["_dead", "_killer", "_by"];
        private _man = _dead isKindOf "CAManBase";
        if !(_man || {_dead isKindOf "LandVehicle"} || {_dead isKindOf "Air"}) exitWith {};
        private _src = if (isNull _by) then {_killer} else {_by};
        private _self = isNull _src || {(vehicle _src) isEqualTo (vehicle _dead)};
        diag_log text format ["AIC_TEST|KILL|%1|%2|%3|%4|%5|%6|%7", round (time - (_thisArgs select 0)),
            if (_man) then {side group _dead} else {_dead getVariable ["AIC_side", sideUnknown]}, typeOf _dead, mapGridPosition _dead,
            if (!_man) then {format ["%1 alive aboard", {alive _x} count crew _dead]} else {
                private _in = objectParent _dead;
                // (crews die in vehicles nobody shot at: how fast was it, was it on its wheels?)
                if (isNull _in) then {"on foot"} else {
                    if (_self) then {format ["%1 at %2 km/h, damage %3, up %4", typeOf _in, round speed _in, (damage _in) toFixed 2, ((vectorUp _in) select 2) toFixed 1]} else {typeOf _in}
                }
            },
            if (_self) then {"by itself"} else {format ["%1 %2", side group _src, typeOf vehicle _src]},
            if (_self) then {0} else {round (_src distance _dead)}];
        if !(_dead isKindOf "Air") exitWith {};
        private _side = _dead getVariable ["AIC_side", sideUnknown];
        private _cmd = [_side] call AIC_fnc_getCommander;
        private _grp = group (driver _dead);
        (_dead getVariable ["AIC_T_hit", [-1, objNull, grpNull]]) params ["_hitTime", "_hitBy", "_hitGrp"];
        // (dead pilots may have left their group)
        if (isNull _grp) then {_grp = _hitGrp};
        // (nobody killed it: whoever hit it last)
        if (_self) then {_src = _hitBy};
        private _knew = "";
        if (!isNull _src) then {
            private _them = group _src;
            if (isNull _them) exitWith {_knew = "his group is gone"};
            private _i = (_cmd getOrDefault ["knownEnemies", []]) findIf {(_x getOrDefault ["group", grpNull]) isEqualTo _them};
            _knew = if (_i < 0) then {"not known"} else {
                private _c = (_cmd get "knownEnemies") select _i;
                format ["known for %1 s, last seen %2 s ago, reckoned %3 m from where he is",
                    round (time - ((AIC_T_knownSince getOrDefault [_side, createHashMap]) getOrDefault [hashValue _them, time])),
                    round (time - (_c getOrDefault ["lastSeen", time])), round ((_c getOrDefault ["pos", [0, 0, 0]]) distance2D _src)]
            };
        };
        private _fnc_at = {
            params ["_o"];
            private _p = getPosATL _o;
            [round (_p select 0), round (_p select 1)]
        };
        private _fnc_who = {
            params ["_o"];
            if (isNull _o) exitWith {"nobody"};
            format ["%1 %2 %3 at %4", side group _o, groupId group _o, typeOf vehicle _o, [_o] call _fnc_at]
        };
        diag_log text format ["AIC_TEST|AIRLOSS|%1|%2|%3|%4, %5|%6, %7 m up|%8|%9|%10", round (time - (_thisArgs select 0)), _side, typeOf _dead,
            groupId _grp, ((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _grp, createHashMap]) getOrDefault ["task", "-"],
            [_dead] call _fnc_at, round ((getPosATL _dead) select 2),
            if (_self) then {"by itself"} else {format ["%1, %2 m", [_src] call _fnc_who, round (_src distance _dead)]}, _knew,
            if (_hitTime < 0) then {"never hit"} else {format ["last hit %1 s ago by %2", round (time - _hitTime), [_hitBy] call _fnc_who]}];
    }, [time]];
};

// why the groups that attack nothing do not: one line per place held, one per reason,
//   AIC_TEST|WHY|<label>|<side>|<place>: wanted 12, there 40, threat 3, spare 25, posture ""
//   AIC_TEST|WHY|<label>|<side>|<reason>: 3 groups, 14 power|<group> <type> <power> s<strength %> m<morale %> <home>, ...
// Reasons, the first that applies: what it does (its task), "to a place that is ours" (still on
// ATTACK there), "back for men" (record "recover"), "driver", "gun", "broken", "holds first"
// (consolidateUntil), "no ammunition", "worn" (retreatThreshold), "told to hold", "QRF", "reserve",
// "shaken", "place pressed" (posture HOLD), "garrison" (the place cannot spare it), "free".
// Returns [power of all that could attack, power on ATTACK or riding to one, power of "free"]
AIC_T_why = {
    params ["_c", "_label"];
    private _side = _c get "side";
    private _objs = createHashMap;
    { _objs set [_x get "id", _x] } forEach (_c get "objectives");
    private _garr = _c getOrDefault ["garrisons", createHashMap];
    private _limit = [_c, "retreatThreshold"] call AIC_fnc_getSetting;
    private _why = createHashMap;
    private _sum = [0, 0, 0];
    private _fnc_name = { ((_objs getOrDefault [_this, createHashMap]) getOrDefault ["name", _this]) };
    {
        private _id = _x;
        private _o = _objs getOrDefault [_id, createHashMap];
        private _let = 0;
        { _let = _let + _y } forEach (_y getOrDefault ["released", createHashMap]);
        diag_log text format ["AIC_TEST|WHY|%1|%2|%3: wanted %4, there %5, coming %6, threat %7, spare %8, posture '%9'", _label, _side, _id call _fnc_name,
            round (_y get "desired"), round (_y get "present"), round (_y get "incoming"), round (_y get "threat"), round ((_y get "surplus") - _let), _o getOrDefault ["posture", ""]];
    } forEach _garr;
    {
        private _r = _y;
        private _g = _r getOrDefault ["group", grpNull];
        private _type = _r getOrDefault ["type", ""];
        if (isNull _g || { _type in ["HELI", "PLANE", "NAVAL"] } || { ((units _g) findIf { alive _x }) < 0 && { (_r getOrDefault ["cache", []]) isEqualTo [] } }) then { continue };
        private _task = _r getOrDefault ["task", ""];
        private _to = _r getOrDefault ["objective", ""];
        if (_task isEqualTo "TRANSPORTED") then {
            private _f = _r getOrDefault ["final", createHashMap];
            _task = "rides to " + (_f getOrDefault ["task", ""]);
            _to = _f getOrDefault ["objective", ""];
        };
        private _p = _r getOrDefault ["power", 0];
        private _home = _r getOrDefault ["home", ""];
        private _ours = ((_objs getOrDefault [_to, createHashMap]) getOrDefault ["owner", sideUnknown]) isEqualTo _side;
        private _entry = _garr getOrDefault [_home, createHashMap];
        private _spare = _entry getOrDefault ["surplus", 1e6];
        private _reason = call {
            if (count (_r getOrDefault ["recover", createHashMap]) > 0) exitWith { "back for men" };
            if ((_r getOrDefault ["transportOnly", false]) isEqualTo true) exitWith { "driver" };
            if (_type in ["STATIC", "ARTY"] || { (_r getOrDefault ["antiAir", false]) isEqualTo true }) exitWith { "gun" };
            if ((_r getOrDefault ["brokenUntil", -1]) > time) exitWith { "broken" };
            if (_task isEqualTo "ATTACK" && { _ours }) exitWith { "to a place that is ours" };
            if !(_task in ["DEFEND", "PATROL", "IDLE"]) exitWith { _task };
            if ((_r getOrDefault ["consolidateUntil", -1]) > time) exitWith { "holds first" };
            if ((_r getOrDefault ["ammo", 1]) < 0.15) exitWith { "no ammunition" };
            if ((_r getOrDefault ["strength", 1]) <= _limit) exitWith { "worn" };
            if (_g getVariable ["AIC_hold", false]) exitWith { "told to hold" };
            if ((_r getOrDefault ["role", ""]) isEqualTo "QRF") exitWith { "QRF" };
            if ((_r getOrDefault ["opReserve", false]) isEqualTo true) exitWith { "reserve" };
            if ((_r getOrDefault ["morale", 1]) < 0.6) exitWith { "shaken" };
            if (((_objs getOrDefault [_home, createHashMap]) getOrDefault ["posture", ""]) isEqualTo "HOLD") exitWith { "place pressed" };
            if (_spare < _p) exitWith { "garrison" };
            "free"
        };
        if !(_reason in ["driver", "gun"]) then {
            _sum set [0, (_sum select 0) + _p];
            if (_reason in ["ATTACK", "rides to ATTACK"]) then { _sum set [1, (_sum select 1) + _p] };
            if (_reason isEqualTo "free") then { _sum set [2, (_sum select 2) + _p] };
        };
        (_why getOrDefault [_reason, [], true]) pushBack [_p, format ["%1 %2 %3 s%4 m%5 %6", groupId _g, _type, _p toFixed 0, round (100 * (_r getOrDefault ["strength", 1])),
            round (100 * (_r getOrDefault ["morale", 1])), ([_home, _to] select (_reason in ["ATTACK", "rides to ATTACK"])) call _fnc_name]];
    } forEach (_c get "groupData");
    {
        private _p = 0;
        { _p = _p + (_x select 0) } forEach _y;
        // (a line of the RPT holds about 1000 characters)
        for "_i" from 0 to (count _y - 1) step 14 do {
            diag_log text format ["AIC_TEST|WHY|%1|%2|%3: %4 groups, %5 power|%6", _label, _side, _x, count _y, round _p, ((_y select [_i, 14]) apply { _x select 1 }) joinString ", "];
        };
    } forEach _why;
    _sum
};

// a direction with dry land all the way out: [centre, distances, first bearing to try,
// degrees to both sides that have to be dry too]; -1 if there is none
AIC_T_dryDir = {
    params ["_pos", "_dists", ["_first", 0], ["_side", 0]];
    private _found = -1;
    for "_i" from 0 to 23 do {
        // (nearest to the first one first, on both sides in turn)
        private _dir = (_first + 15 * (ceil (_i / 2)) * ([1, -1] select (_i % 2 == 0)) + 360) % 360;
        if (([_dir, _dir - _side, _dir + _side] findIf {
            private _a = _x;
            (_dists findIf { (getTerrainHeightASL (_pos getPos [_x, _a])) < 2 }) >= 0
        }) < 0) exitWith { _found = _dir };
    };
    _found
};

// a commander for unit tests: no auto objectives, its loop stopped so no
// cycle runs between the calls of a test
AIC_T_cmd = {
    params ["_side", ["_extra", []]];
    // (reports at once and exact, bases that never run out, no wounded, nobody comes to them from far, no empty rifles:
    // air defences not remembered, guns that stay, no ambushes, no feints or planned withdrawals, nobody gives up, tanks do not wait for infantry, captured places are not searched, no columns, help comes one by one, nobody goes after an intruder, the enemy's base is not known, only sentries and lookouts raise the alarm, a gun without its man stays empty, who has posts is as good to send away as a patrol, the guns of a place just taken stay empty, no squads for the next place after a loss, no depots, a counter-attack is sized for the enemies seen, half squads count as whole ones, every second squad patrols, no roads and no walks round enemy places, a fixed share stays back from the attacks, one where men die is manned again at once, squads get in in view of the enemy: only t_reports, t_convoy, t_wounded, t_ammo, t_airdefence, t_guns, t_ambush, t_feint, t_withdrawal, t_surrender, t_tanks, t_secure, t_escort, t_life, t_lookout, t_pursuit, t_dark, t_clear, t_command_post, t_drone, t_column, t_column_turn, t_safe_road, t_help, t_hunt, t_enemy_base, t_early_alarm, t_keep_guns, t_keep_posts, t_take_over, t_alarm_help, t_second_line, t_depots, t_supply, t_careful_counter, t_wounded_search, t_whole_squads, t_next_ready, t_walk_round, t_settle_in, t_patrol_share, t_settle_armour, t_spare_troops and t_pickup_view are about them)
    private _s = createHashMapFromArray ([["autoObjectives", false], ["loopInterval", 600], ["lateReports", false], ["limitedSupplies", false], ["woundedCare", false], ["squadAmmo", false], ["airDefenceFirst", false], ["gunsMove", false], ["ambushes", false], ["feints", false], ["plannedWithdrawal", false], ["surrender", false], ["tanksWithInfantry", false], ["secureCaptured", false], ["convoyEscorts", false], ["garrisonLife", false], ["lookouts", false], ["commandPost", false], ["fallBackTogether", false], ["scoutDrones", false], ["pursuit", false], ["blackout", false], ["handFlares", false], ["clearMines", false], ["firePlan", false], ["hHour", false], ["armourPairs", false], ["woundedPoint", false], ["repairBeforeAttack", false], ["orderOfMarch", false], ["safeRoads", false], ["helpTogether", false], ["huntIntruders", false], ["knowEnemyBases", false], ["earlyAlarm", false], ["keepGunsManned", false], ["keepPosts", false], ["takeOver", false], ["secondLine", false], ["ridesForAttack", false], ["safeFlights", false], ["supplyDepots", false], ["carefulCounters", false], ["woundedSearch", false], ["ammoBeforeAttack", false], ["wholeSquads", false], ["walkRound", false], ["settleIn", false], ["garrisonPatrols", 0], ["settleArmour", false], ["spareTroopsAttack", false], ["gunLossPause", 0], ["hiddenPickup", false]] + _extra);
    private _c = [_side, _s] call AIC_fnc_createCommander;
    // no planning loop of its own (each test calls the cycles it checks), but
    // still "enabled": the ride and airlift watchers end with a commander that is not
    private _h = _c getOrDefault ["loopHandle", scriptNull];
    if (!scriptDone _h) then { terminate _h; };
    _c
};

// how supply worked for a commander so far (AIC_fnc_needCycle, AIC_fnc_woundedCycle), one text each
AIC_T_needsText = {
    params ["_c"];
    private _over = _c getOrDefault ["needLog", []];
    private _open = values (_c getOrDefault ["needs", createHashMap]);
    (["vehicles", "squads"] apply {
        private _squads = _x isEqualTo "squads";
        private _mine = _over select { ((_x select 0) isEqualTo "squad") isEqualTo _squads };
        private _still = _open select { ((_x get "type") isEqualTo "squad") isEqualTo _squads };
        private _secs = (_mine select { (_x select 5) isEqualTo "served" }) apply { round ((_x select 4) - (_x select 3)) };
        _secs sort true;
        format ["%1: %2 were short of something, %3 got it (after %4 s, the middle one), %5 were lost before, %6 still wait (%7)", _x, count _mine + count _still, count _secs,
            if (_secs isEqualTo []) then { "-" } else { _secs select floor (count _secs / 2) }, { (_x select 5) isEqualTo "lost" } count _mine, count _still,
            (_still apply { format ["%1 %2 %3 for %4 s", _x get "type", _x get "group", (_x get "what") joinString "+", round (time - (_x get "since"))] }) joinString ", "]
    }) joinString "; "
};
AIC_T_woundedText = {
    params ["_c"];
    private _over = _c getOrDefault ["woundedLog", []];
    private _n = { params ["_end"]; { (_x select 3) isEqualTo _end } count _over };
    format ["%1 went down: %2 up again, %3 brought to a base, %4 died untreated, %5 died waiting for a truck, %6 were killed, %7 still lie there", count _over + count (_c getOrDefault ["wounded", []]),
        ["up"] call _n, ["store"] call _n, ["bled"] call _n, ["waited"] call _n, ["killed"] call _n, count (_c getOrDefault ["wounded", []])]
};

// what the steps of a commander cycle really cost: the middle of _n cycles per commander, each in one frame (the
// times AIC_ns "profile" gives for the running loop are mostly waiting for its turn: 3 ms a frame
// for all scripts together). [test id, commanders, cycles] -> "AIC_TEST|<id>|RESULT|cpu_ms_<side>|..."
AIC_T_cycleCost = {
    params ["_id", "_cmds", ["_n", 5]];
    private _was = AIC_ns getOrDefault ["profile", false];
    AIC_ns set ["profile", true];
    {
        private _c = _x;
        private _sum = createHashMap;
        for "_i" from 1 to _n do {
            // (taken out in the same frame: its own loop goes on between them)
            isNil {
                private _kept = _c getOrDefault ["profile", createHashMap];
                _c set ["profile", createHashMap];
                [_c] call AIC_fnc_commanderCycle;
                { (_sum getOrDefault [_x, [], true]) pushBack (1000 * (_y select 1)); } forEach (_c get "profile");
                _c set ["profile", _kept];
            };
            sleep 5;
        };
        private _rows = [];
        private _total = 0;
        {
            // (the middle one: another program that takes the processor for a moment spoils one, not all)
            while { count _y < _n } do { _y pushBack 0 };
            _y sort true;
            private _ms = _y select floor (_n / 2);
            _rows pushBack [_ms, _x];
            _total = _total + _ms;
        } forEach _sum;
        _rows sort false;
        diag_log text format ["AIC_TEST|%1|RESULT|cpu_ms_%2|%3 for %4 groups (%5 units on the map, %6 scripts); %7", _id, _c get "side", _total toFixed 1, count (_c getOrDefault ["groups", []]),
            count allUnits, diag_activeScripts select 0, ((_rows select { (_x select 0) >= 0.05 }) apply { format ["%1 %2", _x select 1, (_x select 0) toFixed 1] }) joinString ", "];
    } forEach _cmds;
    AIC_ns set ["profile", _was];
};

AIC_T_deepCopy = {
    params ["_val", ["_depth", 0]];
    if (isNil "_val") exitWith { nil };
    if (_depth > 16) exitWith { _val };
    if (_val isEqualType createHashMap) exitWith {
        private _copy = createHashMap;
        {
            if (!isNil "_y") then {
                _copy set [_x, [_y, _depth + 1] call AIC_T_deepCopy];
            };
        } forEach _val;
        _copy
    };
    if (_val isEqualType []) exitWith {
        private _out = [];
        _out resize (count _val);
        {
            if (!isNil "_x") then {
                _out set [_forEachIndex, [_x, _depth + 1] call AIC_T_deepCopy];
            };
        } forEach _val;
        _out
    };
    _val
};

// what a test may change and the next one takes for granted: who is whose enemy, and the time of day
// (called once before the first test, then after every one)
AIC_T_world = {
    private _sides = [west, east, independent, civilian];
    if (isNil "AIC_T_worldWas") exitWith {
        AIC_T_worldWas = [date, _sides apply { private _a = _x; _sides apply { _a getFriend _x } }];
    };
    AIC_T_worldWas params ["_date", "_friends"];
    {
        private _a = _x;
        private _row = _friends select _forEachIndex;
        { if (_a isNotEqualTo _x && { (_a getFriend _x) != (_row select _forEachIndex) }) then { _a setFriend [_x, _row select _forEachIndex] } } forEach _sides;
    } forEach _sides;
    // (also in a long run, in which it gets dark: a quarter of an hour does not matter)
    if ((date select [0, 3]) isNotEqualTo (_date select [0, 3]) || { abs (dayTime - ((_date select 3) + (_date select 4) / 60)) > 0.25 }) then { setDate _date };
};

AIC_T_cleanup = {
    { [_x] call AIC_fnc_removeCommander; } forEach [west, east, independent];
    {
        {
            if (!isPlayer _x && { !(_x isKindOf "HeadlessClient_F") }) then {
                if (!isNull objectParent _x) then { deleteVehicle objectParent _x; };
                deleteVehicle _x;
            };
        } forEach units _x;
        if ((units _x) isEqualTo []) then {
            if (!isNil "AIC_fnc_deleteGroup") then {
                [_x] call AIC_fnc_deleteGroup;
            } else {
                if (local _x) then { deleteGroup _x; } else { _x remoteExecCall ["deleteGroup", groupOwner _x]; };
            };
        };
    } forEach (allGroups select { side _x in [west, east, independent, civilian, sideEnemy] });
    { deleteVehicle _x; } forEach (vehicles select { !(_x isKindOf "Logic") });
    { if ((toLowerANSI _x) find "aic_" == 0) then { deleteMarker _x; }; } forEach allMapMarkers;
    // what AIC_fnc_fortifyCycle built
    { deleteVehicle _x; } forEach ((allMissionObjects "All") select { (_x getVariable ["AIC_fortSide", sideUnknown]) isNotEqualTo sideUnknown });
    { deleteVehicle _x; } forEach (allDead select { !isPlayer _x && { !(_x isKindOf "HeadlessClient_F") } && { !(_x isKindOf "Logic") } });
    { deleteVehicle _x; } forEach (allMissionObjects "Land_HelipadEmpty_F");
    // mines, what the dead dropped (a squad short of ammunition takes it), rounds still in the air
    { deleteVehicle _x; } forEach allMines;
    { deleteVehicle _x; } forEach ((allMissionObjects "WeaponHolder") + (entities "WeaponHolderSimulated"));
    if (worldSize < 10000) then { { deleteVehicle _x; } forEach (AIC_T_ctr nearObjects ["ShellBase", worldSize]); };
    if (!isNil "AIC_ns" && { AIC_ns isEqualType createHashMap }) then {
        AIC_ns set ["debug", false];
        AIC_ns set ["profile", false];
        // (worked out with what the last test had standing there)
        { AIC_ns deleteAt _x } forEach ["parkPlaces", "garrisonLayouts"];
        if (!isNil "AIC_T_savedNs") then {
            AIC_T_savedNs params ["_hasAF", "_savedAF", "_hasAFR", "_savedAFR", "_hasJev", "_savedJev", "_hasMods", "_savedMods"];
            private _curEh = (AIC_ns getOrDefault ["jev", createHashMap]) getOrDefault ["ehId", -1];
            private _savedEh = if (_hasJev && { _savedJev isEqualType createHashMap }) then { _savedJev getOrDefault ["ehId", -1] } else { -1 };
            if (_curEh isEqualType 0 && { _curEh >= 0 } && { _curEh isNotEqualTo _savedEh }) then {
                removeMissionEventHandler ["ExtensionCallback", _curEh];
            };
            if (_hasAF) then { AIC_ns set ["airfields", [_savedAF] call AIC_T_deepCopy]; } else { AIC_ns deleteAt "airfields"; };
            if (_hasAFR) then { AIC_ns set ["airfieldsRead", [_savedAFR] call AIC_T_deepCopy]; } else { AIC_ns deleteAt "airfieldsRead"; };
            if (_hasJev) then { AIC_ns set ["jev", [_savedJev] call AIC_T_deepCopy]; } else { AIC_ns deleteAt "jev"; };
            if (_hasMods) then { AIC_ns set ["objectiveModules", [_savedMods] call AIC_T_deepCopy]; } else { AIC_ns deleteAt "objectiveModules"; };
        };
    };
    AIC_T_sbfShots = nil;
    AIC_T_hotFired = nil;
    if (!isNil "AIC_T_savedDate") then {
        setDate AIC_T_savedDate;
        AIC_T_savedDate = nil;
    };
    call AIC_T_world;
    sleep 1;
};

// headless clients this run started (AIC_T_HC, set by the runner's HC=N):
// waits up to 240 s until they are all connected; returns how many are
AIC_T_waitHC = {
    private _need = missionNamespace getVariable ["AIC_T_HC", 0];
    if (_need < 1) exitWith { 0 };
    private _t0 = time;
    waitUntil { sleep 1; count ([] call AIC_fnc_hcOwners) >= _need || { time - _t0 > 240 } };
    count ([] call AIC_fnc_hcOwners)
};

// a check that cannot run here (missing DLC class, no airfield on the map)
AIC_T_skip = {
    params ["_id", "_msg"];
    diag_log text format ["AIC_TEST|%1|SKIP|%2", _id, _msg];
};

AIC_T_run = { params ["_tests"]; [_tests] spawn {
    params ["_tests"];
    waitUntil { time > 2 };
    diag_log text format ["AIC_TEST|START|%1|%2", worldName, productVersion];
    if (isNil "AIC_fnc_createCommander") exitWith {
        ["BOOT", false, "AIC functions not loaded (mod missing?)"] call AIC_T_check;
        diag_log text "AIC_TEST|DONE";
    };
    // AIC_T_ONLY (runner ONLY=<text>[,<text>]): only the test files whose name has one of them
    private _only = missionNamespace getVariable ["AIC_T_ONLY", ""];
    if (_only isNotEqualTo "") then {
        private _wanted = _only splitString ",";
        _tests = _tests select { private _t = _x; (_wanted findIf { (_t find _x) >= 0 }) >= 0 };
        if (_tests isEqualTo []) then {
            diag_log text format ["AIC_TEST|ONLY|SKIP|AIC_T_ONLY='%1' matched 0 test files in %2", _only, worldName];
        };
    };
    call AIC_T_world;
    {
        private _file = _x;
        diag_log text format ["AIC_TEST|RUN|%1", _file];
        if (!isNil "AIC_ns" && { AIC_ns isEqualType createHashMap }) then {
            AIC_T_savedNs = [
                "airfields" in AIC_ns, [AIC_ns getOrDefault ["airfields", []]] call AIC_T_deepCopy,
                "airfieldsRead" in AIC_ns, [AIC_ns getOrDefault ["airfieldsRead", false]] call AIC_T_deepCopy,
                "jev" in AIC_ns, [AIC_ns getOrDefault ["jev", createHashMap]] call AIC_T_deepCopy,
                "objectiveModules" in AIC_ns, [AIC_ns getOrDefault ["objectiveModules", []]] call AIC_T_deepCopy
            ];
        } else {
            // If AIC_ns did not exist before the test, leave it as initialized by the test's preInit.
            AIC_T_savedNs = nil;
        };
        private _h = [] spawn (compile preprocessFileLineNumbers _file);
        private _t0 = time;
        // the soak runs AIC_T_SOAK s; a scenario (a whole paradrop flight) up to 20 min
        private _limit = (120 + (missionNamespace getVariable ["AIC_T_SOAK", 240])) max 1200;
        waitUntil { sleep 0.2; scriptDone _h || { time - _t0 > _limit } };
        if !(scriptDone _h) then {
            terminate _h;
            [_file, false, format ["timed out after %1 s", _limit]] call AIC_T_check;
        };
        call AIC_T_cleanup;
        AIC_T_savedNs = nil;
    } forEach _tests;
    diag_log text format ["AIC_TEST|SUMMARY|%1|%2", AIC_T_pass, AIC_T_fail];
    diag_log text "AIC_TEST|DONE";
}; };
