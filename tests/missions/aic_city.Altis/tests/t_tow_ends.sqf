// a tow that ends early (AIC_fnc_towCycle): the crew is under command again, whether it sat
// in the vehicle or stood beside it, also when the tower's crew is dead; the tower is as fast as
// before after another order and with a new crew; a crew that is outside when its vehicle is
// destroyed in the workshop is under command again too; no tow starts with
// enemies near the tower, and on its way home only enemies ahead of it end one; a crew on a headless client is fetched and stays (runner HC=1)
// needs: HC=1 (part)
#include "\z\aic\addons\main\script_component.hpp"
private _id = "TOWENDS";
private _c = [west, []] call AIC_T_cmd;
// F48: the server moves the crews between cases, including 500 m away from the workshop.
// Transfer groups only in the last case, which checks fetching a crew from the client.
private _withHC = (missionNamespace getVariable ["AIC_T_HC", 0]) >= 1;
if (_withHC) then { (_c get "settings") set ["useHeadlessClients", false] };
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
// (one that has come far already drives home first: AIC_fnc_orderRetreat has its own)
if ((_towerG call _fnc_task) == "IDLE") then {
    [_id, combatMode _towerG == "YELLOW" && { behaviour leader _towerG != "CARELESS" }, format ["the tower waits at the base and would shoot back (%1, %2)", combatMode _towerG, behaviour leader _towerG]] call AIC_T_check;
} else { [_id, format ["the tower does not wait at the base yet (%1)", _towerG call _fnc_task]] call AIC_T_skip; };

// --- another order for the tower with a car on the ropes -------------------------------------------
{ deleteVehicle _x } forEach (units _carG);
// how fast the tower drives on the runway, told by nobody to go slowly but the tow (km/h)
private _ils = getArray (configFile >> "CfgWorlds" >> worldName >> "ilsDirection");
private _runway = ([0, 180] apply {
    private _d = ((_ils select 0) atan2 (_ils select 2)) + _x;
    [{ (nearestTerrainObjects [_af getPos [_x, _d], [], 15, false, true]) isNotEqualTo [] } count [50, 150, 250, 350, 450, 550, 650], _d]
});
_runway sort true;
_runway = (_runway select 0) select 1;
private _fnc_pace = {
    private _g = group (driver _tower);
    [_g] call AIC_fnc_clearWaypoints;
    [_g, "setBehaviourStrong", "CARELESS"] call AIC_fnc_do;
    [_g, "setSpeedMode", "FULL"] call AIC_fnc_do;
    _tower setDir _runway;
    _tower setVehiclePosition [_af getPos [40, _runway], [], 0, "NONE"];
    _tower setDir _runway;
    sleep 2;
    private _wp = _g addWaypoint [_af getPos [700, _runway], 0];
    _wp setWaypointType "MOVE";
    _g setCurrentWaypoint _wp;
    private _best = 0;
    private _t = time;
    waitUntil { sleep 0.5; _best = _best max (speed _tower); time - _t > 45 || { (_tower distance2D (_af getPos [700, _runway])) < 60 } };
    round _best
};
// (with a crew: its men, who bailed out of the disabled vehicle, get in first, as in a real tow)
private _fnc_hitched = {
    params ["_v", ["_crew", grpNull]];
    (_towerG call _fnc_rec) deleteAt "towFailed";
    [_c, _towerG, "DEFEND", _af, _base get "id", true] call AIC_fnc_issueOrder;
    // After the danger clears he is still beside the car. Leave the just-detached pair where they are.
    if ((_tower distance2D _v) > AIC_TOW_NEAR) then {
        _tower setVehiclePosition [(getPosATL _v) getPos [15, 0], [], 0, "NONE"];
    };
    sleep 1;
    call _fnc_cycle;
    private _job = (_towerG call _fnc_rec) getOrDefault ["tow", createHashMap];
    if (count _job > 0 && { !isNull _crew }) then {
        // the tower is there: this is the look at which the men are told to get in
        call _fnc_cycle;
        private _t = time;
        private _log = (units _crew) apply { [_x, round (_x distance2D _v), -1] };
        waitUntil {
            sleep 1;
            { if ((_x select 2) < 0 && { (objectParent (_x select 0)) isEqualTo _v }) then { _x set [2, round (time - _t)] } } forEach _log;
            (_log findIf { alive (_x select 0) && { (_x select 2) < 0 } }) < 0 || { time - _t > 60 }
        };
        diag_log text format ["AIC_TEST|%1|INFO|the crew is told to get in (phase %2): m away, aboard after s (-1: not in 60 s) %3; the ropes come after %4 s",
            _id, _job getOrDefault ["phase", ""], _log apply { [_x select 1, _x select 2] }, AIC_TOW_HITCH_TIME];
        // (what is looked at here is the workshop)
        { if (alive _x && { isNull objectParent _x }) then { _x moveInAny _v } } forEach (units _crew);
        sleep 1;
    };
    if (count _job > 0) then {
        _job set ["phase", "HITCH"];
        _job set ["since", time - 300];
        call _fnc_cycle;
        // With no room on this side the truck has an order to try another side in 15 s.
        private _until = time + 50;
        while { (_job get "phase") == "HITCH" && { "tow" in (_towerG call _fnc_rec) } && { time < _until } } do {
            sleep 1;
            call _fnc_cycle;
        };
    };
    (getTowParent _v) isEqualTo _tower
};
([20] call _fnc_car) params ["_car2", "_carG2"];
private _on = [_car2] call _fnc_hitched;
// (measured without the car, which would hold it back too)
_car2 setTowParent objNull;
{ ropeDestroy _x } forEach (ropes _tower);
private _slow = call _fnc_pace;
[_id, _on && { _slow > 10 } && { _slow < 35 }, format ["setup: on the way home the tower drives slowly (%1 km/h at most, %2 is its limit)", _slow, AIC_TOW_SPEED]] call AIC_T_check;
[_c, _towerG, "DEFEND", _af, _base get "id", true] call AIC_fnc_issueOrder;
private _task = _towerG call _fnc_task;
// (it would go for the same car again at once, with a limit of its own)
(_towerG call _fnc_rec) set ["towFailed", [_car2, time]];
call _fnc_cycle;
[_id, _task != "TOW" && { (_carG2 call _fnc_task) != "TOW" }, format ["another order ends the tow (the tower %1, the car's crew %2)", _task, _carG2 call _fnc_task]] call AIC_T_check;
private _fast = call _fnc_pace;
[_id, _fast > _slow + 15, format ["after that the tower is as fast as before the tow (%1 km/h, %2 with the limit)", _fast, _slow]] call AIC_T_check;

// --- home, and destroyed in the workshop while its crew is outside ---------------------------------
_on = [_car2, _carG2] call _fnc_hitched;
private _job = (_towerG call _fnc_rec) getOrDefault ["tow", createHashMap];
_job set ["dest", (getPosATL _tower) getPos [20, 0]];
call _fnc_cycle;
[_id, _on && { ((_c getOrDefault ["workshop", []]) findIf { (_x get "veh") isEqualTo _car2 }) >= 0 } && { (_carG2 call _fnc_task) == "TOW" } && { (crew _car2) isNotEqualTo [] },
    format ["setup: the car is in the workshop with its crew aboard (%1, %2 men)", _carG2 call _fnc_task, count (crew _car2)]] call AIC_T_check;
private _away = _car2 getPos [500, 180];
private _off = crew _car2;
{ _x allowDamage false; moveOut _x; unassignVehicle _x; _x setPosATL [_away select 0, _away select 1, 0] } forEach _off;
sleep 1;
{ if ((_x get "veh") isEqualTo _car2) then { _x set ["since", time - 7200] } } forEach (_c getOrDefault ["workshop", []]);
call _fnc_cycle;
[_id, damage _car2 < 0.1 && { _off isNotEqualTo [] } && { (_off findIf { !isNull objectParent _x || { (_x distance2D _car2) < 400 } }) < 0 },
    format ["it is repaired, and its crew is not put aboard from %1 m away (damage %2)", _off apply { round (_x distance2D _car2) }, damage _car2]] call AIC_T_check;
[_id, (_carG2 call _fnc_task) != "TOW", format ["and does not wait for it any longer (%1)", _carG2 call _fnc_task]] call AIC_T_check;
_car2 setDamage 1;
sleep 1;
call _fnc_cycle;
private _men = (units _carG2) select { alive _x };
[_id, _men isNotEqualTo [] && { (_carG2 call _fnc_task) != "TOW" } && { (_men findIf { !(_x checkAIFeature "PATH") }) < 0 },
    format ["the car is destroyed there: its crew is under command again (%1) and can move", _carG2 call _fnc_task]] call AIC_T_check;
{ deleteVehicle _x } forEach (units _carG2) + [_car2];

// --- a crew that is still on its way back to its car: the ropes wait for it, but not for ever ---------
([110] call _fnc_car) params ["_car4", "_carG4"];
_car2 = _car4;
_carG2 = _carG4;
{ moveOut _x } forEach (crew _car2);
{ private _p = _car2 getPos [60 + 3 * _forEachIndex, 90]; _x setPosATL [_p select 0, _p select 1, 0] } forEach (units _carG2);
(_towerG call _fnc_rec) deleteAt "towFailed";
[_c, _towerG, "DEFEND", _af, _base get "id", true] call AIC_fnc_issueOrder;
_tower setVehiclePosition [(getPosATL _car2) getPos [15, 0], [], 0, "NONE"];
sleep 1;
call _fnc_cycle;
_job = (_towerG call _fnc_rec) getOrDefault ["tow", createHashMap];
_job set ["tries", 3];
private _roped = [AIC_TOW_HITCH_TIME + 5, AIC_TOW_BOARD + 5] apply {
    _job set ["phase", "HITCH"];
    _job set ["since", time - _x];
    call _fnc_cycle;
    (getTowParent _car2) isEqualTo _tower
};
[_id, _roped isEqualTo [false, true], format ["the crew of the car is 60 m away: the ropes are not on after %1 s, but after %2 s (%3)", AIC_TOW_HITCH_TIME + 5, AIC_TOW_BOARD + 5, _roped]] call AIC_T_check;
[_id, (_job getOrDefault ["tries", -1]) == 0, format ["the tries it took to get there do not count on the way home (%1)", _job getOrDefault ["tries", -1]]] call AIC_T_check;

// --- enemies near the tower on its way home: behind it, then ahead of it ----------------------------
_on = _roped select 1;
private _to = _job getOrDefault ["dest", _af];
[_id, _on && { (_job getOrDefault ["phase", ""]) isEqualTo "HOME" }, format ["setup: the car is on the ropes, on its way home (%1, %2 m to go)", _job getOrDefault ["phase", "-"], round (_tower distance2D _to)]] call AIC_T_check;
private _tows = [[300, 180], [300, 0]] apply {
    _x params ["_m", "_turn"];
    [_tower getPos [_m, (_tower getDir _to) + _turn]] call _fnc_threat;
    private _known = ([_c, getPosATL _tower, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo [];
    call _fnc_cycle;
    [_known, "tow" in (_towerG call _fnc_rec)]
};
[] call _fnc_threat;
[_id, _tows isEqualTo [[true, true], [true, false]], format ["enemies 300 m behind the tower: it drives on; 300 m ahead of it: it lets the car go (known, still towing: %1)", _tows]] call AIC_T_check;
_car2 setVariable ["AIC_towDanger", nil];
{ _x moveInAny _car2 } forEach (units _carG2);

// --- the tower's crew is shot with a car on the ropes --------------------------------------------
_on = [_car2] call _fnc_hitched;
[_id, _on && { (_carG2 call _fnc_task) == "TOW" }, format ["setup: the car is on the ropes, its crew waits (%1)", _carG2 call _fnc_task]] call AIC_T_check;
{ _tower deleteVehicleCrew _x } forEach (crew _tower);
sleep 2;
call _fnc_cycle;
_men = (units _carG2) select { alive _x };
[_id, _men isNotEqualTo [] && { (_carG2 call _fnc_task) != "TOW" } && { (_men findIf { !(_x checkAIFeature "PATH") }) < 0 }, format ["the tower's crew is dead: the car's crew is under command again (%1) and can move", _carG2 call _fnc_task]] call AIC_T_check;
[_id, isNull (getTowParent _car2) && { (ropes _tower) isEqualTo [] } && { isNull (_car2 getVariable ["AIC_towBy", grpNull]) }, "and the car is off the ropes"] call AIC_T_check;

createVehicleCrew _tower;
_fast = call _fnc_pace;
[_id, _fast > _slow + 15, format ["with a new crew the tower is as fast as before the tow (%1 km/h)", _fast]] call AIC_T_check;

// --- a crew on a headless client -------------------------------------------------------------------
if (!_withHC) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
{ deleteVehicle _x } forEach (units _carG2) + [_car2, _tower];
if (([] call AIC_T_waitHC) < 1) exitWith { [_id, false, "no headless client connected"] call AIC_T_check; };
(_c get "settings") set ["useHeadlessClients", true];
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
