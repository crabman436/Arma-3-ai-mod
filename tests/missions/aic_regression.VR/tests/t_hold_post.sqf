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
