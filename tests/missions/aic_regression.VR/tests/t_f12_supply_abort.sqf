// F12: active supply job aborts on helicopter takeoff or player takeover,
// while grounded eligible helicopters still receive service
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F12";
// (it sets arrival times in the past; below 0 they would mean "not there yet")
waitUntil { sleep 0.5; time > AIC_SUPPLY_WORK_TIME + 10 };
private _c = [west, [["useSupplyTrucks", true], ["manageGarrisons", false], ["jevEnabled", false]]] call AIC_T_cmd;

private _hPos = [0, 0] call AIC_T_at;
private _tPos = [15, 0] call AIC_T_at;
private _heli = (["B_Heli_Light_01_F", _hPos] call AIC_T_veh) select 0;
private _tg = (["B_Truck_01_Repair_F", _tPos] call AIC_T_veh) select 1;
_heli setDamage 0.5;
sleep 0.5;

[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tRec = (_c get "groupData") get (hashValue _tg);

// 1) dispatch and start work while landed
[_c] call AIC_fnc_supplyCycle;
[_id, (_tRec getOrDefault ["task", ""]) isEqualTo "SUPPLY" && { (_tRec getOrDefault ["supplyTarget", objNull]) isEqualTo _heli },
    "setup: repair truck dispatched to damaged helicopter"] call AIC_T_check;

[_c] call AIC_fnc_supplyCycle;
[_id, (_tRec getOrDefault ["supplyArrive", -1]) >= 0,
    format ["truck starts service timer while helicopter is landed (%1)", _tRec getOrDefault ["supplyArrive", -1]]] call AIC_T_check;

// 2) helicopter takes off vertically (horizontal distance < AIC_SUPPLY_REACH)
_heli setPosATL (_hPos vectorAdd [0, 0, 20]);
// (isTouchingGround follows a frame later)
private _tUp = time;
waitUntil { sleep 0.05; !isTouchingGround _heli || { time - _tUp > 2 } };
_tRec set ["supplyArrive", time - AIC_SUPPLY_WORK_TIME - 5];
private _servedTakeoff = [_c] call AIC_fnc_supplyCycle;
[_id, _servedTakeoff == 0 && { (_tRec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY" } && { (damage _heli) > 0.4 },
    format ["takeoff aborts active supply job (served %1, task %2, dmg %3)", _servedTakeoff, _tRec getOrDefault ["task", ""], (damage _heli) toFixed 2]] call AIC_T_check;

// 3) grounded eligible helicopter receives service
_heli setPosATL _hPos;
_heli setVelocity [0, 0, 0];
sleep 0.5;
_heli setDamage 0.5;
_tRec set ["task", "IDLE"];
_tRec set ["taskPos", []];
_tRec set ["supplyTarget", objNull];
[_c] call AIC_fnc_supplyCycle;
[_c] call AIC_fnc_supplyCycle;
_tRec set ["supplyArrive", time - AIC_SUPPLY_WORK_TIME - 5];
private _servedLanded = [_c] call AIC_fnc_supplyCycle;
[_id, _servedLanded == 1 && { (damage _heli) < 0.05 },
    format ["grounded helicopter is serviced (served %1, dmg %2)", _servedLanded, (damage _heli) toFixed 2]] call AIC_T_check;

// 4) the setting is switched off while the truck is on its way
_heli setDamage 0.5;
_tRec set ["task", "IDLE"];
_tRec set ["taskPos", []];
_tRec set ["supplyTarget", objNull];
[_c] call AIC_fnc_supplyCycle;
private _sent = _tRec getOrDefault ["task", ""];
(_c get "settings") set ["useSupplyTrucks", false];
[_c] call AIC_fnc_supplyCycle;
[_id, _sent isEqualTo "SUPPLY" && { (_tRec getOrDefault ["task", ""]) isEqualTo "IDLE" } && { isNull (_tRec getOrDefault ["supplyTarget", objNull]) },
    format ["useSupplyTrucks switched off: the truck gives up its job (task %1, then %2)", _sent, _tRec getOrDefault ["task", ""]]] call AIC_T_check;
(_c get "settings") set ["useSupplyTrucks", true];

// 5) player takeover (only testable when a local player exists)
if (hasInterface && { !isNull player }) then {
    _heli setDamage 0.5;
    _tRec set ["task", "IDLE"];
    _tRec set ["taskPos", []];
    _tRec set ["supplyTarget", objNull];
    [_c] call AIC_fnc_supplyCycle;
    [_c] call AIC_fnc_supplyCycle;
    private _oldPos = getPosATL player;
    private _oldVeh = vehicle player;
    private _drv = driver _heli;
    if (!isNull _drv) then { moveOut _drv; };
    player moveInDriver _heli;
    _tRec set ["supplyArrive", time - AIC_SUPPLY_WORK_TIME - 5];
    private _servedPlayer = [_c] call AIC_fnc_supplyCycle;
    moveOut player;
    if (!isNull _oldVeh && { _oldVeh isNotEqualTo player }) then { player moveInAny _oldVeh; } else { player setPosATL _oldPos; };
    [_id, _servedPlayer == 0 && { (_tRec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY" } && { (damage _heli) > 0.4 },
        "player takeover aborts active supply job"] call AIC_T_check;
} else {
    [_id, "no local player on dedicated server for player-takeover supply check"] call AIC_T_skip;
};
