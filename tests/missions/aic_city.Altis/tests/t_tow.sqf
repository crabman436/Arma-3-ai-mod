// disabled vehicles are towed to the base, repaired and used again (AIC_fnc_towCycle):
// a car with its crew by a truck, a tank without a crew by the recovery vehicle;
// a squad at the base gives the tank a new crew. Not while enemies are near or were there a moment
// ago, not from the edge of a place the enemy holds, and not when the crew has just died
#include "\z\aic\addons\main\script_component.hpp"
private _id = "TOW";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
// (the time in the workshop is not what this is about: the same function with 20 s for it; without it the test waits as
// long as the mod does)
private _fnc_tow = ["\z\aic\addons\main\functions\logistics\fn_towCycle.sqf", format ["(_now - (_w get ""since"")) < %1) then", AIC_TOW_WORKSHOP], "(_now - (_w get ""since"")) < 20) then"] call AIC_T_quickFnc;
if (_fnc_tow isEqualTo {}) then { _fnc_tow = AIC_fnc_towCycle; };
private _fnc_cycle = {
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    [_c] call _fnc_tow;
    [_c] call AIC_fnc_resupplyCycle;
    [_c] call AIC_fnc_supplyCycle;
    [_c] call AIC_fnc_monitorOrders;
};
private _start = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 14]) apply { _x select 0 };
private _towers = [];
{
    private _p = (_start select _forEachIndex) findEmptyPosition [0, 45, _x];
    if (_p isEqualTo []) then { _p = (_start select 0) getPos [20 * _forEachIndex, 40 * _forEachIndex] };
    ([_x, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _towers pushBack [_v, _g];
} forEach ["B_APC_Tracked_01_CRV_F", "B_Truck_01_transport_F"];
private _squad = [west, _af getPos [60, 45], 9] call AIC_T_squad;
// disabled in the field, on roads 700 to 1000 m out: where the way home by road is shortest (from
// the places taken before it was 3.6 km for 1 km as the crow flies: a quarter of an hour on the ropes)
private _places = [];
for "_i" from 0 to 23 do {
    private _r = [_af getPos [850, 15 * _i], 150] call AIC_fnc_roadPos;
    if (isOnRoad _r && { (_r distance2D _af) > 700 } && { (_places findIf { (_x distance2D _r) < 100 }) < 0 }) then { _places pushBack _r };
};
private _ways = [_places, _af] call AIC_T_roadWay;
private _order = [];
{ _order pushBack [_ways select _forEachIndex, _forEachIndex] } forEach _places;
_order sort true;
_places = _order apply { _places select (_x select 1) };
private _first = _places select 0;
private _second = (_places select { (_x distance2D _first) > 300 }) select 0;
diag_log text format ["AIC_TEST|%1|INFO|%2 places on roads, home by road %3 m; taken: %4 and %5", _id, count _places, _order apply { round (_x select 0) }, _first, _second];
private _down = [];
{
    ([_x, [_first, _second] select _forEachIndex] call AIC_T_veh) params ["_v", "_g"];
    _down pushBack [_v, _g];
} forEach ["B_MRAP_01_F", "B_MBT_01_cannon_F"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ (_x call _fnc_rec) set ["home", _baseId]; } forEach (((_towers + _down) apply { _x select 1 }) + [_squad]);
[_c, _squad, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder;
[_c] call _fnc_tow;
(_down select 0) params ["_car", "_carG"];
(_down select 1) params ["_tank", "_tankG"];
[_id, count (_c getOrDefault ["motorPool", createHashMap]) == 4 && { ((_towers + _down) findIf { "tow" in ((_x select 1) call _fnc_rec) }) < 0 }, format ["%1 vehicles in the motor pool, nobody tows anything yet", count (_c getOrDefault ["motorPool", createHashMap])]] call AIC_T_check;
{
    private _v = _x select 0;
    { private _h = toLowerANSI _x; if ("wheel" in _h || { "track" in _h }) then { _v setHitPointDamage [_x, 1] }; } forEach ((getAllHitPointsDamage _v) param [0, []]);
    _v setHitPointDamage ["HitEngine", 0.95];
} forEach _down;
{ deleteVehicle _x } forEach (units _tankG);
sleep 1;
{ if ((_y select 0) isEqualTo _tank) then { _y set [1, time - 200] } } forEach (_c get "motorPool");
[_id, !canMove _car && { !canMove _tank } && { alive _car } && { alive _tank }, "setup: a car with its crew and a tank without one are disabled"] call AIC_T_check;

// enemies near them: nobody goes
_c set ["threats", [_car, _tank] apply { createHashMapFromArray [["pos", _x getPos [200, 0]], ["power", 8], ["count", 6], ["radius", 20], ["contacts", []], ["lastSeen", time]] }];
private _near = [_c, getPosATL _car, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat;
if (_near isNotEqualTo []) then {
    [_c] call _fnc_tow;
    [_id, (_towers findIf { "tow" in ((_x select 1) call _fnc_rec) }) < 0, "with enemies near them nobody goes out"] call AIC_T_check;
    _c set ["threats", []];
    [_c] call _fnc_tow;
    [_id, ([_c, getPosATL _car, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] && { (_towers findIf { "tow" in ((_x select 1) call _fnc_rec) }) < 0 },
        format ["nor the moment nobody is known there any more (%1 s of quiet wanted)", AIC_TOW_CALM]] call AIC_T_check;
} else { [_id, "no threat could be set up"] call AIC_T_skip; };
_c set ["threats", []];
{ _x setVariable ["AIC_towDanger", time - AIC_TOW_CALM - 1] } forEach [_car, _tank];
// nor to the edge of a place the enemy holds
private _posts = [_car, _tank] apply {
    private _o = [_c, _x getPos [250, _af getDir _x], format ["Post%1", round (_x distance2D _af)], 100, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o
};
[_c] call _fnc_tow;
[_id, (_towers findIf { "tow" in ((_x select 1) call _fnc_rec) }) < 0, format ["nor to the edge of a place the enemy holds (%1 m from it)", [_car, _tank] apply { private _v = _x; round (selectMin (_posts apply { ((_x get "pos") distance2D _v) - (_x get "radius") })) }]] call AIC_T_check;
[_c] call AIC_fnc_supplyCycle;
private _served = (_towers + _down) select { ((_x select 1) call _fnc_rec) getOrDefault ["task", ""] isEqualTo "SUPPLY" };
[_id, _served isEqualTo [] && { ([_car, _tank] findIf { (time - (_x getVariable ["AIC_towDanger", -1e6])) > 5 }) < 0 }, format ["and no repair truck goes there instead (%1 sent)", count _served]] call AIC_T_check;
{ _x set ["owner", sideUnknown] } forEach _posts;
{ _x setVariable ["AIC_towDanger", time - AIC_TOW_CALM - 1] } forEach [_car, _tank];
// nor while an assault of ours goes in close by
// (midway between the two: from the airfield's edge the car, which stands on the nearest road, was too
// far off for the rule, and only the tank was left where it is)
private _between = ((getPosATL _car) vectorAdd (getPosATL _tank)) vectorMultiply 0.5;
_between = [_between select 0, _between select 1, 0];
private _fight = [_c, _between, "Fight", 100, 1, "MARKER"] call AIC_fnc_addObjective;
_c set ["assaults", createHashMapFromArray [[_fight get "id", createHashMapFromArray [["state", "GO"]]]]];
[_c] call _fnc_tow;
[_id, (_towers findIf { "tow" in ((_x select 1) call _fnc_rec) }) < 0, format ["nor while an assault goes in close by (%1 m from them, the rule says %2 m)", [_car, _tank] apply { round (_x distance2D _between) }, AIC_TOW_FIGHT]] call AIC_T_check;
_c set ["assaults", createHashMap];

// the crew of the tank has died this moment: the truck goes for the car, nobody for the tank yet
{ if ((_y select 0) isEqualTo _tank) then { _y set [1, time] } } forEach (_c get "motorPool");
call _fnc_cycle;
[_id, (_towers apply { "tow" in ((_x select 1) call _fnc_rec) }) isEqualTo [false, true], format ["a crew that has just died: nobody goes for its tank, the truck goes for the car (recovery vehicle, truck: %1)", _towers apply { "tow" in ((_x select 1) call _fnc_rec) }]] call AIC_T_check;
{ if ((_y select 0) isEqualTo _tank) then { _y set [1, time - 200] } } forEach (_c get "motorPool");
// (the recovery vehicle has something else to do: the tank does not wait for the truck, which could not take it)
private _crv = ((_towers select 0) select 1) call _fnc_rec;
private _does = _crv getOrDefault ["task", ""];
_crv set ["task", "PATROL"];
_tank setVariable ["AIC_towWanted", nil];
[_c] call _fnc_tow;
_crv set ["task", _does];
[_id, isNil { _tank getVariable "AIC_towWanted" } && { !("tow" in _crv) }, "a truck tows and no recovery vehicle is free: the tank is not kept for a tower, a repair truck may come"] call AIC_T_check;
call _fnc_cycle;
private _job = (((_towers select 0) select 1) call _fnc_rec) getOrDefault ["tow", createHashMap];
private _job2 = (((_towers select 1) select 1) call _fnc_rec) getOrDefault ["tow", createHashMap];
[_id, (_job getOrDefault ["veh", objNull]) isEqualTo _tank, "the recovery vehicle goes for the tank"] call AIC_T_check;
[_id, (_job2 getOrDefault ["veh", objNull]) isEqualTo _car, "the truck goes for the car"] call AIC_T_check;
[_id, ((_carG call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "TOW", "the car's crew waits for it"] call AIC_T_check;
private _t = time;
private _log = 0;
private _was = [getPosATL _car, getPosATL _tank];
private _ropes = [false, false];
private _home = createHashMap;
private _ready = createHashMap;
// (the empty drive out is not the point either: once a tower has gone 40 m by itself it is put 160 m short of its
// vehicle, on a road, and drives the rest; the way home on the ropes is driven whole)
private _from = _towers apply { getPosATL (_x select 0) };
private _put = [];
waitUntil {
    sleep 5;
    call _fnc_cycle;
    {
        _x params ["_tv", "_tg"];
        private _j = (_tg call _fnc_rec) getOrDefault ["tow", createHashMap];
        private _v = _j getOrDefault ["veh", objNull];
        if (!(_forEachIndex in _put) && { !isNull _v } && { (_j getOrDefault ["phase", ""]) isEqualTo "GO" } && { (_tv distance2D (_from select _forEachIndex)) > 40 } && { (_tv distance2D _v) > 220 }) then {
            private _r = [_v getPos [160, _v getDir _tv], 100] call AIC_fnc_roadPos;
            if (isOnRoad _r && { (_r distance2D _v) > 60 } && { (_r distance2D _v) < 260 }) then {
                _tv setDir (_r getDir _v);
                _tv setVehiclePosition [_r, [], 0, "NONE"];
                _put pushBack _forEachIndex;
            };
        };
    } forEach _towers;
    {
        private _v = _x;
        if (!isNull (getTowParent _v)) then { _ropes set [_forEachIndex, true] };
        if (!(_forEachIndex in _home) && { (_v distance2D _af) < 600 } && { isNull (getTowParent _v) }) then { _home set [_forEachIndex, round (time - _t)] };
        if (!(_forEachIndex in _ready) && { canMove _v } && { damage _v < 0.05 } && { alive (driver _v) } && { !((group (driver _v)) getVariable ["AIC_exclude", false]) }) then { _ready set [_forEachIndex, round (time - _t)] };
    } forEach [_car, _tank];
    if (time - _log > 60) then {
        _log = time;
        {
            _x params ["_tv", "_tg"];
            private _j = (_tg call _fnc_rec) getOrDefault ["tow", createHashMap];
            private _v = _j getOrDefault ["veh", objNull];
            diag_log text format ["AIC_TEST|%1|INFO|t=%2 %3 %4, try %5, %6 km/h, %7 m from the vehicle, vehicle %8 m from its place", _id, round (time - _t), typeOf _tv, _j getOrDefault ["phase", "-"], _j getOrDefault ["tries", "-"],
                round (speed _tv), if (isNull _v) then { "-" } else { (_tv distance _v) toFixed 1 }, if (isNull _v) then { "-" } else { round (_v distance2D (_j get "dest")) }];
            if ((_j getOrDefault ["phase", ""]) in ["GO", "HOME"] && { (abs (speed _tv)) < 2 }) then {
                private _d = driver _tv;
                diag_log text format ["AIC_TEST|%1|INFO|   simulated %12, it stands at %2 dir %3, engine %4, path %5, ready %6, goes to %7, waypoint %8 of %9 at %10; within 12 m: %11", _id, (getPosATL _tv) apply { _x toFixed 1 }, round (getDir _tv), isEngineOn _tv,
                    _d checkAIFeature "PATH", unitReady _d, (expectedDestination _d) select [0, 2], currentWaypoint _tg, count (waypoints _tg), waypointPosition [_tg, currentWaypoint _tg],
                    (((nearestObjects [_tv, [], 12]) - [_tv]) select { !(_x isKindOf "CAManBase") && { (sizeOf (typeOf _x)) > 1 || { (typeOf _x) isEqualTo "" } } } apply { [(getModelInfo _x) select 0, (_x distance _tv) toFixed 1] }) select [0, 8], [simulationEnabled _tv, simulationEnabled _d, dynamicSimulationEnabled _tg]];
            };
        } forEach _towers;
    };
    count _ready == 2 || { time - _t > 2700 }
};
{
    private _v = _x;
    private _n = ["car", "tank"] select _forEachIndex;
    [_id, _ropes select _forEachIndex, format ["the %1 was taken on the ropes", _n]] call AIC_T_check;
    [_id, _forEachIndex in _home, format ["the %1 is home after %2 s (it stood %3 m from the base, now %4 m)", _n, _home getOrDefault [_forEachIndex, "-"], round ((_was select _forEachIndex) distance2D _af), round (_v distance2D _af)]] call AIC_T_check;
    [_id, _forEachIndex in _ready, format ["the %1 is repaired and manned after %2 s (damage %3, can move %4, crew %5, fuel %6)", _n, _ready getOrDefault [_forEachIndex, "-"], (damage _v) toFixed 2, canMove _v, { alive _x } count (crew _v), (fuel _v) toFixed 2]] call AIC_T_check;
} forEach [_car, _tank];
[_id, ({ alive _x } count (units _squad)) in [6, 7], format ["the squad gave men for the tank, %1 stay", { alive _x } count (units _squad)]] call AIC_T_check;
[_id, (_towers findIf { !alive (_x select 0) || { damage (_x select 0) > 0.3 } || { !isNull ((ropes (_x select 0)) param [0, objNull]) } }) < 0, "the towers are whole and free of ropes"] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|INFO|towers put near their vehicle after they had set out: %2 of %3", _id, count _put, count _towers];
sleep 5;
call _fnc_cycle;
private _r = (group (driver _tank)) call _fnc_rec;
[_id, count _r > 0 && { (_r getOrDefault ["type", ""]) in ["ARMOR", "MECH"] }, format ["the tank is under command again (%1, %2)", _r getOrDefault ["type", "-"], _r getOrDefault ["task", "-"]]] call AIC_T_check;
