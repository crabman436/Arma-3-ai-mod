// the road where a truck meets a squad on the march (setting "walkFirst", AIC_fnc_meetDrive): the nearest one within
// 300 m, but not one right beside a place the enemy holds. The meeting point itself lies just outside of that, so
// without the road nobody would object. Only where the truck is sent counts, nobody drives; a few seconds
#include "\z\aic\addons\main\script_component.hpp"
private _id = "MEETROAD";
private _friendE = west getFriend east;
private _friendW = east getFriend west;
west setFriend [east, 0];
east setFriend [west, 0];
private _c = [west, [["walkFirst", true], ["safeRoads", false], ["useAir", false], ["useHeadlessClients", false], ["manageDynSim", false], ["cacheDistance", 0], ["operations", false], ["transportMinDistance", 1200]]] call AIC_T_cmd;
private _hq = [14566, 16654, 0];
(["B_Truck_01_transport_F", [_hq, 150] call AIC_fnc_roadPos] call AIC_T_veh) params ["_v", "_tGroup"];
private _squad = [west, [12502, 14337, 0], 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tRec = (_c get "groupData") getOrDefault [hashValue _tGroup, createHashMap];
private _leader = leader _squad;

// a way whose meeting point has its nearest road 140 to 280 m to one side
private _found = [];
for "_dir" from 0 to 350 step 10 do {
    private _to = _leader getPos [4000, _dir];
    private _p = [_v, _leader, _to, 1200] call AIC_fnc_meetPlace;
    private _road = [_p, 300] call AIC_fnc_roadPos;
    private _m = _p distance2D _road;
    if (!surfaceIsWater _p && { isOnRoad _road } && { _m > 140 } && { _m < 280 }) exitWith { _found = [_to, _p, _road, _m] };
};
[_id, _found isNotEqualTo [] && { count _tRec > 0 }, "setup: a truck, a squad on the march and a meeting point with a road at some distance"] call AIC_T_check;
if (_found isNotEqualTo [] && { count _tRec > 0 }) then {
    _found params ["_to", "_p", "_road", "_m"];
    // where the truck is sent: [the meeting point, its waypoint]
    private _fnc_drive = {
        [_c, _tRec, [_squad], _to] call AIC_fnc_meetDrive;
        [(_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["pos", [0, 0, 0]], _tRec getOrDefault ["taskPos", [0, 0, 0]]]
    };
    private _free = call _fnc_drive;
    [_id, ((_free select 0) distance2D _road) < 40, format ["nobody holds anything there: they meet on the road (%1 m from it; the road is %2 m from the point)", round ((_free select 0) distance2D _road), round _m]] call AIC_T_check;
    // the enemy holds a place beyond that road: the point is 320 m outside its edge, the road nearer than 300 m
    private _held = [_c, _p getPos [150 + AIC_ROAD_OFF + 20, _p getDir _road], "MeetHeld", 150, 1, "MARKER"] call AIC_fnc_addObjective;
    _held set ["owner", east];
    private _edge = { (_this distance2D (_held get "pos")) - 150 };
    private _now = call _fnc_drive;
    [_id, ((_now select 0) call _edge) >= AIC_ROAD_OFF && { ((_now select 0) distance2D _p) < 100 }, format ["the enemy holds a place beside that road: they meet at the point itself, %1 m outside its edge (the road: %2 m)", round ((_now select 0) call _edge), round (_road call _edge)]] call AIC_T_check;
    [_id, ((_now select 1) call _edge) > 170, format ["and the truck drives to a spot %1 m outside its edge", round ((_now select 1) call _edge)]] call AIC_T_check;
};
[_tRec, true] call AIC_fnc_setIdle;
west setFriend [east, _friendE];
east setFriend [west, _friendW];
