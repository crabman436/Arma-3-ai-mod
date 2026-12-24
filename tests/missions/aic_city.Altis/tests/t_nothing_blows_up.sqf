// Two commanders as at the start of a battle, one with a base at the main air field, one with a base in Kavala, with
// vehicles standing about. Each digs in, lays out its depot and sets up its command post. In the first 120 s of the commanders nobody
// dies and nothing is wrecked by what was put up, and every gun stands upright where it was planned.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "BOOM";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af set [2, 0];
private _town = (nearestLocations [[3500, 13000, 0], ["NameCityCapital"], 2000]) param [0, locationNull];
if (isNull _town) exitWith { [_id, "Kavala not found"] call AIC_T_skip };
private _kav = locationPosition _town;
_kav set [2, 0];
{
    _x params ["_name", "_pos"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [300, 300];
    _m setMarkerText _name;
} forEach [["aic_base_west", _af], ["aic_base_east", _kav]];

private _t0 = time;
AIC_BOOM_dead = [];
private _deathLog = addMissionEventHandler ["EntityKilled", {
    params ["_dead", "_killer", "_by"];
    if !(_dead isKindOf "CAManBase" || { _dead isKindOf "LandVehicle" } || { _dead isKindOf "Air" }) exitWith {};
    private _src = if (isNull _by) then { _killer } else { _by };
    if (isNull _src || { (vehicle _src) isEqualTo (vehicle _dead) }) then {
        AIC_BOOM_dead pushBack [round (time - (_thisArgs select 0)), typeOf _dead, mapGridPosition _dead];
    };
}, [_t0]];

private _parked = [];
{
    _x params ["_side", "_pos", "_cars"];
    { [_side, _pos getPos [60, _x], 10] call AIC_T_realSquad } forEach [0, 120, 240];
    // (each on a place of its own with room round it: the test must not wreck them itself)
    private _todo = +_cars;
    for "_d" from 30 to 280 step 10 do {
        for "_b" from 0 to 345 step 15 do {
            if (_todo isEqualTo []) exitWith {};
            private _p = _pos getPos [_d, _b];
            _p set [2, 0];
            if (surfaceIsWater _p || { (_p isFlatEmpty [-1, -1, 0.15, 6, 0, false]) isEqualTo [] }
                || { (nearestTerrainObjects [_p, [], 8, false, true]) isNotEqualTo [] }
                || { (_p nearEntities [["CAManBase", "LandVehicle"], 12]) isNotEqualTo [] }
                || { !([[3, 6], _p, 0, [], "SOLID"] call AIC_fnc_hullRoom) }) then { continue };
            private _v = createVehicle [_todo deleteAt 0, _p, [], 0, "CAN_COLLIDE"];
            _v setDir 0;
            _v setPosATL _p;
            _parked pushBack _v;
        };
    };
} forEach [[west, _af, ["B_Truck_01_transport_F", "B_Truck_01_ammo_F", "B_MRAP_01_hmg_F", "B_MRAP_01_F", "B_APC_Wheeled_01_cannon_F"]],
    [east, _kav, ["O_Truck_03_transport_F", "O_Truck_03_ammo_F", "O_MRAP_02_hmg_F", "O_MRAP_02_F", "O_APC_Wheeled_02_rcws_v2_F"]]];
sleep 8;
private _whole = _parked select { alive _x && { (damage _x) < 0.1 } };
[_id, count _whole == 10, format ["setup: %1 of 10 vehicles parked and whole", count _whole]] call AIC_T_check;
private _set = createHashMapFromArray [["autoObjectives", false], ["fortifyObjectives", true], ["readyFromStart", true], ["supplyDepots", true], ["limitedSupplies", true], ["commandPost", true]];
private _cmds = [west, east] apply { [_x, +_set] call AIC_fnc_createCommander };

waitUntil { sleep 1; time - _t0 >= 128 };
removeMissionEventHandler ["EntityKilled", _deathLog];
[_id, AIC_BOOM_dead isEqualTo [], format ["nobody died and nothing was wrecked by itself (s, class, grid: %1)", AIC_BOOM_dead]] call AIC_T_check;
private _hurt = _parked select { !alive _x || { (damage _x) > 0.1 } };
_hurt append (vehicles select { _x isKindOf "StaticWeapon" && { !alive _x || { (damage _x) > 0.1 } } });
[_id, _hurt isEqualTo [], format ["no gun or vehicle is damaged (%1)", _hurt apply { [typeOf _x, mapGridPosition _x, (damage _x) toFixed 2] }]] call AIC_T_check;

{
    private _cmd = _x;
    private _side = _cmd get "side";
    private _planned = [];
    private _objects = [];
    {
        private _fort = _x getOrDefault ["fort", createHashMap];
        _planned append (((_fort getOrDefault ["items", []]) select { (_x select 0) isEqualTo "STATIC" }) apply { _x select 2 });
        _objects append (_fort getOrDefault ["objects", []]);
    } forEach (_cmd get "objectives");
    private _guns = _objects select { _x isKindOf "StaticWeapon" };
    private _bad = _guns select {
        private _g = _x;
        !alive _g || { ((vectorUp _g) select 2) < 0.8 } || { (_planned findIf { (_g distance2D _x) < 1.5 }) < 0 }
    };
    [_id, count _guns >= 4 && { _bad isEqualTo [] }, format ["%1: %2 guns put up, all alive, upright and where they were planned (bad: %3)", _side, count _guns,
        _bad apply { [typeOf _x, mapGridPosition _x, alive _x, ((vectorUp _x) select 2) toFixed 2] }]] call AIC_T_check;
    [_id, count _objects >= 15, format ["%1: dug in with %2 objects", _side, count _objects]] call AIC_T_check;
    [_id, ({ alive gunner _x } count _guns) >= 1, format ["%1: guns are manned (%2 of %3)", _side, { alive gunner _x } count _guns, count _guns]] call AIC_T_check;
} forEach _cmds;
private _stacks = (allMissionObjects "All") select { !isNil { _x getVariable "AIC_depot" } };
[_id, count _stacks > 0 && { (_stacks findIf { !alive _x || { ((vectorUp _x) select 2) < 0.8 } }) < 0 }, format ["%1 depot stacks, all whole and upright", count _stacks]] call AIC_T_check;
