// mortars get new shells (setting "supplyMortars"): in the battles none ever fired more than its first load,
// 32 of high explosive and 8 of smoke. One without smoke, one nearly without high explosive, one that is full
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MORTARAMMO";
waitUntil { sleep 0.5; time > AIC_SUPPLY_WORK_TIME + 10 };
private _c = [west, [["useSupplyTrucks", true], ["supplyMortars", false], ["manageGarrisons", false], ["jevEnabled", false], ["gunsMove", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_count = {
    params ["_gun", "_kind"];
    private _n = 0;
    { if (([_x select 0, _kind] call AIC_fnc_artilleryMagScore) >= 0) then { _n = _n + (_x select 2) } } forEach (magazinesAllTurrets _gun);
    _n
};
private _fnc_all = { params ["_gun"]; ["HE", "SMOKE", "ILLUM"] apply { [_gun, _x] call _fnc_count } };
// takes shells away until so many of a kind are left
private _fnc_leave = {
    params ["_gun", "_kind", "_n"];
    private _mags = (magazinesAllTurrets _gun) select { ([_x select 0, _kind] call AIC_fnc_artilleryMagScore) >= 0 };
    private _cls = (_mags select 0) select 0;
    { _gun removeMagazineTurret [_x select 0, _x select 1] } forEach _mags;
    if (_n > 0) then { _gun addMagazineTurret [_cls, [0], _n] };
};
// (1.5 km from the middle of the map: that is the commander's base, 300 m wide, and in it they get their shells
// out of the store and the truck is filled up again at once)
private _guns = [0, 1, 2] apply { (["B_Mortar_01_F", [1500 + 150 * _x, 0] call AIC_T_at] call AIC_T_veh) select 0 };
private _hmg = (["B_HMG_01_high_F", [1950, 0] call AIC_T_at] call AIC_T_veh) select 0;
_guns params ["_noSmoke", "_noHe", "_fullGun"];
sleep 1;
private _new = [_fullGun] call _fnc_all;
[_id, (_new select 0) >= 16 && { (_new select 1) >= 4 }, format ["setup: shells of a new mortar [HE, smoke, flares]: %1", _new]] call AIC_T_check;
[_noSmoke, "SMOKE", 0] call _fnc_leave;
[_noHe, "HE", 3] call _fnc_leave;
_hmg setVehicleAmmo 0;
sleep 0.5;
private _needs = [_noSmoke, _noHe, _fullGun, _hmg] apply { [_x] call AIC_fnc_mortarNeeds };
[_id, _needs isEqualTo [["ammo"], ["ammo"], [], []], format ["who needs a truck: no smoke, 3 shells of high explosive, full, an empty machine gun: %1", _needs]] call AIC_T_check;
// (the machine gun has done its part: the engine draws supply trucks to whatever has run dry and keeps them there)
{ _hmg deleteVehicleCrew _x } forEach crew _hmg;
deleteVehicle _hmg;

private _truckRes = ["B_Truck_01_ammo_F", [1575, -250] call AIC_T_at] call AIC_T_veh;
_truckRes params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tRec = (_c get "groupData") getOrDefault [hashValue _tg, createHashMap];
[_c] call AIC_fnc_supplyCycle;
[_id, (_tRec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY", "setting off: nobody drives to a mortar"] call AIC_T_check;

_set set ["supplyMortars", true];
private _t = time;
private _near = 1e6;
waitUntil {
    [_c] call AIC_fnc_supplyCycle;
    { _near = _near min (_truck distance2D _x) } forEach [_noSmoke, _noHe];
    sleep 2;
    time - _t > 300 || { [_noSmoke, _noHe] findIf { ([_x] call _fnc_all) isNotEqualTo _new } < 0 }
};
private _after = _guns apply { [_x] call _fnc_all };
[_id, (_after findIf { _x isNotEqualTo _new }) < 0, format ["after %1 s both have all their shells again: %2", round (time - _t), _after]] call AIC_T_check;
[_id, _near > 4 && { (_guns findIf { !alive _x || { !alive gunner _x } }) < 0 }, format ["the truck stops short of the mortar and its crew (%1 m)", round _near]] call AIC_T_check;
[_id, getAmmoCargo _truck < 0.8, format ["and has given that much of its load (left: %1)", (getAmmoCargo _truck) toFixed 2]] call AIC_T_check;

// inside a base: out of its store, without a truck; with an empty store nothing
{ _truck deleteVehicleCrew _x } forEach crew _truck;
deleteVehicle _truck;
{ _set set _x } forEach [["limitedSupplies", true], ["supplyDepots", false]];
private _base = [_c, getPosATL _fullGun, "MortarBase", 100, 1, "BASE"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
private _fnc_store = {
    params ["_has", ["_busy", -1]];
    [_fullGun, "SMOKE", 0] call _fnc_leave;
    _fullGun setVariable ["AIC_topUp", nil];
    _fullGun setVariable ["AIC_gunBusy", _busy];
    [_c, _base, "ammo", 0] call AIC_fnc_baseStock;
    (_base get "stock") set ["ammo", _has];
    sleep 0.5;
    [_c] call AIC_fnc_supplyCycle;
    sleep 0.5;
    [([_fullGun] call _fnc_all) isEqualTo _new, (_base get "stock") get "ammo"]
};
private _empty = [0] call _fnc_store;
private _firing = [2, time + 60] call _fnc_store;
[_id, _firing isEqualTo [false, 2], format ["one that fires a mission is left alone until it is done %1", _firing]] call AIC_T_check;
private _some = [2] call _fnc_store;
[_id, _empty isEqualTo [false, 0] && { (_some select 0) } && { (_some select 1) < 2 }, format ["inside a base [full again, left in store]: empty store %1, store of 2 %2", _empty, _some]] call AIC_T_check;
// a truck beside it: not sent while the gun only waits for the end of its mission, sent when the store is empty
// (in a battle the only truck of a side left its place three times for nothing)
private _spare = ["B_Truck_01_ammo_F", [1800, -250] call AIC_T_at] call AIC_T_veh;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _sRec = (_c get "groupData") getOrDefault [hashValue (_spare select 1), createHashMap];
private _sent = [[2, time + 60], [0]] apply {
    _x call _fnc_store;
    [_sRec getOrDefault ["task", ""], (_sRec getOrDefault ["supplyTarget", objNull]) isEqualTo _fullGun]
};
[_id, ((_sent select 0) select 0) isNotEqualTo "SUPPLY" && { (_sent select 1) isEqualTo ["SUPPLY", true] }, format ["a truck near by [task, to this gun]: it fires and the store has shells %1, the store is empty %2", _sent select 0, _sent select 1]] call AIC_T_check;
(_spare select 0) deleteVehicleCrew driver (_spare select 0);
deleteVehicle (_spare select 0);
[2] call _fnc_store;

// its smoke is gone again at once (a gun whose smoke cannot be brought back): the store is not emptied for it
[_fullGun, "SMOKE", 0] call _fnc_leave;
private _left = (_base get "stock") get "ammo";
sleep 0.5;
[_c] call AIC_fnc_supplyCycle;
[_id, ((_base get "stock") get "ammo") isEqualTo _left, format ["and asks for smoke once in %1 s only (store %2, then %3)", AIC_TOPUP_PAUSE, _left, (_base get "stock") get "ammo"]] call AIC_T_check;
