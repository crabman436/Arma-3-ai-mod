// a plane on the ground without a job (AIC_fnc_rearmCycle, setting "planesWait"): held there with its engine
// off, let go by its next order; with the setting off, or with a way to go of its own, it is left alone
private _id = "PLANESWAIT";
private _c = [west, [["useAir", true]]] call AIC_T_cmd;
(["B_Plane_CAS_01_dynamicLoadout_F", [2600, -1800] call AIC_T_at] call AIC_T_veh) params ["_plane", "_g"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
[_id, (_rec getOrDefault ["type", ""]) isEqualTo "PLANE" && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" } && { isTouchingGround _plane }, format ["setup: %1 on %2, on the ground", _rec getOrDefault ["type", ""], _rec getOrDefault ["task", ""]]] call AIC_T_check;
private _fnc_parked = { _g getVariable ["AIC_parked", false] };
_plane engineOn true;

(_c get "settings") set ["planesWait", false];
[_c] call AIC_fnc_rearmCycle;
[_id, !(call _fnc_parked), "with ""planesWait"" off it is left alone"] call AIC_T_check;
(_c get "settings") set ["planesWait", true];

private _wp = _g addWaypoint [(getPosATL _plane) getPos [1500, 0], 0];
[_c] call AIC_fnc_rearmCycle;
[_id, !(call _fnc_parked), "one with a waypoint of the mission maker 1500 m away is not held"] call AIC_T_check;
deleteWaypoint _wp;

_plane engineOn true;
private _at = getPosATL _plane;
[_c] call AIC_fnc_rearmCycle;
sleep 10;
[_id, (call _fnc_parked) && { !isEngineOn _plane } && { (_plane distance2D _at) < 20 }, format ["without a job it waits with its engine off (%1 m from where it was after 10 s)", round (_plane distance2D _at)]] call AIC_T_check;
[_g] call AIC_fnc_clearWaypoints;
[_id, !(call _fnc_parked), "its next order lets it go"] call AIC_T_check;
