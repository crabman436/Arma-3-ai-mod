// a cycle with time of its own in each frame (setting "cycleSlice", AIC_fnc_runSteps): the steps that can stop
// half-way come to the same result in pieces, and with 60 busy scripts beside it the cycle is over within 3 s.
// How long it takes without the setting stands in the log (one minute at most)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "OWNTIME";
private _c = [west, [
    ["manageGarrisons", true], ["useAir", false], ["useTransport", false], ["jevEnabled", false], ["aggression", 1],
    ["orderDelay", 0], ["useHeadlessClients", false], ["replanOnContact", false], ["lateReports", false]
]] call AIC_T_cmd;
private _basePos = [-2500, 0] call AIC_T_at;
private _townPos = [1500, 0] call AIC_T_at;
private _base = [_c, _basePos, "OwnBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
private _town = [_c, _townPos, "OwnTown", 300, 5, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
private _squads = [];
for "_i" from 0 to 59 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 10) * 40 - 200, floor (_i / 10) * 40 - 100, 0], 4] call AIC_T_squad) };
private _foes = [];
for "_i" from 0 to 5 do { _foes pushBack ([east, _basePos vectorAdd [600, _i * 60 - 150, 0], 4] call AIC_T_squad) };
{ { _x disableAI "MOVE"; _x disableAI "WEAPONAIM"; _x allowDamage false; _x setCombatMode "BLUE" } forEach units _x } forEach (_squads + _foes);
sleep 1;
{ private _g = _x; { _g reveal [_x, 4] } forEach (_foes apply { leader _x }) } forEach (_squads select [0, 20]);
[_c] call AIC_fnc_registerGroups;

// --- the steps in pieces: one group, one leader, one order a call
private _fnc_pieces = { // [function] -> calls it took
    params ["_fnc"];
    private _state = [];
    private _n = 0;
    while { _n < 500 } do {
        _n = _n + 1;
        [_c, 0.001, _state] call _fnc; // (a time long past: stop as soon as you can)
        if (_state isEqualTo []) then { break };
    };
    _n
};
private _gd = _c get "groupData";
private _fnc_records = { (_squads apply { private _r = _gd getOrDefault [hashValue _x, createHashMap]; ["power", "strength", "type", "morale", "transportOnly"] apply { _r getOrDefault [_x, "none"] } }) };
private _one = [];
private _cut = [];
private _n = 0;
isNil {
    [_c] call AIC_fnc_updateGroups;
    _one = [_c get "ownPower", call _fnc_records];
    _n = [AIC_fnc_updateGroups] call _fnc_pieces;
    _cut = [_c get "ownPower", call _fnc_records];
};
[_id, _n >= 60 && { _one isEqualTo _cut }, format ["updateGroups in %1 pieces: own power %2, in one go %3, the same records", _n, _cut select 0, _one select 0]] call AIC_T_check;
private _fnc_contacts = { private _l = (_c get "knownEnemies") apply { [hashValue (_x get "group"), _x get "power", _x get "type", _x get "seenPos"] }; _l sort true; _l };
isNil {
    [_c] call AIC_fnc_gatherIntel;
    _one = call _fnc_contacts;
    _n = [AIC_fnc_gatherIntel] call _fnc_pieces;
    _cut = call _fnc_contacts;
};
[_id, _n >= 60 && { _one isNotEqualTo [] } && { _one isEqualTo _cut }, format ["gatherIntel in %1 pieces: %2 contacts, in one go %3, the same", _n, count _cut, count _one]] call AIC_T_check;
private _ten = _squads select [0, 10];
private _id0 = _town get "id";
isNil {
    _c deleteAt "plan";
    _c set ["orderQueue", _ten apply { [time - 1, _x, "ATTACK", _townPos, _id0, false, (_gd get hashValue _x) getOrDefault ["taskTime", -1]] }];
    _n = [AIC_fnc_drainOrders] call _fnc_pieces;
};
private _have = { ((_gd get hashValue _x) getOrDefault ["task", ""]) isEqualTo "ATTACK" } count _ten;
[_id, _n == 10 && { _have == 10 } && { (_c get "orderQueue") isEqualTo [] }, format ["drainOrders in %1 pieces: %2 of 10 squads have their order, %3 left in the queue", _n, _have, count (_c get "orderQueue")]] call AIC_T_check;

isNil { _n = [AIC_fnc_monitorOrders] call _fnc_pieces };
[_id, _n >= 60 && { _n < 500 }, format ["monitorOrders in %1 pieces for %2 groups", _n, count _gd]] call AIC_T_check;

// --- whole cycles. The first ones settle the army
private _settings = _c get "settings";
[_c] call AIC_fnc_commanderCycle;
sleep 2;
private _fnc_tasks = { _squads apply { private _r = _gd getOrDefault [hashValue _x, createHashMap]; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] } };
private _fnc_differ = { params ["_a", "_b"]; private _d = 0; { if (_x isNotEqualTo (_b select _forEachIndex)) then { _d = _d + 1 } } forEach _a; _d };
private _t0 = call _fnc_tasks;
[_c] call AIC_fnc_commanderCycle;
private _t1 = call _fnc_tasks;
sleep 2;
private _t2 = call _fnc_tasks;
_settings set ["cycleSlice", 0.005];
_c deleteAt "cycleFrames";
[_c] call AIC_fnc_commanderCycle;
private _t3 = call _fnc_tasks;
private _quiet = _c getOrDefault ["cycleFrames", [0, 0, "", 0]];
private _chance = [_t0, _t1] call _fnc_differ;
private _own = [_t2, _t3] call _fnc_differ;
[_id, (_quiet select 0) > 4 && { (_quiet param [4, true]) isEqualTo false } && { count (_c getOrDefault ["stepTimes", createHashMap]) >= 60 }, format ["with time of its own: %1 steps in %2 frames, %3 s; longest work in one frame %4 ms (last step %5)",
    count (_c getOrDefault ["stepTimes", createHashMap]), _quiet select 0, (_quiet select 3) toFixed 2, round (1000 * (_quiet select 1)), _quiet select 2]] call AIC_T_check;
[_id, _own <= _chance + 5, format ["a cycle of its own changes the order of %1 of 60 squads, the one before without it %2", _own, _chance]] call AIC_T_check;

// --- the runner by itself: a step that stops half-way beside one that knows nothing of it, then a commander who goes
private _calls = [0, 0, 0];
AIC_T_calls = _calls;
[_c, [
    ["half", { AIC_T_calls set [0, (AIC_T_calls select 0) + 1]; _state resize 0; if ((AIC_T_calls select 0) < 3) then { _state pushBack 1 } }],
    ["other", { AIC_T_calls set [1, (AIC_T_calls select 1) + 1] }]
], 0.005, [], {}] call AIC_fnc_runSteps;
[_id, _calls isEqualTo [3, 1, 0], format ["a step that stops twice runs three times, its neighbour once: %1", _calls]] call AIC_T_check;
[_c, [
    ["gone", { _cmd set ["enabled", false]; _state resize 0; _state pushBack 1 }],
    ["after", { AIC_T_calls set [2, (AIC_T_calls select 2) + 1] }]
], 0.005, [], {}] call AIC_fnc_runSteps;
_c set ["enabled", true];
[_id, (_calls select 2) == 0, "a commander who is removed half-way: the later steps do not run, the caller comes back"] call AIC_T_check;

// --- 60 scripts that want 1 ms in every frame
AIC_T_busy = true;
private _busy = [];
for "_i" from 1 to 60 do {
    _busy pushBack ([] spawn { while { AIC_T_busy } do { private _u = diag_tickTime + 0.001; while { diag_tickTime < _u } do { sqrt 2 }; sleep 0.001 } });
};
sleep 2;
private _fnc_time = { // s until the cycle is over, 60 at most
    private _t = diag_tickTime;
    private _h = [_c] spawn { params ["_cmd"]; [_cmd] call AIC_fnc_commanderCycle };
    waitUntil { sleep 0.001; scriptDone _h || { diag_tickTime - _t > 60 } };
    private _s = diag_tickTime - _t;
    if (!scriptDone _h) then { terminate _h };
    _s
};
private _with = call _fnc_time;
private _work = _c getOrDefault ["cycleFrames", [0, 0, "", 99]];
_settings set ["cycleSlice", 0];
private _without = call _fnc_time;
AIC_T_busy = false;
diag_log text format ["AIC_TEST|OWNTIME|RESULT|60 busy scripts beside it: with time of its own %1 frames, %2 s for the steps, %3 s with the caller, longest work in one frame %4 ms (%5); without it %6 s",
    _work select 0, (_work select 3) toFixed 2, _with toFixed 2, round (1000 * (_work select 1)), _work select 2, _without toFixed 2];
[_id, (_work select 3) < 3 && { (_work param [4, true]) isEqualTo false }, format ["60 busy scripts beside it: the cycle's steps are over after %1 s (without the setting the cycle takes %2 s)", (_work select 3) toFixed 2, _without toFixed 2]] call AIC_T_check;
[_id, (_work select 3) < _without, "sooner than without the setting"] call AIC_T_check;
waitUntil { sleep 0.1; (_busy findIf { !scriptDone _x }) < 0 };
_c deleteAt "knownEnemies";
{ private _g = _x; { deleteVehicle _x } forEach units _g; deleteGroup _g } forEach (_squads + _foes);
