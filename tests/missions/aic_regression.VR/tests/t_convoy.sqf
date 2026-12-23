// limited supplies (AIC_fnc_baseStock, AIC_fnc_convoyCycle): a base that runs low gets a convoy
// from the main base, not along a road with enemies near it; trucks and replacements draw on the
// store; what a lost truck carried is lost
#include "\z\aic\addons\main\script_component.hpp"

private _id = "CONVOY";
private _c = [west, [
    ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["manageGarrisons", true], ["supplyPoints", false]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", west];
    _o set ["isBase", true];
    _o
};
private _front = ["CoFront", [1400, 0]] call _fnc_obj;
private _fid = _front get "id";
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
private _trucks = [0, 1] apply { ["B_Truck_01_transport_F", _hqPos vectorAdd [30 + 15 * _x, 30, 0]] call AIC_T_veh };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_has = { params ["_o", "_w"]; [_c, _o, _w, 0] call AIC_fnc_baseStock };

// --- what they start with -------------------------------------------------------------------
private _n = [_c] call AIC_fnc_convoyCycle;
[_id, (_c getOrDefault ["mainBase", ""]) == AIC_BASE_ID && { ([_hq, "fuel"] call _fnc_has) > (2 * ([_front, "fuel"] call _fnc_has)) } && { _n == 0 },
    format ["the HQ base is the main base with more in store (%1 against %2 fillings of fuel), nobody lacks anything", ([_hq, "fuel"] call _fnc_has) toFixed 1, ([_front, "fuel"] call _fnc_has) toFixed 1]] call AIC_T_check;

// --- a cut road -------------------------------------------------------------------------------
(_front get "stock") set ["fuel", 0.5];
(_front get "stock") set ["ammo", 1];
private _foe = [east, [700, 200] call AIC_T_at, 4] call AIC_T_squad;
{ _x disableAI "ALL" } forEach (units _foe);
private _fnc_enemy = { _c set ["knownEnemies", _this]; _c set ["threatGridTime", -1]; _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1]; };
[createHashMapFromArray [["group", _foe], ["pos", [700, 200] call AIC_T_at], ["power", 4], ["lastSeen", time], ["type", "INF"], ["err", 0]]] call _fnc_enemy;
// (the engine is asked for the road first, that takes seconds)
[_c] call AIC_fnc_convoyCycle;
private _asked = time;
waitUntil { sleep 1; scriptDone (_c getOrDefault ["lineJob", scriptNull]) || { time - _asked > 60 } };
_n = [_c] call AIC_fnc_convoyCycle;
[_id, _n == 0 && { _fid in (_c getOrDefault ["roadsCut", createHashMap]) } && { (_c get "shortOf") getOrDefault [_fid, []] isEqualTo ["fuel"] }, format ["enemies by the road: no convoy, and the base is short of %1 (the road was known after %2 s)", (_c get "shortOf") getOrDefault [_fid, []], round (time - _asked)]] call AIC_T_check;

// --- it leaves, arrives and unloads -----------------------------------------------------------
[] call _fnc_enemy;
{ deleteVehicle _x } forEach (units _foe);
private _before = [_hq, "fuel"] call _fnc_has;
_n = [_c] call AIC_fnc_convoyCycle;
private _on = _trucks select { count (((_x select 1) call _fnc_rec) getOrDefault ["errand", createHashMap]) > 0 };
private _load = if (_on isEqualTo []) then { createHashMap } else { ((((_on select 0) select 1) call _fnc_rec) get "errand") get "load" };
[_id, _n == 1 && { count _on == 1 } && { (_load getOrDefault ["fuel", 0]) > 0 } && { (_load getOrDefault ["ammo", 0]) > 0 } && { !("repair" in _load) } && { ([_hq, "fuel"] call _fnc_has) < _before },
    format ["one truck leaves with %1, out of the HQ's store", _load]] call AIC_T_check;
[_id, ([_c] call AIC_fnc_convoyCycle) == 1, "no second one while it is on its way"] call AIC_T_check;
private _t = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_convoyCycle;
    [_c] call AIC_fnc_supplyCycle;
    ([_front, "fuel"] call _fnc_has) > 4 || { time - _t > 300 }
};
[_id, ([_front, "fuel"] call _fnc_has) > 4 && { ([_front, "ammo"] call _fnc_has) > 4 }, format ["it is there and unloaded after %1 s: %2 fillings of fuel, %3 of ammunition", round (time - _t), ([_front, "fuel"] call _fnc_has) toFixed 1, ([_front, "ammo"] call _fnc_has) toFixed 1]] call AIC_T_check;
private _task = if (_on isEqualTo []) then { "" } else { (((_on select 0) select 1) call _fnc_rec) getOrDefault ["task", ""] };
[_id, _task == "RTB", format ["the truck drives home (%1)", _task]] call AIC_T_check;

// --- a lost truck ---------------------------------------------------------------------------------
(_front get "stock") set ["repair", 0];
[_c] call AIC_fnc_convoyCycle;
_on = _trucks select { count (((_x select 1) call _fnc_rec) getOrDefault ["errand", createHashMap]) > 0 };
if (_on isNotEqualTo []) then { ((_on select 0) select 0) setDamage 1; };
sleep 1;
[_c] call AIC_fnc_convoyCycle;
[_id, _on isNotEqualTo [] && { ([_front, "repair"] call _fnc_has) == 0 } && { ((_c getOrDefault ["convoyLost", []]) param [1, ""]) == _fid }, "a truck that is destroyed is lost with its load"] call AIC_T_check;

// --- a supply truck fills up from the store, as far as it goes ---------------------------------------
(["B_Truck_01_fuel_F", (_front get "pos") vectorAdd [20, 20, 0]] call AIC_T_veh) params ["_fuel", "_fg"];
_fuel setFuelCargo 0;
(_front get "stock") set ["fuel", 0.6];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_fg call _fnc_rec) set ["home", _fid];
[_c] call AIC_fnc_supplyCycle;
sleep 0.5;
[_id, abs ((getFuelCargo _fuel) - 0.6) < 0.05 && { ([_front, "fuel"] call _fnc_has) < 0.05 }, format ["the fuel truck gets the last %1 filling, the store is empty (%2)", (getFuelCargo _fuel) toFixed 2, ([_front, "fuel"] call _fnc_has) toFixed 2]] call AIC_T_check;

// --- replacements ---------------------------------------------------------------------------------------
private _squad = [west, (_front get "pos") vectorAdd [-40, 0, 0], 8] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
{ deleteVehicle _x } forEach ((units _squad) select [2, 6]);
sleep 0.5;
[_c] call AIC_fnc_updateGroups;
(_front get "stock") set ["men", 3.4];
private _made = [_c, _squad, _fid] call AIC_fnc_refillGroup;
[_id, _made == 3 && { ([_front, "men"] call _fnc_has) < 1 }, format ["six men missing, three in store: %1 join", _made]] call AIC_T_check;

// --- a truck with enemies near it is not sent -------------------------------------------------------------
private _fnc_truck = {
    // a new truck at the main base (the others are lost or on their way home)
    private _vg = ["B_Truck_01_transport_F", _hqPos vectorAdd [30, 60, 0]] call AIC_T_veh;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    _vg
};
private _fnc_errand = { (_this call _fnc_rec) getOrDefault ["errand", createHashMap] };
(call _fnc_truck) params ["_t3", "_g3"];
[createHashMapFromArray [["group", grpNull], ["pos", _t3 getPos [300, 0]], ["power", 4], ["lastSeen", time], ["type", "INF"], ["err", 0]]] call _fnc_enemy;
private _near = [_c, _hqPos, 1500] call AIC_fnc_errandTruck;
[] call _fnc_enemy;
private _clear = [_c, _hqPos, 1500] call AIC_fnc_errandTruck;
[_id, _near isEqualTo [] && { (_clear param [1, objNull]) isEqualTo _t3 }, format ["enemies 300 m from the truck: %1 truck(s) to send, without them %2", count _near min 1, count _clear min 1]] call AIC_T_check;

// --- a truck that is lost with its crew --------------------------------------------------------------------
(_front get "stock") set ["fuel", 0];
_c deleteAt "convoyLost";
[_c] call AIC_fnc_convoyCycle;
private _sent = count (_g3 call _fnc_errand) > 0;
_t3 setDamage 1;
{ _x setDamage 1 } forEach (units _g3);
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_front get "stock") set ["fuel", 10];
[_c] call AIC_fnc_convoyCycle;
[_id, _sent && { count (_g3 call _fnc_rec) == 0 } && { ((_c getOrDefault ["convoyLost", []]) param [1, ""]) == _fid }, format ["a truck destroyed with its crew: the convoy is reported lost (%1)", _c getOrDefault ["convoyLost", []]]] call AIC_T_check;

// --- a truck that somebody else commands now is not lost ---------------------------------------------------------
(call _fnc_truck) params ["_t6", "_g6"];
(_front get "stock") set ["fuel", 0];
[_c] call AIC_fnc_convoyCycle;
_sent = count (_g6 call _fnc_errand) > 0;
_c deleteAt "convoyLost";
_g6 setVariable ["AIC_exclude", true, true];
[_c] call AIC_fnc_registerGroups;
(_front get "stock") set ["fuel", 10];
[_c] call AIC_fnc_convoyCycle;
[_id, _sent && { count (_g6 call _fnc_rec) == 0 } && { !("convoyLost" in _c) }, format ["a truck taken out of command on its way is not reported as destroyed (%1)", _c getOrDefault ["convoyLost", []]]] call AIC_T_check;
{ deleteVehicle _x } forEach ((units _g6) + [_t6]);

// --- the main base falls while a convoy is under way ---------------------------------------------------------
(call _fnc_truck) params ["_t4", "_g4"];
(_front get "stock") set ["fuel", 0];
[_c] call AIC_fnc_convoyCycle;
_sent = count (_g4 call _fnc_errand) > 0;
_hq set ["owner", east];
_t4 setVehiclePosition [(_front get "pos") getPos [60, 90], [], 0, "NONE"];
if (_sent) then { (_g4 call _fnc_errand) set ["at", time - 2 * AIC_CONVOY_UNLOAD] };
[_c] call AIC_fnc_convoyCycle;
private _goes = (_g4 call _fnc_rec) getOrDefault ["taskPos", []];
[_id, _sent && { count (_g4 call _fnc_errand) == 0 } && { !(((_g4 call _fnc_rec) get "task") == "RTB" && { (_goes distance2D _hqPos) < 300 }) }, format ["the base it came from is lost: the truck does not drive back there (%1)", (_g4 call _fnc_rec) getOrDefault ["task", "-"]]] call AIC_T_check;

// --- and then every base ----------------------------------------------------------------------------------------
_hq set ["owner", west];
_c set ["mainBase", AIC_BASE_ID];
(call _fnc_truck) params ["_t5", "_g5"];
(_front get "stock") set ["fuel", 0];
[_c] call AIC_fnc_convoyCycle;
_sent = count (_g5 call _fnc_errand) > 0;
{ _x set ["owner", east] } forEach [_hq, _front];
[_c] call AIC_fnc_convoyCycle;
[_id, _sent && { count (_g5 call _fnc_errand) == 0 } && { ((_g5 call _fnc_rec) getOrDefault ["task", ""]) != "SUPPLY" }, format ["no base left: the convoy does not drive on (%1)", (_g5 call _fnc_rec) getOrDefault ["task", "-"]]] call AIC_T_check;
{ _x set ["owner", west] } forEach [_hq, _front];

// --- away for supplies: still on its way back to its town ----------------------------------------------------------
private _sr = _squad call _fnc_rec;
[_c] call AIC_fnc_updateGroups;
_sr set ["home", _fid];
private _in = ["RTB", "RESUPPLY", "TOW"] apply { _sr set ["task", _x]; (([_c] call AIC_fnc_garrisonStatus) getOrDefault [_fid, createHashMap]) getOrDefault ["incoming", 0] };
_sr set ["task", "IDLE"];
[_id, (_in select 0) > 0 && { (_in select 1) == (_in select 0) } && { (_in select 2) == (_in select 0) }, format ["a garrison group away for supplies or towed counts as coming, like one that returns (%1)", _in]] call AIC_T_check;

// --- off ---------------------------------------------------------------------------------------------------
(_c get "settings") set ["limitedSupplies", false];
[_id, ([_c, _front, "fuel", 1] call AIC_fnc_baseStock) == 1 && { ([_c] call AIC_fnc_convoyCycle) == 0 }, "setting off: everything there, no convoys"] call AIC_T_check;
