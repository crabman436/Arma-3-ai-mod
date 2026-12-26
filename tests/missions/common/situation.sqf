/*
    Saved battle situations (server): what the general knew at one moment of a battle, as a small file, built up
    again in a few seconds, so that his decisions can be checked without playing the battle.

    RECORD, in any running battle (aic_play.Stratis, a test, the debug console of a local server):
        [[west, east], "play_minute12"] call AIC_T_sitRecord;        // sides or commanders, or one of them
    (compile it first: call compile preprocessFileLineNumbers "situation.sqf"; the runner copies it into every
    test mission). It writes lines "AIC_SIT|<name>|..." into the RPT. Then
        python tests/situations/from-log.py <rpt file>               // -> tests/situations/<name>.sqf
    BUILD and PLAN, in a mission on the SAME MAP, with no other commander:
        private _sit = "play_minute12" call AIC_T_sitBuild;          // from "situations\<name>.sqf" of the mission
        private _orders = [_sit] call AIC_T_sitPlan;                 // one cycle; [_sit, 3] three
    _sit is a HashMap: "cmds" (one commander per recorded side, same sequence), "groups" (name "WEST Alpha 1-2"
    -> group), "names" (their hashValue -> name). _orders: [side as text, groupId, type, task, objective name or
    "", [x, y]], one row for each group under command after the last cycle.

    What is recorded is what the planning steps read, no dump of the commander: the settings that differ from
    the defaults, "stance", objectives (place, priority, owner, what is known of it and how long ago), groups
    (classes and places of men and vehicles, task, home, morale ...), known enemies, the operation, assaults,
    queued orders. Threats are worked out again from the known enemies. Times are saved as ages ("#T") or as
    time left. Groups are named "<side> <groupId>"; a side is its name as text.

    What a built situation cannot hold:
      - a mission is only a few seconds old, so an age of 600 s is a time before the mission began. That is fine
        where the mod subtracts ("time - x"); where a negative time means "not yet" (AIC_T_sitSet below) it
        counts as at the mission's start, so these events are younger than in the battle;
      - nothing is detected: the known enemies are the recorded ones (AIC_fnc_gatherIntel does not run), no Jev,
        no headless clients; orders are given at once ("orderDelay" 0);
      - men stand still (simulation off), heights in buildings become ground level, a squad stored as data by
        AIC_fnc_cacheCycle comes back with its men.
*/

// times (s of the mission) in records, objectives, contacts, assaults and the operation
AIC_T_sitTimes = [
    "taskTime", "homeTime", "lastHit", "lastEngaged", "lastPassed", "consolidateUntil", "brokenUntil", "moraleTime",
    "reconStart", "reconArrive", "reconFirstSeen", "leaderLostTime",
    "ownerTime", "reconTime", "reconSeen", "estTime", "takenTime", "lostTime", "alarmTime", "alertTime", "fightTime",
    "helpAsked", "failedUntil", "givenUntil", "opSkipUntil", "unseenSince", "leaveSince", "giveSince",
    "lastSeen", "posSeen",
    "time", "goTime", "contactTime", "firstArrive", "underFireSince", "weakSince", "illumTime", "prepTime",
    "needSaid", "ammoWait", "restUntil", "restSince", "reserveCommitted", "hNeed", "hReady", "hSeen",
    "start", "waitFrom", "gather", "left", "wave", "reserveSent"
];
// (of these: the mod takes a negative value for "never")
AIC_T_sitSet = ["contactTime", "firstArrive", "underFireSince", "weakSince", "reconStart", "reconArrive",
    "reconFirstSeen", "goTime", "reserveCommitted", "takenTime", "posSeen"];

AIC_T_sitObjKeys = [
    "id", "name", "pos", "radius", "priority", "source", "isBase", "garrison", "owner", "prevOwner", "posture",
    "estPower", "urban", "walkIn", "walkInContact", "walkInBack", "walkInLost", "attackBoost", "attackNeed",
    "attackFull", "needFrom", "attackAsk", "tooWeak", "helpNeed", "reconContacts", "walkShut", "thoughtEmpty",
    "alarmPos", "guardMost", "guardWas", "nextPlace", "reconWatched", "reconGroup", "failReason",
    "ownerTime", "reconTime", "reconSeen", "estTime", "takenTime", "lostTime", "alarmTime", "alertTime",
    "fightTime", "helpAsked", "failedUntil", "givenUntil", "opSkipUntil", "unseenSince", "leaveSince", "giveSince"
];
AIC_T_sitRecKeys = [
    "task", "objective", "taskPos", "home", "role", "opReserve", "outpost", "teamId", "morale", "strength",
    "ammo", "initialSize", "garrisonDone", "rests", "stays", "settles", "hunt", "helpFor", "townJob", "frontHome",
    "readyFor", "briefed", "recover", "final", "antiAir",
    "taskTime", "homeTime", "lastHit", "lastEngaged", "lastPassed", "consolidateUntil", "brokenUntil",
    "moraleTime", "reconStart", "reconArrive", "reconFirstSeen"
];
AIC_T_sitContactKeys = ["pos", "err", "seenPos", "seenErr", "type", "power", "powerSeen", "aaLevel", "airborne",
    "gunCars", "vel", "lastSeen", "posSeen", "known", "group"];
AIC_T_sitCmdKeys = ["stance", "operation", "assaults", "operationCount", "operationPause", "operationEnd",
    "wantsMost", "homesAssigned", "nearReserve", "postDown", "hqOnMap", "ownPower", "orderQueue"];

AIC_T_sitAge = { if (_this isEqualTo -1 || { _this <= -1e5 }) then { _this } else { ["#T", round (time - _this)] } };

// a value as plain data: [value, key it belongs to ("" none), HashMap hashValue -> reference]
AIC_T_sitEnc = {
    params ["_v", ["_key", ""], ["_refs", createHashMap]];
    if (isNil "_v") exitWith { ["#N"] };
    if (_v isEqualType 0) exitWith {
        if (_key in AIC_T_sitTimes) exitWith { _v call AIC_T_sitAge };
        if (_v == round _v) exitWith { _v };
        (round (_v * 1000)) / 1000
    };
    if (_v isEqualType true) exitWith { _v };
    if (_v isEqualType "") exitWith {
        private _ref = _refs getOrDefault [_v, []];
        if (_ref isNotEqualTo [] && { (_ref select 0) isEqualTo "#G" }) then { ["#K", _ref select 1] } else { _v }
    };
    if (_v isEqualType west) exitWith { ["#S", str _v] };
    if (_v isEqualType objNull) exitWith {
        private _ref = _refs getOrDefault [hashValue _v, []];
        if (_ref isEqualTo [] || { isNull _v }) then { ["#O"] } else { _ref }
    };
    if (_v isEqualType grpNull) exitWith {
        private _ref = _refs getOrDefault [hashValue _v, []];
        if (_ref isEqualTo []) then { ["#O"] } else { _ref }
    };
    // (each [power, time])
    if (_key isEqualTo "wantsMost") exitWith {
        ["#H", (keys _v) apply { [_x, [(_v get _x) select 0, ((_v get _x) select 1) call AIC_T_sitAge]] }]
    };
    if (_v isEqualType createHashMap) exitWith {
        private _pairs = [];
        {
            if !(isNil "_y") then { _pairs pushBack [[_x, "", _refs] call AIC_T_sitEnc, [_y, if (_x isEqualType "") then { _x } else { "" }, _refs] call AIC_T_sitEnc] };
        } forEach _v;
        ["#H", _pairs]
    };
    if (_v isEqualType []) exitWith {
        // (lists with a time at a fixed place)
        if (_key in ["readyFor", "briefed", "headway"] && { count _v == 2 }) exitWith { [[_v select 0, "", _refs] call AIC_T_sitEnc, (_v select 1) call AIC_T_sitAge] };
        if (_key isEqualTo "operationEnd" && { count _v == 3 }) exitWith { [(_v select 0) call AIC_T_sitAge, _v select 1, _v select 2] };
        if (_key isEqualTo "walkShut" && { count _v == 2 }) exitWith { [(_v select 0) call AIC_T_sitAge, [_v select 1, "", _refs] call AIC_T_sitEnc] };
        if (_key isEqualTo "orderQueue") exitWith {
            (_v select { _x isEqualType [] && { count _x >= 8 } }) apply {
                [(_x select 0) call AIC_T_sitAge, [_x select 1, "", _refs] call AIC_T_sitEnc, _x select 2, [_x select 3, "", _refs] call AIC_T_sitEnc,
                    _x select 4, _x select 5, (_x select 6) call AIC_T_sitAge, (_x select 7) call AIC_T_sitAge]
            }
        };
        _v apply { [if (isNil "_x") then { nil } else { _x }, "", _refs] call AIC_T_sitEnc }
    };
    ["#N"]
};

// plain data back to values: [data, key, HashMap name -> group]
AIC_T_sitDec = {
    params ["_v", ["_key", ""], ["_groups", createHashMap]];
    if !(_v isEqualType []) exitWith { _v };
    private _tag = if (_v isNotEqualTo [] && { (_v select 0) isEqualType "" }) then { _v select 0 } else { "" };
    if (_tag isEqualTo "#T") exitWith {
        private _t = time - (_v select 1);
        if (_key in AIC_T_sitSet) then { _t max 0 } else { _t }
    };
    if (_tag isEqualTo "#S") exitWith { switch (_v select 1) do { case "WEST": { west }; case "EAST": { east }; case "GUER": { independent }; case "CIV": { civilian }; default { sideUnknown } } };
    if (_tag isEqualTo "#G") exitWith { _groups getOrDefault [_v select 1, grpNull] };
    if (_tag isEqualTo "#K") exitWith {
        private _g = _groups getOrDefault [_v select 1, grpNull];
        if (isNull _g) then { "" } else { hashValue _g }
    };
    if (_tag isEqualTo "#U") exitWith {
        private _g = _groups getOrDefault [_v select 1, grpNull];
        (units _g) param [_v select 2, objNull]
    };
    if (_tag isEqualTo "#O") exitWith { objNull };
    if (_tag isEqualTo "#N") exitWith { [] };
    if (_tag isEqualTo "#H") exitWith {
        createHashMapFromArray ((_v select 1) apply {
            private _k = [_x select 0, "", _groups] call AIC_T_sitDec;
            private _val = [_x select 1, if (_k isEqualType "") then { _k } else { "" }, _groups] call AIC_T_sitDec;
            // (the "#K" of a key is the hashValue of the new group)
            [_k, _val]
        })
    };
    // (the "time" of readyFor and others stands in a "#T" of its own)
    _v apply { [_x, _key, _groups] call AIC_T_sitDec }
};

// "<key>,<value>" pairs of a record, the keys of a list that are there
AIC_T_sitPairs = {
    params ["_map", "_keys", "_refs"];
    private _out = [];
    {
        if (_x in _map) then { _out pushBack [_x, [_map get _x, _x, _refs] call AIC_T_sitEnc] };
    } forEach _keys;
    _out
};

AIC_T_sitName = { format ["%1 %2", side _this, groupId _this] };

AIC_T_sitLog = {
    params ["_name", "_text"];
    // (a line of the RPT holds about 1000 characters)
    private _first = true;
    while { _first || { _text isNotEqualTo "" } } do {
        diag_log text format ["AIC_SIT|%1|%2|%3", _name, ["C", "L"] select _first, _text select [0, 700]];
        _text = _text select [700];
        _first = false;
        AIC_T_sitLines = AIC_T_sitLines + 1;
    };
};

// [side or commander or a list of them, name of the file]
AIC_T_sitRecord = {
    params ["_which", ["_name", "situation"]];
    if !(_which isEqualType []) then { _which = [_which] };
    private _cmds = (_which apply { if (_x isEqualType west) then { [_x] call AIC_fnc_getCommander } else { _x } }) select { count _x > 0 };
    if (_cmds isEqualTo []) exitWith { diag_log text "AIC_SIT: no commander to record"; false };
    isNil {
        AIC_T_sitLines = 0;
        // every group that matters gets a name, its men and vehicles a reference
        private _refs = createHashMap;
        private _own = createHashMap;
        { { private _g = _y getOrDefault ["group", grpNull]; if (!isNull _g) then { _own set [hashValue _g, true] }; } forEach (_x get "groupData") } forEach _cmds;
        private _groups = allGroups select { side _x in [west, east, independent] && { ((units _x) findIf { alive _x }) >= 0 || { (_own getOrDefault [hashValue _x, false]) } } };
        {
            private _g = _x;
            private _gn = _g call AIC_T_sitName;
            _refs set [hashValue _g, ["#G", _gn]];
            { _refs set [hashValue _x, ["#U", _gn, _forEachIndex]] } forEach ((units _g) select { alive _x });
        } forEach _groups;

        private _vehicles = [];
        private _fnc_vehicle = {
            params ["_v"];
            private _i = _vehicles find _v;
            if (_i < 0) then { _i = _vehicles pushBack _v };
            _i
        };
        private _specs = createHashMap;
        {
            private _g = _x;
            private _men = (units _g) select { alive _x };
            private _leader = leader _g;
            private _rows = _men apply {
                private _u = _x;
                private _p = getPosATL _u;
                private _row = [typeOf _u, round (_p select 0), round (_p select 1)];
                private _v = objectParent _u;
                private _rest = _u getVariable ["AIC_rest", objNull];
                private _car = _u getVariable ["AIC_ownVehicle", objNull];
                if (!isNull _v) then {
                    private _seat = (fullCrew [_v, "", false]) select { (_x select 0) isEqualTo _u };
                    _seat = _seat param [0, [_u, "cargo", 0, [], false]];
                    _seat params ["", "_role", "_cargo", "_path"];
                    _row append [[_v] call _fnc_vehicle, [toLowerANSI _role, _cargo, _path]];
                } else {
                    if (!isNull _rest && { alive _rest }) then { _row append [[_rest] call _fnc_vehicle, ["rest"]] } else {
                        if (!isNull _car && { alive _car }) then { _row append [[_car] call _fnc_vehicle, ["own"]] };
                    };
                };
                _row
            };
            _specs set [_g call AIC_T_sitName, [str side _g, groupId _g, _rows, _men find _leader]];
        } forEach _groups;
        // a group stored as data: its men
        {
            private _c = _x;
            {
                private _cache = _y getOrDefault ["cache", []];
                private _g = _y getOrDefault ["group", grpNull];
                if (_cache isNotEqualTo [] && { !isNull _g }) then {
                    ((_specs get (_g call AIC_T_sitName)) select 2) append (_cache apply {
                        private _p = ASLToATL (_x select 2);
                        [_x select 0, round (_p select 0), round (_p select 1)]
                    });
                };
            } forEach (_c get "groupData");
        } forEach _cmds;

        private _vrows = _vehicles apply {
            private _p = getPosATL _x;
            [typeOf _x, round (_p select 0), round (_p select 1), round getDir _x, (round (100 * damage _x)) / 100]
        };

        [_name, format ["// recorded %1 s into a mission on %2 by AIC_T_sitRecord (tests/missions/common/situation.sqf)", round time, worldName]] call AIC_T_sitLog;
        [_name, format ["[[""map"", %1],", str worldName]] call AIC_T_sitLog;
        [_name, """vehicles"", ["] call AIC_T_sitLog;
        // (not a pair: the list is named so that a reader sees what comes)
        { [_name, format ["%1%2", _x, ["", ","] select (_forEachIndex < count _vrows - 1)]] call AIC_T_sitLog } forEach _vrows;
        [_name, "],"] call AIC_T_sitLog;
        private _listed = createHashMap;
        private _fnc_group = {
            params ["_gn", "_record", "_comma"];
            private _s = _specs get _gn;
            if (isNil "_s") exitWith {};
            _listed set [_gn, true];
            _s params ["_side", "_id", "_rows", "_leader"];
            [_name, format ["[%1, %2, %3, %4,", str _side, str _id, _leader, str _rows]] call AIC_T_sitLog;
            [_name, format [" %1]%2", str _record, _comma]] call AIC_T_sitLog;
        };
        [_name, """sides"", ["] call AIC_T_sitLog;
        private _defaults = [] call AIC_fnc_defaultSettings;
        {
            private _c = _x;
            private _ci = _forEachIndex;
            private _settings = [];
            { if !(isNil "_y") then { if (_y isNotEqualTo (_defaults getOrDefault [_x, objNull])) then { _settings pushBack [_x, _y] } } } forEach (_c get "settings");
            _settings sort true;
            private _hq = _c get "hq";
            [_name, format ["[[""side"", %1], [""hq"", %2], [""opening"", %3],", str str (_c get "side"), [round (_hq select 0), round (_hq select 1)], (_c getOrDefault ["lastPlanTime", -1e6]) < 0]] call AIC_T_sitLog;
            [_name, format ["[""settings"", %1],", str _settings]] call AIC_T_sitLog;
            [_name, "[""cmd"", ["] call AIC_T_sitLog;
            private _ck = AIC_T_sitCmdKeys select { _x in _c };
            {
                [_name, format ["[%1, %2]%3", str _x, str ([_c get _x, _x, _refs] call AIC_T_sitEnc), ["", ","] select (_forEachIndex < count _ck - 1)]] call AIC_T_sitLog;
            } forEach _ck;
            [_name, "]],"] call AIC_T_sitLog;
            [_name, "[""objectives"", ["] call AIC_T_sitLog;
            private _objs = _c get "objectives";
            {
                [_name, format ["%1%2", str ([_x, AIC_T_sitObjKeys, _refs] call AIC_T_sitPairs), ["", ","] select (_forEachIndex < count _objs - 1)]] call AIC_T_sitLog;
            } forEach _objs;
            [_name, "]],"] call AIC_T_sitLog;
            [_name, "[""groups"", ["] call AIC_T_sitLog;
            private _recs = (values (_c get "groupData")) select { !isNull (_x getOrDefault ["group", grpNull]) && { !isNil { _specs get ((_x get "group") call AIC_T_sitName) } } };
            // (in the order of their names, so that two records of one moment read alike)
            private _sorted = [];
            { _sorted pushBack [(_x get "group") call AIC_T_sitName, _forEachIndex] } forEach _recs;
            _sorted sort true;
            {
                _x params ["_gn", "_i"];
                [_gn, [_recs select _i, AIC_T_sitRecKeys, _refs] call AIC_T_sitPairs, ["", ","] select (_forEachIndex < count _sorted - 1)] call _fnc_group;
            } forEach _sorted;
            [_name, "]],"] call AIC_T_sitLog;
            [_name, "[""enemies"", ["] call AIC_T_sitLog;
            private _known = _c getOrDefault ["knownEnemies", []];
            {
                [_name, format ["%1%2", str ([_x, AIC_T_sitContactKeys, _refs] call AIC_T_sitPairs), ["", ","] select (_forEachIndex < count _known - 1)]] call AIC_T_sitLog;
            } forEach _known;
            [_name, "]]"] call AIC_T_sitLog;
            [_name, format ["]%1", ["", ","] select (_ci < count _cmds - 1)]] call AIC_T_sitLog;
        } forEach _cmds;
        [_name, "],"] call AIC_T_sitLog;
        // groups no recorded commander leads: they stand on the map all the same
        private _rest = (keys _specs) select { !(_listed getOrDefault [_x, false]) };
        _rest sort true;
        [_name, """others"", ["] call AIC_T_sitLog;
        { [_x, [], ["", ","] select (_forEachIndex < count _rest - 1)] call _fnc_group } forEach _rest;
        [_name, "]]"] call AIC_T_sitLog;
        diag_log text format ["AIC_SIT|%1|E|%2", _name, AIC_T_sitLines];
    };
    true
};

// the value after a label in a list ["a", x, "b", y] or in pairs
AIC_T_sitAfter = { params ["_list", "_label"]; _list select ((_list find _label) + 1) };
AIC_T_sitGet = {
    params ["_pairs", "_key", "_default"];
    private _i = _pairs findIf { (_x select 0) isEqualTo _key };
    if (_i < 0) then { _default } else { (_pairs select _i) select 1 }
};

// "name" -> the situation of "situations\<name>.sqf" on the map, see the top of the file
AIC_T_sitBuild = {
    params ["_name"];
    private _path = format ["situations\%1.sqf", _name];
    if (!isNil "AIC_T_files") then { _path = AIC_T_files getOrDefault [_path, _path] };
    if !(fileExists _path) exitWith { diag_log text format ["AIC_SIT: no file %1 in the mission", _path]; createHashMap };
    private _data = call compile preprocessFileLineNumbers _path;
    private _head = _data select 0;
    if ((_head select 0) isNotEqualTo "map" || { toLowerANSI (_head select 1) isNotEqualTo toLowerANSI worldName }) exitWith {
        diag_log text format ["AIC_SIT: %1 is of %2, this is %3", _name, _head select 1, worldName];
        createHashMap
    };
    private _vrows = [_data, "vehicles"] call AIC_T_sitAfter;
    private _sides = [_data, "sides"] call AIC_T_sitAfter;
    private _groupsSpec = +([_data, "others"] call AIC_T_sitAfter);
    { _groupsSpec append ([_x, "groups", []] call AIC_T_sitGet) } forEach _sides;

    private _vehicles = _vrows apply {
        _x params ["_cls", "_px", "_py", "_dir", "_damage"];
        private _v = createVehicle [_cls, [_px, _py, 0], [], 0, "CAN_COLLIDE"];
        _v allowDamage false;
        _v setDir _dir;
        _v setPosATL [_px, _py, 0];
        _v setDamage [_damage, false];
        _v
    };
    private _groups = createHashMap;    // name -> group
    private _names = createHashMap;     // hashValue -> name
    {
        _x params ["_sideName", "_id", "_leader", "_men"];
        private _side = [["#S", _sideName]] call AIC_T_sitDec;
        private _g = createGroup [_side, true];
        _g setGroupIdGlobal [_id];
        private _units = _men apply {
            _x params ["_cls", "_px", "_py", ["_vi", -1], ["_seat", []]];
            private _u = _g createUnit [_cls, [_px, _py, 0], [], 0, "CAN_COLLIDE"];
            _u allowDamage false;
            _u setPosATL [_px, _py, 0];
            if (_vi >= 0) then {
                private _v = _vehicles select _vi;
                _seat params ["_role", ["_cargo", -1], ["_turret", []]];
                switch (_role) do {
                    case "driver": { _u moveInDriver _v };
                    case "commander": { _u moveInCommander _v };
                    case "gunner": { _u moveInGunner _v };
                    case "turret": { _u moveInTurret [_v, _turret] };
                    case "cargo": { _u moveInCargo _v };
                    case "rest": { _u setVariable ["AIC_rest", _v] };
                    case "own": { _u setVariable ["AIC_ownVehicle", _v] };
                };
                if (_role isEqualTo "cargo" && { isNull objectParent _u }) then { _u moveInAny _v };
            };
            _u
        };
        if (_leader >= 0 && { _leader < count _units }) then { _g selectLeader (_units select _leader) };
        // (men at a place's guns, as AIC_fnc_manGun has them: the squad stays infantry and can be sent away)
        private _atGuns = _units select { (objectParent _x) isKindOf "StaticWeapon" };
        if (count _atGuns < count _units) then {
            { _x setVariable ["AIC_gunnerOf", objectParent _x]; (objectParent _x) setVariable ["AIC_gunner", _x] } forEach _atGuns;
        };
        { _x disableAI "ALL"; _x enableSimulationGlobal false; } forEach _units;
        _groups set [format ["%1 %2", _sideName, _id], _g];
        _names set [hashValue _g, format ["%1 %2", _sideName, _id]];
    } forEach _groupsSpec;
    { _x enableSimulationGlobal false } forEach _vehicles;

    private _cmds = [];
    {
        private _sd = _x;
        private _side = [["#S", [_sd, "side", ""] call AIC_T_sitGet]] call AIC_T_sitDec;
        private _settings = createHashMapFromArray ([_sd, "settings", []] call AIC_T_sitGet);
        // (no objectives of the map's own, nobody outside, nothing that needs its own time)
        { _settings set _x } forEach [["autoObjectives", false], ["loopInterval", 600], ["orderDelay", 0], ["useHeadlessClients", false],
            ["jevEnabled", false], ["reportToPlayers", false], ["cacheDistance", 0], ["manageDynSim", false], ["debugMarkers", false]];
        private _hq = [_sd, "hq", []] call AIC_T_sitGet;
        private _c = [_side, _settings, [_hq select 0, _hq select 1, 0]] call AIC_fnc_createCommander;
        private _h = _c getOrDefault ["loopHandle", scriptNull];
        if (!scriptDone _h) then { terminate _h; };
        _cmds pushBack _c;
    } forEach _sides;

    // the records: what AIC has worked out from the men and vehicles first, then what was recorded
    {
        private _c = _x;
        [_c] call AIC_fnc_registerGroups;
        [_c] call AIC_fnc_updateGroups;
    } forEach _cmds;
    {
        private _sd = _x;
        private _c = _cmds select _forEachIndex;
        private _gd = _c get "groupData";
        private _objs = ([_sd, "objectives", []] call AIC_T_sitGet) apply {
            private _o = createHashMapFromArray [["score", 0]];
            { _o set [_x select 0, [_x select 1, _x select 0, _groups] call AIC_T_sitDec] } forEach _x;
            _o
        };
        _c set ["objectives", _objs];
        _c set ["objectiveIndex", createHashMap];
        {
            _x params ["_sideName", "_id", "", "", "_record"];
            private _rec = _gd getOrDefault [hashValue (_groups get format ["%1 %2", _sideName, _id]), createHashMap];
            if (count _rec == 0) then {
                diag_log text format ["AIC_SIT: %1: %2 %3 is not under command when built", _name, _sideName, _id];
                continue;
            };
            { _rec set [_x select 0, [_x select 1, _x select 0, _groups] call AIC_T_sitDec] } forEach _record;
        } forEach ([_sd, "groups", []] call AIC_T_sitGet);
        // the command post whose staff is in the records (its tent and mast are not rebuilt), else a second staff
        // would be told off; without one the first cycle sets the post up, as in a battle that starts
        {
            if ((_y getOrDefault ["task", ""]) isEqualTo "STAFF") then {
                private _g = _y get "group";
                _c set ["commandPost", createHashMapFromArray [["base", _y getOrDefault ["objective", ""]], ["pos", +(_y get "taskPos")],
                    ["staff", _g], ["staffMen", units _g], ["vital", []], ["objects", []]]];
            };
        } forEach _gd;
        private _contacts = ([_sd, "enemies", []] call AIC_T_sitGet) apply {
            private _k = createHashMap;
            { _k set [_x select 0, [_x select 1, _x select 0, _groups] call AIC_T_sitDec] } forEach _x;
            _k set ["posObj", objNull];
            _k
        };
        _c set ["knownEnemies", _contacts];
        private _enemy = 0;
        { _enemy = _enemy + (_x getOrDefault ["power", 0]) } forEach _contacts;
        _c set ["enemyPower", _enemy];
        {
            _x params ["_key", "_val"];
            private _v = [_val, _key, _groups] call AIC_T_sitDec;
            _c set [_key, _v];
        } forEach ([_sd, "cmd", []] call AIC_T_sitGet);
        _c set ["threatGridTime", -1];
        _c deleteAt "unitPicture";
        _c set ["opening", [_sd, "opening", false] call AIC_T_sitGet];
    } forEach _sides;

    createHashMapFromArray [["cmds", _cmds], ["groups", _groups], ["names", _names], ["name", _name]]
};

// one planning cycle of a commander, the steps of AIC_fnc_commanderCycle up to the garrisons, in the same
// sequence, without those that look (gatherIntel: the recorded enemies stay), ask (jevAdvisor) or hand groups
// away (hcBalance), and without what follows up on orders (transport, supply, assaults ...)
AIC_T_sitCycle = {
    params ["_c"];
    isNil {
        _c deleteAt "unitPicture";
        [_c] call AIC_fnc_registerGroups;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_drainOrders;
        [_c] call AIC_fnc_clusterThreats;
        [_c] call AIC_fnc_airDefenceCycle;
        [_c, true] call AIC_fnc_unitPicture;
        [_c] call AIC_fnc_updateObjectives;
        [_c] call AIC_fnc_settleIn;
        [_c] call AIC_fnc_settleArmour;
        [_c] call AIC_fnc_commandPost;
        [_c] call AIC_fnc_determineStance;
        [_c] call AIC_fnc_scoreObjectives;
        [_c] call AIC_fnc_frontPostures;
        [_c] call AIC_fnc_operationCycle;
        [_c] call AIC_fnc_pursuitCycle;
        [_c] call AIC_fnc_huntCycle;
        [_c] call AIC_fnc_townDefence;
        [_c] call AIC_fnc_helpCycle;
        [_c, true] call AIC_fnc_garrisonCycle;
        [_c] call AIC_fnc_nearReserve;
        private _plan = [_c] call AIC_fnc_allocateForces;
        if (isNil "_plan") then { _plan = [] };
        _c set ["lastPlanTime", time];
        // infantry first, as in the cycle
        private _data = _c get "groupData";
        private _inf = [];
        private _other = [];
        {
            private _g = _x getOrDefault ["group", grpNull];
            if (isNull _g) then { continue };
            private _rec = _data getOrDefault [hashValue _g, createHashMap];
            if ((_rec getOrDefault ["type", ""]) isEqualTo "INF") then { _inf pushBack _x } else { _other pushBack _x };
        } forEach _plan;
        {
            private _g = _x getOrDefault ["group", grpNull];
            private _task = _x getOrDefault ["task", ""];
            if (_task isEqualTo "") then { continue };
            [_c, _g, _task, _x getOrDefault ["pos", []], _x getOrDefault ["objective", ""]] call AIC_fnc_queueOrder;
        } forEach (_inf + _other);
        [_c] call AIC_fnc_drainOrders;
        [_c] call AIC_fnc_garrisonCycle;
        _c deleteAt "opening";
    };
};

// [situation from AIC_T_sitBuild, cycles (1), settings to change for every side as pairs] -> orders (see the top)
AIC_T_sitPlan = {
    params ["_sit", ["_cycles", 1], ["_settings", []]];
    private _cmds = _sit get "cmds";
    { private _c = _x; { (_c get "settings") set _x } forEach _settings } forEach _cmds;
    for "_i" from 1 to _cycles do {
        { [_x] call AIC_T_sitCycle } forEach _cmds;
        if (_i < _cycles) then { sleep 0.2 };
    };
    [_sit] call AIC_T_sitOrders
};

AIC_T_sitOrders = {
    params ["_sit"];
    private _rows = [];
    {
        private _c = _x;
        {
            private _g = _y getOrDefault ["group", grpNull];
            if (isNull _g) then { continue };
            private _task = _y getOrDefault ["task", ""];
            private _to = _y getOrDefault ["objective", ""];
            private _final = _y getOrDefault ["final", createHashMap];
            if (_task isEqualTo "TRANSPORTED") then { _task = _final getOrDefault ["task", ""]; _to = _final getOrDefault ["objective", ""] };
            private _p = _y getOrDefault ["taskPos", []];
            _rows pushBack [str (_c get "side"), groupId _g, _y getOrDefault ["type", ""], _task,
                ([_c, _to] call AIC_fnc_getObjective) getOrDefault ["name", ""], if (_p isEqualTo []) then { [] } else { [round (_p select 0), round (_p select 1)] }];
        } forEach (_c get "groupData");
    } forEach (_sit get "cmds");
    // by side and group
    private _order = [];
    { _order pushBack [format ["%1 %2", _x select 0, _x select 1], _forEachIndex] } forEach _rows;
    _order sort true;
    _order apply { _rows select (_x select 1) }
};

// the orders as one text for the log
AIC_T_sitText = {
    params ["_rows"];
    (_rows apply { format ["%1 %2 %3 %4 %5", _x select 0, _x select 1, _x select 2, _x select 3, _x select 4] }) joinString "; "
};
