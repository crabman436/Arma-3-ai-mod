// squads told to hold ("AIC_hold") stay where the mission maker put them (AIC_fnc_garrisonCycle):
// near a town of ours but outside it, also one that comes after the first cycle, and a truck
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HOLDPOST";
private _c = [west, [
    ["manageGarrisons", true], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useRecon", false], ["jevEnabled", false],
    ["orderDelay", 0], ["useHeadlessClients", false], ["useVehicleParks", false]
]] call AIC_T_cmd;
private _townPos = [1500, 0] call AIC_T_at;
private _town = [_c, _townPos, "HoldTown", 300, 2, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _tid = _town get "id";
// 600 m north of the town: told to hold, not told; and one in the middle of it that is told to hold
private _post = _townPos getPos [600, 0];
private _hold = [west, _post, 6] call AIC_T_squad;
_hold setVariable ["AIC_hold", true];
private _free = [west, _townPos getPos [600, 30], 6] call AIC_T_squad;
private _inside = [west, _townPos getPos [60, 0], 6] call AIC_T_squad;
_inside setVariable ["AIC_hold", true];
// two trucks 600 m south, one told to hold
(["B_Truck_01_transport_F", _townPos getPos [600, 180]] call AIC_T_veh) params ["", "_truck"];
_truck setVariable ["AIC_hold", true];
(["B_Truck_01_transport_F", _townPos getPos [600, 170]] call AIC_T_veh) params ["", "_other"];
sleep 1;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_say = { private _r = _this call _fnc_rec; format ["%1 '%2' at %3", _r getOrDefault ["task", ""], _r getOrDefault ["objective", ""], (_r getOrDefault ["taskPos", []]) apply { round _x }] };
private _fnc_cycle = { [_c] call AIC_fnc_registerGroups; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_garrisonCycle };
private _fnc_stays = {
    private _r = _this call _fnc_rec;
    (_r getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_r getOrDefault ["objective", "-"]) isEqualTo "" } && { count (_r getOrDefault ["outpost", []]) > 1 }
};
call _fnc_cycle;
[_id, (_hold call _fnc_stays) && { ((_hold call _fnc_rec) get "taskPos") distance2D _post < 30 }, format ["600 m from the town and told to hold: it stays there (%1)", _hold call _fnc_say]] call AIC_T_check;
[_id, ((_free call _fnc_rec) getOrDefault ["objective", ""]) isEqualTo _tid, format ["the squad beside it is not: it goes to the town (%1)", _free call _fnc_say]] call AIC_T_check;
[_id, ((_inside call _fnc_rec) getOrDefault ["home", ""]) isEqualTo _tid && { count ((_inside call _fnc_rec) getOrDefault ["outpost", []]) == 0 }, "one that holds in the middle of the town belongs to its garrison"] call AIC_T_check;
[_c, _inside, "DEFEND", _townPos, _tid, true] call AIC_fnc_issueOrder;
[_id, ((_inside call _fnc_rec) getOrDefault ["taskPos", [0, 0]]) distance2D (_townPos getPos [60, 0]) < 15 && { ((_inside call _fnc_rec) getOrDefault ["defendPostR", 0]) == AIC_HOLD_RADIUS }, format ["and holds exactly where it was placed (%1)", _inside call _fnc_say]] call AIC_T_check;
// two others defend the town, it has nothing to do: one more could go on patrol, but not this one
private _pals = [[90, 80], [90, 200]] apply { [west, _townPos getPos _x, 6] call AIC_T_squad };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_idle = { // what the idle squad gets, with the mark and without it
    params ["_on"];
    _inside setVariable ["AIC_hold", [nil, true] select _on];
    { private _q = _x call _fnc_rec; { _q set _x } forEach [["task", "DEFEND"], ["objective", _tid], ["taskPos", +_townPos], ["home", _tid], ["taskTime", time]] } forEach (_pals + [_free]);
    private _q = _inside call _fnc_rec;
    { _q set _x } forEach [["task", "IDLE"], ["objective", ""], ["home", _tid], ["taskTime", time]];
    [_c] call AIC_fnc_garrisonCycle;
    _q getOrDefault ["task", ""]
};
private _without = [false] call _fnc_idle;
private _with = [true] call _fnc_idle;
[_id, _without isEqualTo "PATROL" && { _with isEqualTo "DEFEND" }, format ["idle in the town with two others at its defence: on patrol without the mark (%1), at its post with it (%2)", _without, _with]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units _x) } forEach _pals;
{ (_x call _fnc_rec) set ["taskTime", time - AIC_DEPOT_DELAY - 5] } forEach [_truck, _other];
call _fnc_cycle;
[_id, ((_truck call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "IDLE" && { ((_other call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" },
    format ["a truck told to hold stays (%1), the other one is sent to the base (%2)", _truck call _fnc_say, _other call _fnc_say]] call AIC_T_check;

// --- one that comes later ------------------------------------------------------------------------
private _late = [west, _townPos getPos [700, 270], 6] call AIC_T_squad;
_late setVariable ["AIC_hold", true];
sleep 1;
call _fnc_cycle;
[_id, _late call _fnc_stays, format ["one that comes later stays as well (%1)", _late call _fnc_say]] call AIC_T_check;
[_id, _hold call _fnc_stays, format ["and the first one is still there (%1)", _hold call _fnc_say]] call AIC_T_check;

// --- the question itself ---------------------------------------------------------------------------
private _car = objectParent leader _truck;
[_id, ([_hold, leader _hold, _truck, _car, grpNull, objNull] apply { [_x] call AIC_fnc_mayTake }) isEqualTo [false, false, false, false, false, false]
    && { ([_free, leader _free, _other, objectParent leader _other] apply { [_x] call AIC_fnc_mayTake }) isEqualTo [true, true, true, true] }, "may be taken: the others, not those told to hold (group, man, vehicle)"] call AIC_T_check;

// --- it fell back and goes home to its post -------------------------------------------------------------
private _r = _hold call _fnc_rec;
// (told to stay when the town was its home already: nobody waits there for it)
private _fnc_coming = { (([_c] call AIC_fnc_garrisonStatus) getOrDefault [_tid, createHashMap]) getOrDefault ["incoming", -1] };
_r set ["home", _tid];
private _kept = call _fnc_coming;
_hold setVariable ["AIC_hold", nil];
private _comes = call _fnc_coming;
_hold setVariable ["AIC_hold", true];
_r set ["home", ""];
[_id, _kept >= 0 && { (_comes - _kept) > 0.5 }, format ["at its post it does not count as on its way to the town that was its home (%1 power is coming), without the mark it does (%2)", _kept, _comes]] call AIC_T_check;
{ _x setPosATL (_townPos getPos [700 + random 8, 180]) } forEach units _hold;
private _fnc_away = {
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _tid], ["taskPos", _townPos], ["home", _tid], ["outpost", []], ["taskTime", time], ["morale", 1], ["strength", 1], ["brokenUntil", -1]];
    { _r deleteAt _x } forEach ["recover", "refillDue"];
};
private _fnc_back = { [_c] call AIC_fnc_garrisonCycle; ((_r getOrDefault ["taskPos", [0, 0]]) distance2D _post) < 30 };
private _threats = _c getOrDefault ["threats", []];
call _fnc_away;
_r set ["recover", createHashMapFromArray [["phase", "WAIT"], ["spot", _townPos], ["base", _tid], ["place", ""], ["time", time]]];
private _recovering = call _fnc_back;
call _fnc_away;
_r set ["refillDue", [_tid, time]];
private _refit = call _fnc_back;
call _fnc_away;
_r set ["strength", 0.05];
private _weak = call _fnc_back;
call _fnc_away;
_c set ["threats", [createHashMapFromArray [["pos", _post getPos [200, 0]], ["power", 10], ["count", 4], ["vel", [0, 0, 0]], ["newestSeen", time], ["contacts", []]]]];
private _enemyThere = call _fnc_back;
_c set ["threats", _threats];
call _fnc_away;
private _goes = call _fnc_back;
[_id, !_recovering && { !_refit } && { !_weak } && { !_enemyThere }, format ["a squad that fell back does not return while it recovers (%1), gets new men (%2), is too weak (%3) or the enemy is at its post (%4)", _recovering, _refit, _weak, _enemyThere]] call AIC_T_check;
[_id, _goes && { (_hold call _fnc_stays) }, format ["after that it does (%1)", _hold call _fnc_say]] call AIC_T_check;

// --- the last men stay ---------------------------------------------------------------------------------
private _pair = [[2400, 0], [2430, 0]] apply { [west, _x call AIC_T_at, 6] call AIC_T_squad };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _few = _pair select 0;
{ deleteVehicle _x } forEach ((units _few) select [2, 4]);
sleep 1;
[_c] call AIC_fnc_updateGroups;
{ private _q = _x call _fnc_rec; { _q set _x } forEach [["task", "DEFEND"], ["objective", ""], ["taskPos", [2400, 0] call AIC_T_at], ["lastEngaged", -1e6], ["brokenUntil", -1]]; _q deleteAt "recover" } forEach _pair;
_few setVariable ["AIC_hold", true];
[_c] call AIC_fnc_teamCycle;
private _stay = count units _few;
_few setVariable ["AIC_hold", nil];
[_c] call AIC_fnc_teamCycle;
sleep 1;
[_id, _stay == 2 && { ({ alive _x } count units _few) == 0 || { count units (_pair select 1) == 8 } }, format ["the last %1 men of a squad told to hold join nobody, without the mark they do (%2 men there)", _stay, count units (_pair select 1)]] call AIC_T_check;
