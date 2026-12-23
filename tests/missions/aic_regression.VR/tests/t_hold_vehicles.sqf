// a group told to stay ("AIC_hold") with a vehicle: a truck gives no rides and runs no errands, a
// tank does not drive to a supply point but is served where it stands. Without the
// mark each of them does (so the checks see the mark and nothing else)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "HOLDVEH";
private _c = [west, [["useAir", false], ["useParadrop", false], ["useHeadlessClients", false], ["supplyPoints", true], ["useSupplyTrucks", true], ["vehicleRecovery", true]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_hold = { params ["_g", "_on"]; _g setVariable ["AIC_hold", _on]; _c deleteAt "transportPool" };

(["B_Truck_01_transport_F", _hqPos vectorAdd [400, 0, 0]] call AIC_T_veh) params ["_truck", "_tg"];
(["B_MBT_01_cannon_F", _hqPos vectorAdd [600, 0, 0]] call AIC_T_veh) params ["_tank", "_crew"];
(["B_Truck_01_fuel_F", _hqPos vectorAdd [450, 60, 0]] call AIC_T_veh) params ["_fuel", "_fg"];
private _squad = [west, _hqPos vectorAdd [420, 40, 0], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _dest = _hqPos vectorAdd [400, 3000, 0];
[_id, ((_tg call _fnc_rec) getOrDefault ["transportOnly", false]) isEqualTo true && { count (_crew call _fnc_rec) > 0 }, "setup: a truck, a tank, a fuel truck and a squad"] call AIC_T_check;

// --- rides and errands ---------------------------------------------------------------------------------
private _fnc_asked = { [[_c, _squad, _dest] call AIC_fnc_findTransport, ([_c, getPosATL _truck, 1000] call AIC_fnc_errandTruck) param [1, objNull]] };
[_tg, true] call _fnc_hold;
[_fg, true] call _fnc_hold;
[_crew, true] call _fnc_hold;
private _held = call _fnc_asked;
[_tg, false] call _fnc_hold;
private _free = call _fnc_asked;
[_id, isNull (_held select 0) && { isNull (_held select 1) } && { _free isEqualTo [_tg, _truck] }, format ["a truck told to stay gives no ride and runs no errand (%1), without the mark it does (%2)", _held, _free]] call AIC_T_check;
[_tg, true] call _fnc_hold;

// --- the tank ------------------------------------------------------------------------------------------
_tank setFuel 0.1;
_hq set ["fort", createHashMapFromArray [["service", _hqPos vectorAdd [40, 0, 0]], ["serviceHas", ["fuel"]]]];
private _tr = _crew call _fnc_rec;
[_c] call AIC_fnc_resupplyCycle;
private _stays = _tr getOrDefault ["task", ""];
[_c] call AIC_fnc_supplyCycle;
private _noTruck = (_fg call _fnc_rec) getOrDefault ["task", ""];
[_fg, false] call _fnc_hold;
[_c] call AIC_fnc_supplyCycle;
private _fr = _fg call _fnc_rec;
[_id, _stays isNotEqualTo "RESUPPLY" && { _noTruck isNotEqualTo "SUPPLY" } && { (_fr getOrDefault ["task", ""]) isEqualTo "SUPPLY" } && { (_fr getOrDefault ["supplyTarget", objNull]) isEqualTo _tank },
    format ["a tank told to stay does not drive for fuel (%1), the fuel truck comes to it (%2) unless it is told to stay too (%3)", _stays, _fr getOrDefault ["task", ""], _noTruck]] call AIC_T_check;
[_fr, true] call AIC_fnc_setIdle;
[_crew, false] call _fnc_hold;
_tr deleteAt "resupplyTry";
[_c] call AIC_fnc_resupplyCycle;
[_id, (_tr getOrDefault ["task", ""]) isEqualTo "RESUPPLY", format ["without the mark the tank drives to the supply point (%1)", _tr getOrDefault ["task", ""]]] call AIC_T_check;
_hq deleteAt "fort";
