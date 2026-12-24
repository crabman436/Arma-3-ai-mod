// all who attack a place get to its assembly area at about the same time (setting "arriveTogether",
// AIC_fnc_setOutLater): in the battle final-long the attackers' own vehicles stood there 14 minutes before the
// first assault began, and four of six crews were dead by then. First the rule by itself, then a march: two
// squads and two vehicles from different distances
#include "\z\aic\addons\main\script_component.hpp"

private _id = "TOGETHER";
private _c = [west, [
    ["arriveTogether", true], ["useAir", false], ["useTransport", false], ["useArtillery", false], ["useMorale", false], ["useRecon", false], ["jevEnabled", false],
    ["orderDelay", 0], ["useHeadlessClients", false], ["nightAssaults", false], ["blockAssaults", false], ["operations", false], ["cacheDistance", 0], ["manageDynSim", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _town = [_c, [2000, 0] call AIC_T_at, "ToTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["urban", false]];
private _tid = _town get "id";
private _tPos = _town get "pos";
// (they all come from the west: m to the assembly area, which is 700 m from the middle of the town)
private _fnc_from = { params ["_m", "_side"]; (_tPos getPos [700 + _m, 270]) getPos [_side, 0] };
private _far = [west, [900, 0] call _fnc_from, 10] call AIC_T_squad;
private _near = [west, [400, 80] call _fnc_from, 4] call AIC_T_squad;
(["B_MRAP_01_hmg_F", [900, -80] call _fnc_from] call AIC_T_veh) params ["_car", "_carG"];
(["B_APC_Wheeled_01_cannon_F", [500, -160] call _fnc_from] call AIC_T_veh) params ["_apc", "_apcG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _groups = [_far, _near, _carG, _apcG];
private _recs = _groups apply { _gd getOrDefault [hashValue _x, createHashMap] };
if ((_recs findIf { count _x == 0 }) >= 0) exitWith { [_id, false, "setup: four groups under command"] call AIC_T_check };
_recs params ["_fr", "_nr", "_cr", "_ar"];
_c set ["plan", _groups apply { createHashMapFromArray [["group", _x], ["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]] }];
private _fnc_queued = { params ["_g"]; (hashValue _g) in ([_c] call AIC_fnc_queuedGroups) };
private _fnc_reset = {
    _c set ["assaults", createHashMap];
    _c set ["orderQueue", []];
    _c deleteAt "orderQueueIndex";
    {
        private _r = _x;
        { _r deleteAt _x } forEach ["rideWait", "stagePos", "stuckCount"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", ""], ["staged", false], ["power", 5], ["lastMoveTime", time]];
    } forEach _recs;
    // (without the big squad it is not enough)
    _fr set ["power", 10];
};
// asks for one of them: does it wait?
private _fnc_waits = { params ["_g"]; [_c, _g, _tPos, _tid] call AIC_fnc_setOutLater };

// --- how long it takes ------------------------------------------------------------------------------
private _foot = [3000, "FOOT"] call AIC_fnc_travelTime;
private _drive = [3000, "DRIVE"] call AIC_fnc_travelTime;
private _ride = [3000, "DRIVE", 1000] call AIC_fnc_travelTime;
[_id, abs (_foot - 1000) < 1 && { abs (_drive - 390) < 1 } && { abs (_ride - 580) < 1 },
    format ["3 km: %1 s on foot, %2 s in its own vehicle, %3 s with one that comes from 1 km away", round _foot, round _drive, round _ride]] call AIC_T_check;

// --- who waits --------------------------------------------------------------------------------------
call _fnc_reset;
private _all = _groups apply { [_x] call _fnc_waits };
[_id, _all isEqualTo [false, true, true, true], format ["the squad with the longest way sets out, the others wait (%1)", _all]] call AIC_T_check;
[_id, [_apcG] call _fnc_queued && { (_ar get "task") isEqualTo "DEFEND" } && { !((hashValue _apcG) in ([_c, true] call AIC_fnc_queuedGroups)) },
    format ["the APC keeps its task (%1), its order is in the queue, and the garrison can count on it", _ar get "task"]] call AIC_T_check;
[_id, !((hashValue _apcG) in ([_c, _tPos] call AIC_fnc_queuedGroups)) && { (hashValue _apcG) in ([_c, _tPos getPos [1000, 0]] call AIC_fnc_queuedGroups) },
    "it can take along a squad to the same place, not one to another"] call AIC_T_check;
call _fnc_reset;
_set set ["arriveTogether", false];
_all = _groups apply { [_x] call _fnc_waits };
[_id, _all isEqualTo [false, false, false, false], format ["setting off: nobody waits (%1)", _all]] call AIC_T_check;
_set set ["arriveTogether", true];

// --- who does not wait any longer -------------------------------------------------------------------
call _fnc_reset;
_c set ["assaults", createHashMapFromArray [[_tid, createHashMapFromArray [["id", _tid], ["key", "t"], ["state", "GO"], ["stage", _tPos getPos [700, 270]]]]]];
private _go = [_apcG] call _fnc_waits;
((_c get "assaults") get _tid) set ["state", "STAGE"];
private _stage = [_apcG] call _fnc_waits;
((_c get "assaults") get _tid) set ["underFireSince", time];
private _fire = [_apcG] call _fnc_waits;
[_id, !_go && { _stage } && { !_fire }, format ["the assault has begun: it goes (waits %1); they gather: it waits (%2); they are shot at: it goes (waits %3)", _go, _stage, _fire]] call AIC_T_check;
((_c get "assaults") get _tid) deleteAt "underFireSince";
((_c get "assaults") get _tid) set ["firstArrive", time - AIC_ASSAULT_MAX_WAIT + 60];
private _late = [_apcG] call _fnc_waits;
[_id, !_late, "somebody has been there for so long that the assault may start in a minute: it goes"] call AIC_T_check;
call _fnc_reset;
[_apcG] call _fnc_waits;
private _w = _ar getOrDefault ["rideWait", []];
private _most = (_w param [5, 1e9]) - time;
_w set [5, time - 1];
[_id, _most < AIC_TOGETHER_MAX + 1 && { !([_apcG] call _fnc_waits) }, format ["it waits %1 s at most, then it goes although the others are not there", round _most]] call AIC_T_check;
// (the squad with the longest way is on the march and does not get on: the near one has the longest time then)
call _fnc_reset;
{ _fr set _x } forEach [["task", "ATTACK"], ["objective", _tid], ["stuckCount", 1]];
private _alone = [_near] call _fnc_waits;
_fr set ["stuckCount", 0];
private _now = [_near] call _fnc_waits;
[_id, !_alone && { _now }, format ["nobody waits for a squad that is stuck (the near squad waits: %1), as soon as it walks they do (%2)", _alone, _now]] call AIC_T_check;

// (a team split off a squad that sets out is not in the plan: its order would be dropped from the queue)
call _fnc_reset;
private _inPlan = [_apcG] call _fnc_waits;
private _plan = _c get "plan";
call _fnc_reset;
_c set ["plan", _plan select { (_x get "group") isNotEqualTo _apcG }];
private _outside = [_apcG] call _fnc_waits;
_c set ["plan", _plan];
[_id, _inPlan && { !_outside }, format ["a group in the plan waits (%1), one that is not goes (waits %2)", _inPlan, _outside]] call AIC_T_check;
// (the time it waited for another place does not count when it then waits for a ride)
call _fnc_reset;
_ar set ["rideWait", [time - 500, time, 1000, "ELSEWHERE", true, time - 1]];
_c set ["assaults", createHashMapFromArray [[_tid, createHashMapFromArray [["id", _tid], ["key", "t"], ["state", "GO"], ["stage", _tPos getPos [700, 270]]]]]];
[_apcG] call _fnc_waits;
[_id, !("rideWait" in _ar), "another target: the old waiting time is gone"] call AIC_T_check;

// --- where vehicles stand at the assembly area ------------------------------------------------------
call _fnc_reset;
_set set ["arriveTogether", false];
[_c, _apcG, "ATTACK", _tPos, _tid, true] call AIC_fnc_issueOrder;
private _open = (_ar getOrDefault ["stagePos", _tPos]) distance2D _tPos;
call _fnc_reset;
_set set ["arriveTogether", true];
{ _x deleteAt "assaultId" } forEach _recs;
[_c, _apcG, "ATTACK", _tPos, _tid, true] call AIC_fnc_issueOrder;
private _hidden = (_ar getOrDefault ["stagePos", _tPos]) distance2D _tPos;
[_id, _hidden > _open + 150, format ["on flat ground it stands further back: %1 m from the middle of the town, %2 m without the setting", round _hidden, round _open]] call AIC_T_check;

// --- the march --------------------------------------------------------------------------------------
{ [_x] call AIC_fnc_clearWaypoints; } forEach _groups;
call _fnc_reset;
{ _x deleteAt "assaultId" } forEach _recs;
private _t0 = time;
{ [_c, _x, "ATTACK", _tPos, _tid] call AIC_fnc_issueOrder } forEach _groups;
private _left = _groups apply { -1 };
private _there = _groups apply { -1 };
while { (_there findIf { _x < 0 }) >= 0 && { time - _t0 < 540 } } do {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_monitorOrders;
    [_c] call AIC_fnc_drainOrders;
    {
        private _r = _recs select _forEachIndex;
        if ((_r get "task") isEqualTo "ATTACK") then {
            if ((_left select _forEachIndex) < 0) then { _left set [_forEachIndex, round (time - _t0)] };
            private _at = _r getOrDefault ["stagePos", []];
            if ((_there select _forEachIndex) < 0 && { count _at >= 2 } && { ((leader _x) distance2D _at) < 120 }) then { _there set [_forEachIndex, round (time - _t0)] };
        };
    } forEach _groups;
};
[_id, (_left select 0) < 30 && { (_left select 1) > 60 } && { (_left select 2) > 60 } && { (_left select 3) > (_left select 2) },
    format ["they set out after %1 s (squad with 0.9 km to go, squad 0.4 km, car 0.9 km, APC 0.5 km)", _left]] call AIC_T_check;
private _came = _there select { _x >= 0 };
[_id, count _came == 4, format ["all four get there, after %1 s", _there]] call AIC_T_check;
[_id, count _came == 4 && { (selectMax _came) - (selectMin _came) <= 180 }, format ["%1 s between the first and the last (180 at most)", (selectMax _came) - (selectMin _came)]] call AIC_T_check;
