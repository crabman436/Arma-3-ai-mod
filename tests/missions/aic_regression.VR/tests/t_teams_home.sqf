// men sent out from their squad (ambush, lookouts) who have had enough go back to it (setting "teamsGoHome",
// AIC_fnc_teamGoesHome): a team of four 500 m outside a place of ours loses two men. It does not break and run a
// kilometre off, it gets the order to go back to the place; there it does not break under fire either, and it is one
// squad with the others when it is quiet. It breaks as before with the setting off, with the enemy on its way, when the
// place is lost, after AIC_AMBUSH_WALK s, and when it is nobody's team. On the way to its ambush a third lost is enough.
// Nobody shoots: the losses are made by the test
#include "\z\aic\addons\main\script_component.hpp"
private _id = "TEAMHOME";
private _c = [west, [["teamsGoHome", true], ["dynamicSquads", true], ["cacheDistance", 0], ["manageGarrisons", false], ["manageDynSim", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [0, 0] call AIC_T_at;
private _obj = [_c, _pos, "TeamTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _oid = _obj get "id";
private _out = _pos getPos [500, 90];

// a squad at home, half of it sent out
private _fnc_pair = {
    params ["_at"];
    private _g = [west, _at, 8] call AIC_T_squad;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c, _g, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder;
    private _t = ([_c, _g, 2, (units _g) select [4, 4], true] call AIC_fnc_splitGroup) param [0, grpNull];
    { _x setPosATL (_out getPos [3 * _forEachIndex, 0]) } forEach (units _t);
    [_g, _t]
};
([_pos] call _fnc_pair) params ["_squad", "_team"];
[_id, count units _squad == 4 && { count units _team == 4 }, format ["half of the squad is out (%1 and %2 men)", count units _squad, count units _team]] call AIC_T_check;
private _rec = _gd getOrDefault [hashValue _team, createHashMap];
private _sq = _gd getOrDefault [hashValue _squad, createHashMap];
{ if (_forEachIndex > 1) then { _x setDamage 1 } } forEach (units _team);
{ _x allowDamage false } forEach ((units _team) select { alive _x });
sleep 1;

private _fnc_enemy = {
    // ([]: nobody known)
    private _list = if (_this isEqualTo []) then { [] } else {
        [createHashMapFromArray [["pos", _this], ["power", 8], ["count", 6], ["type", "INF"], ["lastSeen", time], ["known", []], ["contacts", []], ["airborne", false]]]
    };
    _c set ["knownEnemies", _list];
    _c set ["threats", +_list];
    _c set ["threatGridTime", -1];
};
// the commander looks at the team after its losses; what comes of it
private _fnc_look = {
    params ["_task", "_at", ["_change", {}]];
    { _x setPosATL (_at getPos [3 * _forEachIndex, 0]) } forEach ((units _team) select { alive _x });
    {
        _rec set _x;
    } forEach [["task", _task], ["taskTime", time - 60], ["taskPos", +_at], ["objective", _oid], ["home", _oid], ["morale", 1], ["brokenUntil", -1],
        ["lastHit", time], ["lastEngaged", time], ["initialSize", 4], ["sentOut", [_rec get "teamId", _oid, -1]]];
    { _rec deleteAt _x } forEach ["recover", "brokenPos"];
    _c set ["lossLog", [[time, "U", hashValue _team, ""], [time, "U", hashValue _team, ""]]];
    _set set ["teamsGoHome", true];
    _obj set ["owner", west];
    (_pos getPos [650, 90]) call _fnc_enemy;
    call _change;
    [_c] call AIC_fnc_updateGroups;
    [(_rec getOrDefault ["brokenUntil", -1]) > time, _rec get "task", (_rec getOrDefault ["morale", -1]) toFixed 2]
};

// --- it goes back
{
    private _r = [_x, _out] call _fnc_look;
    [_id, _r isEqualTo [false, "DEFEND", "0.35"] && { (_rec get "objective") isEqualTo _oid } && { ((_rec get "taskPos") distance2D _pos) < 250 },
        format ["%1, two of four lost, the enemy behind them: back to the squad (broken, task, morale: %2)", _x, _r]] call AIC_T_check;
} forEach ["AMBUSH", "LOOKOUT"];
// there under fire, the enemy in the place: it stays, at the next look too
private _token = _team getVariable ["AIC_orderToken", 0];
private _r = ["DEFEND", _pos getPos [120, 90], { (_pos getPos [40, 90]) call _fnc_enemy }] call _fnc_look;
_rec set ["lastHit", time];
[_c] call AIC_fnc_updateGroups;
[_id, _r isEqualTo [false, "DEFEND", "0.35"] && { (_rec getOrDefault ["brokenUntil", -1]) < time } && { (_team getVariable ["AIC_orderToken", 0]) isEqualTo _token },
    format ["home and still under fire: it stays there, no new order (%1)", _r]] call AIC_T_check;

// --- it breaks as before
{
    _x params ["_what", "_change", ["_task", "AMBUSH"], ["_at", _out]];
    private _r = [_task, _at, _change] call _fnc_look;
    [_id, (_r select 0) && { (_r select 1) isNotEqualTo "DEFEND" }, format ["%1: it breaks (%2)", _what, _r]] call AIC_T_check;
} forEach [
    ["setting off", { _set set ["teamsGoHome", false] }],
    ["the enemy between it and the place", { (_pos getPos [300, 90]) call _fnc_enemy }],
    ["the place lost", { _obj set ["owner", east] }],
    ["no team of this squad any more", { (_rec get "sentOut") set [0, 99] }],
    ["a squad that was not sent out", { _rec deleteAt "sentOut" }]
];
// (a time before the mission start means "not on its way yet": early in a run the rule itself is asked, with 5 s for its limit)
if (time > AIC_AMBUSH_WALK + 10) then {
    _r = ["AMBUSH", _out, { (_rec get "sentOut") set [2, time - AIC_AMBUSH_WALK - 5] }] call _fnc_look;
    [_id, (_r select 0) && { (_r select 1) isNotEqualTo "DEFEND" }, format ["sent back too long ago: it breaks (%1)", _r]] call AIC_T_check;
} else {
    private _fnc_quick = ["\z\aic\addons\main\functions\groups\fn_teamGoesHome.sqf", format ["(time - _since) > %1", AIC_AMBUSH_WALK], "(time - _since) > 5"] call AIC_T_quickFnc;
    ["AMBUSH", _out] call _fnc_look;
    (_rec get "sentOut") set [2, time - 10];
    [_id, _fnc_quick isNotEqualTo {} && { [_c, _rec] call AIC_fnc_teamGoesHome } && { !([_c, _rec] call _fnc_quick) }, "sent back too long ago (5 s for the limit): no way home any more"] call AIC_T_check;
};
// (the enemy beside it, no nearer than the ambush reaches)
_r = ["AMBUSH", _out, { (_pos getPos [500 - AIC_AMBUSH_ZONE + 10, 90]) call _fnc_enemy }] call _fnc_look;
[_id, !(_r select 0), format ["the enemy in the ambush itself does not count as on its way (%1)", _r]] call AIC_T_check;

// --- so few that the commander would send them to the rear
private _fnc_rear = {
    params ["_on"];
    _set set ["teamsGoHome", _on];
    [] call _fnc_enemy;
    { _rec set _x } forEach [["task", "DEFEND"], ["objective", _oid], ["strength", 0.25], ["brokenUntil", -1], ["sentOut", [_rec get "teamId", _oid, -1]]];
    _rec deleteAt "recover";
    private _plan = [];
    private _handled = createHashMap;
    private _hq = _pos getPos [3000, 270];
    [_c, [_team], _gd, [_obj], [_pos], _hq, "", true, [], 0.3, [], _plan, _handled] call AIC_fnc_allocateRetreats;
    [count _plan, (hashValue _team) in _handled]
};
private _rear = [[true] call _fnc_rear, [false] call _fnc_rear];
[_id, _rear isEqualTo [[0, true], [1, true]], format ["one of four left: not sent to the rear (orders, taken care of: %1; setting off %2)", _rear select 0, _rear select 1]] call AIC_T_check;

// --- quiet again: one squad
[] call _fnc_enemy;
_set set ["teamsGoHome", true];
{ _x setPosATL (_pos getPos [40 + 3 * _forEachIndex, 90]) } forEach ((units _team) select { alive _x });
{
    private _r = _x;
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _oid], ["taskPos", +_pos], ["lastEngaged", -1e6], ["lastHit", -1e6], ["teamTime", time - AIC_TEAM_MIN_APART - 10], ["brokenUntil", -1], ["rejoin", true]];
    _r deleteAt "recover";
} forEach [_rec, _sq];
private _n = [_c] call AIC_fnc_teamCycle;
sleep 1;
[_id, _n == 1 && { { alive _x } count (units _squad) == 6 }, format ["quiet again: one squad with the others (%1 merge, %2 men)", _n, { alive _x } count (units _squad)]] call AIC_T_check;
[_id, !([_c, _rec] call AIC_fnc_teamGoesHome) && { !([_c, _sq] call AIC_fnc_teamGoesHome) }, "it counts as a squad again"] call AIC_T_check;

// --- on the way to its ambush
([_pos getPos [60, 180]] call _fnc_pair) params ["_squad2", "_team2"];
private _rec2 = _gd getOrDefault [hashValue _team2, createHashMap];
{ _rec2 set _x } forEach [["task", "AMBUSH"], ["taskTime", time], ["objective", _oid], ["home", _oid], ["sentOut", [_rec2 getOrDefault ["teamId", 0], _oid, -1]]];
_set set ["teamsGoHome", false];
[_c, _team2, _oid, _out getPos [400, 90], _out getPos [430, 90], 90, false] spawn AIC_fnc_ambushWatch;
sleep 1;
{ if (_forEachIndex > 1) then { _x setDamage 1 } } forEach (units _team2);
sleep 8;
private _before = _rec2 get "task";
_set set ["teamsGoHome", true];
private _t = time;
waitUntil { sleep 0.5; (_rec2 get "task") isNotEqualTo "AMBUSH" || { time - _t > 15 } };
[_id, _before isEqualTo "AMBUSH" && { (_rec2 get "task") isEqualTo "DEFEND" } && { (_rec2 get "objective") isEqualTo _oid } && { !(_oid in (_c getOrDefault ["ambushes", createHashMap])) },
    format ["two of four lost on the way out: home after %1 s (%2; setting off: %3)", round (time - _t), _rec2 get "task", _before]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units _x) } forEach [_squad, _team, _squad2, _team2];
