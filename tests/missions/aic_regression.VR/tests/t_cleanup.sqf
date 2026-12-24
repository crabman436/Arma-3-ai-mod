// what AIC_fnc_cleanupCycle takes away and what not: "cleanupDelay", "cleanupMaxPerCycle",
// "manageCleanup", the variable "AIC_keep". ("cleanupPlayerDistance" needs a player: not tested)
private _id = "CLEANUP";
private _c = [west, [["manageDynSim", false], ["manageCleanup", true], ["cleanupDelay", 300], ["cleanupMaxPerCycle", 2], ["replanOnContact", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _g = [west, [0, 0] call AIC_T_at, 6] call AIC_T_squad;
private _truck = (["B_Truck_01_transport_F", [150, 0] call AIC_T_at] call AIC_T_veh) select 0;
sleep 1;
[_c] call AIC_fnc_registerGroups;
deleteVehicleCrew _truck;
private _men = (units _g) select [2, 4];
private _kept = _men select 3;
_kept setVariable ["AIC_keep", true];
{ _x setDamage 1; sleep 0.3 } forEach _men;
_truck setDamage 1;
private _dead = _men + [_truck];
private _fnc_queue = { _c getOrDefault ["deadQueue", []] };
private _fnc_there = { { !isNull _x } count _dead };
// (made to look dead for longer than the 300 s)
private _fnc_old = { { if (!isNull _x) then { _x setVariable ["AIC_killedAt", time - 310] } } forEach _this };
private _t = time;
waitUntil { sleep 0.5; count (call _fnc_queue) >= 5 || { time - _t > 10 } };
[_id, count (call _fnc_queue) == 5 && { (_dead findIf { !(_x in (call _fnc_queue)) || { time - (_x getVariable ["AIC_killedAt", -1e6]) > 15 } }) < 0 }, format ["four men and a truck are down, each with its time (%1 queued)", count (call _fnc_queue)]] call AIC_T_check;
private _n = [_c] call AIC_fnc_cleanupCycle;
sleep 0.5;
[_id, _n == 0 && { call _fnc_there == 5 }, format ["nothing goes before its time (%1 taken away)", _n]] call AIC_T_check;
_men call _fnc_old;
_n = [_c] call AIC_fnc_cleanupCycle;
sleep 0.5;
[_id, _n == 2 && { call _fnc_there == 3 }, format ["no more than two at a time (%1, %2 left)", _n, call _fnc_there]] call AIC_T_check;
_n = [_c] call AIC_fnc_cleanupCycle;
sleep 0.5;
[_id, _n == 1 && { !isNull _kept } && { !(_kept in (call _fnc_queue)) }, format ["then the third; the one to be kept stays for good (%1)", _n]] call AIC_T_check;
[_id, !isNull _truck && { _truck in (call _fnc_queue) }, "the wreck is not old enough yet"] call AIC_T_check;
[_truck] call _fnc_old;
_n = [_c] call AIC_fnc_cleanupCycle;
sleep 0.5;
[_id, _n == 1 && { isNull _truck } && { (call _fnc_queue) isEqualTo [] }, format ["when it is, it goes (%1)", _n]] call AIC_T_check;

// --- groups without men
private _empty = [1, 2] apply { private _e = createGroup [west, false]; _e setVariable ["AIC_ehAttached", true]; _e };
(_empty select 1) setVariable ["AIC_keep", true];
[_c] call AIC_fnc_cleanupCycle;
sleep 1;
[_id, isNull (_empty select 0) && { !isNull (_empty select 1) }, "a group without men goes, one to be kept stays"] call AIC_T_check;
deleteGroup (_empty select 1);

// --- switched off
private _last = (units _g) select { alive _x } select 0;
_last setDamage 1;
_t = time;
waitUntil { sleep 0.5; _last in (call _fnc_queue) || { time - _t > 10 } };
private _queued = _last in (call _fnc_queue);
[_last] call _fnc_old;
_set set ["manageCleanup", false];
_n = [_c] call AIC_fnc_cleanupCycle;
sleep 0.5;
[_id, _queued && { _n == 0 } && { !isNull _last } && { (call _fnc_queue) isEqualTo [] }, "switched off it takes nobody away and forgets the list"] call AIC_T_check;
