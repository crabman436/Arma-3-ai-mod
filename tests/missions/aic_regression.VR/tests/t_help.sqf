// help comes together (setting "helpTogether", AIC_fnc_helpCycle): two trucks, a helicopter and a squad on
// foot are on their way to a place of ours when it falls: nobody gets off near it, all of them gather and go
// in as one assault. Too few turn round. Who comes too late for a place that is fought over waits for the rest.
// The reserve of the operation is no help, and a truck asks for a new road round the enemy (AIC_fnc_safeRoads)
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
private _fought = ["HpFought", [1800, -2800], 10] call _fnc_obj;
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
_c set ["operation", createHashMap];

// --- fought over ------------------------------------------------------------------------------------------
{ _x setPosATL (([300, -2800] call AIC_T_at) vectorAdd [random 10, random 10, 0]) } forEach units _far;
{ _x setPosATL (([1350, -2800] call AIC_T_at) vectorAdd [random 10, random 10, 0]) } forEach units _near;
private _fid = _fought get "id";
_fought set ["prevOwner", west];
_fought set ["owner", sideUnknown];
_fought set ["holders", [[time - 100, 4]]];
_n = [_c] call AIC_fnc_helpCycle;
[_id, _n == 0 && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] }, format ["a place that holds gets its help at once (%1)", _far call _fnc_job]] call AIC_T_check;
_fought set ["holders", [[time - 100, 12]]];
_n = [_c] call AIC_fnc_helpCycle;
private _free = [_c] call AIC_fnc_availableGroups;
[_id, _n == 1 && { (_far call _fnc_job) isEqualTo ["ATTACK", _fid] } && { !(_far in _free) } && { (_near call _fnc_job) isEqualTo ["REINFORCE", _fid] } && { _near in _free },
    format ["one that will fall in a minute: the squad 1500 m away gathers outside (%1), the one that is nearly there goes in (%2)", _far call _fnc_job, _near call _fnc_job]] call AIC_T_check;
_fought set ["owner", west];
[_c] call AIC_fnc_helpCycle;
[_c] call AIC_fnc_assaultCycle;
[_id, !("helpFor" in (_far call _fnc_rec)), "it held after all: the squad is the planner's again"] call AIC_T_check;

// --- off ---------------------------------------------------------------------------------------------------
_set set ["helpTogether", false];
[_c, _far, "REINFORCE", _fought get "pos", _fid, true] call AIC_fnc_issueOrder;
_fought set ["owner", east];
_n = [_c] call AIC_fnc_helpCycle;
[_id, _n == 0 && { (_far call _fnc_job) isEqualTo ["REINFORCE", _fid] }, format ["with the setting off nothing is changed (%1)", _far call _fnc_job]] call AIC_T_check;
