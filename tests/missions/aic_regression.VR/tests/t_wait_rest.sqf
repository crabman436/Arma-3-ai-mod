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
// (times are put into the past: before the start of the mission would mean "never")
waitUntil { sleep 1; time > 210 };

private _a = createHashMap;
// each group: [type, power, m from its place, m/s it comes nearer, [phase of its ride, s in it]];
// 0 m: it is in place. Those left over are not part of it
private _fnc_case = {
    params ["_list", ["_since", AIC_ASSAULT_WAIT + 20], ["_late", -1]]; // (m/s in the last 30 s, if that was another speed)
    _c set ["assaults", createHashMap];
    _town deleteAt "failedUntil";
    {
        private _r = _x;
        { _r deleteAt _x } forEach ["stageWay", "final", "airAssault", "transportPhase", "phaseTime"];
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
        { _x setPosATL [(_p select 0) + random 4, (_p select 1) + random 4, 0] } forEach units (_groups select _forEachIndex);
        if (_m > 0) then { _r set ["stageWay", [_a get "key", time - 90, _m + ([_speed * 90, _late * 30] select (_late >= 0)), time - 30, _m + ([_speed, _late] select (_late >= 0)) * 30]] };
        if (_ride isNotEqualTo []) then {
            { _r set _x } forEach [["task", "TRANSPORTED"], ["transportPhase", _ride select 0], ["phaseTime", time - (_ride select 1)], ["final", createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]]];
        };
    } forEach _list;
    _a set ["firstArrive", time - _since];
    [_c] call AIC_fnc_assaultCycle;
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

// --- not without end -----------------------------------------------------------------------------------------
waitUntil { sleep 1; time > AIC_ASSAULT_MAX_WAIT + 30 };
private _near = [["INF", 8, 0, 0], ["INF", 8, 0, 0], ["INF", 8, 350, 1.5]];
_now = [_near] call _fnc_case;
_old = [_near, AIC_ASSAULT_MAX_WAIT + 5] call _fnc_case;
[_id, _now isEqualTo "STAGE" && { _old isEqualTo "GO" }, format ["the third squad is three minutes away: waited for (%1), but not longer than %2 s after the first arrival (%3)", _now, AIC_ASSAULT_MAX_WAIT, _old]] call AIC_T_check;
