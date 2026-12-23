// stuck vehicles (AIC_fnc_freeVehicles): who waits for whom, a truck whose driver gave up
// its way, a vehicle settled near its post
#include "\z\aic\addons\main\script_component.hpp"

private _id = "JAM";
private _c = [west, [["jevEnabled", false], ["useHeadlessClients", false], ["freeStuckVehicles", true]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _made = [];
private _fnc_truck = {
    params ["_p", "_dir"];
    (["B_Truck_01_transport_F", _p] call AIC_T_veh) params ["_v", "_g"];
    _v setDir _dir;
    _v setPosATL [_p select 0, _p select 1, 0.1];
    _made pushBack _v;
    [_v, _g]
};
private _fnc_go = {
    params ["_g", "_to"];
    [_g] call AIC_fnc_clearWaypoints;
    private _wp = _g addWaypoint [_to, 0];
    _wp setWaypointType "MOVE";
    _g setCurrentWaypoint _wp;
};
// it has stood there for so many seconds
private _fnc_stood = {
    params ["_v", "_s", ["_step", 0]];
    _v setVelocity [0, 0, 0];
    _v setVariable ["AIC_jam", [getPosATL _v, time - _s, _step, getPosATL _v]];
};

// --- nose to nose -------------------------------------------------------------------------------
private _p = [0, 300] call AIC_T_at;
([_p, 90] call _fnc_truck) params ["_v1", "_g1"];
([_p getPos [10.5, 90], 270] call _fnc_truck) params ["_v2", "_g2"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_g1, _p getPos [300, 90]] call _fnc_go;
[_g2, _p getPos [300, 270]] call _fnc_go;
{ _x engineOn true } forEach [_v1, _v2];
sleep 1.5;
[_v1, 30] call _fnc_stood;
[_v2, 10] call _fnc_stood;
private _n = [_c] call AIC_fnc_freeVehicles;
[_id, _n == 0, format ["one that stands behind another that has just stopped waits (%1 helped)", _n]] call AIC_T_check;
[_v1, 60] call _fnc_stood;
[_v2, 60] call _fnc_stood;
_n = [_c] call AIC_fnc_freeVehicles;
[_id, _n >= 1, format ["two that stand nose to nose do not wait for each other for good (%1 helped, %2 m apart)", _n, (_v1 distance2D _v2) toFixed 1]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_v1, _v2];
sleep 1;

// --- behind one that is parked with its engine running --------------------------------------------
([_p, 90] call _fnc_truck) params ["_v3", "_g3"];
([_p getPos [10.5, 90], 90] call _fnc_truck) params ["_v4", "_g4"];
_g4 setVariable ["AIC_exclude", true];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_g3, _p getPos [300, 90]] call _fnc_go;
doStop (driver _v4);
_v4 engineOn true;
sleep 1.5;
[_v3, 60] call _fnc_stood;
_v4 setVariable ["AIC_jam", nil];
_n = [_c] call AIC_fnc_freeVehicles;
[_id, isEngineOn _v4 && { _n == 1 }, format ["behind a parked one with its engine running it looks for another way (%1 helped)", _n]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_v3, _v4];
sleep 1;

// --- a truck on a job whose driver has given up ------------------------------------------------------
([_p, 90] call _fnc_truck) params ["_v5", "_g5"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _rec = _gd get (hashValue _g5);
private _to = _p getPos [250, 90];
[_c, _rec, "CONVOY", _to, 40] call AIC_fnc_errandStart;
for "_i" from (count waypoints _g5) - 1 to 0 step -1 do { deleteWaypoint [_g5, _i] };
(driver _v5) moveTo (getPosATL _v5);
sleep 12;
private _mode = (expectedDestination (driver _v5)) select 1;
private _d0 = _v5 distance2D _to;
[_id, _d0 > 150, format ["setup: the driver has no way any more (%1, %2 m to go)", _mode, round _d0]] call AIC_T_check;
private _t = time;
private _helped = 0;
waitUntil {
    sleep 5;
    _helped = _helped + ([_c] call AIC_fnc_freeVehicles);
    (_v5 distance2D _to) < 45 || { time - _t > 150 }
};
[_id, (_v5 distance2D _to) < 45, format ["it sets out again: %1 m to go after %2 s, helped %3 times", round (_v5 distance2D _to), round (time - _t), _helped]] call AIC_T_check;
sleep 60;
_helped = 0;
for "_i" from 1 to 8 do { sleep 5; _helped = _helped + ([_c] call AIC_fnc_freeVehicles) };
[_id, _helped == 0, format ["at the place it is left alone (%1 helped)", _helped]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_v5];
sleep 1;

// --- settled near its post -----------------------------------------------------------------------------
([_p, 90] call _fnc_truck) params ["_v6", "_g6"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_g6, _p getPos [60, 90]] call _fnc_go;
sleep 1;
_v6 setVariable ["AIC_vehPost", [_p getPos [60, 90], 90]];
_v6 setVariable ["AIC_vehPosted", true];
[_v6, 60] call _fnc_stood;
_n = [_c] call AIC_fnc_freeVehicles;
[_id, _n == 0, format ["one that has settled near its post stays there (%1 helped)", _n]] call AIC_T_check;
_v6 setVariable ["AIC_vehPosted", false];
[_v6, 60] call _fnc_stood;
_n = [_c] call AIC_fnc_freeVehicles;
[_id, _n == 1, format ["one on its way there is helped (%1)", _n]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_v6];
sleep 1;

// --- arrived at the place it holds, short of the middle of it --------------------------------------------
([_p, 90] call _fnc_truck) params ["_v7", "_g7"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_g7] call AIC_fnc_clearWaypoints;
{
    private _wp = _g7 addWaypoint [_p getPos [32, 90], 0];
    _wp setWaypointType _x;
    _wp setWaypointCompletionRadius 40;
} forEach ["MOVE", "HOLD"];
_g7 setCurrentWaypoint [_g7, 0];
sleep 5;
private _seven = 0;
for "_i" from 1 to 4 do {
    [_v7, 60] call _fnc_stood;
    _seven = _seven + ([_c] call AIC_fnc_freeVehicles);
    sleep 2;
};
[_id, _seven == 0, format ["one that holds within the completion radius of its place is left alone (%1 helped, waypoint %2 of %3, %4 m from it, driver %5)", _seven,
    currentWaypoint _g7, count waypoints _g7, round (_v7 distance2D (_p getPos [32, 90])), (expectedDestination (driver _v7)) select 1]] call AIC_T_check;
{ if (!isNull _x) then { deleteVehicleCrew _x; deleteVehicle _x } } forEach _made;
