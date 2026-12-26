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

// a point of a way round the enemy is still ahead (AIC_fnc_safeRoads puts it before the truck's own), and the target moves
_heli setDamage 0;
private _carPos = [300, 0] call AIC_T_at;
private _car = (["B_MRAP_01_F", _carPos] call AIC_T_veh) select 0;
_car setDamage 0.5;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ _tRec set _x } forEach [["task", "IDLE"], ["taskPos", []], ["supplyTarget", objNull]];
[_c] call AIC_fnc_supplyCycle;
private _i = _tRec getOrDefault ["supplyWp", -1];
if ((_tRec getOrDefault ["supplyTarget", objNull]) isNotEqualTo _car || { _i < 0 }) then { [_id, false, format ["setup: the truck goes for the car (%1, waypoint %2)", _tRec getOrDefault ["supplyTarget", objNull], _i]] call AIC_T_check } else {
    private _via = _tg addWaypoint [[150, 150] call AIC_T_at, 0, _i];
    _tRec set ["supplyWp", _i + 1];
    _tg setCurrentWaypoint _via;
    _car setPosATL (_carPos vectorAdd [60, 0, 0]);
    sleep 0.5;
    [_c] call AIC_fnc_supplyCycle;
    private _end = waypointPosition [_tg, _i + 1];
    [_id, (currentWaypoint _tg) == _i && { (_end distance2D _car) < 40 }, format ["the target moves 60 m: the truck still goes round first (waypoint %1, the point of the way round is %2), then to the new place (%3 m from the car)", currentWaypoint _tg, _i, round (_end distance2D _car)]] call AIC_T_check;
    // F46: while the truck is on its way, a second car beside it needs its own work time.
    private _truck = vehicle leader _tg;
    private _first = (["B_MRAP_01_F", _truck getPos [20, 0]] call AIC_T_veh) select 0;
    private _next = (["B_MRAP_01_F", _truck getPos [20, 180]] call AIC_T_veh) select 0;
    _first setDamage 0.5;
    _truck setVelocity [0, 0, 0];
    [_c] call AIC_fnc_supplyCycle;
    [_id, "supplyBy" in _tRec && {damage _first > 0.4}, "setup: the truck starts work on the first car beside it"] call AIC_T_check;
    _tRec set ["supplyBy", time - AIC_SUPPLY_WORK_TIME - 1];
    _first setDamage 0;
    _next setDamage 0.5;
    _truck setVelocity [0, 0, 0];
    private _start = time;
    private _early = [_c] call AIC_fnc_supplyCycle;
    [_id, _early == 0 && {damage _next > 0.4} && {(_tRec getOrDefault ["supplyBy", -1]) >= _start},
        format ["a second car cannot use the first car's repair time (served %1, damage %2)", _early, damage _next]] call AIC_T_check;
    _tRec set ["supplyBy", time - AIC_SUPPLY_WORK_TIME - 1];
    _truck setVelocity [0, 0, 0];
    private _done = [_c] call AIC_fnc_supplyCycle;
    [_id, _done == 1 && {damage _next < 0.05} && {!("supplyBy" in _tRec)} && {!("supplyByVehicle" in _tRec)}
        && {(_tRec get "supplyTarget") isEqualTo _car},
        "after its own repair time the second car is served and the truck keeps its original destination"] call AIC_T_check;

    // a longer way takes longer than the time for the straight one
    _tRec set ["supplyExtra", 300];
    _tRec set ["taskTime", time - AIC_SUPPLY_TIMEOUT - 60];
    [_c] call AIC_fnc_supplyCycle;
    private _still = _tRec getOrDefault ["task", ""];
    _tRec deleteAt "supplyExtra";
    [_c] call AIC_fnc_supplyCycle;
    [_id, _still isEqualTo "SUPPLY" && { (_tRec getOrDefault ["supplyWp", _i + 1]) != _i + 1 || { (_tRec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY" } },
        format ["it has more time on a longer way (%1), and gives up without that (%2)", _still, _tRec getOrDefault ["task", ""]]] call AIC_T_check;
};
{ _tRec set _x } forEach [["task", "IDLE"], ["taskPos", []], ["supplyTarget", objNull]];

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
