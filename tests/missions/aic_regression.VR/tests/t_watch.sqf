// the battle watcher (common/watch.sqf): for every kind a small case in which it must speak and one close to it in
// which it must not. The commanders are made by hand (no planning, nothing moves by itself), the limits are a few
// seconds, and faults are said as "TRIAL", so that no reader of the log takes them for alarms
call compile preprocessFileLineNumbers "watch.sqf";
private _id = "WATCH";

private _fnc_cmd = {
    params ["_side", ["_aggression", 0.5]];
    createHashMapFromArray [["side", _side], ["enabled", true], ["settings", createHashMapFromArray [["aggression", _aggression], ["loopInterval", 30]]],
        ["groupData", createHashMap], ["garrisons", createHashMap], ["stance", "BALANCED"], ["lastPlanTime", time], ["loopHandle", scriptNull],
        ["objectives", [createHashMapFromArray [["id", "town"], ["name", "Town"], ["owner", sideUnknown]]]]]
};
// a squad of three that stands still, with its record; returns the record
private _fnc_squad = {
    params ["_c", "_at", ["_task", "DEFEND"]];
    private _g = [_c get "side", _at call AIC_T_at, 3] call AIC_T_squad;
    { _x disableAI "all" } forEach units _g;
    private _r = createHashMapFromArray [["group", _g], ["type", "INF"], ["task", _task], ["objective", "town"], ["taskPos", [_at select 0, (_at select 1) + 1000] call AIC_T_at],
        ["taskTime", time], ["power", 3], ["morale", 1], ["strength", 1]];
    (_c get "groupData") set [hashValue _g, _r];
    _r
};
private _fnc_clear = {
    { { deleteVehicle _x } forEach units _x; deleteGroup _x } forEach (allGroups select { side _x in [west, east] });
    { deleteVehicle _x } forEach (vehicles + allDeadMen);
    sleep 0.3;
};
// [commanders, kind, options, s, what must come ("" nothing), what the case is, what to do every second]
private _fnc_case = {
    params ["_cmds", "_kind", "_opts", "_secs", "_want", "_what", ["_each", {}]];
    private _o = createHashMapFromArray [["kinds", [_kind]], ["say", "TRIAL"], ["every", 1]];
    _o merge [createHashMapFromArray _opts, true];
    private _w = [_cmds, _o] call AIC_T_watch;
    private _t = time;
    while { !(_w get "stopped") && { time - _t < _secs } } do {
        call _each;
        sleep 1;
    };
    _w call AIC_T_watchStop;
    [_id, (_w get "kind") isEqualTo _want, format ["%1: %2 (%3 after %4 s: %5)", _kind, _what, ["nothing said", _w get "kind"] select (_w get "stopped"),
        round (time - _t), (_w get "text") select [0, 160]]] call AIC_T_check;
    call _fnc_clear;
};

// --- noorders ----------------------------------------------------------------------------
private _fnc_army = {
    params ["_aggression", "_task"];
    private _c = [west, _aggression] call _fnc_cmd;
    { [_c, [_x, 0]] call _fnc_squad } forEach [0, 50];
    [_c, [100, 0], _task] call _fnc_squad;
    _c
};
[[[0.5, "DEFEND"] call _fnc_army], "noorders", [["noOrdersAfter", 4]], 9, "noorders", "three squads at home, a place to take"] call _fnc_case;
[[[0.5, "ATTACK"] call _fnc_army], "noorders", [["noOrdersAfter", 4]], 7, "", "one of the three attacks"] call _fnc_case;
[[[0.1, "DEFEND"] call _fnc_army], "noorders", [["noOrdersAfter", 4]], 7, "", "a side that is meant to defend"] call _fnc_case;

// --- quiet -------------------------------------------------------------------------------
private _fnc_pair = {
    private _c = [west] call _fnc_cmd;
    private _e = [east] call _fnc_cmd;
    [_c, [0, 0]] call _fnc_squad;
    [_e, [400, 0]] call _fnc_squad;
    [_c, _e]
};
[call _fnc_pair, "quiet", [["quietAfter", 4]], 9, "quiet", "nobody does anything"] call _fnc_case;
private _cmds = call _fnc_pair;
private _shooter = leader ((values ((_cmds select 0) get "groupData") select 0) get "group");
// (a man with all his AI off cannot fire)
_shooter enableAI "all";
_shooter disableAI "PATH";
_shooter selectWeapon (primaryWeapon _shooter);
sleep 1;
[_cmds, "quiet", [["quietAfter", 4]], 8, "", "somebody shoots", { _shooter forceWeaponFire [currentMuzzle _shooter, "Single"] }] call _fnc_case;

// --- boom --------------------------------------------------------------------------------
private _fnc_blow = { private _v = createVehicle ["B_HMG_01_high_F", [0, 100] call AIC_T_at, [], 0, "NONE"]; sleep 0.5; _v setDamage 1 };
private _c = [west] call _fnc_cmd;
private _done = false;
[[_c], "boom", [], 5, "boom", "a gun blows up just after the start", { if (!_done) then { _done = true; call _fnc_blow } }] call _fnc_case;
private _man = leader ([west, [0, 0] call AIC_T_at, 1] call AIC_T_squad);
private _foe = leader ([east, [200, 0] call AIC_T_at, 1] call AIC_T_squad);
_done = false;
[[_c], "boom", [], 5, "", "a man killed by the enemy", { if (!_done) then { _done = true; _man setDamage [1, true, _foe, _foe] } }] call _fnc_case;
private _t1 = time;
_done = false;
[[_c], "boom", [["boomWithin", 2]], 7, "", "a gun blows up later", { if (!_done && { time - _t1 > 3 }) then { _done = true; call _fnc_blow } }] call _fnc_case;

// --- stuck -------------------------------------------------------------------------------
private _fnc_two = {
    private _c = [west] call _fnc_cmd;
    private _recs = [0, 50] apply { [_c, [_x, 0], "ATTACK"] call _fnc_squad };
    [_c, _recs]
};
private _walk = {
    { private _l = leader (_x get "group"); _l setPosATL ((getPosATL _l) vectorAdd [0, 30, 0]) } forEach _walkers;
};
(call _fnc_two) params ["_c", "_recs"];
[[_c], "stuck", [["stuckAfter", 4]], 9, "stuck", "two squads with a way to go stand"] call _fnc_case;
(call _fnc_two) params ["_c", "_recs"];
private _walkers = _recs;
[[_c], "stuck", [["stuckAfter", 4]], 7, "", "both get on", _walk] call _fnc_case;
(call _fnc_two) params ["_c", "_recs"];
_walkers = [_recs select 0];
[[_c], "stuck", [["stuckAfter", 4]], 7, "", "one of the two gets on", _walk] call _fnc_case;

// --- noplan ------------------------------------------------------------------------------
_c = [west] call _fnc_cmd;
_c set ["lastPlanTime", time];
[[_c], "noplan", [["planLeast", 3], ["planIntervals", 0]], 8, "noplan", "no cycle any more"] call _fnc_case;
_c = [west] call _fnc_cmd;
[[_c], "noplan", [["planLeast", 3], ["planIntervals", 0]], 6, "", "a cycle every second", { _c set ["lastPlanTime", time] }] call _fnc_case;

// --- slow --------------------------------------------------------------------------------
[[[west] call _fnc_cmd], "slow", [["fpsUnder", 1000], ["slowFor", 3]], 8, "slow", "frames under the limit all the time"] call _fnc_case;
[[[west] call _fnc_cmd], "slow", [["fpsUnder", 1], ["slowFor", 3]], 6, "", "frames over the limit"] call _fnc_case;

// --- nothing -----------------------------------------------------------------------------
_cmds = call _fnc_pair;
_done = false;
private _east = (values ((_cmds select 1) get "groupData") select 0) get "group";
[_cmds, "nothing", [], 6, "nothing", "a side loses its last man", { if (!_done) then { _done = true } else { { deleteVehicle _x } forEach units _east } }] call _fnc_case;
_cmds = call _fnc_pair;
_done = false;
_east = (values ((_cmds select 1) get "groupData") select 0) get "group";
[_cmds, "nothing", [], 6, "", "a side has one man left", { if (!_done) then { _done = true } else { { deleteVehicle _x } forEach ((units _east) select [1, 5]) } }] call _fnc_case;

// --- the watcher looks at the commanders themselves, not at a copy ------------------------
_c = [west] call _fnc_cmd;
private _w = [[_c], createHashMapFromArray [["kinds", []]]] call AIC_T_watch;
_c set ["lastPlanTime", time + 1];
private _seen = (_w get "commanders") select 0;
_w call AIC_T_watchStop;
[_id, _seen isEqualRef _c && { (_seen get "lastPlanTime") isEqualTo (_c get "lastPlanTime") }, "what a commander is given after the start is seen by the watcher"] call AIC_T_check;
