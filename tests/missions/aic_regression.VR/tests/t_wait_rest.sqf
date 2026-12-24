// an assault waits at its assembly area for those who are nearly there, on foot and in vehicles, and not
// only for squads that ride (setting "waitForRest", AIC_fnc_assaultCycle). The numbers of the first case are
// those of a battle on Altis: 10 of 47 power went in 200 s after the first squad had arrived, while a tank
// and three cars were 2 km away on the road; those of the far squads come from another one (3 km on foot)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WAITREST";
private _c = [west, [
    ["useAir", false], ["useTransport", false], ["useArtillery", false], ["useMorale", false], ["useRecon", false], ["jevEnabled", false],
    ["orderDelay", 0], ["useHeadlessClients", false], ["nightAssaults", false], ["blockAssaults", false], ["operations", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _base = [_c, [-2500, 0] call AIC_T_at, "WrBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
private _town = [_c, [1500, 0] call AIC_T_at, "WrTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["urban", false], ["attackNeed", 5], ["attackAsk", 14], ["attackFull", 40]];
private _tid = _town get "id";
private _tPos = _town get "pos";

// two men each stand for a group: what it is and how strong it is comes from its record
private _groups = [];
for "_i" from 0 to 8 do { _groups pushBack ([west, [-2500, _i * 30 - 120] call AIC_T_at, 2] call AIC_T_squad) };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _recs = _groups apply { _gd getOrDefault [hashValue _x, createHashMap] };
if ((_recs findIf { count _x == 0 }) >= 0) exitWith { [_id, false, "setup: nine groups under command"] call AIC_T_check };
// (put down in another place some 14 times within two seconds, one group was dead after the eighth time, with no
// enemy anywhere: the numbers of the cases after it were those of eight groups. Nobody takes damage here, each man
// has a spot of his own, and a check at the end says whether all were alive in every case)
private _men = [];
{ _men append (units _x) } forEach _groups;
{ _x allowDamage false } forEach _men;
private _fnc_put = {
    params ["_i", "_p"];
    {
        private _n = 2 * _i + _forEachIndex;
        _x setPosATL [(_p select 0) + 2.5 * (_n % 6), (_p select 1) + 2.5 * floor (_n / 6), 0];
    } forEach units (_groups select _i);
};
private _cases = 0;
private _short = []; // [number of the case, men alive, groups under fire]
private _fnc_whole = {
    _cases = _cases + 1;
    private _alive = { alive _x } count _men;
    private _hit = { (_x getOrDefault ["lastHit", -1e6]) > 0 } count _recs;
    if (_alive < 18 || { _hit > 0 }) then { _short pushBack [_cases, _alive, _hit] };
};
// (times are put into the past: before the start of the mission would mean "never")
waitUntil { sleep 1; time > 210 };

private _a = createHashMap;
// each group: [type, power, m from its place, m/s it comes nearer, [phase of its ride, s in it]
// or ["MEET", crew of the lorry that drives after it, m between the two]];
// 0 m: it is in place. Those left over are not part of it
private _fnc_case = {
    params ["_list", ["_since", AIC_ASSAULT_WAIT + 20], ["_late", -1]]; // (m/s in the last 30 s, if that was another speed)
    _c set ["assaults", createHashMap];
    _town deleteAt "failedUntil";
    {
        private _r = _x;
        { _r deleteAt _x } forEach ["stageWay", "final", "airAssault", "transportPhase", "phaseTime", "rideMeet"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _base get "pos"], ["staged", false], ["lastHit", -1e6]];
    } forEach _recs;
    {
        _x params ["_type", "_power"];
        private _r = _recs select _forEachIndex;
        _r set ["type", _type];
        _r set ["power", _power];
        [_c, _groups select _forEachIndex, "ATTACK", _tPos, _tid, true] call AIC_fnc_issueOrder;
    } forEach _list;
    _a = (_c get "assaults") getOrDefault [_tid, createHashMap];
    {
        _x params ["_type", "_power", "_m", "_speed", ["_ride", []]];
        private _r = _recs select _forEachIndex;
        private _at = _r getOrDefault ["stagePos", []];
        if (count _at < 2) then { _at = _a getOrDefault ["stage", _tPos] };
        private _p = _at getPos [_m, _tPos getDir (_base get "pos")];
        [_forEachIndex, _p] call _fnc_put;
        if (_m > 0) then { _r set ["stageWay", [_a get "key", time - 90, _m + ([_speed * 90, _late * 30] select (_late >= 0)), time - 30, _m + ([_speed, _late] select (_late >= 0)) * 30]] };
        if ((_ride param [0, ""]) isEqualTo "MEET") then {
            _ride params ["", "_by", "_apart"];
            (vehicle leader _by) setPosATL (_p getPos [_apart, 90]);
            _r set ["rideMeet", [_by, time, "ATTACK", +_tPos, _tid]];
            _ride = [];
        };
        if (_ride isNotEqualTo []) then {
            { _r set _x } forEach [["task", "TRANSPORTED"], ["transportPhase", _ride select 0], ["phaseTime", time - (_ride select 1)], ["final", createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]]];
        };
    } forEach _list;
    _a set ["firstArrive", time - _since];
    [_c] call AIC_fnc_assaultCycle;
    call _fnc_whole;
    _a getOrDefault ["state", "-"]
};
private _fnc_why = { format ["%1, '%2'", _a getOrDefault ["state", "-"], _a getOrDefault ["stagingReason", ""]] };

// --- 10 of 47: a squad and a car are there, a tank and three cars 2 km away, three squads far out on foot
private _first = [["INF", 7, 0, 0], ["MOTOR", 3, 0, 0], ["MECH", 7, 2000, 10], ["MOTOR", 3, 2000, 10], ["MOTOR", 3, 2100, 10], ["MOTOR", 3, 2200, 10], ["INF", 7, 1260, 1.5], ["INF", 7, 1260, 1.5], ["INF", 7, 2700, 1.5]];
_set set ["waitForRest", false];
private _was = [_first] call _fnc_case;
[_id, _was isEqualTo "GO", format ["setting off: 10 of 47 go in while the vehicles are 200 s away (%1)", call _fnc_why]] call AIC_T_check;
_set set ["waitForRest", true];
private _now = [_first] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { "restSince" in _a }, format ["on: they wait for them (%1)", call _fnc_why]] call AIC_T_check;
private _there = +_first;
{ (_there select _x) set [2, 0] } forEach [2, 3, 4, 5];
_now = [_there] call _fnc_case;
[_id, _now isEqualTo "GO", format ["the vehicles are there, 26 of 47: they do not wait for the squads that need another quarter of an hour (%1)", call _fnc_why]] call AIC_T_check;

// --- who does not come nearer, and who will not be there in time ----------------------------------------
private _stuck = _first apply { private _g = +_x; if ((_g select 2) > 0) then { _g set [3, 0] }; _g };
_now = [_stuck] call _fnc_case;
[_id, _now isEqualTo "GO", format ["none of the others comes nearer: nobody waits for them (%1)", call _fnc_why]] call AIC_T_check;
_now = [[["MECH", 7, 0, 0], ["MOTOR", 3, 0, 0], ["INF", 8, 3000, 1.5], ["INF", 8, 3000, 1.5], ["INF", 7, 3000, 1.5], ["INF", 6, 3000, 1.5]]] call _fnc_case;
[_id, _now isEqualTo "GO", format ["four squads 3 km away on foot, more than half an hour: they follow (%1)", call _fnc_why]] call AIC_T_check;
_now = [[["INF", 8, 0, 0], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5]]] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["one of four squads is there, the others need ten minutes: it does not go alone (%1)", call _fnc_why]] call AIC_T_check;

// --- the staff says "attack now" (AIC_fnc_jevAdvisor): half of the force, strong enough by itself, not one squad alone
_set set ["jevWeight", 0.6];
_c set ["advice", createHashMapFromArray [["_assault", _tid], ["attack_now", createHashMapFromArray [["type", "noul"], ["value", 0.95], ["confidence", 0.9]]]]];
private _alone = [["INF", 8, 0, 0], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5]];
private _half = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5]];
_now = [_alone, 10] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["the staff says attack now with one of four squads there: it does not go alone (%1)", call _fnc_why]] call AIC_T_check;
_now = [_half, 10] call _fnc_case;
[_id, _now isEqualTo "GO", format ["two of four are there: they go on the staff's advice, 10 s after the first arrival (%1)", call _fnc_why]] call AIC_T_check;
_town set ["attackNeed", 60];
_now = [_half, 10] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["60 needed, 16 there: no advice sends them in (%1)", call _fnc_why]] call AIC_T_check;
_town set ["attackNeed", 5];
_c deleteAt "advice";
_now = [_half, 10] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["the same two of four without advice: they wait (%1)", call _fnc_why]] call AIC_T_check;

// --- vehicles wait for the squads that march (third battle: a car first, ten minutes later the first squad on
// foot, and the attack went in with 23 of 60 while six squads were 141 to 602 m away) ------------------------
waitUntil { sleep 1; time > AIC_ASSAULT_MAX_WAIT + 90 };
private _cars = [["MECH", 7, 0, 0], ["MOTOR", 3, 0, 0], ["INF", 8, 500, 3], ["INF", 8, 600, 3], ["INF", 8, 700, 3]];
_now = [_cars, AIC_ASSAULT_MAX_WAIT + 60] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { (_a getOrDefault ["footLag", 0]) > AIC_ASSAULT_MAX_WAIT }, format ["two vehicles are there for %1 s, three squads on foot 500 to 700 m away: they wait for them (%2, clock stood still for %3 s)", AIC_ASSAULT_MAX_WAIT + 60, call _fnc_why, round (_a getOrDefault ["footLag", 0])]] call AIC_T_check;
// (the first squad gets there: from now on the usual times run)
[2, (_recs select 2) getOrDefault ["stagePos", _tPos]] call _fnc_put;
[_c] call AIC_fnc_assaultCycle;
private _with = call _fnc_why;
private _stays = (_a get "state") isEqualTo "STAGE";
{ [_x, (_recs select _x) getOrDefault ["stagePos", _tPos]] call _fnc_put } forEach [3, 4];
[_c] call AIC_fnc_assaultCycle;
[_id, _stays && { (_a get "state") isEqualTo "GO" }, format ["one squad is there: they wait for the other two (%1); all are there: they go (%2)", _with, call _fnc_why]] call AIC_T_check;
_now = [_cars apply { private _g = +_x; if ((_g select 2) > 0) then { _g set [3, 0] }; _g }, AIC_ASSAULT_MAX_WAIT + 60] call _fnc_case;
[_id, _now isEqualTo "GO", format ["none of the squads comes nearer: the vehicles do not wait for them (%1)", call _fnc_why]] call AIC_T_check;

// (nor does it run for a squad that waits in its helicopter at home, which counts as in place)
_now = [[["MOTOR", 3, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 500, 3], ["INF", 8, 600, 3], ["INF", 8, 700, 3]], 10] call _fnc_case;
_set set ["hHour", true];
{ (_recs select 1) set _x } forEach [["airAssault", _a get "key"], ["task", "TRANSPORTED"], ["final", createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]]];
_a set ["firstArrive", time - AIC_ASSAULT_MAX_WAIT - 60];
[_c] call AIC_fnc_assaultCycle;
_set set ["hHour", false];
[_id, (_a get "state") isEqualTo "STAGE" && { (_a getOrDefault ["footLag", 0]) > AIC_ASSAULT_MAX_WAIT }, format ["a car is there and a squad sits in its helicopter: the clock stands still for the three on foot (%1 s; %2)", round (_a getOrDefault ["footLag", 0]), call _fnc_why]] call AIC_T_check;

// --- enough with those on their way, too little in place: the time for that is not started anew by each squad that sets out ---
_town set ["attackNeed", 30];
private _rest = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 1000, 0], ["INF", 8, 1000, 0]];
_now = [_rest] call _fnc_case;
private _short0 = _a getOrDefault ["shortSince", -1];
private _wait0 = call _fnc_why;
sleep 2;
// (one of them comes nearer: it is waited for, and the clock of "too weak" is over)
private _far = (leader (_groups select 3)) distance2D ((_recs select 3) getOrDefault ["stagePos", _tPos]);
(_recs select 3) set ["stageWay", [_a get "key", time - 90, _far + 450, time - 30, _far + 150]];
[_c] call AIC_fnc_assaultCycle;
private _weakOver = (_a getOrDefault ["weakSince", -1]) < 0;
(_recs select 3) set ["stageWay", [_a get "key", time - 90, 100, time - 30, 100]];
[_c] call AIC_fnc_assaultCycle;
[_id, _now isEqualTo "STAGE" && { _short0 >= 0 } && { _weakOver } && { (_a getOrDefault ["shortSince", -1]) == _short0 }, format ["24 of 40 are there and 30 are needed: they wait (%1); another one comes and stops again: the time goes on (since %2, %3)", _wait0, _short0, _a getOrDefault ["shortSince", -1]]] call AIC_T_check;
_a set ["shortSince", time - AIC_WAVE_STAGE_WAIT - 5];
[_c] call AIC_fnc_assaultCycle;
[_id, (_a get "state") isEqualTo "GO", format ["%1 s of that: they go in with those who are there (%2)", AIC_WAVE_STAGE_WAIT + 5, call _fnc_why]] call AIC_T_check;
_town set ["attackNeed", 5];

// --- a helicopter in the air: the hour stands with half of what is needed (pair4-on, Lakka: called off, and it flew on alone) ---
_town set ["attackNeed", 30];
_set set ["hHour", true];
private _tr = _recs select 8;
private _fnc_air = {
    params ["_gone"];
    [[["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 1000, 0], ["INF", 8, 1000, 0]], 10] call _fnc_case;
    { (_recs select 2) set _x } forEach [["airAssault", _a get "key"], ["task", "TRANSPORTED"], ["transportPhase", "RIDE"], ["transport", _groups select 8], ["final", createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]]];
    if (_gone) then { _tr set ["airGone", time - 10] } else { _tr deleteAt "airGone" };
    _a set ["hHour", time + 60];
    [_c] call AIC_fnc_assaultCycle;
    "hHour" in _a
};
private _stands = [true] call _fnc_air;
private _off = !([false] call _fnc_air);
(_recs select 2) deleteAt "transport";
_tr deleteAt "airGone";
_set set ["hHour", false];
_town set ["attackNeed", 5];
[_id, _stands && { _off }, format ["24 in place, 30 needed, more on the way: the hour stands with a helicopter in the air (%1) and is called off without (%2)", _stands, _off]] call AIC_T_check;

// --- one squad of five shot at does not send in the others, two do --------------------------------------------
private _shot = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5], ["INF", 8, 1000, 1.5]];
_now = [_shot, 10] call _fnc_case;
(_recs select 0) set ["lastHit", time];
[_c] call AIC_fnc_assaultCycle;
private _one = call _fnc_why;
_stays = _now isEqualTo "STAGE" && { (_a get "state") isEqualTo "STAGE" };
(_recs select 1) set ["lastHit", time];
[_c] call AIC_fnc_assaultCycle;
[_id, _stays && { (_a get "state") isEqualTo "GO" }, format ["40 of 72 are there, one squad is shot at: the force waits for its rest (%1); two are: it goes (%2)", _one, call _fnc_why]] call AIC_T_check;

// (more squads arrive while the same one is shot at: the time under fire goes on)
_now = [[["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0]] + ([1, 2, 3, 4, 5, 6] apply { ["INF", 8, 1000, 1.5] }), 10] call _fnc_case;
(_recs select 0) set ["lastHit", time];
[_c] call AIC_fnc_assaultCycle;
private _began = _a getOrDefault ["underFireSince", -1];
{ [_x, (_recs select _x) getOrDefault ["stagePos", _tPos]] call _fnc_put } forEach [3, 4];
sleep 2;
(_recs select 0) set ["lastHit", time];
[_c] call AIC_fnc_assaultCycle;
[_id, _began >= 0 && { (_a getOrDefault ["underFireSince", -1]) == _began }, format ["one of three squads is shot at, then one of five: under fire since the same moment (%1, %2; %3)", _began, _a getOrDefault ["underFireSince", -1], call _fnc_why]] call AIC_T_check;

// --- rides ------------------------------------------------------------------------------------------------
private _fnc_rider = { params ["_phase", "_age", ["_speed", 0]]; [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 2500, _speed, [_phase, _age]]] };
_now = [["PICKUP", AIC_ASSAULT_COMING + 100] call _fnc_rider] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["a squad stands at its pickup for %1 s, its lorry is still on the way: it is waited for (%2)", AIC_ASSAULT_COMING + 100, call _fnc_why]] call AIC_T_check;
_now = [["RIDE", 30] call _fnc_rider] call _fnc_case;
private _drives = [["RIDE", AIC_ASSAULT_COMING + 60, 12] call _fnc_rider] call _fnc_case;
private _old = [["RIDE", AIC_ASSAULT_COMING + 60] call _fnc_rider] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { _drives isEqualTo "STAGE" } && { _old isEqualTo "GO" }, format ["its lorry has just left: waited for (%1); it drives and will be there in time: waited for (%2); it left six minutes ago and does not get on: not any more (%3)", _now, _drives, _old]] call AIC_T_check;
// (it stood until half a minute ago)
_now = [[["INF", 8, 0, 0], ["INF", 8, 0, 0], ["MOTOR", 8, 1500, 0]], AIC_ASSAULT_WAIT + 20, 10] call _fnc_case;
[_id, _now isEqualTo "STAGE", format ["a car that stood and set out half a minute ago counts as coming (%1)", call _fnc_why]] call AIC_T_check;

// --- a lorry drives after them while they march (setting "walkFirst", AIC_fnc_sendAfter) -------------------
// (three squads 3.5 km out, 1000 s left to wait: about 1130 s on foot, 650 s with a lorry 1 km from them,
// 1100 s with one 4.5 km from them)
(["B_Truck_01_transport_F", [-2500, 600] call AIC_T_at] call AIC_T_veh) params ["", "_crew"];
private _fnc_march = {
    params [["_apart", -1]];
    private _list = [["MECH", 7, 0, 0], ["MOTOR", 3, 0, 0]];
    for "_i" from 1 to 3 do { _list pushBack (["INF", 8, 3500, 3] + ([[["MEET", _crew, _apart]], []] select (_apart < 0))) };
    _list
};
private _foot = [[] call _fnc_march] call _fnc_case;
_now = [[1000] call _fnc_march] call _fnc_case;
private _why2 = call _fnc_why;
private _farOff = [[4500] call _fnc_march] call _fnc_case;
[_id, _foot isEqualTo "GO" && { _now isEqualTo "STAGE" } && { _farOff isEqualTo "GO" }, format ["10 of 34 there, three squads on the march: without a lorry nobody waits for them (%1), with one that brings them in time they are waited for (%2), with one that comes too late not (%3)", _foot, _why2, _farOff]] call AIC_T_check;

// --- half of what was asked for ----------------------------------------------------------------------------
_town set ["attackNeed", 0];
_town set ["attackAsk", 80];
private _all = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0]];
_now = [_all] call _fnc_case;
private _why = call _fnc_why;
_set set ["waitForRest", false];
_was = [_all] call _fnc_case;
_set set ["waitForRest", true];
[_id, _now isEqualTo "STAGE" && { _was isEqualTo "GO" }, format ["80 asked for, 24 there, no enemy known at the moment: they wait for more (%1), with the setting off they go (%2)", _why, _was]] call AIC_T_check;
{ _town set _x } forEach [["attackNeed", 5], ["attackAsk", 14]];

// --- enough for this place (the first attack of the other battle: 71 of 135) --------------------------------
_now = [[["INF", 24, 0, 0], ["INF", 24, 0, 0], ["INF", 23, 0, 0], ["INF", 32, 400, 1.5], ["INF", 32, 600, 1.5]]] call _fnc_case;
[_id, _now isEqualTo "GO", format ["71 of 135 are more than a full attack needs: they go, though the others are near (%1)", call _fnc_why]] call AIC_T_check;

// (Kavala: 113 of 372 went in as enough for the place, on what was known of the 446 men there)
_town set ["attackFull", 10];
private _third = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 0, 0]];
_now = [_third + ([1, 2, 3, 4, 5, 6] apply { ["INF", 8, 600, 3] })] call _fnc_case;
_why = call _fnc_why;
_was = [_third + ([1, 2, 3, 4, 5, 6] apply { ["INF", 8, 600, 0] })] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { _was isEqualTo "GO" }, format ["24 of 72 would be enough for what is known: they wait for those who are coming (%1), and go when nobody comes (%2)", _why, call _fnc_why]] call AIC_T_check;
_town set ["attackFull", 40];

// --- not without end -----------------------------------------------------------------------------------------
waitUntil { sleep 1; time > AIC_ASSAULT_MAX_WAIT + 30 };
private _near = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 350, 1.5]];
_now = [_near] call _fnc_case;
_old = [_near, AIC_ASSAULT_MAX_WAIT + 5] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { _old isEqualTo "GO" }, format ["the third squad is three minutes away: waited for (%1), but not longer than %2 s after the first arrival (%3)", _now, AIC_ASSAULT_MAX_WAIT, _old]] call AIC_T_check;

// --- the vehicles have waited 20 minutes for the squads: from now on the usual times run --------------------------
// (only late enough in the mission: the first arrival would lie before its start)
if (time > AIC_WAVE_STAGE_WAIT + 300) then {
    // minute 20 and minute 21, the first squad three minutes away
    _now = [_cars, AIC_WAVE_STAGE_WAIT - 10] call _fnc_case;
    private _still = _a getOrDefault ["footLag", 0];
    _a set ["firstArrive", time - AIC_WAVE_STAGE_WAIT - 60];
    [_c] call AIC_fnc_assaultCycle;
    [_id, _now isEqualTo "STAGE" && { (_a get "state") isEqualTo "STAGE" } && { (_a getOrDefault ["footLag", 0]) == _still }, format ["21 minutes after the car, squads 3 minutes away: they are waited for, but the clock runs again (stood still for %1 s, then %2 s; %3)", round _still, round (_a getOrDefault ["footLag", 0]), call _fnc_why]] call AIC_T_check;
    // (nobody comes any nearer, and the three minutes for that are over as well)
    { private _r = _recs select _x; _r set ["stageWay", [_a get "key", time - 90, 100, time - 30, 100]] } forEach [2, 3, 4];
    _a set ["firstArrive", time - AIC_WAVE_STAGE_WAIT - AIC_ASSAULT_WAIT - 20];
    [_c] call AIC_fnc_assaultCycle;
    [_id, (_a get "state") isEqualTo "GO", format ["24 minutes after it and nobody comes: the vehicles go (%1)", call _fnc_why]] call AIC_T_check;
} else {
    diag_log text format ["AIC_TEST|%1|INFO|not looked at: what vehicles do that waited 20 minutes for the squads (%2 s into the mission, it takes %3)", _id, round time, AIC_WAVE_STAGE_WAIT + 300];
};

// --- the attacks of an operation start together, also when one of them waits for its rest (AIC_fnc_hHour) ----
// (AIC_T_cmd has the setting off)
_set set ["hHour", true];
private _side = [_c, [1500, 2500] call AIC_T_at, "WrSide", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _side set _x } forEach [["owner", east], ["urban", false], ["attackNeed", 5], ["attackAsk", 14], ["attackFull", 40]];
private _sid = _side get "id";
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _tid], ["supports", [_sid]], ["place", ""], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]]];
private _main = createHashMap;
private _support = createHashMap;
// four squads for the main attack, two or four for the other one: m from their places, s since the first is there
private _fnc_two = {
    params ["_forMain", "_forSide", ["_since", AIC_ASSAULT_WAIT + 20]];
    private _all = (_forMain apply { [_town, _x] }) + (_forSide apply { [_side, _x] });
    _c set ["assaults", createHashMap];
    {
        private _r = _x;
        { _r deleteAt _x } forEach ["stageWay", "final", "airAssault", "transportPhase", "phaseTime"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _base get "pos"], ["staged", false], ["lastHit", -1e6]];
    } forEach _recs;
    { _x deleteAt "failedUntil" } forEach [_town, _side];
    {
        _x params ["_obj"];
        private _r = _recs select _forEachIndex;
        { _r set _x } forEach [["type", "INF"], ["power", 8]];
        [_c, _groups select _forEachIndex, "ATTACK", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
    } forEach _all;
    private _assaults = _c get "assaults";
    _main = _assaults getOrDefault [_tid, createHashMap];
    _support = _assaults getOrDefault [_sid, createHashMap];
    {
        _x params ["_obj", "_m"];
        [_forEachIndex, _obj, _m] call _fnc_at;
    } forEach _all;
    { _x set ["firstArrive", time - _since] } forEach [_main, _support];
    [_c] call AIC_fnc_assaultCycle;
    call _fnc_whole;
};
private _fnc_at = {
    params ["_i", "_obj", "_m"];
    private _r = _recs select _i;
    private _as = [_main, _support] select (_obj isEqualTo _side);
    private _at = _r getOrDefault ["stagePos", []];
    if (count _at < 2) then { _at = _as getOrDefault ["stage", _obj get "pos"] };
    private _p = _at getPos [_m, (_obj get "pos") getDir (_base get "pos")];
    [_i, _p] call _fnc_put;
    if (_m > 0) then { _r set ["stageWay", [_as get "key", time - 90, _m + 135, time - 30, _m + 45]] } else { _r deleteAt "stageWay" };
};
// (as if it could have gone in that many s ago)
private _fnc_again = {
    params ["_as", "_ago"];
    _as set ["hReady", time - _ago];
    [_c] call AIC_fnc_assaultCycle;
};
private _fnc_both = { format ["main %1 '%2', the other one %3 '%4'", _main getOrDefault ["state", "-"], _main getOrDefault ["stagingReason", ""], _support getOrDefault ["state", "-"], _support getOrDefault ["stagingReason", ""]] };
private _fnc_stay = { (_main getOrDefault ["state", "-"]) isEqualTo "STAGE" && { (_support getOrDefault ["state", "-"]) isEqualTo "STAGE" } };

[[0, 1000, 1000, 1000], [0, 0]] call _fnc_two;
[_support, AIC_HHOUR_WAIT + 20] call _fnc_again;
[_id, call _fnc_stay && { (_support getOrDefault ["stagingReason", ""]) isEqualTo "h-hour" } && { "restUntil" in _main },
    format ["the main attack waits for three of its four squads: the supporting one, ready for %1 s, does not go in alone (%2)", AIC_HHOUR_WAIT + 20, call _fnc_both]] call AIC_T_check;
{ [_x, _town, 0] call _fnc_at } forEach [1, 2, 3];
[_c] call AIC_fnc_assaultCycle;
private _gap = (_main getOrDefault ["hHour", -1e6]) - (_support getOrDefault ["hHour", 1e6]);
[_id, round _gap == AIC_HHOUR_SUPPORT, format ["they are there: both get their hour, the supporting one %1 s before the main one (%2)", round _gap, call _fnc_both]] call AIC_T_check;

// (the main attack turns out too weak: its hour is off, and the supporting one waits for it again)
// (an hour that is still to come, as with guns or helicopters. Without those the supporting attack starts in the
// cycle in which both get theirs, while the main one is still strong enough)
[[0, 1000, 1000, 1000], [0, 0]] call _fnc_two;
{ [_x, _town, 0] call _fnc_at } forEach [1, 2, 3];
_main set ["hHour", time + 60];
_support set ["hHour", time + 60 - AIC_HHOUR_SUPPORT];
{ _x set ["hReady", time - AIC_HHOUR_WAIT - 100] } forEach [_main, _support];
[_c] call AIC_fnc_assaultCycle;
private _set2 = call _fnc_stay && { "hHour" in _main } && { "hHour" in _support };
_town set ["attackNeed", 100];
for "_i" from 1 to 2 do { [_c] call AIC_fnc_assaultCycle };
_town set ["attackNeed", 5];
[_id, _set2 && { call _fnc_stay } && { !("hHour" in _main) } && { !("hHour" in _support) }, format ["both had their hour, the main attack is too weak after all: the supporting one gets no hour of its own (both waited for it before: %1; now %2)", _set2, call _fnc_both]] call AIC_T_check;

// (the hour of the supporting one has come, and in the same cycle the main one is found too weak. Once with each of
// the two as the main attack: which of them the commander comes to first in his list of attacks is chance)
private _op = _c get "operation";
private _inTurn = [_town, _side] apply {
    private _mainObj = _x;
    _op set ["main", _tid];
    _op set ["supports", [_sid]];
    [[0, 1000, 1000, 1000], [0, 0]] call _fnc_two;
    { [_x, _town, 0] call _fnc_at } forEach [1, 2, 3];
    _op set ["main", _mainObj get "id"];
    _op set ["supports", [_tid, _sid] - [_mainObj get "id"]];
    {
        _x params ["_as", "_obj"];
        _as set ["hReady", time - AIC_HHOUR_WAIT - 100];
        _as set ["hHour", time + ([-1, AIC_HHOUR_SUPPORT - 1] select (_obj isEqualTo _mainObj))];
    } forEach [[_main, _town], [_support, _side]];
    _mainObj set ["attackNeed", 100];
    [_c] call AIC_fnc_assaultCycle;
    _mainObj set ["attackNeed", 5];
    [call _fnc_stay, [_main getOrDefault ["state", "-"], _support getOrDefault ["state", "-"]]]
};
_op set ["main", _tid];
_op set ["supports", [_sid]];
[_id, (_inTurn findIf { !(_x select 0) }) < 0, format ["the hour of the supporting attack has come, but the main one is found too weak in that moment: it does not go in alone, whichever of the two is the main one (%1)", _inTurn]] call AIC_T_check;

// (three minutes away: a supporting attack waits for squads on foot AIC_ASSAULT_MAX_WAIT s at most)
[[0, 0, 0, 0], [0, 400, 400, 400]] call _fnc_two;
[_main, AIC_HHOUR_WAIT_MAIN + 60] call _fnc_again;
_now = call _fnc_stay;
_why = call _fnc_both;
[_main, AIC_HHOUR_WAIT + 1] call _fnc_again;
[_id, _now && { (_main getOrDefault ["state", "-"]) isEqualTo "GO" }, format ["the main attack is ready and the supporting one waits for its rest: %1 s later it still waits (%2), after %3 s it goes (%4)", AIC_HHOUR_WAIT_MAIN + 60, _why, AIC_HHOUR_WAIT + 1, call _fnc_both]] call AIC_T_check;

// (on foot the supporting one waits no longer than that: it would come long after the main one)
[[0, 1000, 1000, 1000], [0, 1000, 1000, 1000], AIC_ASSAULT_MAX_WAIT + 5] call _fnc_two;
[_id, call _fnc_stay && { "restUntil" in _main } && { !("restUntil" in _support) } && { (_support getOrDefault ["stagingReason", ""]) isEqualTo "h-hour" },
    format ["a quarter of each is there for %1 s: the main attack goes on waiting for its squads on foot, the supporting one only for the main attack (%2)", AIC_ASSAULT_MAX_WAIT + 5, call _fnc_both]] call AIC_T_check;

_set set ["waitForRest", false];
[[0, 1000, 1000, 1000], [0, 0], AIC_ASSAULT_WAIT - 60] call _fnc_two;
[_support, AIC_HHOUR_WAIT + 20] call _fnc_again;
[_id, (_main getOrDefault ["state", "-"]) isEqualTo "STAGE" && { (_support getOrDefault ["state", "-"]) isEqualTo "GO" }, format ["setting off: after %1 s it goes in alone (%2)", AIC_HHOUR_WAIT + 20, call _fnc_both]] call AIC_T_check;
_set set ["waitForRest", true];

[_id, _short isEqualTo [] && { count _men == 18 }, format ["setup: all nine groups alive and nobody under fire in each of the %1 cases ([case, men alive, groups under fire]: %2)", _cases, _short]] call AIC_T_check;

// --- what killed them (no check, for the log): pairs put down 14 times on one spot, others 3 m apart -----------
private _pairs = [];
for "_i" from 0 to 11 do { _pairs pushBack ([west, [-3000, _i * 40 - 1500] call AIC_T_at, 2] call AIC_T_squad) };
sleep 1;
for "_n" from 1 to 14 do {
    {
        private _p = [-3000 + 400 * (_n % 2), _forEachIndex * 40 - 1500] call AIC_T_at;
        private _gap = [3, 0.2] select (_forEachIndex < 6);
        { _x setPosATL [(_p select 0) + _gap * _forEachIndex, _p select 1, 0] } forEach units _x;
    } forEach _pairs;
    sleep 0.1;
};
sleep 2;
private _fnc_dead = { params ["_some"]; private _d = 0; { _d = _d + 2 - ({ alive _x } count units _x) } forEach _some; _d };
diag_log text format ["AIC_TEST|%1|INFO|put down 14 times: %2 of 12 men dead on one spot, %3 of 12 with 3 m between them", _id, [_pairs select [0, 6]] call _fnc_dead, [_pairs select [6, 6]] call _fnc_dead];
