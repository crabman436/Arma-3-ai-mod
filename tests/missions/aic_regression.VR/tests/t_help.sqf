// help comes together (setting "helpTogether", AIC_fnc_helpCycle): two trucks, a helicopter and a squad on
// foot are on their way to a place of ours when it falls: nobody gets off near it, all of them gather and go
// in as one assault. Too few turn round. Who comes too late for a place that is fought over waits for the rest.
// The reserve of the operation is no help, and a truck asks for a new road round the enemy (AIC_fnc_safeRoads).
// The planner sends all that an assault takes to a place that will not hold, or nobody waits outside; a place
// retaken beside an operation takes nothing from it and is no aim of its own. An APC with no road there but
// past another enemy place is not told to gather again and again
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HELP";
private _c = [west, [
    ["helpTogether", true], ["useArtillery", false], ["useAir", true], ["useTransport", false], ["useAirlift", false], ["useParadrop", false], ["useFastRope", false],
    ["transportWaves", false], ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false],
    ["nightAssaults", false], ["cacheDistance", 0], ["manageGarrisons", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_est"];
    private _o = [_c, _at call AIC_T_at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["urban", false], ["estPower", _est]];
    _o
};
private _base = ["HpBase", [-2000, 0], 0] call _fnc_obj;
private _town = ["HpTown", [1800, 0], 10] call _fnc_obj;
private _strong = ["HpStrong", [1800, 2800], 60] call _fnc_obj;
private _fought = ["HpFought", [1800, -2800], 8] call _fnc_obj;
private _tid = _town get "id";
private _tPos = _town get "pos";

// [transport group, squad aboard]
private _fnc_aboard = {
    params ["_class", "_at"];
    ([_class, _at call AIC_T_at] call AIC_T_veh) params ["_veh", "_vg"];
    private _sq = [west, (_at call AIC_T_at) getPos [15, 90], 8] call AIC_T_squad;
    { _x moveInCargo _veh } forEach units _sq;
    [_vg, _sq, _veh]
};
private _t1 = ["B_Truck_01_transport_F", [-1900, -40]] call _fnc_aboard;
private _t2 = ["B_Truck_01_transport_F", [-1900, 40]] call _fnc_aboard;
private _h = ["B_Heli_Transport_01_F", [-2100, 300]] call _fnc_aboard;
private _t3 = ["B_Truck_01_transport_F", [-300, 2800]] call _fnc_aboard;
private _foot = [west, [300, 200] call AIC_T_at, 8] call AIC_T_squad;
private _far = [west, [300, -2800] call AIC_T_at, 8] call AIC_T_squad;
private _near = [west, [1350, -2800] call AIC_T_at, 8] call AIC_T_squad;
private _in = [west, [1800, -2800] call AIC_T_at, 4] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_ride = {
    params ["_r", "_obj"];
    [_c, _r select 0, _r select 1, _obj get "pos", "REINFORCE", _obj get "pos", _obj get "id"] call AIC_fnc_orderTransport
};
// [task, objective] at the end of the way
private _fnc_job = {
    private _r = _this call _fnc_rec;
    if ((_r getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED") exitWith { [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] };
    [(_r get "final") get "task", (_r get "final") get "objective"]
};
{ [_x, _town] call _fnc_ride } forEach [_t1, _t2];
[_c, _foot, "REINFORCE", _tPos, _tid, true] call AIC_fnc_issueOrder;
{ [_c, _x, "REINFORCE", _fought get "pos", _fought get "id", true] call AIC_fnc_issueOrder } forEach [_far, _near];
[_c, _in, "DEFEND", _fought get "pos", _fought get "id", true] call AIC_fnc_issueOrder;

private _next = 0;
private _fnc_step = {
    sleep 1;
    if (time < _next) exitWith {};
    _next = time + 10;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_helpCycle;
    [_c] call AIC_fnc_transportCycle;
    [_c] call AIC_fnc_assaultCycle;
};
private _t0 = time;
private _trucks = [_t1 select 2, _t2 select 2];
private _starts = _trucks apply { getPosATL _x };
waitUntil { call _fnc_step; time - _t0 > 120 || { ((_trucks select 0) distance2D (_starts select 0)) > 400 && { ((_trucks select 1) distance2D (_starts select 1)) > 400 } } };
[_h, _town] call _fnc_ride;
private _heli = _h select 2;
waitUntil { call _fnc_step; time - _t0 > 180 || { ((getPosATL _heli) select 2) > 20 } };
private _squads = [_t1 select 1, _t2 select 1, _h select 1, _foot];
private _jobs = _squads apply { _x call _fnc_job };
private _drops = [_t1, _t2, _h] apply { round ((((_x select 0) call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]]) distance2D _tPos) };
[_id, (_jobs findIf { _x isNotEqualTo ["REINFORCE", _tid] }) < 0 && { (_drops findIf { _x > 460 }) < 0 },
    format ["setup: after %1 s two trucks, a helicopter and a squad on foot are on their way to the place (%2 m away, drops %3 m from it)", round (time - _t0),
        (_trucks + [_heli, leader _foot]) apply { round (_x distance2D _tPos) }, _drops]] call AIC_T_check;

// --- it falls -------------------------------------------------------------------------------------------
_town set ["prevOwner", west];
_town set ["owner", east];
_town set ["lostTime", time];
private _tFell = time;
private _n = [_c] call AIC_fnc_helpCycle;
_jobs = _squads apply { _x call _fnc_job };
_drops = [_t1, _t2, _h] apply { round ((((_x select 0) call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]]) distance2D _tPos) };
private _assault = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_tid, createHashMap];
[_id, _n == 4 && { (_jobs findIf { _x isNotEqualTo ["ATTACK", _tid] }) < 0 } && { (_drops findIf { _x < 500 }) < 0 } && { (_assault getOrDefault ["state", ""]) isEqualTo "STAGE" },
    format ["it falls: all %1 have the order to retake it (%2), the rides end %3 m from it", _n, _jobs apply { _x select 0 }, _drops]] call AIC_T_check;
[_id, ({ ((_x call _fnc_rec) get "task") isEqualTo "TRANSPORTED" } count _squads) == 3 && { ([_c] call AIC_fnc_helpCycle) == 0 }, "nobody gets off for that, and nothing changes the next time"] call AIC_T_check;

// where men get off, and how near anybody comes before the assault begins
private _off = _squads apply { -1 };
private _nearest = 1e9;
waitUntil {
    call _fnc_step;
    {
        private _l = leader _x;
        if (isNull objectParent _l) then {
            private _d = _l distance2D _tPos;
            if ((_assault get "state") isEqualTo "STAGE") then { _nearest = _nearest min _d };
            if ((_off select _forEachIndex) < 0) then { _off set [_forEachIndex, round _d] };
        };
    } forEach _squads;
    time - _tFell > 330 || { (_assault get "state") isEqualTo "GO" }
};
private _took = round (time - _tFell);
private _there = { ((leader _x) distance2D (_assault get "stage")) < 400 } count _squads;
_jobs = _squads apply { _x call _fnc_job };
[_id, ((_off select [0, 3]) findIf { _x >= 0 && { _x < 500 } }) < 0 && { _nearest >= 500 } && { ({ _x >= 0 } count (_off select [0, 3])) >= 2 },
    format ["nobody is set down within 500 m of it (%1 m), nobody comes nearer than %2 m before the assault", _off select [0, 3], round _nearest]] call AIC_T_check;
[_id, (_assault get "state") isEqualTo "GO" && { _there >= 3 } && { (_jobs findIf { _x isNotEqualTo ["ATTACK", _tid] }) < 0 },
    format ["they go in together after %1 s: %2 of 4 at the assembly area, state %3 ('%4'), %5", _took, _there, _assault get "state", _assault getOrDefault ["stagingReason", ""], _jobs apply { _x select 0 }]] call AIC_T_check;
[_id, alive _heli && { canMove _heli }, format ["the helicopter is whole (%1 m up)", round ((getPosATL _heli) select 2)]] call AIC_T_check;

// --- too few for it ---------------------------------------------------------------------------------------
// (a place the enemy holds lies between the truck and the way back)
private _between = ["HpBetween", [0, 1400], 10] call _fnc_obj;
_between set ["owner", east];
_set set ["safeRoads", true];
[_t3, _strong] call _fnc_ride;
_t0 = time;
waitUntil { call _fnc_step; time - _t0 > 20 };
_strong set ["prevOwner", west];
_strong set ["owner", east];
_n = [_c] call AIC_fnc_helpCycle;
private _job = (_t3 select 1) call _fnc_job;
private _back = [_c, _job select 1] call AIC_fnc_getObjective;
private _drop = round ((((_t3 select 0) call _fnc_rec) getOrDefault ["dropPos", [0, 0, 0]]) distance2D (_back getOrDefault ["pos", [0, 0, 0]]));
[_id, _n == 1 && { (_job select 0) isEqualTo "DEFEND" } && { (_back getOrDefault ["owner", east]) isEqualTo west } && { _drop < 400 } && { !((_strong get "id") in (_c get "assaults")) },
    format ["one squad against a strong enemy: its truck turns round (%1), it gets off %2 m from the place we hold", _job, _drop]] call AIC_T_check;
private _tr = (_t3 select 0) call _fnc_rec;
private _asked = (_c getOrDefault ["roadsAsked", []]) select { (_x get "group") isEqualTo (_t3 select 0) };
[_id, count _asked == 1 && { (((_asked select 0) get "goal") distance2D (_tr get "dropPos")) < 1 }, format ["and it asks for a road round the enemy to its new destination (%1 questions)", count _asked]] call AIC_T_check;
_set set ["safeRoads", false];
_c set ["roadsAsked", []];

// the reserve of the operation on the same way: it stays the reserve and rides to where it waits now
private _sr = (_t3 select 1) call _fnc_rec;
_sr set ["opReserve", true];
_sr set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +(_strong get "pos")], ["objective", _strong get "id"]]];
_c set ["operation", createHashMapFromArray [["n", 1], ["main", ""], ["supports", []], ["place", _base get "id"]]];
_strong set ["estPower", 5];
_n = [_c] call AIC_fnc_helpCycle;
_job = (_t3 select 1) call _fnc_job;
_drop = round ((_tr getOrDefault ["dropPos", [0, 0, 0]]) distance2D (_base get "pos"));
[_id, _n == 1 && { _job isEqualTo ["DEFEND", _base get "id"] } && { _sr getOrDefault ["opReserve", false] } && { _drop < 400 } && { !((_strong get "id") in (_c get "assaults")) },
    format ["the reserve is not used up for it: %1, %2 m from where it waits", _job, _drop]] call AIC_T_check;
// (the place that fell is the one where it waits, and it is not moved: the reserve is being sent in)
_sr set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +(_strong get "pos")], ["objective", _strong get "id"]]];
(_c get "operation") set ["place", _strong get "id"];
_n = [_c] call AIC_fnc_helpCycle;
_job = (_t3 select 1) call _fnc_job;
_back = [_c, _job select 1] call AIC_fnc_getObjective;
[_id, _n == 1 && { (_job select 0) isEqualTo "DEFEND" } && { (_back getOrDefault ["owner", east]) isEqualTo west }, format ["its own place fell: it rides to one we hold (%1)", _job]] call AIC_T_check;
_c set ["operation", createHashMap];
// a squad told to stay (AIC_hold) is not sent to retake it, though it would be enough
_sr set ["opReserve", false];
_sr set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +(_strong get "pos")], ["objective", _strong get "id"]]];
(_t3 select 1) setVariable ["AIC_hold", true];
_n = [_c] call AIC_fnc_helpCycle;
_job = (_t3 select 1) call _fnc_job;
_back = [_c, _job select 1] call AIC_fnc_getObjective;
[_id, _n == 1 && { (_job select 0) isEqualTo "DEFEND" } && { (_back getOrDefault ["owner", east]) isEqualTo west } && { !((_strong get "id") in (_c getOrDefault ["assaults", createHashMap])) },
    format ["told to stay, it rides to a place we hold as well (%1)", _job]] call AIC_T_check;
(_t3 select 1) setVariable ["AIC_hold", nil];
_sr set ["opReserve", true];

// --- fought over ------------------------------------------------------------------------------------------
{ _x setPosATL (([300, -2800] call AIC_T_at) vectorAdd [random 10, random 10, 0]) } forEach units _far;
// (the near squad: 300 m short of the edge, or its first men 50 m inside it)
private _first = 0;
private _fnc_near = {
    { _x setPosATL ((([[1350, -2800], [1700, -2800]] select (_forEachIndex < _first)) call AIC_T_at) vectorAdd [random 10, random 10, 0]) } forEach units _near;
};
call _fnc_near;
private _fid = _fought get "id";
_fought set ["prevOwner", west];
_fought set ["owner", sideUnknown];
_fought set ["holders", [[time - 100, 4]]];
_n = [_c] call AIC_fnc_helpCycle;
[_id, _n == 0 && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] }, format ["a place that holds gets its help at once (%1)", _far call _fnc_job]] call AIC_T_check;
_far setVariable ["AIC_hold", true];
_fought set ["holders", [[time - 100, 12]]];
_n = [_c] call AIC_fnc_helpCycle;
[_id, _n == 0 && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] }, format ["a squad told to stay gathers for no attack (%1)", _far call _fnc_job]] call AIC_T_check;
_far setVariable ["AIC_hold", nil];
_fought set ["holders", [[time - 100, 12]]];
_n = [_c] call AIC_fnc_helpCycle;
private _free = [_c] call AIC_fnc_availableGroups;
[_id, _n == 1 && { (_far call _fnc_job) isEqualTo ["ATTACK", _fid] } && { !(_far in _free) } && { (_near call _fnc_job) isEqualTo ["REINFORCE", _fid] } && { _near in _free },
    format ["one that will fall in a minute: the squad 1500 m away gathers outside (%1), the one that is nearly there goes in (%2)", _far call _fnc_job, _near call _fnc_job]] call AIC_T_check;
// two men their truck has left behind on the way there have the order of their squad and no more
// (AIC_fnc_leaveBehind; the teams of a squad that is split for its rides are the same)
private _lost = [west, [200, -2700] call AIC_T_at, 2] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _lost, "ATTACK", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
_free = _lost in ([_c] call AIC_fnc_availableGroups);
_fought set ["holders", [[time - 100, 12]]];
[_c] call AIC_fnc_helpCycle;
[_id, _free && { ((_lost call _fnc_rec) getOrDefault ["helpFor", ""]) isEqualTo _fid } && { !(_lost in ([_c] call AIC_fnc_availableGroups)) } && { (_lost call _fnc_job) isEqualTo ["ATTACK", _fid] },
    format ["two men left behind by their truck wait with their squad, the planner does not send them in (free before %1, %2)", _free, _lost call _fnc_job]] call AIC_T_check;
{ deleteVehicle _x } forEach units _lost;
sleep 0.5;
[_c] call AIC_fnc_updateGroups;
// too weak, called off: that is no failed attack on a place of ours
private _fnc_again = {
    [_c, _far, "REINFORCE", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
    _fought set ["holders", [[time - 100, 12]]];
    call _fnc_near;
    [_c] call AIC_fnc_helpCycle
};
private _fnc_where = { (units _near) apply { round (_x distance2D (_fought get "pos")) } };
{ ((_c get "assaults") get _fid) set _x } forEach [["callOff", true], ["callOffWhy", "strong"]];
[_c] call AIC_fnc_assaultCycle;
private _off1 = !(_fid in (_c get "assaults")) && { (_far call _fnc_job) isNotEqualTo ["ATTACK", _fid] };
_n = call _fnc_again;
[_id, _off1 && { (_fought getOrDefault ["failedUntil", -1]) <= time } && { _n == 1 } && { (_far call _fnc_job) isEqualTo ["ATTACK", _fid] },
    format ["called off while it is still ours (%1): help may gather again at once (%2, the men of the near squad %3 m from it)", _off1, _far call _fnc_job, call _fnc_where]] call AIC_T_check;
_fought set ["givenUntil", time + 600];
[_c] call AIC_fnc_helpCycle;
private _alone = !("helpFor" in (_far call _fnc_rec));
[_c] call AIC_fnc_assaultCycle;
_off1 = !(_fid in (_c get "assaults"));
_n = call _fnc_again;
[_id, _alone && { _off1 } && { _n == 0 } && { !(_fid in (_c get "assaults")) }, format ["given up on purpose: nobody gathers for it (%1, %2, %3)", _alone, _off1, _n]] call AIC_T_check;
_fought deleteAt "givenUntil";
// (setting "carefulCounters": once it has fallen the garrison it had counts. Too few for that would wait outside for
// nothing: they go in as they come)
_set set ["carefulCounters", true];
_fought set ["guardMost", 60];
_n = call _fnc_again;
[_id, _n == 0 && { !(_fid in (_c get "assaults")) } && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] } && { (_fought getOrDefault ["helpNeed", 0]) > 60 },
    format ["too few to retake it from those who beat a garrison of 60: nobody waits outside (%1, %2), and the planner is asked for enough (%3 power)", _n, _far call _fnc_job, round (_fought getOrDefault ["helpNeed", 0])]] call AIC_T_check;
_fought deleteAt "guardMost";
_set set ["carefulCounters", false];
// (4 men in there, 8 nearly there and 8 who come too late are enough, however many of the 8 are over the edge)
_first = 1;
_n = call _fnc_again;
[_id, _n == 1 && { (_far call _fnc_job) isEqualTo ["ATTACK", _fid] } && { (_near call _fnc_job) isEqualTo ["REINFORCE", _fid] },
    format ["the first man of the near squad is in there: the others still count, the late squad gathers (%1, the men of the near squad %2 m from it)", _far call _fnc_job, call _fnc_where]] call AIC_T_check;
// an APC that has given that order back, because every road leads past another place he holds (AIC_fnc_safeRoads)
private _apc = (["B_APC_Wheeled_01_cannon_F", [300, -2600] call AIC_T_at] call AIC_T_veh) select 1;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_apc = { // the place that was in the way
    params ["_way"];
    [_c, _apc, "REINFORCE", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
    (_apc call _fnc_rec) set ["roadShut", createHashMapFromArray [[_fid, [[+(_way get "pos")], time]]]];
};
[_between] call _fnc_apc;
_n = call _fnc_again;
[_id, _n == 1 && { (_far call _fnc_job) isEqualTo ["ATTACK", _fid] } && { (_apc call _fnc_job) isEqualTo ["REINFORCE", _fid] },
    format ["an APC with no road there but past the enemy is not told to gather, it goes on (%1), the squad gathers (%2)", _apc call _fnc_job, _far call _fnc_job]] call AIC_T_check;
[_base] call _fnc_apc;
_n = call _fnc_again;
[_id, _n == 2 && { (_apc call _fnc_job) isEqualTo ["ATTACK", _fid] }, format ["the place in the way is ours now: the APC gathers too (%1)", _apc call _fnc_job]] call AIC_T_check;
_fought set ["owner", west];
[_c] call AIC_fnc_helpCycle;
[_c] call AIC_fnc_assaultCycle;
[_id, !("helpFor" in (_far call _fnc_rec)), "it held after all: the squad is the planner's again"] call AIC_T_check;
[_c, _far, "REINFORCE", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
[_between] call _fnc_apc;
{ _fought set _x } forEach [["owner", east], ["estPower", 5]];
[_c] call AIC_fnc_helpCycle;
[_id, (_far call _fnc_job) isEqualTo ["ATTACK", _fid] && { (_apc call _fnc_job) isEqualTo ["REINFORCE", _fid] },
    format ["the same when the place has fallen: the squad is to retake it (%1), the APC is left to the planner (%2)", _far call _fnc_job, _apc call _fnc_job]] call AIC_T_check;
{ _fought set _x } forEach [["owner", west], ["estPower", 8]];
[_c] call AIC_fnc_helpCycle;
[_c] call AIC_fnc_assaultCycle;

// --- off ---------------------------------------------------------------------------------------------------
_set set ["helpTogether", false];
[_c, _far, "REINFORCE", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
_fought set ["owner", east];
_n = [_c] call AIC_fnc_helpCycle;
[_id, _n == 0 && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] }, format ["with the setting off nothing is changed (%1)", _far call _fnc_job]] call AIC_T_check;

// --- with the planner ---------------------------------------------------------------------------------------
call AIC_T_cleanup;
_c = [west, [
    ["helpTogether", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["aggression", 0.5], ["useAir", false], ["useTransport", false], ["useQRF", false],
    ["useMorale", false], ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false], ["dynamicSquads", false]
]] call AIC_T_cmd;
_base = ["HpBase", [-2500, 0], 0] call _fnc_obj;
_base set ["isBase", true];
private _village = ["HpVillage", [-1500, 3000], 12] call _fnc_obj;
private _aim = ["HpAim", [2600, -2600], 20] call _fnc_obj;
private _vid = _village get "id";
private _aid = _aim get "id";
private _army = [];
for "_i" from 0 to 13 do { _army pushBack ([west, [-2600 + (_i % 7) * 40, floor (_i / 7) * 40] call AIC_T_at, 8] call AIC_T_squad) };
private _inside = [west, [-1500, 3000] call AIC_T_at, 4] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
_gd = _c get "groupData";
private _fnc_give = {
    params ["_groups", "_task", "_obj"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", _task], ["objective", _obj get "id"], ["taskPos", +(_obj get "pos")], ["taskTime", time]];
        _r deleteAt "helpFor";
    } forEach _groups;
};
// the planner's orders, squads of the army only: [group, task]
private _fnc_plan = {
    params ["_obj"];
    ([_c] call AIC_fnc_allocateForces) select { (_x get "objective") isEqualTo (_obj get "id") && { (_x get "group") in _army } && { (_x get "task") in ["ATTACK", "DEFEND", "REINFORCE"] } } apply { [_x get "group", _x get "task"] }
};
private _fnc_reset = {
    _c set ["assaults", createHashMap];
    _c set ["operation", createHashMap];
    [_army, "DEFEND", _base] call _fnc_give;
    [[_inside], "DEFEND", _village] call _fnc_give;
};
private _fnc_fight = { // it is fought over, eight of twelve men have fallen
    params ["_est"];
    call _fnc_reset;
    { _village set _x } forEach [["prevOwner", west], ["owner", sideUnknown], ["estPower", _est], ["holders", [[time - 100, 12]]]];
    _village deleteAt "lostTime";
    [_c] call AIC_fnc_helpCycle;
};
private _fnc_fell = { // [squads that gather, estimate]: it fell while they did
    params ["_k", "_est"];
    call _fnc_reset;
    { _village set _x } forEach [["prevOwner", sideUnknown], ["owner", east], ["estPower", _est], ["lostTime", time]];
    private _g = _army select [0, _k];
    private _a = [_c, _g select 0, _village get "pos", _vid] call AIC_fnc_assaultFor;
    _a set ["help", true];
    [_g, "ATTACK", _village] call _fnc_give;
    _a
};
_c set ["stance", "BALANCED"];

// the same measure for those who gather and for the planner
[12] call _fnc_fight;
private _sent = [];
private _fnc_more = { // the planner's help for it, on its way there; returns how many of them gather then
    private _new = (([_village] call _fnc_plan) apply { _x select 0 }) - _sent;
    [_new, "REINFORCE", _village] call _fnc_give;
    _sent append _new;
    _village set ["holders", [[time - 100, 12]]];
    [_c] call AIC_fnc_helpCycle
};
_n = call _fnc_more;
private _usual = count _sent;
[_id, _usual > 0 && { _n == 0 } && { (_village getOrDefault ["helpNeed", 0]) > 14.4 }, format ["the usual help (%1 squad) is too late and too weak: it goes on, more is asked for (%2 power, not 14)", _usual, _village getOrDefault ["helpNeed", 0]]] call AIC_T_check;
_n = call _fnc_more;
private _eff = 0;
{ _eff = _eff + 0.8 * ((_x call _fnc_rec) get "power") } forEach _sent;
private _need = _village getOrDefault ["attackNeed", 1e9];
[_id, _n > _usual && { _n == count _sent } && { _vid in (_c get "assaults") } && { _eff >= AIC_ASSAULT_ENOUGH * _need },
    format ["the planner sends %1 squads to a place that will not hold, all of them gather (%2) and are enough: %3 for the %4 an assault needs", count _sent, _n, _eff, AIC_ASSAULT_ENOUGH * _need]] call AIC_T_check;
private _more = ([_village] call _fnc_plan) select { !((_x select 0) in _sent) };
[_id, _more isEqualTo [], format ["nobody is sent there one by one meanwhile (%1)", count _more]] call AIC_T_check;
[70] call _fnc_fight;
_sent = [];
call _fnc_more;
_n = call _fnc_more;
[_id, _sent isNotEqualTo [] && { count _sent < 13 } && { _n == 0 } && { !(_vid in (_c get "assaults")) },
    format ["more than can be spared: the usual help (%1 squads) goes in as it comes, nobody waits outside (%2)", count _sent, _n]] call AIC_T_check;

// it falls: one squad is not enough, whatever has been seen; three are
private _a = [1, 4] call _fnc_fell;
[_c] call AIC_fnc_helpCycle;
[_c] call AIC_fnc_assaultCycle;
[_id, !(_vid in (_c get "assaults")) && { (_village getOrDefault ["failedUntil", -1]) <= time } && { (((_army select 0) call _fnc_rec) get "task") isEqualTo "DEFEND" },
    format ["one squad does not go in where a garrison was beaten (%1)", (_army select 0) call _fnc_job]] call AIC_T_check;
_a = [3, 4] call _fnc_fell;
[_c] call AIC_fnc_helpCycle;
[_village] call _fnc_plan;
_need = _village getOrDefault ["attackNeed", 0];
_village set ["reconTime", time + 1];
[_village] call _fnc_plan;
[_id, !((_a getOrDefault ["callOff", false]) isEqualTo true) && { _need >= AIC_WALKIN_GARRISON } && { (_village get "attackNeed") < _need },
    format ["three wait for what a garrison takes (%1), once a scout has looked for what is there (%2)", _need, _village get "attackNeed"]] call AIC_T_check;
_village deleteAt "reconTime";
// (nobody gathers without "stagedAssaults": then the setting changes nothing here either)
(_c get "settings") set ["stagedAssaults", false];
[_village] call _fnc_plan;
private _loose = _village get "attackNeed";
(_c get "settings") set ["stagedAssaults", true];
[_village] call _fnc_plan;
[_id, _loose < AIC_WALKIN_GARRISON && { (_village get "attackNeed") >= AIC_WALKIN_GARRISON }, format ["no garrison is assumed there when assaults do not gather (%1), one is when they do (%2)", _loose, _village get "attackNeed"]] call AIC_T_check;

// beside an operation
{ _aim set _x } forEach [["owner", east], ["prevOwner", west], ["score", 50], ["ownerTime", time]];
_village set ["score", 10];
[3, 20] call _fnc_fell;
_c set ["stance", "OFFENSIVE"];
_c set ["operationPause", -1];
[_c] call AIC_fnc_operationCycle;
private _op = _c get "operation";
[_id, (_op getOrDefault ["main", ""]) isEqualTo _aid && { !(_vid in (_op getOrDefault ["supports", [_vid]])) }, format ["the village is no aim of the operation: %1, %2", _op getOrDefault ["main", ""], _op getOrDefault ["supports", []]]] call AIC_T_check;
_village set ["source", "BASE"];
_c set ["operation", createHashMap];
[_c] call AIC_fnc_operationCycle;
[_id, ((_c get "operation") getOrDefault ["main", ""]) isEqualTo _vid, format ["a base is (%1)", (_c get "operation") getOrDefault ["main", ""]]] call AIC_T_check;
_village set ["source", "MARKER"];
private _fnc_beside = { // [time since when the next attack gathers, -1: it does not]
    params ["_gather"];
    [3, 20] call _fnc_fell;
    _op = createHashMapFromArray [
        ["n", 1], ["main", _aid], ["supports", []], ["place", _base get "id"], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
    ];
    if (_gather >= 0) then { _op set ["gather", _gather] };
    _c set ["operation", _op];
    _aim set ["estPower", [10, 200] select (_gather >= 0)];
    count ([_village] call _fnc_plan)
};
_n = [time] call _fnc_beside;
[_id, _n == 3 && { "gather" in _op }, format ["the next attack gathers: only the three who were on their way go to the village (%1)", _n]] call AIC_T_check;
_n = [-1] call _fnc_beside;
_need = _village get "attackNeed";
[_id, _n > 3 && { (_n - 1) * 6.4 < _need }, format ["an attack is under way: the village gets what it needs and no more (%1 squads for %2)", _n, _need]] call AIC_T_check;
