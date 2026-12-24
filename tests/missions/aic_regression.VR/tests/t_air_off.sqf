// an assault is called off altogether while a helicopter is on its way to it (AIC_fnc_assaultCycle, AIC_fnc_airBack):
// it sets its squad down where it took off, or at the place of ours the squad is to go to, not alone at the assembly area
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AIROFF";
private _c = [west, [
    ["hHour", true], ["useArtillery", false], ["useAir", true], ["useTransport", true], ["useAirlift", false], ["useParadrop", false], ["useFastRope", false],
    ["heliTransportDistance", 1500], ["transportMinDistance", 1000], ["transportWaves", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["nightAssaults", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _base = [_c, [-2100, 0] call AIC_T_at, "OffBase", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
// (their headquarters is there too, not in the middle of the map: that would be the nearest place to go back to)
_c set ["hq", +(_base get "pos")];
([_c, "BASE_HQ"] call AIC_fnc_getObjective) set ["pos", +(_base get "pos")];
private _obj = [_c, [2000, 0] call AIC_T_at, "OffTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
_obj set ["urban", false];
private _oid = _obj get "id";
["B_Heli_Transport_01_F", [-2000, -200] call AIC_T_at] call AIC_T_veh;
["B_Heli_Transport_01_F", [-2000, 400] call AIC_T_at] call AIC_T_veh;
private _squads = [[west, [-2000, 0] call AIC_T_at, 8] call AIC_T_squad, [west, [-2000, 200] call AIC_T_at, 8] call AIC_T_squad];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";

private _next = 0;
private _fnc_step = {
    sleep 0.5;
    if (time < _next) exitWith {};
    _next = time + 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_transportCycle;
};

// one flight: called off _out m from the pickup, the squad is to get out near _where ([] = its pickup)
private _fnc_flight = {
    params ["_squad", "_out", "_where", "_name"];
    private _rec = _gd get hashValue _squad;
    [_c, _squad, "ATTACK", _obj get "pos", _oid] call AIC_fnc_issueOrder;
    private _assault = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_oid, createHashMap];
    private _tr = _gd getOrDefault [hashValue (_rec getOrDefault ["transport", grpNull]), createHashMap];
    private _heli = _tr getOrDefault ["transportVeh", objNull];
    private _ok = (_rec get "task") isEqualTo "TRANSPORTED" && { _heli isKindOf "Helicopter" } && { (_assault getOrDefault ["state", ""]) isEqualTo "STAGE" };
    [_id, _ok, format ["setup, %1: an assault gathers and a squad goes there by helicopter (%2, %3)", _name, _rec get "task", _assault getOrDefault ["state", "-"]]] call AIC_T_check;
    if (!_ok) exitWith {};
    private _fnc_aboard = { { alive _x && { (objectParent _x) isEqualTo _heli } } count units _squad };

    private _t = time;
    waitUntil { call _fnc_step; time - _t > 170 || { "airSince" in _tr } };
    private _pickup = +(_tr getOrDefault ["pickupPos", [0, 0, 0]]);
    private _drop = +(_tr getOrDefault ["dropPos", [0, 0, 0]]);
    _assault set ["hHour", time + 60];
    _t = time;
    waitUntil { call _fnc_step; time - _t > 120 || { "airGone" in _tr && { (_heli distance2D _pickup) > _out } } };
    [_id, "airGone" in _tr && { (_heli distance2D _pickup) > _out } && { (_heli distance2D _drop) > AIC_AIR_BACK } && { (call _fnc_aboard) == 8 },
        format ["setup, %1: it is on its way (%2 m out, %3 m to go, %4 aboard)", _name, round (_heli distance2D _pickup), round (_heli distance2D _drop), call _fnc_aboard]] call AIC_T_check;

    // the assault is called off the way an operation does it (AIC_fnc_operationCycle)
    _assault set ["callOff", true];
    [_c] call AIC_fnc_assaultCycle;
    private _final = _rec getOrDefault ["final", createHashMap];
    [_id, !(_oid in (_c get "assaults")) && { (_final getOrDefault ["task", ""]) isEqualTo "DEFEND" } && { (_rec get "task") isEqualTo "TRANSPORTED" },
        format ["setup, %1: the assault is gone, the squad aboard is to go to '%2' (%3)", _name, _final getOrDefault ["objective", "-"], _final getOrDefault ["task", "-"]]] call AIC_T_check;
    _t = time;
    private _least = 1e6;
    waitUntil {
        call _fnc_step;
        _least = _least min (_heli distance2D _drop);
        time - _t > 240 || { (call _fnc_aboard) == 0 }
    };
    private _to = [_where, _pickup] select (_where isEqualTo []);
    private _lead = leader _squad;
    [_id, (call _fnc_aboard) == 0 && { (_lead distance2D _to) < 600 } && { ({ alive _x } count units _squad) == 8 },
        format ["%1: out after %2 s, %3 m from there, %4 alive (%5 aboard)", _name, round (time - _t), round (_lead distance2D _to), { alive _x } count units _squad, call _fnc_aboard]] call AIC_T_check;
    [_id, (call _fnc_aboard) == 0 && { (_lead distance2D _drop) > AIC_AIR_BACK }, format ["%1: %2 m from the old landing zone (the helicopter came as near as %3 m)", _name, round (_lead distance2D _drop), round _least]] call AIC_T_check;
    _t = time;
    waitUntil { call _fnc_step; time - _t > 40 || { (_rec get "task") isEqualTo "DEFEND" } };
    [_id, (_rec get "task") isEqualTo "DEFEND", format ["%1: the squad has its order to defend there (%2)", _name, _rec get "task"]] call AIC_T_check;
};

[_squads select 0, 600, [], "back to the pickup"] call _fnc_flight;
// farther out, with a place of ours not far from its way: the squad is sent there (AIC_REGROUP_FAR)
private _middle = [_c, [-300, 500] call AIC_T_at, "OffMiddle", 100, 1, "MARKER"] call AIC_fnc_addObjective;
_middle set ["owner", west];
// (a place whose assault was called off is left alone for a while)
{ _obj deleteAt _x } forEach ["failedUntil", "failReason"];
[_squads select 1, 1600, _middle get "pos", "to the place in the middle"] call _fnc_flight;
