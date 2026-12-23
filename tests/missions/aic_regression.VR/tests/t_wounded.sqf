// badly wounded men (AIC_fnc_manHit, AIC_fnc_woundedCycle): one who is down leaves the squad, a
// medic gets him up again, without a medic he is bandaged, carried away from the enemy and fetched
// by a truck; untreated he dies. One who rode in a truck while he was down gets up as well
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WOUNDED";
private _c = [west, [
    ["woundedCare", true], ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false]
]] call AIC_T_cmd;
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
private _squad = [west, [900, 0] call AIC_T_at, 6] call AIC_T_squad;
private _medic = _squad createUnit ["B_medic_F", [905, 5] call AIC_T_at, [], 0, "NONE"];
(["B_Truck_01_transport_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_entry = { params ["_u"]; private _l = _c getOrDefault ["wounded", []]; private _i = _l findIf { (_x get "unit") isEqualTo _u }; if (_i < 0) then { createHashMap } else { _l select _i } };
// what the engine asks when he is hit, with the decision made beforehand
private _fnc_hit = {
    params ["_u", "_dmg", "_lives"];
    _u setVariable ["AIC_fate", [time, _lives]];
    [_u, "head", _dmg, objNull, "", -1, objNull, "", true, 0] call AIC_fnc_manHit
};
private _fnc_until = {
    params ["_code", "_max"];
    private _t = time;
    waitUntil { sleep 3; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_woundedCycle; call _code || { time - _t > _max } };
    round (time - _t)
};
private _men = (units _squad) - [leader _squad, _medic];

// --- the hit --------------------------------------------------------------------------------------
private _a = _men select 0;
private _r = [_a, 0.4, true] call _fnc_hit;
[_id, isNil "_r", "a light hit is left to the engine"] call AIC_T_check;
_r = [_a, 1.5, false] call _fnc_hit;
[_id, isNil "_r" && { (_a getVariable ["AIC_down", -1]) < 0 }, "one that kills him is too"] call AIC_T_check;
_r = [_a, 1.5, true] call _fnc_hit;
sleep 2;
[_id, !isNil "_r" && { _r <= 0.8 } && { alive _a } && { lifeState _a == "INCAPACITATED" } && { captive _a }, format ["or he goes down (%1, captive %2)", lifeState _a, captive _a]] call AIC_T_check;
[_id, !(_a in units _squad) && { count ([_a] call _fnc_entry) > 0 } && { ((_c getOrDefault ["lossLog", []]) findIf { (_x select 1) == "U" }) >= 0 } && { !((group _a) in (_c get "groups")) },
    format ["he is out of his squad (%1 left) and counts as a loss", count units _squad]] call AIC_T_check;

// --- a medic ----------------------------------------------------------------------------------------
private _s = [{ _a in units _squad }, 150] call _fnc_until;
[_id, _a in units _squad && { !captive _a } && { (damage _a) < 0.3 }, format ["the medic gets him up, he is back in his squad after %1 s", _s]] call AIC_T_check;
sleep 14;
private _p = getPosATL _a;
_squad move ([900, 80] call AIC_T_at);
_s = time;
waitUntil { sleep 2; (_a distance2D _p) > 25 || { time - _s > 60 } };
[_id, (_a distance2D _p) > 25, format ["and moves with it (%1 m in %2 s, %3)", round (_a distance2D _p), round (time - _s), animationState _a]] call AIC_T_check;

// --- no medic ----------------------------------------------------------------------------------------
deleteVehicle _medic;
{ (group _x) move getPosATL _x } forEach [leader _squad];
sleep 8;
private _b = _men select 1;
private _enemy = (getPosATL _b) getPos [450, 90];
_c set ["knownEnemies", [createHashMapFromArray [["group", grpNull], ["pos", _enemy], ["power", 4], ["lastSeen", time], ["type", "INF"], ["err", 0]]]];
_c set ["threatGridTime", -1]; _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
[_b, 1.5, true] call _fnc_hit;
sleep 2;
private _from = getPosATL _b;
_s = [{ (([_b] call _fnc_entry) getOrDefault ["state", ""]) isEqualTo "STABLE" }, 180] call _fnc_until;
[_id, (([_b] call _fnc_entry) getOrDefault ["state", ""]) isEqualTo "STABLE" && { alive _b }, format ["without a medic he is bandaged after %1 s", _s]] call AIC_T_check;
[_id, (_b distance2D _from) > 10 && { (_b distance2D _enemy) > (_from distance2D _enemy) } && { isNull attachedTo _b } && { ((getPosATL _b) select 2) < 0.5 },
    format ["and carried %1 m away from the enemy", round (_b distance2D _from)]] call AIC_T_check;
[_c] call AIC_fnc_woundedCycle;
[_id, count ((_tg call _fnc_rec) getOrDefault ["errand", createHashMap]) == 0, "no truck comes while the enemy is near"] call AIC_T_check;

// --- fetched -----------------------------------------------------------------------------------------
_c set ["knownEnemies", []];
_c set ["threatGridTime", -1]; _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
[_c] call AIC_fnc_woundedCycle;
[_id, ((_tg call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] isEqualTo "EVAC", "then the truck sets out"] call AIC_T_check;
_s = [{ (objectParent _b) isEqualTo _truck }, 240] call _fnc_until;
[_id, (objectParent _b) isEqualTo _truck, format ["he is aboard after %1 s", _s]] call AIC_T_check;
private _store = [_c, _hq, "men", 0] call AIC_fnc_baseStock;
_s = [{ isNull _b || { !alive _b } }, 240] call _fnc_until;
[_id, isNull _b && { (_c getOrDefault ["broughtBack", 0]) == 1 } && { ([_c, _hq, "men", 0] call AIC_fnc_baseStock) >= _store }, format ["and at the base after %1 s, one more man in store", _s]] call AIC_T_check;

// --- nobody there ----------------------------------------------------------------------------------------
private _d = _men select 2;
[_d, 1.5, true] call _fnc_hit;
sleep 2;
_d setPosATL ([2000, 600] call AIC_T_at);
([_d] call _fnc_entry) set ["since", time - AIC_WOUND_BLEED - 1];
[_c] call AIC_fnc_woundedCycle;
sleep 0.5;
[_c] call AIC_fnc_woundedCycle;
[_id, !alive _d && { (_c getOrDefault ["wounded", []]) isEqualTo [] }, "one nobody comes to dies"] call AIC_T_check;

// --- treated after a ride ----------------------------------------------------------------------------------
// (as at a base: he is taken out of the truck unconscious and lies there as "deadstate", which no move leads out of)
private _e = _men select 3;
private _ldr = leader _squad;
[_e, 1.5, true] call _fnc_hit;
sleep 2;
private _van = createVehicle ["B_Truck_01_transport_F", (getPosATL _ldr) getPos [15, 180], [], 0, "NONE"];
[_e, "moveInCargo", _van] call AIC_fnc_do;
_s = time;
waitUntil { sleep 0.5; (objectParent _e) isEqualTo _van || { time - _s > 15 } };
private _in = (objectParent _e) isEqualTo _van;
sleep 2;
[_e, "moveOut"] call AIC_fnc_do;
_s = time;
waitUntil { sleep 0.5; isNull objectParent _e || { time - _s > 15 } };
sleep 3;
private _lay = animationState _e;
[_id, _in && { isNull objectParent _e } && { lifeState _e == "INCAPACITATED" } && { [_c, [_e] call _fnc_entry, 0.25] call AIC_fnc_manUp },
    format ["a man rides in a truck unconscious, is taken out (%1) and treated", _lay]] call AIC_T_check;
deleteVehicle _van;
sleep 15;
private _stood = animationState _e;
_p = getPosATL _e;
_e doMove (_p getPos [60, 0]);
_s = time;
waitUntil { sleep 1; (_e distance2D _p) > 25 || { time - _s > 60 } };
[_id, _e in units _squad && { (_e distance2D _p) > 25 }, format ["he gets up as well (%1) and walks %2 m in %3 s (%4)", _stood, round (_e distance2D _p), round (time - _s), animationState _e]] call AIC_T_check;
