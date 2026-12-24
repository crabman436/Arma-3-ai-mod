// the hour of an assault is taken back while its helicopter is on the way (AIC_fnc_airBack, setting "hHour"):
// it turns round with everybody aboard and waits at the pickup, flies again at the next hour, and flies on when
// it is nearly there. In a battle on Altis one flew on alone and was shot down with its squad
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AIRBACK";
private _c = [west, [
    ["hHour", true], ["useArtillery", false], ["useAir", true], ["useTransport", true], ["useAirlift", false], ["useParadrop", false], ["useFastRope", false],
    ["heliTransportDistance", 1500], ["transportMinDistance", 1000], ["transportWaves", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _obj = [_c, [2000, 0] call AIC_T_at, "BackTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
_obj set ["urban", false];
private _oid = _obj get "id";
(["B_Heli_Transport_01_F", [-2000, -200] call AIC_T_at] call AIC_T_veh) params ["_heli", "_heliG"];
private _squad = [west, [-2000, 0] call AIC_T_at, 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _rec = _gd get hashValue _squad;
private _tr = _gd get hashValue _heliG;
[_c, _squad, "ATTACK", _obj get "pos", _oid] call AIC_fnc_issueOrder;
private _assault = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_oid, createHashMap];
[_id, (_rec get "task") isEqualTo "TRANSPORTED" && { (_assault getOrDefault ["state", ""]) isEqualTo "STAGE" },
    format ["setup: an assault gathers and a squad goes there by helicopter (%1, %2)", _rec get "task", _assault getOrDefault ["state", "-"]]] call AIC_T_check;
if ((_rec get "task") isNotEqualTo "TRANSPORTED") exitWith {};

// (the hours are given and taken by hand: AIC_fnc_assaultCycle does not run here)
private _next = 0;
private _fnc_step = {
    sleep 0.5;
    if (time < _next) exitWith {};
    _next = time + 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_transportCycle;
};
private _fnc_aboard = { { alive _x && { (objectParent _x) isEqualTo _heli } } count units _squad };
private _fnc_toDrop = { _heli distance2D (_tr getOrDefault ["dropPos", [0, 0, 0]]) };

private _t = time;
waitUntil { call _fnc_step; time - _t > 170 || { "airSince" in _tr } };
private _pickup = +(_tr getOrDefault ["pickupPos", [0, 0, 0]]);
private _far = round (_pickup distance2D (_tr getOrDefault ["dropPos", [0, 0, 0]]));
[_id, "airSince" in _tr && { !("airGone" in _tr) } && { (call _fnc_aboard) == 8 } && { _far > AIC_AIR_BACK + 800 },
    format ["setup: it waits at the pickup with %1 men, %2 m from its landing zone", call _fnc_aboard, _far]] call AIC_T_check;

// the hour is set, it takes off, 600 m out the hour is taken back
_assault set ["hHour", time + 60];
_t = time;
waitUntil { call _fnc_step; time - _t > 90 || { "airGone" in _tr && { (_heli distance2D _pickup) > 600 } } };
private _out = round (_heli distance2D _pickup);
private _left = round (call _fnc_toDrop);
[_id, "airGone" in _tr && { _out > 600 } && { _left > AIC_AIR_BACK }, format ["setup: it takes off for the hour (%1 m out, %2 m to go)", _out, _left]] call AIC_T_check;
_assault deleteAt "hHour";
_t = time;
private _least = 1e6;
waitUntil {
    call _fnc_step;
    _least = _least min (call _fnc_toDrop);
    time - _t > 150 || { time - _t > 20 && { [_heli] call AIC_fnc_isLanded } } || { (call _fnc_aboard) < 8 }
};
[_id, [_heli] call AIC_fnc_isLanded && { (_heli distance2D _pickup) < 100 } && { (call _fnc_aboard) == 8 },
    format ["the hour is taken back: %1 s later it is %2 m from its pickup with %3 men aboard, never nearer than %4 m to the landing zone", round (time - _t), round (_heli distance2D _pickup), call _fnc_aboard, round _least]] call AIC_T_check;
[_id, (_rec getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP" && { !("airGone" in _tr) } && { (_rec getOrDefault ["airAssault", ""]) isEqualTo (_assault getOrDefault ["key", "-"]) },
    format ["and the ride waits for the next hour, the squad still counts for the assault (%1)", _rec getOrDefault ["transportPhase", ""]]] call AIC_T_check;
_t = time;
waitUntil { call _fnc_step; time - _t > 25 };
[_id, [_heli] call AIC_fnc_isLanded && { (call _fnc_aboard) == 8 } && { (_rec get "task") isEqualTo "TRANSPORTED" },
    format ["it stays there while there is none (%1 aboard, %2)", call _fnc_aboard, _rec get "task"]] call AIC_T_check;

// the next hour; this time it is taken back when the helicopter is nearly there
_assault set ["hHour", time + 60];
_t = time;
waitUntil { call _fnc_step; time - _t > 150 || { "airGone" in _tr && { (call _fnc_toDrop) < AIC_AIR_BACK - 100 } } };
private _again = "airGone" in _tr;
_left = round (call _fnc_toDrop);
[_id, _again && { _left < AIC_AIR_BACK }, format ["at the next hour it takes off again (%1 s, %2 m to go)", round (time - _t), _left]] call AIC_T_check;
_assault deleteAt "hHour";
_t = time;
waitUntil { call _fnc_step; time - _t > 120 || { (call _fnc_aboard) == 0 } };
[_id, _again && { (call _fnc_aboard) == 0 } && { ((leader _squad) distance2D _pickup) > 1000 } && { ({ alive _x } count units _squad) == 8 },
    format ["taken back when it is nearly there: it flies on and sets the squad down (%1 aboard after %2 s, %3 m from the pickup)", call _fnc_aboard, round (time - _t), round ((leader _squad) distance2D _pickup)]] call AIC_T_check;
