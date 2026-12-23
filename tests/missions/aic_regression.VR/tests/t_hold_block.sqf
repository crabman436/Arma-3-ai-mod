// a roadblock on the edge of a town of ours: a squad, a tank, a truck and a manned gun, all told to stay
// ("AIC_hold"), left alone for five minutes with the commander at work and an attack going on beside it:
// nothing moves away (AIC_fnc_mayTake, AIC_fnc_holdPost)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HOLDBLOCK";
private _c = [west, createHashMapFromArray [
    ["autoObjectives", false], ["loopInterval", 10], ["replanMinInterval", 10], ["orderDelay", 0], ["aggression", 1],
    ["useAir", false], ["useRecon", false], ["useHeadlessClients", false], ["jevEnabled", false], ["manageDynSim", false], ["cacheDistance", 0]
]] call AIC_fnc_createCommander;
private _townPos = [1500, 0] call AIC_T_at;
private _town = [_c, _townPos, "BlockTown", 300, 2, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _village = [_c, _townPos getPos [1200, 90], "BlockVillage", 150, 3, "MARKER"] call AIC_fnc_addObjective;
{ _village set _x } forEach [["owner", east], ["ownerTime", time]];
private _enemy = [east, _townPos getPos [1200, 90], 4] call AIC_T_squad;

// the roadblock, on the side of the village
private _post = _townPos getPos [260, 90];
private _squad = [west, _post, 6] call AIC_T_squad;
(["B_MBT_01_cannon_F", _post getPos [25, 0]] call AIC_T_veh) params ["_tank", "_tankG"];
(["B_Truck_01_transport_F", _post getPos [25, 180]] call AIC_T_veh) params ["_truck", "_truckG"];
(["B_HMG_01_high_F", _post getPos [15, 90]] call AIC_T_veh) params ["_gun", "_gunG"];
{ _x setVariable ["AIC_hold", true, true] } forEach [_squad, _tankG, _truckG, _gunG];
// the others: two squads in the town, four to attack with
{ [west, _townPos getPos [80, _x], 8] call AIC_T_squad } forEach [0, 180];
private _attackers = [60, 80, 100, 120] apply { [west, _townPos getPos [550, _x], 8] call AIC_T_squad };
sleep 3;
private _start = [_tank, _truck, _gun] apply { getPosATL _x };
private _gd = _c get "groupData";
private _most = [0, 0, 0];
private _mostMen = 0;
private _attacks = 0;
private _seats = 1e6;
private _t0 = time;
while { time - _t0 < 300 } do {
    sleep 5;
    { if (alive _x) then { _most set [_forEachIndex, (_most select _forEachIndex) max (_x distance2D (_start select _forEachIndex))] } } forEach [_tank, _truck, _gun];
    { if (alive _x) then { _mostMen = _mostMen max (_x distance2D _post) } } forEach (units _squad);
    _seats = _seats min ({ alive _x && { !isNull objectParent _x } } count (units _tankG));
    _attacks = _attacks max ({ ((_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isEqualTo "ATTACK" } count (allGroups select { side _x isEqualTo west }));
};
private _tasks = [_squad, _tankG, _truckG, _gunG] apply { private _r = _gd getOrDefault [hashValue _x, createHashMap]; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] };
[_id, _attacks > 0, format ["the army attacks beside it meanwhile (%1 squads at once)", _attacks]] call AIC_T_check;
[_id, _most select 0 < 10 && { _seats > 0 }, format ["the tank stays (%1 m at most, %2)", (_most select 0) toFixed 1, _tasks select 1]] call AIC_T_check;
[_id, _most select 1 < 10, format ["the truck stays (%1 m at most, %2)", (_most select 1) toFixed 1, _tasks select 2]] call AIC_T_check;
[_id, _most select 2 < 10 && { !alive _gun || { alive gunner _gun } }, format ["the gun is manned and stays (%1 m, %2)", (_most select 2) toFixed 1, _tasks select 3]] call AIC_T_check;
[_id, _mostMen < 2 * AIC_HOLD_RADIUS, format ["the squad stays (no man farther than %1 m from its post, %2)", round _mostMen, _tasks select 0]] call AIC_T_check;
[_id, ((_tasks apply { _x select 0 }) arrayIntersect ["ATTACK", "REINFORCE", "PATROL", "TRANSPORT", "RETREAT"]) isEqualTo [], format ["none of them has another job (%1)", _tasks]] call AIC_T_check;
