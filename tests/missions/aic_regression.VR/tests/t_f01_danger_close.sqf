// F01: no CAS on top of friendly troops: a squad member away from his leader,
// men outside the commander's groups (as a player's are), allies, vehicle
// crews, a low helicopter. Each time the same strike goes ahead once they are gone
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F01";
private _cls = "B_Plane_CAS_01_dynamicLoadout_F";
if !(isClass (configFile >> "CfgVehicles" >> _cls)) exitWith { [_id, format ["no %1 class", _cls]] call AIC_T_skip; };

private _tgt = [0, 3000] call AIC_T_at;
private _friendI = west getFriend independent;
private _c = [west, [
    ["useAir", true], ["useArtillery", false], ["airCooldown", 0], ["useTransport", false], ["jevEnabled", false]
]] call AIC_T_cmd;
([_cls, [0, 0] call AIC_T_at] call AIC_T_veh) params ["_plane", "_pg"];
_plane allowDamage false;
private _far = [west, _tgt getPos [900, 180], 4] call AIC_T_squad;
private _eg = [east, _tgt, 4] call AIC_T_squad;
{ _x setCombatMode "BLUE"; { _x disableAI "ALL"; _x allowDamage false; } forEach units _x; } forEach [_far, _eg];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _pg, createHashMap];
[_id, (_rec getOrDefault ["type", ""]) == "PLANE" && { (hashValue _far) in (_c get "groupData") }, "setup: the plane and the squad are registered"] call AIC_T_check;

// one support cycle with the plane free and the target fresh: is it sent?
private _more = [];
private _fnc_strike = {
    [_pg] call AIC_fnc_clearWaypoints;
    _pg setVariable ["AIC_airLoiterWp", -1];
    _rec set ["task", "IDLE"];
    _rec set ["taskPos", []];
    _plane setFuel 1;
    _c set ["lastAirTime", -1e6];
    private _contact = createHashMapFromArray [
        ["pos", _tgt], ["group", _eg], ["type", "INF"], ["power", 4], ["lastSeen", time], ["known", units _eg]
    ];
    _c set ["knownEnemies", [_contact]];
    _c set ["threats", [createHashMapFromArray [["pos", _tgt], ["power", 4], ["count", 1], ["contacts", [_contact]]]]];
    if (_more isNotEqualTo []) then {
        _c set ["knownEnemies", [_contact] + _more];
        _c set ["threatGridTime", -1];
        [_c] call AIC_fnc_clusterThreats;
    };
    private _r = [_c] call AIC_fnc_supportCycle;
    (_r param [1, false]) && { (_rec getOrDefault ["task", ""]) == "SUPPORT" }
};
[_id, call _fnc_strike, "a target with no friendly near it gets CAS (the squad is 900 m away)"] call AIC_T_check;

// an aircraft 450 m from the men makes one cluster with them, and they are 340 m from its middle
_more = [createHashMapFromArray [["pos", _tgt getPos [450, 0]], ["group", grpNull], ["type", "HELI"], ["power", 12], ["airborne", true], ["lastSeen", time]]];
private _sent = call _fnc_strike;
private _middle = ((_c get "threats") select 0) get "pos";
private _aim = _rec getOrDefault ["taskPos", []];
[_id, _sent && { (_middle distance2D _tgt) > 300 } && { _aim isNotEqualTo [] } && { (_aim distance2D _tgt) < 1 }, format ["CAS goes to the men on the ground (%1 m off), not to the middle of the cluster (%2 m off)", if (_aim isEqualTo []) then { -1 } else { round (_aim distance2D _tgt) }, round (_middle distance2D _tgt)]] call AIC_T_check;
_more = [];

private _near = _tgt getPos [120, 90];
private _fnc_case = {
    params ["_what", "_away"];
    private _held = !(call _fnc_strike) && { (_rec getOrDefault ["task", ""]) == "IDLE" };
    call _away;
    // (a deleted man is still listed until the next frame)
    sleep 0.2;
    private _goes = call _fnc_strike;
    [_id, _held && { _goes }, format ["%1 120 m from the target holds CAS back, gone it is flown (held %2, flown %3)", _what, _held, _goes]] call AIC_T_check;
};

private _man = (units _far) select 3;
private _was = getPosATL _man;
_man setPosATL _near;
["one man of a squad whose leader is far away", { _man setPosATL _was; }] call _fnc_case;

private _other = [west, _near, 1] call AIC_T_squad;
_other setVariable ["AIC_exclude", true];
["a man of a group not under command", { { deleteVehicle _x; } forEach units _other; }] call _fnc_case;

west setFriend [independent, 1];
independent setFriend [west, 1];
private _ally = [independent, _near, 1] call AIC_T_squad;
{ _x disableAI "ALL"; } forEach units _ally;
// (the same man counts no more once his side is hostile)
["an allied man", { west setFriend [independent, 0]; independent setFriend [west, 0]; }] call _fnc_case;
{ deleteVehicle _x; } forEach units _ally;
west setFriend [independent, _friendI];
independent setFriend [west, _friendI];

(["B_MRAP_01_F", _near] call AIC_T_veh) params ["_car", "_cg"];
_cg setVariable ["AIC_exclude", true];
["a crewed car", { { deleteVehicle _x; } forEach (units _cg); }] call _fnc_case;
[_id, alive _car && { crew _car isEqualTo [] }, "(the empty car left there does not count)"] call AIC_T_check;
deleteVehicle _car;

private _heli = createVehicle ["B_Heli_Light_01_F", _near, [], 0, "FLY"];
private _hg = createVehicleCrew _heli;
_hg setVariable ["AIC_exclude", true];
_heli allowDamage false;
private _fnc_heliAt = { params ["_h"]; _heli setPosATL [_near select 0, _near select 1, _h]; _heli setVelocity [0, 0, 0]; };
[25] call _fnc_heliAt;
["a helicopter 25 m up", { [150] call _fnc_heliAt; }] call _fnc_case;
{ deleteVehicle _x; } forEach (units _hg);
deleteVehicle _heli;
