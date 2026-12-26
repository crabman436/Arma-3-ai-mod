// the trucks are for the attack (setting "ridesForAttack"): a truck on its way home takes the next squad
// (AIC_fnc_findTransport), the squad with the longest way rides first and one with a short way sets out
// later (AIC_fnc_waitForRide, AIC_fnc_longerWay), and no truck goes for the wounded or tows meanwhile,
// ten minutes per operation at most (AIC_fnc_spareTruck)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "RIDESFIRST";
// (with setting "walkFirst" nobody waits for a truck: t_walk_first)
private _c = [west, [["walkFirst", false], ["ridesForAttack", true], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false], ["transportMinDistance", 800]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _base = [0, -800] call AIC_T_at;
private _town = [0, 2600] call AIC_T_at;
private _obj = [_c, _town, "RidesTown", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";
(["B_Truck_01_transport_F", _base] call AIC_T_veh) params ["_truck", "_tg"];
private _far = [west, _base getPos [60, 90], 6] call AIC_T_squad;
private _near = [west, _town getPos [1400, 180], 6] call AIC_T_squad;
private _third = [west, _base getPos [90, 90], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c deleteAt "plan";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _tr = _tg call _fnc_rec;
private _fnc_due = { { if (count _x >= 5) then { _x set [0, time - 1]; }; } forEach (_c getOrDefault ["orderQueue", []]); _c deleteAt "transportPool"; [_c] call AIC_fnc_drainOrders; };
private _fnc_queued = { params ["_g"]; ((_c getOrDefault ["orderQueue", []]) findIf { count _x >= 5 && { (_x select 1) isEqualTo _g } && { (_x select 2) isEqualTo "ATTACK" } }) >= 0 };
[_id, (_tr getOrDefault ["transportOnly", false]) isEqualTo true && { ((leader _far) distance2D _town) > AIC_WAVE_DISTANCE },
    format ["setup: a truck, a squad with %1 m to go and one with %2 m", round ((leader _far) distance2D _town), round ((leader _near) distance2D _town)]] call AIC_T_check;

// --- on its way home -------------------------------------------------------------------------------
_tr set ["task", "RTB"];
private _found = [_c, _far, _town] call AIC_fnc_findTransport;
[_id, _found isEqualTo _tg, "a truck that drives home empty can be had"] call AIC_T_check;
private _rider = (units _third) select 5;
_rider moveInCargo _truck;
sleep 0.5;
_c deleteAt "transportPool";
_found = [_c, _far, _town] call AIC_fnc_findTransport;
[_id, isNull _found && { objectParent _rider isEqualTo _truck }, "not with somebody of another squad aboard"] call AIC_T_check;
moveOut _rider;
sleep 0.5;
(_c get "settings") set ["ridesForAttack", false];
_c deleteAt "transportPool";
_found = [_c, _far, _town] call AIC_fnc_findTransport;
[_id, isNull _found, "setting off: it drives home first"] call AIC_T_check;
(_c get "settings") set ["ridesForAttack", true];

// --- who rides --------------------------------------------------------------------------------------
// (the truck is out; the one with the short way was told first)
_tr set ["task", "TRANSPORT"];
private _queue = _c getOrDefault ["orderQueue", []];
{ _queue pushBack [time - 5 + _forEachIndex, _x, "ATTACK", _town, _oid, false, (_x call _fnc_rec) getOrDefault ["taskTime", -1], time - 5]; } forEach [_near, _far];
_c set ["orderQueue", _queue];
call _fnc_due;
private _nr = _near call _fnc_rec;
private _fr = _far call _fnc_rec;
[_id, [_far] call _fnc_queued && { [_near] call _fnc_queued } && { (_nr get "task") isNotEqualTo "ATTACK" }, format ["the far squad waits for the truck, the near one waits with it (tasks %1, %2)", _fr get "task", _nr get "task"]] call AIC_T_check;
// a car too small for the far squad is not kept for it, the truck is
(["B_MRAP_01_F", (getPosATL leader _near) getPos [150, 200]] call AIC_T_veh) params ["_jeep", "_jg"];
private _team = [west, (getPosATL leader _near) getPos [80, 200], 2] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _seats = [_jeep, _jg] call AIC_fnc_freeSeats;
[_c, _team, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, ((_team call _fnc_rec) get "task") isEqualTo "TRANSPORTED" && { ((_team call _fnc_rec) getOrDefault ["transport", grpNull]) isEqualTo _jg } && { _seats < 6 },
    format ["two men take a car with %1 seats although six wait for a vehicle (task %2)", _seats, (_team call _fnc_rec) get "task"]] call AIC_T_check;
_tr set ["task", "IDLE"];
_c deleteAt "transportPool";
[_c, _near, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, (_nr get "task") isNotEqualTo "TRANSPORTED" && { (_tr get "task") isEqualTo "IDLE" }, "the near squad leaves the truck to the far one, who can use it"] call AIC_T_check;
call _fnc_due;
[_id, (_fr get "task") isEqualTo "TRANSPORTED" && { (_fr getOrDefault ["transport", grpNull]) isEqualTo _tg }, format ["the truck is back: the far squad rides (task %1)", _fr get "task"]] call AIC_T_check;
[_id, (_nr get "task") isNotEqualTo "ATTACK" && { [_near] call _fnc_queued }, "the near one still waits: it would be there long before"] call AIC_T_check;
_nr set ["rideWait", [time - AIC_RIDES_LATER - 1, time, 1300, _oid, true]];
[_id, !([_c, _near, _town, _oid] call AIC_fnc_waitForRide), format ["%1 s at most", AIC_RIDES_LATER]] call AIC_T_check;
{ _x moveInCargo _truck } forEach units _far;
sleep 0.5;
call _fnc_due;
[_id, !isNull objectParent leader _far && { (_nr get "task") isEqualTo "ATTACK" } && { !([_near] call _fnc_queued) }, format ["the far squad is aboard: the near one sets out on foot (task %1)", _nr get "task"]] call AIC_T_check;

// a squad that only sets out later wants no vehicle: no helicopter leaves early for it (AIC_fnc_airHold)
private _heli = createVehicle ["B_Heli_Transport_01_F", [600, -600] call AIC_T_at, [], 0, "NONE"];
private _was = _c getOrDefault ["assaults", createHashMap];
(_c get "settings") set ["hHour", true];
_c set ["assaults", createHashMapFromArray [[_oid, createHashMapFromArray [["id", _oid], ["key", "rides"], ["state", "STAGE"], ["stage", _town getPos [500, 180]]]]]];
private _air = createHashMapFromArray [["group", _tg], ["transport", _far], ["dropPos", _town getPos [520, 180]]];
{ (_x call _fnc_rec) deleteAt "rideWait"; } forEach [_near, _far, _third, _team];
_c set ["operation", createHashMap];
_nr set ["rideWait", [time, time, 1300, _oid, true]];
private _stays = [_c, _air, _heli] call AIC_fnc_airHold;
private _wanted = [_c] call AIC_fnc_ridesWanted;
_nr set ["rideWait", [time, time, 1300, _oid, false]];
_air deleteAt "airCheck";
[_id, _stays && { !_wanted } && { !([_c, _air, _heli] call AIC_fnc_airHold) } && { [_c] call AIC_fnc_ridesWanted },
    format ["a helicopter keeps waiting for its hour while a squad sets out later (%1), not while one waits for a ride", _stays]] call AIC_T_check;
_nr deleteAt "rideWait";
_c set ["assaults", _was];
(_c get "settings") set ["hHour", false];
deleteVehicle _heli;

// --- errands ----------------------------------------------------------------------------------------
(["B_Truck_01_transport_F", _base getPos [40, 200]] call AIC_T_veh) params ["_truck2", "_tg2"];
(["B_Truck_01_transport_F", _base getPos [70, 200]] call AIC_T_veh) params ["", "_tg3"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ (_x call _fnc_rec) set ["task", "IDLE"]; } forEach [_tg2, _tg3];
{ (_x call _fnc_rec) deleteAt "rideWait"; } forEach [_near, _far, _third];
private _fnc_errand = { params [["_urgent", false]]; ([_c, _base, 3000, "", 0, _urgent] call AIC_fnc_errandTruck) isNotEqualTo [] };
_c deleteAt "ridesNeed";
_c set ["operation", createHashMap];
[_id, [] call _fnc_errand, "no attack is coming: a truck can go on an errand"] call AIC_T_check;
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _oid], ["next", _oid]]];
[_id, !([] call _fnc_errand) && { [true] call _fnc_errand }, "the next aim is known: only for a man who would die"] call AIC_T_check;
[_id, !([_c] call AIC_fnc_ridesWanted) && { [_c, true] call AIC_fnc_ridesWanted }, "remnants still get a vehicle until it leaves"] call AIC_T_check;
_c set ["operation", createHashMapFromArray [["n", 2], ["main", _oid], ["gather", time]]];
private _since = (_c get "ridesNeed") select 1;
sleep 1;
[_id, !([] call _fnc_errand) && { ((_c get "ridesNeed") select 1) isEqualTo _since }, "it gathers: the time runs on from when it was known"] call AIC_T_check;
(_c get "ridesNeed") set [1, time - AIC_RIDES_HOLD - 1];
[_id, [] call _fnc_errand, "after ten minutes one truck may go"] call AIC_T_check;
[_c, _tg2 call _fnc_rec, "EVAC", _base getPos [900, 180], 60] call AIC_fnc_errandStart;
[_id, ((_tg2 call _fnc_rec) get "task") isEqualTo "SUPPLY" && { !([] call _fnc_errand) }, "but one at a time"] call AIC_T_check;
_c set ["operation", createHashMapFromArray [["n", 3], ["main", _oid], ["left", time - AIC_NEXT_RIDES - 1]]];
[_id, [] call _fnc_errand, "the attack is on its way and nobody waits: they are free again"] call AIC_T_check;

// --- towing -----------------------------------------------------------------------------------------
private _home = [_c, _base, "RidesBase", 300, 3, "BASE", true, 0] call AIC_fnc_addObjective;
_home set ["owner", west];
(["B_MRAP_01_F", _base getPos [900, 270]] call AIC_T_veh) params ["_car"];
(["B_MRAP_01_F", _base getPos [900, 280]] call AIC_T_veh) params ["_car2"];
(_tg2 call _fnc_rec) deleteAt "errand";
{ (_x call _fnc_rec) set ["task", "IDLE"]; } forEach [_tg2, _tg3];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle;
{
    private _v = _x;
    { if ("wheel" in toLowerANSI _x) then { _v setHitPointDamage [_x, 1]; }; } forEach ((getAllHitPointsDamage _v) param [0, []]);
    _v setHitPointDamage ["HitEngine", 0.95];
} forEach [_car, _car2];
sleep 1;
private _fnc_tows = { { _x isEqualType createHashMap && { "tow" in _x } } count (values _gd) };
_c set ["operation", createHashMapFromArray [["n", 4], ["main", _oid], ["gather", time]]];
[_c] call AIC_fnc_towCycle;
private _none = call _fnc_tows;
(_c get "ridesNeed") set [1, time - AIC_RIDES_HOLD - 1];
[_c] call AIC_fnc_towCycle;
private _one = call _fnc_tows;
_c set ["operation", createHashMap];
[_c] call AIC_fnc_towCycle;
[_id, !canMove _car && { !canMove _car2 } && { _none == 0 } && { _one == 1 } && { (call _fnc_tows) == 2 },
    format ["two broken cars: none is towed while the attack gathers (%1), after ten minutes one (%2), then both (%3)", _none, _one, call _fnc_tows]] call AIC_T_check;

// A tow belongs to the truck that was sent. Its driver takes another one away from the base.
private _towRec = _tg2 call _fnc_rec;
private _job = _towRec getOrDefault ["tow", createHashMap];
private _broken = _job getOrDefault ["veh", objNull];
private _crewRec = (group ((_job getOrDefault ["men", []]) param [0, objNull])) call _fnc_rec;
private _other = createVehicle ["B_Truck_01_transport_F", _base getPos [750, 90], [], 0, "NONE"];
private _driver = driver _truck2;
unassignVehicle _driver;
moveOut _driver;
_driver moveInDriver _other;
[_id, (_job getOrDefault ["tower", objNull]) isEqualTo _truck2 && { (_crewRec getOrDefault ["task", ""]) isEqualTo "TOW" }
    && { (driver _other) isEqualTo _driver } && { (leader _tg2) isEqualTo _driver }, "the leader now drives another truck during a tow"] call AIC_T_check;
[_c] call AIC_fnc_towCycle;
[_id, !("tow" in _towRec) && { (_towRec get "task") isEqualTo "IDLE" } && { (call _fnc_tows) == 1 }
    && { !((hashValue _broken) in (_c get "tows")) } && { isNull (_broken getVariable ["AIC_towBy", grpNull]) }
    && { (_crewRec getOrDefault ["task", ""]) isNotEqualTo "TOW" },
    format ["only the original tow ends, freeing the crew without sending the replacement truck out or home (task %1, tows %2)", _towRec get "task", call _fnc_tows]] call AIC_T_check;
