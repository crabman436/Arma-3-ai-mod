// groups told to hold (group variable "AIC_hold", AIC_fnc_holdPosts, AIC_fnc_holdPost): ten minutes of a commander
// with everything on that gives orders. A squad 300 m from the base, a car 300 m from it and a squad 1500 m away are told
// to hold; five other squads stand in the base, an enemy town lies 800 m from the far one, and after four minutes the
// enemy comes to the base past the near one. The three stay at their posts while others attack the town, and count for
// the base. Any order for them becomes DEFEND at the post, except when they are broken; afterwards they go back.
// Without the variable the group is one like any other
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HOLDPOST";
private _mark = createMarker ["aic_base_west", [-2000, 0] call AIC_T_at];
private _c = [west, [
    ["manageGarrisons", true], ["aggression", 1], ["useAir", false], ["useTransport", false], ["useMorale", false], ["useRecon", false], ["jevEnabled", false],
    ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["cacheDistance", 0], ["operations", false], ["fortifyObjectives", false],
    ["keepPosts", true], ["settleIn", true], ["earlyAlarm", true]
]] call AIC_T_cmd;
private _base = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _town = [_c, [300, 0] call AIC_T_at, "HpTown", 150, 3, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["urban", false], ["estPower", 3]];
[_id, (_base getOrDefault ["isBase", false]) isEqualTo true, "setup: the base is there"] call AIC_T_check;

private _near = [west, [-2000, 300] call AIC_T_at, 8] call AIC_T_realSquad;
private _far = [west, [-500, 0] call AIC_T_at, 8] call AIC_T_realSquad;
private _car = createVehicle ["B_MRAP_01_hmg_F", [-1700, 0] call AIC_T_at, [], 0, "NONE"];
_car setDir 45;
private _crew = createVehicleCrew _car;
private _others = [-80, -40, 0, 40, 80] apply { [west, [-2000 + _x, -60] call AIC_T_at, 8] call AIC_T_realSquad };
private _guard = [east, [300, 0] call AIC_T_at, 4] call AIC_T_squad;
private _held = [_near, _crew, _far];
{ _x setVariable ["AIC_hold", true, true]; { _x allowDamage false } forEach (units _x) } forEach _held;
_car allowDamage false;
sleep 2;
private _posts = _held apply { getPosATL (vehicle leader _x) };
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
// [leader, the man farthest away] in m from the post, for each of the three
private _fnc_away = {
    _held apply {
        private _p = _posts select (_held find _x);
        [round ((vehicle leader _x) distance2D _p), round selectMax ((units _x) apply { _x distance2D _p })]
    }
};
private _fnc_atPost = { ((call _fnc_away) findIf { (_x select 0) > 50 || { (_x select 1) > 50 } }) < 0 };
private _fnc_jobs = { _held apply { private _r = _x call _fnc_rec; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", "-"]] } };

private _attackers = [];
private _foe = grpNull;
private _start = time;
private _worst = [0, 0, 0];
private _wrong = [];
private _half = [];
while { time - _start < 600 } do {
    [_c] call AIC_fnc_commanderCycle;
    { if (((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "ATTACK") then { _attackers pushBackUnique _x } } forEach _others;
    { _worst set [_forEachIndex, (_worst select _forEachIndex) max (_x select 0)] } forEach (call _fnc_away);
    { if (_x isNotEqualTo ["DEFEND", ""]) then { _wrong pushBackUnique [_forEachIndex, _x] } } forEach (call _fnc_jobs);
    if (isNull _foe && { time - _start > 240 }) then {
        _half = [call _fnc_atPost, call _fnc_away];
        _foe = [east, [-2000, 1000] call AIC_T_at, 8] call AIC_T_realSquad;
        private _wp = _foe addWaypoint [[-2000, 0] call AIC_T_at, 0];
        _wp setWaypointType "SAD";
    };
    sleep 10;
};
diag_log text format ["AIC_TEST|%1|INFO|leader and farthest man from the post (near, car, far): after 4 min %2, after 10 min %3, leader at most %4; other squads that attacked: %5",
    _id, _half param [1, []], call _fnc_away, _worst, count _attackers];
[_id, _half param [0, false], format ["after four quiet minutes all three are at their posts (%1)", _half param [1, []]]] call AIC_T_check;
[_id, call _fnc_atPost, format ["and after ten, with an attack beside each of them (%1)", call _fnc_away]] call AIC_T_check;
[_id, _wrong isEqualTo [], format ["they never had another job than to hold there (%1)", _wrong]] call AIC_T_check;
[_id, _attackers isNotEqualTo [], format ["while others attacked the town (%1 of 5 squads)", count _attackers]] call AIC_T_check;
private _homes = [_near, _crew] apply { (_x call _fnc_rec) getOrDefault ["home", ""] };
[_id, _homes isEqualTo [AIC_BASE_ID, AIC_BASE_ID], format ["the two near the base belong to its garrison (%1)", _homes]] call AIC_T_check;

// --- orders -----------------------------------------------------------------------------------
private _r = _near call _fnc_rec;
private _post = _r getOrDefault ["holdPost", [0, 0, 0]];
[_c, _near, "ATTACK", _town get "pos", _town get "id", true] call AIC_fnc_issueOrder;
[_id, (_r get "task") isEqualTo "DEFEND" && { ((_r get "taskPos") distance2D _post) < 1 } && { (_post distance2D (_posts select 0)) < 10 },
    format ["an attack order for it becomes DEFEND at its post (%1 at %2)", _r get "task", _r get "taskPos"]] call AIC_T_check;
_r set ["brokenUntil", time + 60];
[_c, _near, "RETREAT", _base get "pos", "", true] call AIC_fnc_issueOrder;
private _back = [_r get "task", [_c] call AIC_fnc_holdPosts];
[_id, _back isEqualTo ["RETREAT", 0], format ["broken it may fall back, and nobody sends it to its post (%1)", _back]] call AIC_T_check;
_r set ["brokenUntil", -1];
[_r, true] call AIC_fnc_setIdle;
private _sent = [_c] call AIC_fnc_holdPosts;
[_id, _sent == 1 && { (_r get "task") isEqualTo "DEFEND" } && { ((_r get "taskPos") distance2D _post) < 1 }, format ["fit again it goes back to it (%1, %2)", _sent, _r get "task"]] call AIC_T_check;
// (its home may be a place it does not stand in: it is not on its way there)
private _f = _far call _fnc_rec;
private _home = _f getOrDefault ["home", ""];
private _incoming = ["", AIC_BASE_ID] apply {
    _f set ["home", _x];
    (([_c] call AIC_fnc_garrisonStatus) getOrDefault [AIC_BASE_ID, createHashMap]) getOrDefault ["incoming", -1]
};
_f set ["home", _home];
[_id, (_f getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_incoming select 0) >= 0 } && { abs ((_incoming select 0) - (_incoming select 1)) < 0.01 },
    format ["one that holds 1500 m from its home is not counted as on its way there (%1)", _incoming]] call AIC_T_check;
_far setVariable ["AIC_hold", nil, true];
[_c] call AIC_fnc_holdPosts;
[_c, _far, "ATTACK", _town get "pos", _town get "id", true] call AIC_fnc_issueOrder;
[_id, !("holdPost" in _f) && { (_f get "task") isNotEqualTo "DEFEND" || { (_f get "objective") isNotEqualTo "" } }, format ["without the variable it is a group like any other (%1 '%2')", _f get "task", _f get "objective"]] call AIC_T_check;
{ deleteVehicle _x } forEach ((units _foe) + (units _guard));
deleteVehicleCrew _car;
deleteVehicle _car;
deleteMarker _mark;
