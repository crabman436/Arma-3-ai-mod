// a squad led by a player asks the commander what it can do (AIC_fnc_findJob, AIC_fnc_playerJob,
// AIC_fnc_playerJobCycle). No player on the test server: an AI squad nobody commands stands in for him
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PJOB";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["manageGarrisons", true]]] call AIC_T_cmd;
private _squad = [west, [0, 0] call AIC_T_at, 3] call AIC_T_squad;
_squad setVariable ["AIC_exclude", true];
private _lead = leader _squad;
sleep 0.5;
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MODULE"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _mine = ["PjMine", [-1500, 0], west] call _fnc_obj;
private _enemy = ["PjEnemy", [1500, 0], east] call _fnc_obj;
private _farther = ["PjFarther", [2500, 0], east] call _fnc_obj;
{ _x set ["ownerTime", time]; } forEach [_enemy, _farther]; // (looked at just now)
_c set ["knownEnemies", []];
_c set ["threats", []];
_c set ["garrisons", createHashMap];
private _fnc_find = { ([_c, getPosATL _lead, _this] call AIC_fnc_findJob) params [["_kind", ""], ["_obj", createHashMap], ["_to", [0, 0, 0]]]; [_kind, _obj getOrDefault ["name", ""], _to] };
private _fnc_task = { (values (_c getOrDefault ["playerJobs", createHashMap])) param [0, createHashMap] getOrDefault ["task", ""] };
private _fnc_state = { [_this] call BIS_fnc_taskState };
// (without the wait between two questions)
private _fnc_ask = { _squad setVariable ["AIC_jobAsked", nil]; [_lead] call AIC_fnc_playerJob };
private _fnc_go = { [_c, false, true] call AIC_fnc_playerJobCycle };

private _e = configFile >> "CfgCommunicationMenu" >> "AIC_Job";
[_id, isClass _e && { fileExists getText (_e >> "icon") }, "the menu entry is there, with its picture"] call AIC_T_check;
[_id, ([(units _squad) select 1] call AIC_fnc_playerJob) isNotEqualTo "" && { ([_lead] call AIC_fnc_playerJob) isNotEqualTo "" } && { (call _fnc_task) isEqualTo "" }, "not the leader, and nothing to do: no task"] call AIC_T_check;

// --- look
_farther set ["ownerTime", -1e6];
private _f = "" call _fnc_find;
[_id, (_f select [0, 2]) isEqualTo ["LOOK", "PjFarther"], format ["nobody has looked at one of the two: that one (%1)", _f]] call AIC_T_check;
private _why = call _fnc_ask;
private _t1 = call _fnc_task;
[_id, _why isEqualTo "" && { [_t1] call BIS_fnc_taskExists } && { (([_t1] call BIS_fnc_taskDestination) distance2D (_farther get "pos")) < 1 }, format ["a task at that place (%1)", _t1]] call AIC_T_check;
[_id, (call _fnc_ask) isNotEqualTo "" && { (call _fnc_task) isEqualTo _t1 }, "asked again, nothing else to do: he keeps it"] call AIC_T_check;
_why = [_lead] call AIC_fnc_playerJob;
[_id, _why isEqualTo "one moment", format ["and again at once: one question in %1 s (%2)", AIC_JOB_ASK, _why]] call AIC_T_check;
private _n = call _fnc_go;
[_id, _n == 1 && { !((_t1 call _fnc_state) in ["SUCCEEDED", "CANCELED", "FAILED"]) }, "far away from it: it goes on"] call AIC_T_check;

private _data = _c getOrDefault ["groupData", createHashMap, true];
_data set [hashValue _squad, createHashMapFromArray [["group", _squad]]];
_why = call _fnc_ask;
_data deleteAt (hashValue _squad);
[_id, _why isNotEqualTo "" && { (call _fnc_task) isEqualTo _t1 }, format ["a squad with orders of its own gets no job (%1)", _why]] call AIC_T_check;

// --- hold comes before it, and asking again gives another place
_c set ["garrisons", createHashMapFromArray [[_mine get "id", createHashMapFromArray [["desired", 10], ["present", 2]]]]];
call _fnc_ask;
private _t2 = call _fnc_task;
[_id, _t2 isNotEqualTo _t1 && { (_t1 call _fnc_state) isEqualTo "CANCELED" } && { (([_t2] call BIS_fnc_taskDestination) distance2D (_mine get "pos")) < 1 }, "too few men in a place of ours: that is the job now, the first task is cancelled"] call AIC_T_check;
{ _x setPosATL ((_mine get "pos") vectorAdd [2 * _forEachIndex, 0, 0]); } forEach (units _squad);
private _job = (values (_c get "playerJobs")) select 0;
_job set ["last", time - AIC_JOB_HOLD - 5];
_n = call _fnc_go;
[_id, _n == 0 && { (_t2 call _fnc_state) isEqualTo "SUCCEEDED" }, "long enough there: done"] call AIC_T_check;
_f = "" call _fnc_find;
[_id, (_f select [0, 2]) isEqualTo ["LOOK", "PjFarther"], format ["as few men there as before, but he is not sent back at once (%1)", _f]] call AIC_T_check;
_mine deleteAt "jobHeld";
_mine set ["givenUntil", time + 600];
_f = "" call _fnc_find;
[_id, (_f select 0) isEqualTo "LOOK", format ["nor to a place the commander gives up (%1)", _f]] call AIC_T_check;
_mine deleteAt "givenUntil";
call _fnc_ask;
private _t8 = call _fnc_task;
_mine set ["givenUntil", time + 600];
_n = call _fnc_go;
_mine deleteAt "givenUntil";
[_id, _t8 isNotEqualTo "" && { _n == 0 } && { (_t8 call _fnc_state) isEqualTo "CANCELED" }, "given up while he holds it: cancelled"] call AIC_T_check;
_c set ["garrisons", createHashMap];

// --- a look that is done is not asked for again
call _fnc_ask;
private _t9 = call _fnc_task;
{ _x setPosATL ((_farther get "pos") vectorAdd [AIC_JOB_LOOK_NEAR - 100 + 2 * _forEachIndex, 0, 0]); } forEach (units _squad);
_job = (values (_c get "playerJobs")) select 0;
_job set ["last", time - AIC_JOB_LOOK - 5];
_n = call _fnc_go;
_f = "" call _fnc_find;
[_id, _n == 0 && { (_t9 call _fnc_state) isEqualTo "SUCCEEDED" } && { _f isEqualTo ["", "", [0, 0, 0]] }, format ["looked at it: done, and it is not offered again (%1)", _f]] call AIC_T_check;
{ _x setPosATL ((_mine get "pos") vectorAdd [2 * _forEachIndex, 0, 0]); } forEach (units _squad);

// --- the main attack, from the assembly area on
private _eid = _enemy get "id";
private _stage = [900, 300] call AIC_T_at;
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _eid], ["supports", []]]];
_c set ["assaults", createHashMap];
call _fnc_ask;
private _t3 = call _fnc_task;
private _d0 = ([_t3] call BIS_fnc_taskDestination) distance2D _lead;
call _fnc_go;
[_id, _d0 < 5 && { (([_t3] call BIS_fnc_taskDestination) distance2D _lead) < 5 }, format ["the attack is only planned: he waits where he is (%1 m off)", round _d0]] call AIC_T_check;
_c set ["assaults", createHashMapFromArray [[_eid, createHashMapFromArray [["state", "STAGE"], ["stage", _stage]]]]];
call _fnc_go;
private _d1 = ([_t3] call BIS_fnc_taskDestination) distance2D _stage;
((_c get "assaults") get _eid) set ["state", "GO"];
_n = call _fnc_go;
private _d2 = ([_t3] call BIS_fnc_taskDestination) distance2D (_enemy get "pos");
[_id, _d1 < 1 && { _d2 < 1 } && { _n == 1 }, format ["it gathers and sets out: first to the assembly area (%1 m off), then to the place (%2 m off)", round _d1, round _d2]] call AIC_T_check;

// --- help comes before everything
_mine set ["prevOwner", west];
_mine set ["owner", sideUnknown];
call _fnc_ask;
private _t4 = call _fnc_task;
_job = (values (_c get "playerJobs")) select 0;
[_id, (_job get "kind") isEqualTo "HELP" && { (_job get "id") isEqualTo (_mine get "id") } && { (_t3 call _fnc_state) isEqualTo "CANCELED" }, "a place of ours is fought over: help there"] call AIC_T_check;
sleep 1;
call _fnc_go;
_mine set ["owner", west];
_n = call _fnc_go;
private _calm = _job get "calm";
// (put into the past: a time before the mission start would mean "not calm yet")
waitUntil { sleep 1; time > AIC_JOB_CALM + 2 };
_job set ["calm", time - AIC_JOB_CALM - 1];
private _n2 = call _fnc_go;
[_id, _n == 1 && { _calm >= 0 } && { _n2 == 0 } && { (_t4 call _fnc_state) isEqualTo "SUCCEEDED" }, format ["it goes on until it has been calm for a while (%1, %2, %3)", _n, _calm, _t4 call _fnc_state]] call AIC_T_check;
_mine set ["owner", sideUnknown];
call _fnc_ask;
private _t5 = call _fnc_task;
_mine set ["owner", east];
call _fnc_go;
[_id, _t5 isNotEqualTo "" && { (_t5 call _fnc_state) isEqualTo "FAILED" }, "the enemy takes it: failed"] call AIC_T_check;

_enemy set ["walkIn", true];
_c set ["assaults", createHashMap];
_f = "" call _fnc_find;
_enemy deleteAt "walkIn";
[_id, (_f select 0) isEqualTo "ATTACK" && { ((_f select 2) distance2D (_enemy get "pos")) < 1 }, format ["nobody is there: straight to the place, no assembly area (%1)", _f]] call AIC_T_check;

// --- it ends
call _fnc_ask;
private _t6 = call _fnc_task;
_n = [_c] call AIC_fnc_playerJobCycle;
[_id, _t6 isNotEqualTo "" && { _n == 1 } && { (_t6 call _fnc_state) isNotEqualTo "CANCELED" }, "no player in the squad just now: the job waits for him"] call AIC_T_check;
((values (_c get "playerJobs")) select 0) set ["seen", time - AIC_JOB_AWAY - 1];
_n = [_c] call AIC_fnc_playerJobCycle;
[_id, _n == 0 && { (_t6 call _fnc_state) isEqualTo "CANCELED" }, "no player for a while: cancelled"] call AIC_T_check;
call _fnc_ask;
private _t7 = call _fnc_task;
[west] call AIC_fnc_removeCommander;
[_id, _t7 isNotEqualTo "" && { (_t7 call _fnc_state) isEqualTo "CANCELED" }, "the commander goes: cancelled"] call AIC_T_check;
{ [_x] call BIS_fnc_deleteTask; } forEach ([_t1, _t2, _t3, _t4, _t5, _t6, _t7, _t8, _t9] - [""]);
{ deleteVehicle _x; } forEach (units _squad);
