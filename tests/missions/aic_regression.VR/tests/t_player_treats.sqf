// a badly wounded man (AIC_fnc_manDown) healed by somebody the commander does not know, a player or Zeus:
// he gets up and goes back to his squad, or is a group of his own when none is near (AIC_fnc_woundedCycle)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PTREATS";
private _c = [west, [["woundedCare", true], ["woundedSearch", false], ["woundedPoint", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false]]] call AIC_T_cmd;
private _squad = [west, [900, 0] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _men = (units _squad) - [leader _squad];
private _down = _men select [0, 4];
{
    _x setVariable ["AIC_fate", [time, true]];
    [_x, "head", 1.5, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit;
} forEach _down;
sleep 3;
_down params ["_healed", "_far", "_left", "_byEngine"];
// (nobody of the squad may help: the cycle is not to send anybody)
private _rec = (_c get "groupData") get hashValue _squad;
private _fnc_cycle = { _rec set ["lastHit", time]; [_c] call AIC_fnc_woundedCycle };
{ _x setPosATL ([900, 2500 + 20 * _forEachIndex] call AIC_T_at) } forEach [_far, _left];
call _fnc_cycle;
[_id, (_down findIf { !alive _x || { (lifeState _x) isNotEqualTo "INCAPACITATED" } || { _x in units _squad } || { (damage _x) < 0.45 } }) < 0, format ["setup: four men down, each with damage that can be healed (%1)", _down apply { [lifeState _x, damage _x] }]] call AIC_T_check;

{ _x setDamage 0.25 } forEach [_healed, _far];
call _fnc_cycle;
sleep 5;
[_id, _healed in units _squad && { !captive _healed } && { (lifeState _healed) isNotEqualTo "INCAPACITATED" } && { (damage _healed) < 0.3 }, format ["healed beside his squad he gets up and is back in it (%1)", lifeState _healed]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_id, !captive _far && { (lifeState _far) isNotEqualTo "INCAPACITATED" } && { (group _far) isNotEqualTo _squad } && { (group _far) in (_c get "groups") }, format ["healed with no squad near he gets up in a group of his own (%1)", lifeState _far]] call AIC_T_check;
[_id, (lifeState _left) isEqualTo "INCAPACITATED" && { captive _left }, "one nobody healed stays down"] call AIC_T_check;

// --- does the engine's own healing work on a man who is unconscious? ------------------------------------
private _helper = [west, (getPosATL _byEngine) getPos [2, 90], 1] call AIC_T_squad;
_helper setVariable ["AIC_exclude", true];
private _h = leader _helper;
_h addItem "FirstAidKit";
_h action ["HealSoldier", _byEngine];
private _t0 = time;
waitUntil { sleep 1; (damage _byEngine) < 0.45 || { time - _t0 > 20 } };
if ((damage _byEngine) < 0.45) then {
    call _fnc_cycle;
    sleep 5;
    [_id, (lifeState _byEngine) isNotEqualTo "INCAPACITATED" && { _byEngine in units _squad }, format ["one healed with the engine's action (damage %1 after %2 s) gets up", damage _byEngine, round (time - _t0)]] call AIC_T_check;
} else {
    [_id, "the engine's action HealSoldier did nothing for an unconscious man within 20 s"] call AIC_T_skip;
};
