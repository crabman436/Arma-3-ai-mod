// what supply trucks have left when ACE3 has taken the game's cargo out of them (AIC_fnc_truckCargo).
// Without ACE its three parts are played: the flags of the cache and an emptied truck
#include "\z\aic\addons\main\script_component.hpp"

private _id = "CARGO";
private _c = [west, [
    ["squadAmmo", true], ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false]
]] call AIC_T_cmd;
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
(["B_Truck_01_ammo_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _tg, createHashMap];
_rec set ["home", AIC_BASE_ID];
private _ace = isClass (configFile >> "CfgPatches" >> "ace_rearm");
private _cache = AIC_ns getOrDefault ["aceCargoParts", []];
private _fnc_found = { ([_c, _hqPos, 3000, "ammo"] call AIC_fnc_errandTruck) isNotEqualTo [] };

if (_ace) then {
    [_id, (getAmmoCargo _truck) == 0 && { (([_truck] call AIC_fnc_truckCargo) select 2) == 1 } && { call _fnc_found }, "ACE has emptied the truck, the commander counts it as full and can send it"] call AIC_T_check;
} else {
    [_id, ([_truck] call AIC_fnc_truckCargo) isEqualTo [getRepairCargo _truck, getFuelCargo _truck, getAmmoCargo _truck] && { call _fnc_found }, format ["without ACE: the game's own cargo (%1)", [_truck] call AIC_fnc_truckCargo]] call AIC_T_check;
    [_truck, "ammo", 0.4] call AIC_fnc_truckCargo;
    [_id, abs ((getAmmoCargo _truck) - 0.4) < 0.01, "a change is a change of the game's cargo"] call AIC_T_check;
    _truck setAmmoCargo 0;
    [_id, !(call _fnc_found), "empty: not sent"] call AIC_T_check;
    AIC_ns set ["aceCargoParts", [true, true, true]];
    [_id, ([_truck] call AIC_fnc_truckCargo) isEqualTo [0, 0, 1] && { call _fnc_found }, format ["with ACE: full of what it carries, whatever the game says (%1)", [_truck] call AIC_fnc_truckCargo]] call AIC_T_check;
};

[_truck, "ammo", 0.3] call AIC_fnc_truckCargo;
[_id, (([_truck] call AIC_fnc_truckCargo) select 2) == 0.3 && { (getAmmoCargo _truck) == 0 }, "what is given out is taken off the own count"] call AIC_T_check;
[_truck, "ammo", -1] call AIC_fnc_truckCargo;
[_id, (([_truck] call AIC_fnc_truckCargo) select 2) == 0 && { !(call _fnc_found) }, "not less than nothing, and then it is not sent"] call AIC_T_check;

private _store = [_c, _hq, "ammo", 0] call AIC_fnc_baseStock;
[_c] call AIC_fnc_supplyCycle;
sleep 0.5;
[_id, (([_truck] call AIC_fnc_truckCargo) select 2) > 0.9 && { ([_c, _hq, "ammo", 0] call AIC_fnc_baseStock) < _store }, format ["at the base it is filled out of the store (%1 left of %2)", ([_c, _hq, "ammo", 0] call AIC_fnc_baseStock) toFixed 1, _store toFixed 1]] call AIC_T_check;

if (!_ace) then { if (_cache isEqualTo []) then { AIC_ns deleteAt "aceCargoParts" } else { AIC_ns set ["aceCargoParts", _cache] }; };
deleteVehicleCrew _truck;
deleteVehicle _truck;
