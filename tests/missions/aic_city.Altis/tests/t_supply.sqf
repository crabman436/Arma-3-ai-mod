// supply points (AIC_fnc_supplyPoints, AIC_fnc_resupplyCycle, AIC_fnc_supplyCycle) at the
// main air base: the trucks go to spots of their own, vehicles that run low drive to
// them and back, aircraft and a vehicle without fuel get the trucks sent; the stacks that show a
// full store (AIC_fnc_depotCycle) stand there meanwhile and are in nobody's way
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SUPPLY";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _places = [_base] call AIC_fnc_parkPlaces;
private _spots = _places select { (_x select 4) isEqualTo "SUPPLY" };
private _roles = _spots apply { _x select 2 };
[_id, count _spots == 3 && { count (_roles arrayIntersect ["ammo", "fuel", "repair"]) == 3 }, format ["the base has spots for %1", _roles]] call AIC_T_check;
if (count _spots < 3) exitWith {};
private _ammo = (_spots select (_roles find "ammo")) select 0;
private _gap = selectMin (((_places select { (_x select 2) isNotEqualTo "ammo" }) apply { (_x select 0) distance2D _ammo }));
[_id, _gap >= 60, format ["nothing is parked nearer to the ammunition than %1 m", round _gap]] call AIC_T_check;
[_id, (_spots findIf { private _d = (_x select 0) distance2D (_x select 5); _d < 5 || { _d > 40 } }) < 0, format ["the stops are %1 m from the trucks", _spots apply { round ((_x select 0) distance2D (_x select 5)) }]] call AIC_T_check;

// --- the depot, full, before anybody drives --------------------------------------------
private _fnc_free = {
    // which of these stacks stand on a road or a runway, or where one of the places needs room
    params ["_at", "_list"];
    _at select {
        private _p = _x;
        isOnRoad _p || { [_p] call AIC_fnc_onRunway } || {
            (_list findIf {
                _x params ["_q", "_dir"];
                private _d = _q distance2D _p;
                private _a = (_q getDir _p) - _dir;
                (abs (_d * sin _a)) < 3.5 && { _d * cos _a > -6 } && { _d * cos _a < 18 }
            }) >= 0
        }
    }
};
{ (_c get "settings") set [_x, true] } forEach ["limitedSupplies", "supplyDepots"];
{ [_c, _base, _x, -1000] call AIC_fnc_baseStock } forEach ["ammo", "fuel", "repair"];
for "_i" from 1 to 8 do { [_c] call AIC_fnc_depotCycle };
(_c get "settings") set ["limitedSupplies", false];
sleep 2;
private _stacks = (nearestObjects [_af, [], 700]) select { (_x getVariable ["AIC_depot", ""]) isNotEqualTo "" };
private _in = ["ammo", "fuel", "repair"] apply { private _w = _x; { (_x getVariable "AIC_depot") isEqualTo _w } count _stacks };
private _wrong = [_stacks apply { getPosATL _x }, _places] call _fnc_free;
[_id, (selectMin _in) >= 3 && { (selectMax _in) <= 5 } && { _wrong isEqualTo [] }, format ["a full store shows as %1 stacks of ammunition, fuel and spare parts, %2 of them on a road, a runway or where vehicles park and drive out", _in, count _wrong]] call AIC_T_check;
[_id, (_stacks findIf { !alive _x || { ((vectorUp _x) select 2) < 0.95 } }) < 0, format ["they stand upright (%1)", _stacks apply { ((vectorUp _x) select 2) toFixed 2 }]] call AIC_T_check;
// bases of other sizes: the four nearest towns and villages
private _towns = (nearestLocations [_af, ["NameCityCapital", "NameCity", "NameVillage"], 9000]) select [0, 4];
{
    private _p = locationPosition _x;
    private _r = [200, 350] select (_forEachIndex % 2);
    private _rec = createHashMapFromArray [["name", text _x], ["pos", [_p select 0, _p select 1, 0]], ["radius", _r], ["isBase", true]];
    private _all = [_rec] call AIC_fnc_parkPlaces;
    private _t0 = diag_tickTime;
    private _map = [_rec] call AIC_fnc_depotSpots;
    private _ms = round ((diag_tickTime - _t0) * 1000);
    private _pos = [];
    { { _pos pushBack (_x select 0) } forEach _y } forEach _map;
    private _bad = [_pos, _all] call _fnc_free;
    [_id, _bad isEqualTo [] && { count _pos <= 15 }, format ["a base at %1 (%2 m): %3 supply spots, room for %4 stacks, none in the way (%5), worked out in %6 ms", text _x, _r, { (_x select 4) isEqualTo "SUPPLY" } count _all, (keys _map) apply { [_x, count (_map get _x)] }, _bad, _ms]] call AIC_T_check;
} forEach _towns;

private _start = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 14]) apply { _x select 0 };
private _n = 0;
private _fnc_veh = {
    params ["_cls"];
    private _p = (_start select (_n % count _start)) findEmptyPosition [0, 45, _cls];
    if (_p isEqualTo []) then { _p = (_start select 0) getPos [20 * _n, 40 * _n] };
    _n = _n + 1;
    ([_cls, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setVehiclePosition [_p, [], 0, "NONE"];
    [_v, _g]
};
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_cycle = {
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_resupplyCycle;
    [_c] call AIC_fnc_supplyCycle;
    [_c] call AIC_fnc_freeVehicles;
    [_c] call AIC_fnc_monitorOrders;
    [_c] call AIC_fnc_rearmCycle;
};
private _fnc_full = { params ["_v"]; ([_v, false] call AIC_fnc_vehicleNeeds) isEqualTo [] && { fuel _v > 0.8 } && { damage _v < 0.05 } };

// --- a spot that a truck could not get to is not given out again ------------------------
private _bad = _places findIf { (_x select 4) isEqualTo "SUPPLY" && { (_x select 2) isEqualTo "fuel" } };
_base set ["parkBad", [_bad]];
(["B_Truck_01_fuel_F"] call _fnc_veh) params ["_bv", "_bg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
(_bg call _fnc_rec) set ["home", _baseId];
[_c, _bg, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder;
private _post = (_bv getVariable ["AIC_vehPost", [[]]]) select 0;
[_id, count _post >= 2 && { (_post distance2D ((_places select _bad) select 0)) > 5 }, format ["a fuel truck that cannot get to the fuel spot is parked elsewhere (%1 m from it)", if (count _post < 2) then { "-" } else { round (_post distance2D ((_places select _bad) select 0)) }]] call AIC_T_check;
{ deleteVehicle _x } forEach ((units _bg) + [_bv]);
_base deleteAt "parkBad";
sleep 1;
[_c] call AIC_fnc_registerGroups;

// --- the trucks ----------------------------------------------------------------------
private _trucks = ["B_Truck_01_ammo_F", "B_Truck_01_fuel_F", "B_Truck_01_Repair_F"] apply { [_x] call _fnc_veh };
sleep 2;
[_c] call AIC_fnc_registerGroups;
{ ((_x select 1) call _fnc_rec) set ["home", _baseId]; } forEach _trucks;
private _t = time;
private _fnc_there = { { private _v = _x select 0; alive _v && { (speed _v) < 1 } && { (_spots findIf { ((_x select 0) distance2D _v) < 20 }) >= 0 } } count _trucks };
waitUntil { sleep 5; call _fnc_cycle; (call _fnc_there) == 3 || { time - _t > 400 } };
[_id, (call _fnc_there) == 3, format ["%1 of 3 trucks stand at their spots after %2 s", call _fnc_there, round (time - _t)]] call AIC_T_check;
if ((call _fnc_there) < 3) then {
    {
        _x params ["_v", "_g"];
        private _r = _g call _fnc_rec;
        private _d = driver _v;
        diag_log text format ["AIC_TEST|%1|INFO|%2 at %3: alive %4, can move %5, fuel %6, simulated %7, driver %8 in %9 (his group's %10), task '%11', park %12, waypoint %13 of %14, path %15, engine %16", _id, typeOf _v, (getPosATL _v) apply { _x toFixed 1 }, alive _v, canMove _v, (fuel _v) toFixed 2,
            simulationEnabled _v, _d, _g, (units _g) apply { [alive _x, simulationEnabled _x, objectParent _x isEqualTo _v] }, _r getOrDefault ["task", "no record"], _r getOrDefault ["parkTry", "-"], currentWaypoint _g, count (waypoints _g), !isNull _d && { _d checkAIFeature "PATH" }, isEngineOn _v];
    } forEach _trucks;
};
private _points = [_c] call AIC_fnc_supplyPoints;
private _have = [];
{ { _have pushBackUnique _x } forEach (_x select 1) } forEach _points;
[_id, count (_have arrayIntersect ["ammo", "fuel", "repair"]) == 3, format ["%1 supply points with %2", count _points, _have]] call AIC_T_check;

// --- vehicles that run low come to them --------------------------------------------------
private _fnc_trace = {
    {
        private _v = _x select 0;
        private _r = (_x select 1) call _fnc_rec;
        private _d = selectMin (_spots apply { (_x select 0) distance2D _v });
        if (_d > 8 && { !((_r getOrDefault ["task", ""]) isEqualTo "SUPPLY") }) then {
            diag_log text format ["AIC_TEST|%1|INFO|%2 is %3 m off its spot, %4 km/h, task %5, posted %6, done %7, waypoint %8 of %9, post %10 m off", _id, typeOf _v, _d toFixed 1, round (speed _v),
                _r getOrDefault ["task", ""], _v getVariable ["AIC_vehPosted", "-"], _r getOrDefault ["garrisonDone", "-"], currentWaypoint (_x select 1), count (waypoints (_x select 1)), round (_v distance2D ((_v getVariable ["AIC_vehPost", [[0, 0, 0]]]) select 0))];
        };
    } forEach _trucks;
};
private _low = ["B_MRAP_01_hmg_F", "B_APC_Wheeled_01_cannon_F"] apply { [_x] call _fnc_veh };
sleep 2;
[_c] call AIC_fnc_registerGroups;
{
    _x params ["_v", "_g"];
    (_g call _fnc_rec) set ["home", _baseId];
    [_c, _g, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder;
    _v setFuel 0.15;
    _v setVehicleAmmo 0.1;
} forEach _low;
(_low select 0) select 0 setDamage 0.35;
sleep 1;
call _fnc_cycle;
[_id, ({ (((_x select 1) call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "RESUPPLY" } count _low) == 2, format ["both are sent to a supply point (%1)", _low apply { ((_x select 1) call _fnc_rec) getOrDefault ["task", ""] }]] call AIC_T_check;
_t = time;
private _left = 0;
waitUntil {
    sleep 5;
    call _fnc_cycle;
    _left = _left max (3 - (call _fnc_there));
    call _fnc_trace;
    ({ [_x select 0] call _fnc_full && { (((_x select 1) call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" } } count _low) == 2 || { time - _t > 700 }
};
{
    _x params ["_v", "_g"];
    [_id, [_v] call _fnc_full, format ["%1 is full after %2 s (fuel %3, damage %4, still needs %5)", typeOf _v, round (time - _t), (fuel _v) toFixed 2, (damage _v) toFixed 2, [_v] call AIC_fnc_vehicleNeeds]] call AIC_T_check;
    private _r = _g call _fnc_rec;
    [_id, (_r getOrDefault ["task", ""]) isEqualTo "DEFEND" && { (_r getOrDefault ["objective", ""]) isEqualTo _baseId }, format ["and back on its order (%1 '%2')", _r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]]] call AIC_T_check;
} forEach _low;
[_id, _left == 0, format ["the trucks stayed at their spots (%1 left at most)", _left]] call AIC_T_check;

// --- a vehicle without fuel, a helicopter and a plane get the trucks sent --------------------
private _heli = ["B_Heli_Attack_01_dynamicLoadout_F"] call _fnc_veh;
// (planes stand on the taxiways: where a landing one stops, and where the way to the runway starts)
private _fnc_taxi = {
    params ["_key", "_atEnd"];
    private _l = getArray (configFile >> "CfgWorlds" >> worldName >> _key);
    private _i = [0, (count _l) - 2] select _atEnd;
    private _j = [2, (count _l) - 4] select _atEnd;
    private _p = [_l select _i, _l select (_i + 1), 0];
    private _dir = _p getDir [_l select _j, _l select (_j + 1), 0];
    (["B_Plane_CAS_01_dynamicLoadout_F", _p] call AIC_T_veh) params ["_v", "_g"];
    _v setDir ([_dir, _dir + 180] select _atEnd);
    _v setVehiclePosition [_p, [], 0, "NONE"];
    [_v, _g]
};
private _plane = ["ilsTaxiOff", true] call _fnc_taxi;
private _dry = ["B_MRAP_01_F"] call _fnc_veh;
// a second plane, full and without a job: its pilot must not drive off with it
private _idle = ["ilsTaxiIn", false] call _fnc_taxi;
diag_log text format ["AIC_TEST|%1|INFO|the planes stand %2 m apart, %3 and %4 m from the base", _id, round ((_plane select 0) distance2D (_idle select 0)), round ((_plane select 0) distance2D _af), round ((_idle select 0) distance2D _af)];
(_heli select 0) engineOn false; { _x disableAI "MOVE" } forEach (crew (_heli select 0));
sleep 1;
[_c] call AIC_fnc_registerGroups;
{ ((_x select 1) call _fnc_rec) set ["home", _baseId]; } forEach [_heli, _plane, _dry, _idle];
call _fnc_cycle;
sleep 3;
private _planeAt = [_plane, _idle] apply { getPosATL (_x select 0) };
{ (_x select 0) setFuel 0.3; (_x select 0) setVehicleAmmo 0.1; (_x select 0) setDamage 0.2; } forEach [_heli, _plane];
(_dry select 0) setFuel 0;
_t = time;
private _atOnce = 0;
private _doneAt = createHashMap;
private _said = 1;
waitUntil {
    sleep 5;
    call _fnc_cycle;
    if (time - _t > 60 * _said) then {
        _said = _said + 1;
        {
            _x params ["_v", "_g"];
            private _r = _g call _fnc_rec;
            private _front = ((_v getPos [9, getDir _v]) nearEntities [["LandVehicle"], 7]) - [_v];
            diag_log text format ["AIC_TEST|%1|TRACE|t%2 %3 at %4: %5, %6 km/h, %7 m to go, waypoint %8 of %9, driver %10, stuck %11, in front of it %12", _id, round (time - _t), typeOf _v, (getPosATL _v) apply { round _x }, _r getOrDefault ["task", "-"], round (speed _v),
                round (_v distance2D (_r getOrDefault ["taskPos", _v])), currentWaypoint _g, count (waypoints _g), (expectedDestination (driver _v)) select [1, 2], _v getVariable ["AIC_jam", []], _front apply { [typeOf _x, isEngineOn _x, round (speed _x), _x getVariable ["AIC_jam", []]] }];
        } forEach (_trucks select { (((_x select 1) call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "SUPPLY" });
    };
    _atOnce = _atOnce max ({ (((_x select 1) call _fnc_rec) getOrDefault ["supplyTarget", objNull]) isEqualTo (_heli select 0) } count _trucks);
    // (the engine itself may fill up the dry one from a truck beside it, to less than full: it drives again)
    { if (!(_forEachIndex in _doneAt) && { [_x select 0] call _fnc_full || { _forEachIndex == 2 && { fuel (_x select 0) > 0.5 } } }) then { _doneAt set [_forEachIndex, round (time - _t)] } } forEach [_heli, _plane, _dry];
    count _doneAt == 3 || { time - _t > 900 }
};
{
    private _v = _x select 0;
    [_id, _forEachIndex in _doneAt, format ["%1: full after %2 s (fuel %3, damage %4, still needs %5)", typeOf _v, _doneAt getOrDefault [_forEachIndex, "-"], (fuel _v) toFixed 2, (damage _v) toFixed 2, [_v] call AIC_fnc_vehicleNeeds]] call AIC_T_check;
} forEach [_heli, _plane, _dry];
[_id, _atOnce >= 2, format ["%1 trucks at the helicopter's service at once", _atOnce]] call AIC_T_check;
[_id, ([_heli, _plane] findIf { !alive (_x select 0) || { damage (_x select 0) > 0.05 } }) < 0, "no truck ran into an aircraft"] call AIC_T_check;
{
    private _v = _x select 0;
    private _moved = _v distance2D (_planeAt select _forEachIndex);
    [_id, alive _v && { _moved < 40 }, format ["%1 stays where it is (moved %2 m, alive %3)", ["the plane that is served", "the plane without a job"] select _forEachIndex, round _moved, alive _v]] call AIC_T_check;
} forEach [_plane, _idle];
// and goes when it gets a job
[_c, _idle select 1, _af getPos [3000, 0], "CAS"] call AIC_fnc_tasksAir;
// (the trucks drive home meanwhile. In the air for 10 s: then it has taken off)
_t = time;
private _upSince = -1;
private _upAfter = -1;
private _backAfter = -1;
waitUntil {
    sleep 5;
    call _fnc_cycle;
    if (_backAfter < 0 && { (call _fnc_there) == 3 }) then { _backAfter = time - _t };
    if (alive (_idle select 0) && { !isTouchingGround (_idle select 0) }) then {
        if (_upSince < 0) then { _upSince = time };
        if (_upAfter < 0 && { time - _upSince >= 10 }) then { _upAfter = time - _t };
    } else { _upSince = -1 };
    ((_upAfter >= 0 || { !alive (_idle select 0) } || { time - _t > 310 }) && { _backAfter >= 0 }) || { time - _t > 600 }
};
[_id, alive (_idle select 0) && { _upAfter >= 0 } && { _upAfter <= 315 }, format ["with a job it takes off (%1 s, %2 m up)", round _upAfter, round ((getPosATL (_idle select 0)) select 2)]] call AIC_T_check;
[_id, _backAfter >= 0, format ["3 of 3 trucks are back at their spots after %1 s (%2 there now)", round _backAfter, call _fnc_there]] call AIC_T_check;

// --- off -------------------------------------------------------------------------------------
(_c get "settings") set ["supplyPoints", false];
[_id, ([_c] call AIC_fnc_supplyPoints) isEqualTo [], "setting off: no supply points"] call AIC_T_check;
