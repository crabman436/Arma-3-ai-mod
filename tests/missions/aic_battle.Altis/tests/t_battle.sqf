// battle: a whole army attacks a town held by another army. 113 BLUFOR groups
// at the main airfield, 102 independent groups in Kavala, 11.7 km apart (the
// size and mix of a real mission; vanilla units, no fixed-wing aircraft).
// Measures what the commander makes of it: how fast every group gets an order,
// how many of them do something useful, how fast the defenders stand in their
// positions, how close together they stand, ground taken, losses, server FPS.
// Numbers, not verdicts: "AIC_TEST|BATTLE|RESULT|<name>|<value>" lines to compare
// one version with the next; only what must never happen is a check.
// Rows every 60 s: "AIC_TEST|SOAKSTAT|...". Give it time (SOAK=2700): the way
// to Kavala is 11.7 km. The watcher (common/watch.sqf) ends it at the first sign of
// trouble, so a short run is worth something too.
private _id = "BATTLE";
private _tFile = time;
private _dur = missionNamespace getVariable ["AIC_T_SOAK", 2700];
private _hcN = [] call AIC_T_waitHC;
if ((missionNamespace getVariable ["AIC_T_HC", 0]) > 0) then {
    [_id, _hcN >= (missionNamespace getVariable ["AIC_T_HC", 0]), format ["%1 headless client(s) connected", _hcN]] call AIC_T_check;
};

private _fnc_result = {
    params ["_name", "_value"];
    diag_log text format ["AIC_TEST|BATTLE|RESULT|%1|%2", _name, _value];
};

[_id] call compile preprocessFileLineNumbers "armies.sqf";
private _west = AIC_B_west;
private _town = AIC_B_town;
private _sides = [west, independent];
private _fnc_men = AIC_B_men;
private _start = AIC_B_start;
["groups_west", count groups west] call _fnc_result;
["groups_independent", count groups independent] call _fnc_result;

// the AI alone, once everybody has settled
sleep 20;
private _fps = [];
for "_k" from 1 to 4 do { sleep 5; _fps pushBack diag_fps; };
private _fnc_avg = { params ["_a"]; private _s = 0; { _s = _s + _x } forEach _a; _s / ((count _a) max 1) };
private _fpsBase = [_fps] call _fnc_avg;
["fps_without_commanders", round _fpsBase] call _fnc_result;

// --- the commanders, set as in that mission ----------------------------------------
private _killLog = call AIC_T_killLog;
AIC_ns set ["profile", true];
private _tick0 = diag_tickTime;
private _tStart = time;
private _cw = [west, createHashMapFromArray [["aggression", 1], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _ci = [independent, createHashMapFromArray [["aggression", 0], ["autoObjectives", false], ["jevEnabled", false]]] call AIC_fnc_createCommander;
private _cmds = [_cw, _ci];
call compile preprocessFileLineNumbers "watch.sqf";
private _watch = [_cmds] call AIC_T_watch;
["create_commanders_ms", round ((diag_tickTime - _tick0) * 1000)] call _fnc_result;

// the groups each commander has from the start: these are followed (squads
// split and merge later)
private _own = _cmds apply { +(keys (_x get "groupData")) };
private _firstOrder = [createHashMap, createHashMap];  // hv -> s to its first order
private _firstOut = createHashMap;                     // west: hv -> s to its first order away from the base
private _firstPlan = [-1, -1];
private _landTypes = ["INF", "MOTOR", "MECH", "ARMOR"];
private _outTasks = ["ATTACK", "RECON", "REINFORCE", "SUPPORT", "TRANSPORT", "TRANSPORTED", "SUPPLY"];
private _maxGroups = [0, 0];
private _maxAttack = 0;
private _maxOut = 0;
private _townTaken = -1;
private _firstNear = -1;
private _placed = [];       // [s, share of the defenders' men and vehicles in position]
private _nextRow = 60;
private _nextFps = 10;
private _still = createHashMap;  // west hv -> [last position, time it last moved 20 m]
_fps = [];

private _fnc_isOut = {
    params ["_rec"];
    private _task = _rec getOrDefault ["task", "IDLE"];
    if (_task in _outTasks) exitWith { true };
    if !(_task in ["DEFEND", "PATROL"]) exitWith { false };
    private _tp = _rec getOrDefault ["taskPos", []];
    _tp isEqualType [] && { count _tp >= 2 } && { (_tp distance2D _west) > 1500 }
};
private _fnc_obj = {
    params ["_c"];
    private _objs = (_c getOrDefault ["objectives", []]) select { ((_x get "pos") distance2D _town) < 100 && { !((_x getOrDefault ["isBase", false]) isEqualTo true) } };
    _objs param [0, createHashMap]
};
private _fnc_tasks = {
    params ["_c"];
    private _n = createHashMap;
    { private _t = _y getOrDefault ["task", "IDLE"]; _n set [_t, (_n getOrDefault [_t, 0]) + 1]; } forEach (_c get "groupData");
    private _rows = [];
    { _rows pushBack format ["%1 %2", _x, _y] } forEach _n;
    _rows sort true;
    _rows joinString ", "
};
// the defenders: [men on foot of infantry on DEFEND, of them with a place, of
// them there, vehicles on DEFEND, of them with a post, of them there,
// infantry leaders with another one within 15 m, infantry groups, of these
// with all positions taken, on the way to them, still far from their post]
private _fnc_defence = {
    params ["_c"];
    private _r = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    private _leaders = [];
    {
        private _rec = _y;
        if ((_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND") then { continue };
        private _g = _rec getOrDefault ["group", grpNull];
        if (isNull _g) then { continue };
        if ((_rec getOrDefault ["type", ""]) isEqualTo "INF") then {
            private _given = (_rec getOrDefault ["garrisonToken", -1]) isEqualTo (_g getVariable ["AIC_orderToken", 0]);
            private _done = _given && { (_rec getOrDefault ["garrisonDone", false]) isEqualTo true };
            private _state = if (_done) then { 8 } else { [10, 9] select _given };
            _r set [_state, (_r select _state) + 1];
            // men stored as data stand where they were stored: in place only if the squad was
            private _stored = count (_rec getOrDefault ["cache", []]);
            { _r set [_x, (_r select _x) + _stored]; } forEach ([[0], [0, 1, 2]] select _done);
            _r set [7, (_r select 7) + 1];
            _leaders pushBack leader _g;
            {
                if (alive _x) then {
                    _r set [0, (_r select 0) + 1];
                    private _spot = _x getVariable ["AIC_garrisonSpot", []];
                    private _to = _x getVariable ["AIC_garrisonPos", []];
                    private _gunner = !isNull objectParent _x;
                    if (_gunner || { _spot isNotEqualTo [] } || { _to isNotEqualTo [] }) then { _r set [1, (_r select 1) + 1]; };
                    if (_gunner || { _spot isNotEqualTo [] && { ((ASLToAGL getPosASL _x) distance _spot) < 4 } }) then { _r set [2, (_r select 2) + 1]; };
                };
            } forEach units _g;
        } else {
            private _vehs = [];
            { private _v = objectParent _x; if (!isNull _v && { alive _v } && { _v isKindOf "LandVehicle" }) then { _vehs pushBackUnique _v; }; } forEach units _g;
            {
                _r set [3, (_r select 3) + 1];
                private _post = _x getVariable ["AIC_vehPost", []];
                if (_post isNotEqualTo []) then {
                    _r set [4, (_r select 4) + 1];
                    if ((_x distance2D (_post select 0)) < 20) then { _r set [5, (_r select 5) + 1]; };
                };
            } forEach _vehs;
        };
    } forEach (_c get "groupData");
    { private _l = _x; if ((_leaders findIf { _x isNotEqualTo _l && { (_x distance2D _l) < 15 } }) >= 0) then { _r set [6, (_r select 6) + 1]; }; } forEach _leaders;
    _r
};
private _fnc_pct = { params ["_a", "_b"]; round (100 * _a / (_b max 1)) };

waitUntil {
    sleep 1;
    private _t = time - _tStart;
    {
        private _side = _forEachIndex;
        private _data = _x get "groupData";
        private _firsts = _firstOrder select _side;
        if ((_firstPlan select _side) < 0 && { (_x getOrDefault ["lastPlanTime", -1e6]) >= _tStart }) then { _firstPlan set [_side, _t]; };
        {
            private _hv = _x;
            private _rec = _data getOrDefault [_hv, createHashMap];
            if (count _rec > 0) then {
                if (!(_hv in _firsts) && { (_rec getOrDefault ["task", "IDLE"]) isNotEqualTo "IDLE" }) then { _firsts set [_hv, _t]; };
                if (_side == 0 && { !(_hv in _firstOut) } && { [_rec] call _fnc_isOut }) then { _firstOut set [_hv, _t]; };
            };
        } forEach (_own select _side);
    } forEach _cmds;

    if (_t >= _nextFps) then { _fps pushBack diag_fps; _nextFps = _nextFps + 10; };

    if (_t >= _nextRow) then {
        private _min = round (_nextRow / 60);
        _nextRow = _nextRow + 60;
        { _maxGroups set [_forEachIndex, (_maxGroups select _forEachIndex) max (count groups _x)]; } forEach _sides;

        // west: who does something, who stands still on an attack order, how near they are
        private _recsW = values (_cw get "groupData");
        private _land = _recsW select { (_x getOrDefault ["type", ""]) in _landTypes && { !((_x getOrDefault ["transportOnly", false]) isEqualTo true) } };
        private _out = { [_x] call _fnc_isOut } count _land;
        private _attack = {
            (_x getOrDefault ["task", ""]) isEqualTo "ATTACK"
            || { (_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { ((_x getOrDefault ["final", createHashMap]) getOrDefault ["task", ""]) isEqualTo "ATTACK" } }
        } count _land;
        _maxAttack = _maxAttack max _attack;
        _maxOut = _maxOut max _out;
        private _stuck = 0;
        private _nearest = 1e6;
        private _in1500 = 0;
        {
            private _g = _x getOrDefault ["group", grpNull];
            private _l = leader _g;
            if (isNull _l) then { continue };
            private _d = _l distance2D _town;
            _nearest = _nearest min _d;
            if (_d < 1500) then { _in1500 = _in1500 + 1; };
            private _hv = hashValue _g;
            private _s = _still getOrDefault [_hv, [getPosATL _l, time]];
            if (((_s select 0) distance2D _l) > 20) then { _s = [getPosATL _l, time]; };
            _still set [_hv, _s];
            private _tp = _x getOrDefault ["taskPos", []];
            private _staged = (_x getOrDefault ["staged", false]) isEqualTo true || { (_x getOrDefault ["overwatch", false]) isEqualTo true };
            if ((_x getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE", "RECON"] && { count _tp >= 2 } && { (_l distance2D _tp) > 800 } && { !_staged } && { (time - (_s select 1)) > 180 }) then { _stuck = _stuck + 1; };
        } forEach _land;
        if (_firstNear < 0 && { _in1500 > 0 }) then { _firstNear = _t; };
        private _held = (_cw getOrDefault ["objectives", []]) select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo west && { !((_x getOrDefault ["isBase", false]) isEqualTo true) } };
        if (_townTaken < 0 && { (([_cw] call _fnc_obj) getOrDefault ["owner", sideUnknown]) isEqualTo west }) then { _townTaken = _t; };
        diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|west|%2 of %3 land groups out (%4 attacking), %5 stuck, nearest %6 m, %7 within 1500 m, holds %8, %9 orders waiting, %10 men|%11", _min,
            _out, count _land, _attack, _stuck, round _nearest, _in1500, count _held, count ((_cw getOrDefault ["orderQueue", []]) select { count _x >= 5 }), [west] call _fnc_men, [_cw] call _fnc_tasks];

        // independent: who stands where he should
        private _def = [_ci] call _fnc_defence;
        private _all = (_def select 0) + (_def select 3);
        private _there = [(_def select 2) + (_def select 5), _all] call _fnc_pct;
        _placed pushBack [_t, _there];
        diag_log text format ["AIC_TEST|SOAKSTAT|%1 min|guer|%2 pct in position: men %3 of %4 there (%5 have a place), vehicles %6 of %7 there (%8 have a post); %9 of %10 squads within 15 m of another; squads %14 in place, %15 taking places, %16 without; %11 men, fps %12|%13", _min,
            _there, _def select 2, _def select 0, _def select 1, _def select 5, _def select 3, _def select 4, _def select 6, _def select 7, [independent] call _fnc_men, round diag_fps, [_ci] call _fnc_tasks,
            _def select 8, _def select 9, _def select 10];

        if (_min in [2, 5, 10, 20, 30, 45]) then {
            [format ["west_out_pct_%1min", _min], [_out, count _land] call _fnc_pct] call _fnc_result;
            [format ["west_attacking_groups_%1min", _min], _attack] call _fnc_result;
            [format ["west_stuck_groups_%1min", _min], _stuck] call _fnc_result;
            [format ["defenders_in_position_pct_%1min", _min], _there] call _fnc_result;
            [format ["defender_squads_stacked_%1min", _min], format ["%1 of %2", _def select 6, _def select 7]] call _fnc_result;
        };
    };
    (time - _tFile) > (_dur + 60) || { _watch get "stopped" }
};
_watch call AIC_T_watchStop;
// (stopped before the first sample)
if (_fps isEqualTo []) then { _fps pushBack diag_fps };

// --- the numbers -------------------------------------------------------------------
removeMissionEventHandler ["EntityKilled", _killLog];
private _fnc_spread = {
    params ["_map", "_total"];
    private _v = values _map;
    _v sort true;
    if (_v isEqualTo []) exitWith { format ["none of %1", _total] };
    format ["%1 of %2, half after %3 s, 90 pct after %4 s, last %5 s", count _v, _total,
        round (_v select floor ((count _v) * 0.5)), round (_v select floor ((count _v) * 0.9)), round (_v select -1)]
};
["minutes", round ((time - _tStart) / 60)] call _fnc_result;
["first_plan_s_west", round (_firstPlan select 0)] call _fnc_result;
["first_plan_s_independent", round (_firstPlan select 1)] call _fnc_result;
["first_order_west", [_firstOrder select 0, count (_own select 0)] call _fnc_spread] call _fnc_result;
["first_order_independent", [_firstOrder select 1, count (_own select 1)] call _fnc_spread] call _fnc_result;
["first_order_away_from_base_west", [_firstOut, count (_own select 0)] call _fnc_spread] call _fnc_result;
["west_max_groups_attacking", _maxAttack] call _fnc_result;
["west_max_groups_out", _maxOut] call _fnc_result;
["west_first_within_1500m_s", round _firstNear] call _fnc_result;
["town_taken_s", round _townTaken] call _fnc_result;
["west_objectives_held", ((_cw getOrDefault ["objectives", []]) select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo west && { !((_x getOrDefault ["isBase", false]) isEqualTo true) } }) apply { _x get "name" }] call _fnc_result;
{
    _x params ["_name", "_share"];
    private _i = _placed findIf { (_x select 1) >= _share };
    [_name, if (_i < 0) then { -1 } else { round ((_placed select _i) select 0) }] call _fnc_result;
} forEach [["defenders_half_in_position_s", 50], ["defenders_80pct_in_position_s", 80]];
{
    [format ["men_%1", _x], format ["%1 of %2 (%3 of them stored)", [_x] call _fnc_men, _start select _forEachIndex, [_x] call AIC_B_stored]] call _fnc_result;
} forEach _sides;
["max_groups_west", _maxGroups select 0] call _fnc_result;
["max_groups_independent", _maxGroups select 1] call _fnc_result;
["fps_avg", round ([_fps] call _fnc_avg)] call _fnc_result;
["fps_min", round (selectMin _fps)] call _fnc_result;
{
    private _stats = _x getOrDefault ["profile", createHashMap];
    private _rows = [];
    private _total = 0;
    { private _ms = 1000 * (_y select 1) / ((_y select 0) max 1); _total = _total + _ms; _rows pushBack [_ms, _x, 1000 * (_y select 2)]; } forEach _stats;
    _rows sort false;
    private _cycles = (_stats getOrDefault ["registerGroups", [0]]) select 0;
    [format ["cycle_ms_%1", _x get "side"], format ["%1 over %2 cycles; %3", round _total, _cycles, (_rows select [0, 6]) apply { format ["%1 %2 (max %3)", _x select 1, round (_x select 0), round (_x select 2)] }]] call _fnc_result;
    [_id, (_x getOrDefault ["enabled", false]) && { !scriptDone (_x getOrDefault ["loopHandle", scriptNull]) }, format ["%1 commander still running", _x get "side"]] call AIC_T_check;
    [_id, _cycles >= floor ((time - _tStart) / 90), format ["%1 completed %2 cycles in %3 s", _x get "side", _cycles, round (time - _tStart)]] call AIC_T_check;
} forEach _cmds;
AIC_ns set ["profile", false];
[_id, (selectMax _maxGroups) < 280, format ["at most %1 groups on a side (the engine allows 288)", selectMax _maxGroups]] call AIC_T_check;
