// in calm times a truck stands near the front (AIC_fnc_frontTrucks): one of two, at the place with the most squads, and
// the main base keeps the other; it drives there, parks and is the one a squad there gets; when the place is
// attacked it belongs to the main base again
#include "\z\aic\addons\main\script_component.hpp"
private _id = "FRONTTRUCK";
private _c = [west, [["ridesForAttack", true], ["manageGarrisons", true], ["garrisonMovesPerCycle", 0], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false],
    ["manageDynSim", false], ["cacheDistance", 0], ["transportMinDistance", 1200], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _af = [14560, 16640, 0];
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
{ _hq set _x; } forEach [["pos", +_af], ["radius", 400], ["owner", west]];
{ _hq deleteAt _x; } forEach ["parkPlaces", "parkClaims", "garrisonLayout"];
_c set ["hq", +_af];
private _town = [_c, [14039, 18600, 0], "Front town", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _tid = _town get "id";
private _enemy = [_c, [12950, 15041, 0], "Front enemy", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_enemy set ["owner", east];
private _trucks = [];
private _fnc_truck = {
    params ["_n"];
    (["B_Truck_01_transport_F", [_af getPos [40 + 60 * _n, 20], 150] call AIC_fnc_roadPos] call AIC_T_veh) params ["_v", "_g"];
    _trucks pushBack [_v, _g];
};
[0] call _fnc_truck;
private _squads = [[60, 200], [90, 20]] apply { [west, (_town get "pos") getPos _x, 6] call AIC_T_squad };
sleep 2;
private _fnc_update = {
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
};
call _fnc_update;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_front = { _trucks select { (((_x select 1) call _fnc_rec) getOrDefault ["frontHome", ""]) isEqualTo _tid } };
_c set ["operation", createHashMap];
[_c] call AIC_fnc_frontTrucks;
[_id, count _hq > 0 && { (call _fnc_front) isEqualTo [] } && { (((_squads select 0) call _fnc_rec) getOrDefault ["home", ""]) isEqualTo _tid },
    format ["one truck only: it stays at the main base (squads at home at '%1')", ((_squads select 0) call _fnc_rec) getOrDefault ["home", ""]]] call AIC_T_check;
[1] call _fnc_truck;
sleep 1;
call _fnc_update;
[_c, true] call AIC_fnc_garrisonCycle;
_town set ["alarmTime", time - AIC_LIFE_CALM + 60]; // (no "alarmPos": not attacked any more, only not calm yet)
[_c] call AIC_fnc_frontTrucks;
[_id, (call _fnc_front) isEqualTo [], "the last alarm there is not long ago: none goes there"] call AIC_T_check;
_town deleteAt "alarmTime";
{ (_x select 1) setVariable ["AIC_hold", true]; } forEach _trucks;
[_c] call AIC_fnc_frontTrucks;
[_id, (call _fnc_front) isEqualTo [], "both are told to stay where they are: none goes there"] call AIC_T_check;
{ (_x select 1) setVariable ["AIC_hold", nil]; } forEach _trucks;
[_c] call AIC_fnc_frontTrucks;
[_c] call AIC_fnc_frontTrucks;
private _front = call _fnc_front;
[_id, count _front == 1, format ["two trucks and a quiet town with two squads: %1 belongs there now", count _front]] call AIC_T_check;
if (count _front != 1) exitWith {};
(_front select 0) params ["_v", "_g"];
private _rec = _g call _fnc_rec;

// --- it drives there and parks --------------------------------------------------------------------
{ ((_x select 1) call _fnc_rec) set ["taskTime", time - AIC_DEPOT_DELAY - 1]; } forEach _trucks;
[_c] call AIC_fnc_garrisonCycle;
private _other = ((_trucks - _front) select 0) select 1;
[_id, (_rec get "task") isEqualTo "DEFEND" && { (_rec get "objective") isEqualTo _tid } && { (_rec get "home") isEqualTo _tid } && { ((_other call _fnc_rec) get "home") isEqualTo AIC_BASE_ID },
    format ["it is sent there (%1 '%2'), the other one is at home at '%3'", _rec get "task", _rec get "objective", (_other call _fnc_rec) get "home"]] call AIC_T_check;
private _place = [];
// (a place it cannot get to is changed for another on the way: AIC_fnc_monitorVehiclePosts)
private _fnc_place = {
    _place = [];
    { if ((_y select 0) isEqualTo _v) exitWith { _place = ((_town getOrDefault ["parkPlaces", []]) select _x) select 0 }; } forEach (_town getOrDefault ["parkClaims", createHashMap]);
};
call _fnc_place;
private _t = time;
waitUntil { sleep 5; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; call _fnc_place; (_place isNotEqualTo [] && { _v distance2D _place < 15 } && { abs (speed _v) < 1 }) || { time - _t > 480 } };
[_id, _place isNotEqualTo [] && { _v distance2D _place < 15 }, format ["it stands in its parking place in the town after %1 s (%2 m from it)", round (time - _t), if (_place isEqualTo []) then { -1 } else { round (_v distance2D _place) }]] call AIC_T_check;

// --- who gets it ------------------------------------------------------------------------------------
{ ((_x select 1) call _fnc_rec) set ["task", "DEFEND"]; } forEach _trucks;
private _by = [_c, _squads select 0, _enemy get "pos"] call AIC_fnc_findTransport;
private _errand = [_c, (_town get "pos") getPos [700, 165], 4000] call AIC_fnc_errandTruck;
[_id, _by isEqualTo _g && { (_errand param [1, objNull]) isEqualTo ((_trucks - _front) select 0 select 0) }, "a squad there gets this truck, an errand 700 m from it the other one"] call AIC_T_check;

// --- attacked ----------------------------------------------------------------------------------------
_town set ["alarmTime", time];
_town set ["alarmPos", (_town get "pos") getPos [300, 0]];
_g setVariable ["AIC_hold", true];
[_c] call AIC_fnc_frontTrucks;
[_id, (_rec getOrDefault ["frontHome", ""]) isEqualTo _tid, "the town is attacked, but the truck is told to stay: its place is still there"] call AIC_T_check;
_g setVariable ["AIC_hold", nil];
[_c] call AIC_fnc_frontTrucks;
_rec set ["taskTime", time - AIC_DEPOT_DELAY - 1];
[_c] call AIC_fnc_garrisonCycle;
[_id, !("frontHome" in _rec) && { (_rec get "home") isEqualTo AIC_BASE_ID }, format ["the town is attacked: it belongs to '%1' again", _rec get "home"]] call AIC_T_check;
