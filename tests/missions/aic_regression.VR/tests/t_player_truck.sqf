// squad leaders ask for a truck with ammunition, for a ride and for medical help (AIC_fnc_playerTruck,
// AIC_fnc_playerTruckWatch), three squads at the same time: each drive takes minutes. No player on the test
// server: AI squads nobody commands stand in for them
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PTRUCK";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false]]] call AIC_T_cmd;
private _hqPos = ([_c, AIC_BASE_ID] call AIC_fnc_getObjective) get "pos";
private _squads = [90, 180, 270] apply {
    private _g = [west, _hqPos getPos [500, _x], 4] call AIC_T_squad;
    _g setVariable ["AIC_exclude", true];
    _g
};
_squads params ["_a", "_b", "_m"];
(["B_Truck_01_ammo_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["_ammo", "_ammoG"];
(["B_Truck_01_transport_F", _hqPos vectorAdd [60, 30, 0]] call AIC_T_veh) params ["_bus1", "_bus1G"];
(["B_Truck_01_transport_F", _hqPos vectorAdd [90, 30, 0]] call AIC_T_veh) params ["_bus2", "_bus2G"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { (_c get "groupData") getOrDefault [hashValue _this, createHashMap] };
private _fnc_kind = { ((_this call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] };
private _fnc_truck = { _this getVariable ["AIC_truck", objNull] };
private _to = _hqPos getPos [1100, 180];

[_id, (["AIC_TruckAmmo", "AIC_TruckMedic", "AIC_TruckRide"] findIf { private _e = configFile >> "CfgCommunicationMenu" >> _x; !isClass _e || { !fileExists getText (_e >> "icon") } }) < 0, "the three menu entries are there, with their pictures"] call AIC_T_check;
[_id, ([_ammoG, _bus1G, _bus2G] findIf { ((_x call _fnc_rec) getOrDefault ["transportOnly", false]) isNotEqualTo true }) < 0, "setup: the trucks are under command"] call AIC_T_check;
private _why = [(units _a) select 1, _to, "AMMO"] call AIC_fnc_playerTruck;
[_id, "leader" in _why, format ["not the leader: %1", _why]] call AIC_T_check;
_why = [leader _b, (getPosATL (leader _b)) getPos [50, 0], "RIDE"] call AIC_fnc_playerTruck;
[_id, "nearly" in _why, format ["50 m: %1", _why]] call AIC_T_check;
{ _x lock 2; } forEach [_bus1, _bus2];
_why = [leader _b, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, "is free" in _why, format ["the trucks with seats are locked: %1", _why]] call AIC_T_check;
{ _x lock 0; clearItemCargoGlobal _x; } forEach [_bus1, _bus2]; // (the game's own first aid kits: those of the commander are counted)

// --- all three ask
private _mag = (primaryWeaponMagazine (leader _a)) param [0, "-"];
private _fnc_load = { private _i = ((getMagazineCargo _ammo) select 0) findIf { _x == _mag }; if (_i < 0) then { 0 } else { ((getMagazineCargo _ammo) select 1) select _i } };
private _before = call _fnc_load;
_why = [leader _a, getPosATL (leader _a), "AMMO"] call AIC_fnc_playerTruck;
[_id, _why isEqualTo "" && { (_a call _fnc_truck) isEqualTo _ammo } && { (_ammoG call _fnc_kind) isEqualTo "PLAYER" }, format ["the ammunition truck sets out (%1)", _why]] call AIC_T_check;
_why = [leader _a, _to, "RIDE"] call AIC_fnc_playerTruck;
[_id, "already" in _why, format ["a second one meanwhile: %1", _why]] call AIC_T_check;
_why = [leader _b, _to, "RIDE"] call AIC_fnc_playerTruck;
private _bus = _b call _fnc_truck;
[_id, _why isEqualTo "" && { _bus in [_bus1, _bus2] }, format ["a truck with seats sets out (%1)", _why]] call AIC_T_check;
private _man = (units _m) select 2;
_man setDamage 0.5;
_why = [leader _m, getPosATL (leader _m), "MEDIC"] call AIC_fnc_playerTruck;
private _med = _m call _fnc_truck;
[_id, _why isEqualTo "" && { _med in ([_bus1, _bus2] - [_bus]) }, format ["the medical truck sets out, not the one of the ride (%1)", _why]] call AIC_T_check;

// --- ammunition
private _partA = [_id, _c, _a, _ammo, _ammoG, _mag, _before, _fnc_load, _fnc_rec, _fnc_kind, _fnc_truck] spawn {
    params ["_id", "_c", "_a", "_ammo", "_ammoG", "_mag", "_before", "_fnc_load", "_fnc_rec", "_fnc_kind", "_fnc_truck"];
    private _t = time;
    waitUntil { sleep 2; (call _fnc_load) > _before || { time - _t > 200 } };
    [_id, (call _fnc_load) >= _before + 4 * AIC_PLAYER_MAGS && { (_ammo distance2D (leader _a)) < 150 }, format ["%1 magazines more in its load after %2 s, %3 m from the squad", (call _fnc_load) - _before, round (time - _t), round (_ammo distance2D (leader _a))]] call AIC_T_check;
    _t = time;
    waitUntil { sleep 2; isNull (_a call _fnc_truck) || { time - _t > AIC_PLAYER_TRUCK_WAIT + 30 } };
    sleep 1; // (the errand ends just after)
    [_id, (_ammoG call _fnc_kind) isEqualTo "", format ["the ammunition truck leaves after %1 s", round (time - _t)]] call AIC_T_check;
};

// --- a ride
private _partB = [_id, _c, _b, _bus, group (driver _bus), _to, _fnc_rec, _fnc_kind, _fnc_truck] spawn {
    params ["_id", "_c", "_b", "_bus", "_busG", "_to", "_fnc_rec", "_fnc_kind", "_fnc_truck"];
    private _t = time;
    waitUntil { sleep 1; "at" in ((_busG call _fnc_rec) getOrDefault ["errand", createHashMap]) || { time - _t > 200 } };
    [_id, (_bus distance2D (leader _b)) < 150, format ["the ride is with the squad after %1 s, %2 m away", round (time - _t), round (_bus distance2D (leader _b))]] call AIC_T_check;
    { _x moveInCargo _bus; } forEach (units _b);
    _t = time;
    waitUntil { sleep 1; (_bus distance2D _to) < AIC_PLAYER_TRUCK_NEAR || { time - _t > 200 } };
    [_id, (_bus distance2D _to) < AIC_PLAYER_TRUCK_NEAR && { ((units _b) findIf { (objectParent _x) isNotEqualTo _bus }) < 0 }, format ["all four are at the place after %1 s (%2 m)", round (time - _t), round (_bus distance2D _to)]] call AIC_T_check;
    sleep 25;
    { moveOut _x; } forEach (units _b);
    _t = time;
    waitUntil { sleep 1; isNull (_b call _fnc_truck) || { time - _t > 20 } };
    sleep 1;
    [_id, (_busG call _fnc_kind) isEqualTo "" && { isNull (_b call _fnc_truck) }, "they are out: it drives home"] call AIC_T_check;
    // (it is free again once the commander has seen that it is home)
    _t = time;
    private _fnc_home = { ((_busG call _fnc_rec) getOrDefault ["task", ""]) in ["IDLE", "DEFEND"] };
    waitUntil { sleep 2; [_c] call AIC_fnc_monitorOrders; call _fnc_home || { time - _t > 240 } };
    [_id, call _fnc_home, format ["it is home and free after %1 s (%2)", round (time - _t), (_busG call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
};

// --- medical help
private _partC = [_id, _c, _m, _man, _med, group (driver _med), _fnc_rec, _fnc_kind, _fnc_truck] spawn {
    params ["_id", "_c", "_m", "_man", "_med", "_medG", "_fnc_rec", "_fnc_kind", "_fnc_truck"];
    private _t = time;
    waitUntil { sleep 1; "FirstAidKit" in ((getItemCargo _med) select 0) || { time - _t > 200 } };
    [_id, "FirstAidKit" in ((getItemCargo _med) select 0) && { (_med distance2D (leader _m)) < 150 }, format ["the medical truck is with the squad after %1 s, %2 m away", round (time - _t), round (_med distance2D (leader _m))]] call AIC_T_check;
    { _x setPosATL ((getPosATL _med) vectorAdd [6 + _forEachIndex, 6, 0]); } forEach (units _m);
    _t = time;
    waitUntil { sleep 1; damage _man < 0.05 || { time - _t > 40 } };
    (getItemCargo _med) params ["_names", "_numbers"];
    [_id, damage _man < 0.05 && { (_numbers param [_names find "FirstAidKit", 0]) >= 4 * AIC_PLAYER_KITS }, format ["the hurt man is well after %1 s, in its load: %2", round (time - _t), getItemCargo _med]] call AIC_T_check;
    _t = time;
    waitUntil { sleep 2; isNull (_m call _fnc_truck) || { time - _t > AIC_PLAYER_TRUCK_WAIT + 30 } };
    sleep 1;
    [_id, (_medG call _fnc_kind) isEqualTo "", format ["the medical truck leaves after %1 s", round (time - _t)]] call AIC_T_check;
};

private _t = time;
private _parts = [_partA, _partB, _partC];
waitUntil { sleep 1; (_parts findIf { !scriptDone _x }) < 0 || { time - _t > 900 } };
[_id, (_parts findIf { !scriptDone _x }) < 0, format ["all three are over after %1 s", round (time - _t)]] call AIC_T_check;
{ if (!scriptDone _x) then { terminate _x; }; } forEach _parts;

[_c, "playerTrucks", false] call AIC_fnc_setSetting;
_why = [leader _b, _hqPos, "RIDE"] call AIC_fnc_playerTruck;
[_id, "nobody" in _why, format ["switched off: %1", _why]] call AIC_T_check;
{ deleteVehicle _x; } forEach ((units _a) + (units _b) + (units _m) + (units _ammoG) + (units _bus1G) + (units _bus2G) + [_ammo, _bus1, _bus2]);
[west] call AIC_fnc_removeCommander;
