// a squad leader asks for a truck with ammunition and for a ride (AIC_fnc_playerTruck,
// AIC_fnc_playerTruckWatch). No player on the test server: an AI squad nobody commands stands in for him
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PTRUCK";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false]]] call AIC_T_cmd;
private _hqPos = ([_c, AIC_BASE_ID] call AIC_fnc_getObjective) get "pos";
private _at = _hqPos getPos [500, 90];
private _squad = [west, _at, 4] call AIC_T_squad;
_squad setVariable ["AIC_exclude", true];
(["B_Truck_01_ammo_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["_ammo", "_ammoG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _lead = leader _squad;
private _to = _at getPos [600, 90];
private _fnc_rec = { (_c get "groupData") getOrDefault [hashValue _this, createHashMap] };
private _fnc_kind = { ((_this call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] };

[_id, (["AIC_TruckAmmo", "AIC_TruckMedic", "AIC_TruckRide"] findIf { private _e = configFile >> "CfgCommunicationMenu" >> _x; !isClass _e || { !fileExists getText (_e >> "icon") } }) < 0, "the three menu entries are there, with their pictures"] call AIC_T_check;
[_id, ((_ammoG call _fnc_rec) getOrDefault ["transportOnly", false]) isEqualTo true, "setup: the truck is under command"] call AIC_T_check;
private _why = [(units _squad) select 1, _to, "AMMO"] call AIC_fnc_playerTruck;
[_id, "leader" in _why, format ["not the leader: %1", _why]] call AIC_T_check;
_why = [_lead, _at getPos [50, 0], "RIDE"] call AIC_fnc_playerTruck;
[_id, "nearly" in _why, format ["50 m: %1", _why]] call AIC_T_check;

// --- ammunition
_why = [_lead, _at, "AMMO"] call AIC_fnc_playerTruck;
[_id, _why isEqualTo "" && { (_ammoG call _fnc_kind) isEqualTo "PLAYER" }, format ["the ammunition truck sets out (%1)", _why]] call AIC_T_check;
_why = [_lead, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, "already" in _why, format ["a second one meanwhile: %1", _why]] call AIC_T_check;
private _mag = (primaryWeaponMagazine _lead) param [0, "-"];
private _fnc_load = { private _i = ((getMagazineCargo _ammo) select 0) findIf { _x == _mag }; if (_i < 0) then { 0 } else { ((getMagazineCargo _ammo) select 1) select _i } };
private _before = call _fnc_load;
private _t = time;
waitUntil { sleep 2; (call _fnc_load) > _before || { time - _t > 150 } };
[_id, (call _fnc_load) >= _before + 4 * AIC_PLAYER_MAGS && { (_ammo distance2D _lead) < 150 }, format ["%1 magazines more in its load after %2 s, %3 m from the squad", (call _fnc_load) - _before, round (time - _t), round (_ammo distance2D _lead)]] call AIC_T_check;
_t = time;
waitUntil { sleep 2; isNull (_squad getVariable ["AIC_truck", objNull]) || { time - _t > AIC_PLAYER_TRUCK_WAIT + 30 } };
[_id, (_ammoG call _fnc_kind) isEqualTo "", format ["it leaves after %1 s", round (time - _t)]] call AIC_T_check;

// --- a ride
(["B_Truck_01_transport_F", _hqPos vectorAdd [60, 30, 0]] call AIC_T_veh) params ["_bus", "_busG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_bus lock 2;
_why = [_lead, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, "is free" in _why, format ["the only truck is locked: %1", _why]] call AIC_T_check;
_bus lock 0;
_why = [_lead, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, _why isEqualTo "" && { (_squad getVariable ["AIC_truck", objNull]) isEqualTo _bus }, format ["the truck with seats sets out (%1)", _why]] call AIC_T_check;
_t = time;
waitUntil { sleep 1; "at" in ((_busG call _fnc_rec) getOrDefault ["errand", createHashMap]) || { time - _t > 150 } };
[_id, (_bus distance2D _lead) < 150, format ["it is with the squad after %1 s, %2 m away", round (time - _t), round (_bus distance2D _lead)]] call AIC_T_check;
{ _x moveInCargo _bus; } forEach (units _squad);
_t = time;
waitUntil { sleep 1; (_bus distance2D _to) < AIC_PLAYER_TRUCK_NEAR || { time - _t > 180 } };
[_id, (_bus distance2D _to) < AIC_PLAYER_TRUCK_NEAR && { ((units _squad) findIf { (objectParent _x) isNotEqualTo _bus }) < 0 }, format ["all four are at the place after %1 s (%2 m)", round (time - _t), round (_bus distance2D _to)]] call AIC_T_check;
sleep 25;
{ moveOut _x; } forEach (units _squad);
sleep 5;
[_id, (_busG call _fnc_kind) isEqualTo "" && { isNull (_squad getVariable ["AIC_truck", objNull]) }, "they are out: it drives home"] call AIC_T_check;

// --- medical help: the ammunition truck is out of the way, the one with seats comes
_ammo setFuel 0;
_t = time;
// (it is free again once the commander has seen that it is home)
waitUntil { sleep 2; [_c] call AIC_fnc_monitorOrders; (((_busG call _fnc_rec) getOrDefault ["task", ""]) in ["IDLE", "DEFEND"] && { speed _bus < 3 }) || { time - _t > 200 } };
[_id, ((_busG call _fnc_rec) getOrDefault ["task", ""]) in ["IDLE", "DEFEND"], format ["setup: the truck is home after %1 s (%2)", round (time - _t), (_busG call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
clearItemCargoGlobal _bus; // (the game's own first aid kits: those of the commander are counted)
private _man = (units _squad) select 2;
_man setDamage 0.5;
_why = [_lead, getPosATL _lead, "MEDIC"] call AIC_fnc_playerTruck;
[_id, _why isEqualTo "" && { (_squad getVariable ["AIC_truck", objNull]) isEqualTo _bus }, format ["the medical truck sets out (%1)", _why]] call AIC_T_check;
_t = time;
waitUntil { sleep 1; "FirstAidKit" in ((getItemCargo _bus) select 0) || { time - _t > 150 } };
{ _x setPosATL ((getPosATL _bus) vectorAdd [6 + _forEachIndex, 6, 0]); } forEach (units _squad);
_t = time;
waitUntil { sleep 1; damage _man < 0.05 || { time - _t > 40 } };
(getItemCargo _bus) params ["_names", "_numbers"];
[_id, damage _man < 0.05 && { (_numbers param [_names find "FirstAidKit", 0]) >= 4 * AIC_PLAYER_KITS }, format ["the hurt man is well after %1 s, in its load: %2", round (time - _t), getItemCargo _bus]] call AIC_T_check;
_t = time;
waitUntil { sleep 2; isNull (_squad getVariable ["AIC_truck", objNull]) || { time - _t > AIC_PLAYER_TRUCK_WAIT + 30 } };
[_id, (_busG call _fnc_kind) isEqualTo "", format ["it leaves after %1 s", round (time - _t)]] call AIC_T_check;

[_c, "playerTrucks", false] call AIC_fnc_setSetting;
_why = [_lead, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, "nobody" in _why, format ["switched off: %1", _why]] call AIC_T_check;
{ deleteVehicle _x; } forEach ((units _squad) + (units _ammoG) + (units _busG) + [_ammo, _bus]);
[west] call AIC_fnc_removeCommander;
