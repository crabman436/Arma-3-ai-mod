// attack waves by the transport there is (AIC_fnc_waitForRide): the only
// truck is out, two squads 3.4 km from their objective are ordered to attack.
// One waits for the truck (its order goes back into the queue), the other
// sets off on foot; once the truck is home the one that waited rides. A squad
// that has waited long enough walks
#include "\z\aic\addons\main\script_component.hpp"
private _id = "WAVES";
// (with setting "walkFirst" nobody waits: t_walk_first)
private _c = [west, [["walkFirst", false], ["useParadrop", false], ["useAirlift", false], ["transportMinDistance", 1000]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _base = [0, -800] call AIC_T_at;
private _town = [0, 2600] call AIC_T_at;
private _obj = [_c, _town, "WaveTown", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";
private _truck = (["B_Truck_01_transport_F", _base] call AIC_T_veh) select 0;
private _squads = [];
{ _squads pushBack ([west, _base getPos [60 + 25 * _x, 90], 6] call AIC_T_squad); } forEach [0, 1, 2];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c deleteAt "plan";
private _tg = group (driver _truck);
private _tr = _gd getOrDefault [hashValue _tg, createHashMap];
private _recs = _squads apply { _gd get hashValue _x };
[_id, count _tr > 0 && { (_tr get "type") in ["MOTOR", "MECH"] } && { ((leader (_squads select 0)) distance2D _town) > AIC_WAVE_DISTANCE }, format ["setup: a truck (%1), the town %2 m away", _tr getOrDefault ["type", ""], round ((leader (_squads select 0)) distance2D _town)]] call AIC_T_check;
private _fnc_queued = { params ["_g"]; ((_c getOrDefault ["orderQueue", []]) findIf { count _x >= 5 && { (_x select 1) isEqualTo _g } && { (_x select 2) isEqualTo "ATTACK" } }) >= 0 };

// the truck is on its way home from another ride
_tr set ["task", "RTB"];
[_c, _squads select 0, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, ((_recs select 0) get "task") isNotEqualTo "ATTACK" && { [_squads select 0] call _fnc_queued }, format ["the first squad waits for the truck (task %1), its order is queued", (_recs select 0) get "task"]] call AIC_T_check;
[_c, _squads select 1, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, ((_recs select 1) get "task") isEqualTo "ATTACK" && { !([_squads select 1] call _fnc_queued) }, format ["the second walks: one squad per vehicle (task %1)", (_recs select 1) get "task"]] call AIC_T_check;

// asked again while the truck is still out: waits on, since the same time
private _since = ((_recs select 0) getOrDefault ["rideWait", [-1]]) select 0;
{ if (count _x >= 5) then { _x set [0, time - 1]; }; } forEach (_c get "orderQueue");
_c deleteAt "ordersOut";
private _parked = [_c, _squads select 0, true] call AIC_fnc_setGroupSim;
[_c] call AIC_fnc_drainOrders;
[_id, _parked && { dynamicSimulationEnabled (_squads select 0) }, "a parked squad is not woken as long as it only waits"] call AIC_T_check;
[_id, !(_oid in (_c getOrDefault ["ordersOut", createHashMap])), "an order that only waits is not reported as issued"] call AIC_T_check;
[_id, [_squads select 0] call _fnc_queued && { (((_recs select 0) getOrDefault ["rideWait", [-2]]) select 0) isEqualTo _since }, "asked again, it waits on"] call AIC_T_check;

// the truck is home
_tr set ["task", "IDLE"];
{ if (count _x >= 5) then { _x set [0, time - 1]; }; } forEach (_c get "orderQueue");
_c deleteAt "transportPool";
[_c] call AIC_fnc_drainOrders;
[_id, ((_recs select 0) get "task") isEqualTo "TRANSPORTED" && { ((_recs select 0) getOrDefault ["transport", grpNull]) isEqualTo _tg }, format ["the truck is back: it rides (task %1)", (_recs select 0) get "task"]] call AIC_T_check;
[_id, !("rideWait" in (_recs select 0)) && { !dynamicSimulationEnabled (_squads select 0) }, "it waits no more and is awake"] call AIC_T_check;

// too long: on foot (the truck is out again, on that ride: with the first
// squad aboard and on its way, nobody can join it any more)
(_recs select 0) set ["transportPhase", "RIDE"];
{ _x moveInCargo _truck; } forEach units (_squads select 0);
(_recs select 2) set ["rideWait", [time - AIC_WAVE_WAIT_PER_KM * 4, time]];
[_c, _squads select 2, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, ((_recs select 2) get "task") isEqualTo "ATTACK", format ["a squad that waited long enough walks (task %1)", (_recs select 2) get "task"]] call AIC_T_check;

// an armed carrier goes in with the squad it carries: nobody waits for it, only for one on its way home
{ deleteVehicle _x; } forEach ((units (_squads select 0)) + (crew _truck) + [_truck]);
private _ag = group (driver ((["B_APC_Wheeled_01_cannon_F", _base getPos [60, 270]] call AIC_T_veh) select 0));
private _more = [0, 1] apply { [west, _base getPos [140 + 25 * _x, 90], 6] call AIC_T_squad };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _ar = _gd getOrDefault [hashValue _ag, createHashMap];
private _mr = _more apply { _gd get hashValue _x };
_ar set ["task", "TRANSPORT"];
[_c, _more select 0, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, (_ar getOrDefault ["type", ""]) isEqualTo "MECH" && { ((_mr select 0) get "task") isEqualTo "ATTACK" } && { !([_more select 0] call _fnc_queued) }, format ["an APC carries another squad: nobody waits for it (task %1)", (_mr select 0) get "task"]] call AIC_T_check;
_ar set ["task", "RTB"];
[_c, _more select 1, "ATTACK", _town, _oid] call AIC_fnc_issueOrder;
[_id, ((_mr select 1) get "task") isNotEqualTo "ATTACK" && { [_more select 1] call _fnc_queued }, format ["it is on its way home: a squad waits for it (task %1)", (_mr select 1) get "task"]] call AIC_T_check;
