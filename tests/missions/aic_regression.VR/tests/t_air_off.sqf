// an assault is called off altogether while a helicopter is on its way to it (AIC_fnc_assaultCycle, AIC_fnc_airBack):
// it turns round and sets its squad down where it took off, not alone at the assembly area
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AIROFF";
private _c = [west, [
    ["hHour", true], ["useArtillery", false], ["useAir", true], ["useTransport", true], ["useAirlift", false], ["useParadrop", false], ["useFastRope", false],
    ["heliTransportDistance", 1500], ["transportMinDistance", 1000], ["transportWaves", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _base = [_c, [-2100, 0] call AIC_T_at, "OffBase", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _obj = [_c, [2000, 0] call AIC_T_at, "OffTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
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

private _next = 0;
private _fnc_step = {
    sleep 0.5;
    if (time < _next) exitWith {};
    _next = time + 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_transportCycle;
};
private _fnc_aboard = { { alive _x && { (objectParent _x) isEqualTo _heli } } count units _squad };

private _t = time;
waitUntil { call _fnc_step; time - _t > 170 || { "airSince" in _tr } };
private _pickup = +(_tr getOrDefault ["pickupPos", [0, 0, 0]]);
private _drop = +(_tr getOrDefault ["dropPos", [0, 0, 0]]);
_assault set ["hHour", time + 60];
_t = time;
waitUntil { call _fnc_step; time - _t > 90 || { "airGone" in _tr && { (_heli distance2D _pickup) > 600 } } };
[_id, "airGone" in _tr && { (_heli distance2D _pickup) > 600 } && { (_heli distance2D _drop) > AIC_AIR_BACK } && { (call _fnc_aboard) == 8 },
    format ["setup: it is on its way (%1 m out, %2 m to go, %3 aboard)", round (_heli distance2D _pickup), round (_heli distance2D _drop), call _fnc_aboard]] call AIC_T_check;

// the assault is called off the way an operation does it (AIC_fnc_operationCycle)
_assault set ["callOff", true];
[_c] call AIC_fnc_assaultCycle;
private _final = _rec getOrDefault ["final", createHashMap];
[_id, !(_oid in (_c get "assaults")) && { (_final getOrDefault ["task", ""]) isEqualTo "DEFEND" } && { (_rec get "task") isEqualTo "TRANSPORTED" },
    format ["setup: the assault is gone, the squad aboard is to go home (%1 at '%2')", _final getOrDefault ["task", "-"], _final getOrDefault ["objective", "-"]]] call AIC_T_check;
_t = time;
private _least = 1e6;
waitUntil {
    call _fnc_step;
    _least = _least min (_heli distance2D _drop);
    time - _t > 240 || { (call _fnc_aboard) == 0 }
};
private _lead = leader _squad;
[_id, (call _fnc_aboard) == 0 && { (_lead distance2D _pickup) < 500 } && { ({ alive _x } count units _squad) == 8 },
    format ["it brings the squad home: out after %1 s, %2 m from the pickup, %3 alive (%4 aboard)", round (time - _t), round (_lead distance2D _pickup), { alive _x } count units _squad, call _fnc_aboard]] call AIC_T_check;
[_id, _least > AIC_AIR_BACK, format ["and was never nearer than %1 m to the old landing zone", round _least]] call AIC_T_check;
_t = time;
waitUntil { call _fnc_step; time - _t > 40 || { (_rec get "task") isEqualTo "DEFEND" } };
[_id, (_rec get "task") isEqualTo "DEFEND", format ["the squad has its order to defend there (%1)", _rec get "task"]] call AIC_T_check;
