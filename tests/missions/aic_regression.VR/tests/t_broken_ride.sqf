// a vehicle that got stuck on a ride is not given to the next squad right away
#include "\z\aic\addons\main\script_component.hpp"

private _id = "BROKENRIDE";
private _c = [west, [
    ["useTransport", true], ["useAir", false], ["manageGarrisons", false], ["useQRF", false], ["useMorale", false], ["useRecon", false],
    ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["transportSearchRadius", 4000]
]] call AIC_T_cmd;
private _at = [0, -1500] call AIC_T_at;
private _dest = [0, 2000] call AIC_T_at;
private _town = [_c, _dest, "BrTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
(["B_Truck_01_transport_F", _at getPos [500, 180]] call AIC_T_veh) params ["_truck", "_crew"];
private _first = [west, _at, 6] call AIC_T_squad;
private _second = [west, _at getPos [40, 90], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _rT = _gd getOrDefault [hashValue _crew, createHashMap];
private _r1 = _gd getOrDefault [hashValue _first, createHashMap];
private _ok = [_c, _crew, _first, _dest, "ATTACK", _dest, _town get "id"] call AIC_fnc_orderTransport;
// it stands still 500 m away, longer than AIC_STUCK_TIMEOUT
_truck setFuel 0;
_truck setVelocity [0, 0, 0];
private _t = time;
waitUntil { sleep 0.5; (abs (speed _truck)) < 1 || { time - _t > 20 } };
_rT set ["lastPos", getPosATL _truck];
_rT set ["lastMoveTime", time - 1000];
[_c] call AIC_fnc_transportCycle;
[_id, _ok && { (_r1 getOrDefault ["task", ""]) == "ATTACK" }, format ["setup: the truck is stuck %1 m from the squad, which goes on foot (%2)", round (_truck distance2D (leader _first)), _r1 getOrDefault ["task", ""]]] call AIC_T_check;

// it runs again and its crew is free
_truck setFuel 1;
_rT set ["task", "IDLE"];
private _fnc_ride = { _c deleteAt "transportPool"; sleep 0.1; [_c, _second, _dest] call AIC_fnc_findTransport };
private _got = call _fnc_ride;
[_id, isNull _got, format ["the next squad does not get this truck (%1)", groupId _got]] call AIC_T_check;
// nor does a squad wait for it
private _r2 = _gd getOrDefault [hashValue _second, createHashMap];
_rT set ["task", "RTB"];
private _waits = [_c, _second, _dest, _town get "id"] call AIC_fnc_waitForRide;
[_id, !_waits && { !("rideWait" in _r2) }, "or wait for it"] call AIC_T_check;
_rT set ["task", "IDLE"];
// a while later it is worth another try
if ("rideFailTime" in _rT) then { _rT set ["rideFailTime", time - AIC_RIDE_ABORT_COOLDOWN - 1]; };
_got = call _fnc_ride;
[_id, _got isEqualTo _crew, format ["later it is given out again (%1)", groupId _got]] call AIC_T_check;
