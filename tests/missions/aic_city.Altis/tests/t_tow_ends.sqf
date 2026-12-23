// a tow that ends early (AIC_fnc_towCycle): the crew is under command again, whether it sat
// in the vehicle or stood beside it, also when the tower's crew is dead; no tow starts with
// enemies near the tower; a crew on a headless client is fetched and stays (runner HC=1)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "TOWENDS";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_cycle = {
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_hcBalance;
    [_c] call AIC_fnc_towCycle;
};
private _fnc_task = { (_this call _fnc_rec) getOrDefault ["task", ""] };
private _spots = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 14]) apply { _x select 0 };
private _fnc_tower = {
    private _p = (_spots select 0) findEmptyPosition [0, 45, "B_Truck_01_transport_F"];
    if (_p isEqualTo []) then { _p = _spots select 0 };
    ["B_Truck_01_transport_F", _p] call AIC_T_veh
};
// a car with its crew, disabled out in the field
private _fnc_car = {
    params ["_dir"];
    private _r = [_af getPos [1100, _dir], 400] call AIC_fnc_roadPos;
    private _vg = ["B_MRAP_01_hmg_F", _r] call AIC_T_veh;
    _vg params ["_v"];
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_towCycle;
    { if ("wheel" in (toLowerANSI _x)) then { _v setHitPointDamage [_x, 1] } } forEach ((getAllHitPointsDamage _v) param [0, []]);
    _v setHitPointDamage ["HitEngine", 0.95];
    sleep 1;
    _vg
};
private _fnc_threat = { _c set ["threats", _this apply { createHashMapFromArray [["pos", _x], ["power", 8], ["count", 6], ["radius", 20], ["contacts", []], ["lastSeen", time]] }]; };

(call _fnc_tower) params ["_tower", "_towerG"];
([200] call _fnc_car) params ["_car", "_carG"];

// --- enemies near the tower, none near the car -------------------------------------------------
private _bad = (getPosATL _tower) getPos [350, _car getDir _tower];
[_bad] call _fnc_threat;
if (([_c, getPosATL _tower, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo [] && { ([_c, getPosATL _car, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }) then {
    private _went = 0;
    for "_i" from 1 to 3 do { call _fnc_cycle; if ("tow" in (_towerG call _fnc_rec)) then { _went = _went + 1 }; };
    [_id, _went == 0, format ["enemies near the tower: it is sent out in %1 of 3 cycles", _went]] call AIC_T_check;
} else { [_id, "no threat could be set up"] call AIC_T_skip; };
[] call _fnc_threat;

// --- the crew stands beside the car, and the car is destroyed ----------------------------------
{ moveOut _x } forEach (crew _car);
sleep 1;
if ("tow" in (_towerG call _fnc_rec)) then { [_id, "the tower was sent before, the next check starts from there"] call AIC_T_skip; } else { call _fnc_cycle; };
[_id, "tow" in (_towerG call _fnc_rec) && { (_carG call _fnc_task) == "TOW" } && { (crew _car) isEqualTo [] }, format ["setup: the tower goes, the crew waits outside (%1, %2 aboard)", _carG call _fnc_task, count (crew _car)]] call AIC_T_check;
{ _x allowDamage false } forEach (units _carG);
_car setDamage 1;
sleep 1;
call _fnc_cycle;
[_id, !("tow" in (_towerG call _fnc_rec)) && { ({ alive _x } count (units _carG)) > 0 } && { (_carG call _fnc_task) != "TOW" }, format ["the car is destroyed: its crew is under command again (%1)", _carG call _fnc_task]] call AIC_T_check;

// --- the tower's crew is shot with a car on the ropes --------------------------------------------
{ deleteVehicle _x } forEach (units _carG);
([20] call _fnc_car) params ["_car2", "_carG2"];
[_c, _towerG, "DEFEND", _af, _base get "id", true] call AIC_fnc_issueOrder;
_tower setVehiclePosition [(getPosATL _car2) getPos [15, 0], [], 0, "NONE"];
sleep 1;
call _fnc_cycle;
private _job = (_towerG call _fnc_rec) getOrDefault ["tow", createHashMap];
if (count _job > 0) then { _job set ["phase", "HITCH"]; _job set ["since", time - 300]; call _fnc_cycle; };
[_id, (getTowParent _car2) isEqualTo _tower && { (_carG2 call _fnc_task) == "TOW" }, format ["setup: the car is on the ropes, its crew waits (%1)", _carG2 call _fnc_task]] call AIC_T_check;
{ _tower deleteVehicleCrew _x } forEach (crew _tower);
sleep 2;
call _fnc_cycle;
private _men = (units _carG2) select { alive _x };
[_id, _men isNotEqualTo [] && { (_carG2 call _fnc_task) != "TOW" } && { (_men findIf { !(_x checkAIFeature "PATH") }) < 0 }, format ["the tower's crew is dead: the car's crew is under command again (%1) and can move", _carG2 call _fnc_task]] call AIC_T_check;
[_id, isNull (getTowParent _car2) && { (ropes _tower) isEqualTo [] } && { isNull (_car2 getVariable ["AIC_towBy", grpNull]) }, "and the car is off the ropes"] call AIC_T_check;

// --- a crew on a headless client -------------------------------------------------------------------
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
{ deleteVehicle _x } forEach (units _carG2) + [_car2, _tower];
if (([] call AIC_T_waitHC) < 1) exitWith { [_id, false, "no headless client connected"] call AIC_T_check; };
([110] call _fnc_car) params ["_car3", "_carG3"];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_hcBalance;
private _t = time;
waitUntil { sleep 0.5; !local _carG3 || { time - _t > 30 } };
[_id, !local _carG3, "setup: the crew of a disabled car is on the headless client"] call AIC_T_check;
(call _fnc_tower) params ["", "_towerG3"];
sleep 1;
private _moves = 0;
private _was = local _carG3;
_t = time;
waitUntil {
    call _fnc_cycle;
    sleep 5;
    if ((local _carG3) isNotEqualTo _was) then { _was = local _carG3; _moves = _moves + 1 };
    "tow" in (_towerG3 call _fnc_rec) || { time - _t > 90 }
};
[_id, "tow" in (_towerG3 call _fnc_rec), format ["the crew is fetched and the tower goes after %1 s (the crew changed its owner %2 times)", round (time - _t), _moves]] call AIC_T_check;
