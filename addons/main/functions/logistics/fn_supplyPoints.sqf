/*
 * Name: AIC_fnc_supplyPoints
 * Description:
 *   The places where vehicles of a side can get fuel, ammunition or repairs
 *   right now (server only, setting "supplyPoints"):
 *     - TRUCK: a supply truck standing at its supply spot at a base
 *       (AIC_fnc_parkPlaces, handed out by AIC_fnc_parkVehicles).
 *     - FORT: the service point of a fortified place (AIC_fnc_fortifyCycle,
 *       fort keys "service" and "serviceHas"); it serves what stands there
 *       by itself. At a base only what its store still has (setting
 *       "limitedSupplies", AIC_fnc_baseStock).
 *     - STATION: a fuel station of the map in a place the side holds
 *       (objective key "fuelStations": looked for once).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - [where the customer stops [x, y, 0], roles ("repair" / "fuel" /
 *           "ammo"), truck or pump (objNull at a service point), "TRUCK" /
 *           "FORT" / "STATION", objective id] each
 *
 * Example:
 *   private _points = [_cmd] call AIC_fnc_supplyPoints;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {[]};
if !(([_cmd, "supplyPoints"] call AIC_fnc_getSetting) isEqualTo true) exitWith {[]};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _points = [];
{
    private _obj = _x;
    if !(_obj isEqualType createHashMap) then {continue};
    if ((_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side) then {continue};
    private _id = _obj getOrDefault ["id", ""];

    private _claims = _obj getOrDefault ["parkClaims", createHashMap];
    if (count _claims > 0) then {
        private _places = _obj getOrDefault ["parkPlaces", []];
        {
            _y params ["_v"];
            private _place = _places param [_x, []];
            if ((_place param [4, ""]) isNotEqualTo "SUPPLY" || {!alive _v} || {(abs (speed _v)) > 1}
                || {(_v distance2D (_place select 0)) > 20}) then {continue};
            private _cargo = [_v] call AIC_fnc_truckCargo;
            private _roles = ([_v] call AIC_fnc_supplyRoles) select {(_cargo select (["repair", "fuel", "ammo"] find _x)) > 0};
            if (_roles isNotEqualTo []) then {_points pushBack [_place select 5, _roles, _v, "TRUCK", _id]};
        } forEach _claims;
    };

    private _fort = _obj getOrDefault ["fort", createHashMap];
    private _sp = _fort getOrDefault ["service", []];
    private _has = _fort getOrDefault ["serviceHas", []];
    // (nobody drives there for what is used up. What happens to stand at the point still gets
    // a little for nothing: AIC_fnc_fortifyCycle does not ask the store)
    if ((_obj getOrDefault ["isBase", false]) isEqualTo true) then {_has = _has select {([_cmd, _obj, toLowerANSI _x, 0] call AIC_fnc_baseStock) > 0.05}};
    if (_has isNotEqualTo [] && {_sp isEqualType []} && {count _sp >= 2}) then {
        _points pushBack [[_sp select 0, _sp select 1, 0], _has apply {toLowerANSI _x}, objNull, "FORT", _id];
    };

    private _stations = _obj get "fuelStations";
    if (isNil "_stations") then {
        _stations = [];
        private _c = _obj getOrDefault ["pos", []];
        if (count _c >= 2) then {
            {
                private _pump = _x;
                // the free side of the pump, the one towards a road first
                private _road = ((getPosATL _pump) nearRoads 60) param [0, objNull];
                private _to = if (isNull _road) then {(getDir _pump) + 90} else {_pump getDir _road};
                private _bay = [];
                {
                    private _p = _pump getPos [6, _to + _x];
                    if (!surfaceIsWater _p && {(_p isFlatEmpty [2.5, -1, 0.3, 4, 0, false, _pump]) isNotEqualTo []}) exitWith {_bay = [_p select 0, _p select 1, 0]};
                } forEach [0, 45, -45, 90, -90, 135, -135, 180];
                if (_bay isNotEqualTo [] && {(_stations findIf {((_x select 1) distance2D _bay) < 60}) < 0}) then {_stations pushBack [_pump, _bay]};
            } forEach (nearestTerrainObjects [_c, ["FUELSTATION"], (_obj getOrDefault ["radius", 300]) max 150, true, true]);
        };
        _obj set ["fuelStations", _stations];
    };
    {
        _x params ["_pump", "_bay"];
        if (alive _pump && {(damage _pump) < 0.9}) then {_points pushBack [_bay, ["fuel"], _pump, "STATION", _id]};
    } forEach _stations;
} forEach (_cmd getOrDefault ["objectives", []]);

_points
