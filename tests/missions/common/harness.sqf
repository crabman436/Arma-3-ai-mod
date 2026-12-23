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

AIC_T_veh = {
    params ["_cls", "_pos"];
    private _v = createVehicle [_cls, _pos, [], 0, "NONE"];
    private _g = createVehicleCrew _v;
    [_v, _g]
};

// who died where and of what, for the long battles: one line per man and vehicle,
// AIC_TEST|KILL|<s>|<side>|<class>|<grid>|<vehicle he sat in, or "on foot">|<by whom>|<m>
// ("by itself": a crash, a fall, a burning vehicle, or a mine without an owner)
AIC_T_killLog = {
    addMissionEventHandler ["EntityKilled", {
        params ["_dead", "_killer", "_by"];
        private _man = _dead isKindOf "CAManBase";
        if !(_man || {_dead isKindOf "LandVehicle"} || {_dead isKindOf "Air"}) exitWith {};
        private _src = if (isNull _by) then {_killer} else {_by};
        private _self = isNull _src || {(vehicle _src) isEqualTo (vehicle _dead)};
        diag_log text format ["AIC_TEST|KILL|%1|%2|%3|%4|%5|%6|%7", round (time - (_thisArgs select 0)),
            if (_man) then {side group _dead} else {_dead getVariable ["AIC_side", sideUnknown]}, typeOf _dead, mapGridPosition _dead,
            if (!_man) then {format ["%1 alive aboard", {alive _x} count crew _dead]} else {["on foot", typeOf objectParent _dead] select (!isNull objectParent _dead)},
            if (_self) then {"by itself"} else {format ["%1 %2", side group _src, typeOf vehicle _src]},
            if (_self) then {0} else {round (_src distance _dead)}];
    }, [time]];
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
    // (reports at once and exact, bases that never run out, no wounded, no empty rifles:
    // air defences not remembered, guns that stay, no ambushes, no feints or planned withdrawals, nobody gives up, tanks do not wait for infantry, captured places are not searched, no columns: only t_reports, t_convoy, t_wounded, t_ammo, t_airdefence, t_guns, t_ambush, t_feint, t_withdrawal, t_surrender, t_tanks, t_secure, t_escort, t_life, t_lookout, t_pursuit, t_dark, t_clear, t_command_post, t_drone, t_column and t_column_turn are about them)
    private _s = createHashMapFromArray ([["autoObjectives", false], ["loopInterval", 600], ["lateReports", false], ["limitedSupplies", false], ["woundedCare", false], ["squadAmmo", false], ["airDefenceFirst", false], ["gunsMove", false], ["ambushes", false], ["feints", false], ["plannedWithdrawal", false], ["surrender", false], ["tanksWithInfantry", false], ["secureCaptured", false], ["convoyEscorts", false], ["garrisonLife", false], ["lookouts", false], ["commandPost", false], ["fallBackTogether", false], ["scoutDrones", false], ["pursuit", false], ["blackout", false], ["handFlares", false], ["clearMines", false], ["firePlan", false], ["hHour", false], ["armourPairs", false], ["woundedPoint", false], ["orderOfMarch", false]] + _extra);
    private _c = [_side, _s] call AIC_fnc_createCommander;
    // no planning loop of its own (each test calls the cycles it checks), but
    // still "enabled": the ride and airlift watchers end with a commander that is not
    private _h = _c getOrDefault ["loopHandle", scriptNull];
    if (!scriptDone _h) then { terminate _h; };
    _c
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
    if (!isNil "AIC_ns" && { AIC_ns isEqualType createHashMap }) then {
        AIC_ns set ["debug", false];
        AIC_ns set ["profile", false];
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
