// a tower takes a vehicle on its ropes (AIC_fnc_towCycle) while many other scripts run, as in a
// large battle: the two are put in line in one go, never inside each other or in something that
// stands there (both blew up with their crews); without room the tower drives on a little first
#include "\z\aic\addons\main\script_component.hpp"
private _id = "HITCH";
private _c = [west, [["vehicleRecovery", true]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
// flat ground with nothing within 25 m that the two could be put into (AIC_fnc_towCycle looks for the same
// kinds; the walls below stand 13 m out): the engine's best places first, then rings round the airfield
private _spot = [];
private _looked = 0;
private _wet = 0;
private _steep = 0;
private _full = 0;
private _places = (selectBestPlaces [_af, 900, "meadow - 3*houses - 3*trees - 10*sea", 30, 60]) apply { _x select 0 };
{
    private _r = _x;
    for "_k" from 0 to 23 do { _places pushBack (_af getPos [_r, 15 * _k]) };
} forEach [300, 500, 700, 900, 1200, 1500, 1800, 2100, 2500];
{
    private _p = [_x select 0, _x select 1, 0];
    _looked = _looked + 1;
    if (surfaceIsWater _p) then { _wet = _wet + 1; continue };
    if ((_p isFlatEmpty [-1, -1, 0.15, 25, 0, false]) isEqualTo []) then { _steep = _steep + 1; continue };
    if ((nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "BUILDING", "HOUSE", "WALL", "FENCE", "ROCK", "ROCKS", "POWER LINES"], 25, false]) isNotEqualTo []
        || { (_p nearEntities [["LandVehicle", "Air"], 25]) isNotEqualTo [] }) then { _full = _full + 1; continue };
    _spot = _p;
    break;
} forEach _places;
private _search = format ["%1 of %2 places looked at: %3 in water, %4 too steep, %5 with something on them", _looked, count _places, _wet, _steep, _full];
diag_log text format ["AIC_TEST|%1|INFO|ground for the two at %2 (%3)", _id, _spot, _search];
if (_spot isEqualTo []) exitWith { [_id, format ["no open ground near the airfield (%1)", _search]] call AIC_T_skip; };
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

(["B_Truck_01_transport_F", _spot] call AIC_T_veh) params ["_tower", "_towerG"];
(["B_MRAP_01_hmg_F", _spot getPos [25, 90]] call AIC_T_veh) params ["_car", "_carG"];
// (without wheels they would climb out, and the car is put down among them)
_car allowCrewInImmobile true;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _mass = getMass _car;
{ if ("wheel" in (toLowerANSI _x)) then { _car setHitPointDamage [_x, 1] } } forEach ((getAllHitPointsDamage _car) param [0, []]);
sleep 1;
private _hurt = damage _car;
// side by side, 6 m apart; the way home leads off at a right angle, so the tower is turned towards the car
private _fnc_place = {
    params ["_dir"];
    { ropeDestroy _x } forEach (ropes _tower);
    _car setTowParent objNull;
    _car setMass _mass;
    // (the tower stands, as it does when it has come to a vehicle: with the way home of the try
    // before it would drive off, across the car beside it)
    isNil {
        for "_k" from (count (waypoints _towerG)) - 1 to 0 step -1 do { deleteWaypoint [_towerG, _k] };
        doStop (driver _tower);
        { _x setVelocity [0, 0, 0]; _x setDir _dir; _x setVectorUp [0, 0, 1] } forEach [_tower, _car];
        _tower setPosATL [_spot select 0, _spot select 1, 0.1];
        private _q = _spot getPos [6, _dir + 90];
        _car setPosATL [_q select 0, _q select 1, 0.1];
    };
};
private _fnc_job = {
    params ["_dir"];
    private _rec = _towerG call _fnc_rec;
    private _dest = _tower getPos [900, _dir + 90];
    _rec set ["task", "TOW"];
    _rec set ["taskTime", time];
    _rec set ["tow", createHashMapFromArray [
        ["veh", _car], ["key", hashValue _car], ["tower", _tower], ["men", []], ["base", _base get "id"], ["dest", [_dest select 0, _dest select 1, 0]], ["dir", 0], ["phase", "HITCH"],
        ["since", time - 300], ["start", time], ["tries", 0], ["way", 900], ["route", [900, _dir + 90]]
    ]];
    _car setVariable ["AIC_towBy", _towerG];
};
AIC_T_load = true;
for "_i" from 1 to 60 do {
    [] spawn { while { AIC_T_load } do { private _s = 0; for "_k" from 1 to 500 do { _s = _s + sqrt _k }; } };
};
private _ok = 0;
private _lost = -1;
for "_i" from 1 to 25 do {
    private _dir = (_i * 40) % 360;
    [_dir] call _fnc_place;
    sleep 0.3;
    [_dir] call _fnc_job;
    [_c] call AIC_fnc_towCycle;
    if ((getTowParent _car) isEqualTo _tower) then { _ok = _ok + 1 };
    sleep 0.5;
    if (!alive _tower || { !alive _car } || { (damage _car) > _hurt + 0.1 } || { (damage _tower) > 0.1 } || { ({ alive _x } count (units _towerG + units _carG)) < (count (units _towerG + units _carG)) }) exitWith { _lost = _i };
};
AIC_T_load = false;
[_id, _lost < 0, format ["nobody is hurt when a car is taken on the ropes (accident at try %1; tower %2, car %3 damaged)", _lost, (damage _tower) toFixed 2, (damage _car) toFixed 2]] call AIC_T_check;
[_id, _ok == 25 || { _lost >= 0 && { _ok >= _lost - 1 } }, format ["it was on the ropes %1 times", _ok]] call AIC_T_check;
if (_lost >= 0) exitWith {};

// --- walls all round: no room to put the two in line ----------------------------------------------
[0] call _fnc_place;
sleep 0.5;
private _walls = [];
for "_i" from 0 to 11 do {
    private _w = createVehicle ["Land_CncWall4_F", _spot getPos [13, _i * 30], [], 0, "CAN_COLLIDE"];
    _w setDir (_i * 30);
    _walls pushBack _w;
};
sleep 0.5;
[0] call _fnc_job;
[_c] call AIC_fnc_towCycle;
sleep 2;
private _job = (_towerG call _fnc_rec) getOrDefault ["tow", createHashMap];
[_id, alive _tower && { alive _car } && { (damage _car) <= _hurt + 0.1 } && { (damage _tower) <= 0.1 }, format ["between walls: nothing is put into them (tower %1, car %2 damaged)", (damage _tower) toFixed 2, (damage _car) toFixed 2]] call AIC_T_check;
[_id, isNull (getTowParent _car) && { (_job getOrDefault ["tries", 0]) == 1 }, format ["the tower drives on a little and tries again (try %1, %2)", _job getOrDefault ["tries", "-"], _job getOrDefault ["phase", "-"]]] call AIC_T_check;
{ deleteVehicle _x } forEach _walls;
