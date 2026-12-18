/*
 * Name: AIC_fnc_vehicleWeapons
 * Description:
 *   The real weapons of a vehicle: every weapon on the driver / pilot
 *   turret [-1] and the other (non-FFV) turrets, without horns, smoke
 *   launchers, countermeasure flares, searchlights, laser designators and
 *   fake weapons. The one ignore list used by every subsystem that asks
 *   "is this vehicle armed?" (AIC_fnc_groupPower, AIC_fnc_findTransport,
 *   AIC_fnc_supportCycle), so they always agree. Static turret paths per
 *   class (AIC_ns "turretPathsClasses") and ignore-word checks per weapon
 *   class (AIC_ns "realWeaponClasses") are cached globally; each vehicle's
 *   current loadout is tracked against its live weapons/pylons signature in
 *   vehicle variable "AIC_weaponCache" so dynamic pylons or scripted
 *   turret weapon changes refresh automatically.
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: BOOL   - (optional) only turrets manned by an alive unit, default false
 *   2: BOOL   - (optional) return [turretPath, [weapons]] pairs instead of flat array, default false
 *   3: BOOL   - (optional) internal no-copy flag when _withPaths is true, default false
 *
 * Returns:
 *   ARRAY - weapon class names (may contain duplicates; [] = unarmed), or
 *           [[turretPath, [weapons]], ...] when _withPaths is true
 *
 * Example:
 *   private _armed = ([_veh, true] call AIC_fnc_vehicleWeapons) isNotEqualTo [];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_veh", objNull, [objNull]],
    ["_mannedOnly", false, [false]],
    ["_withPaths", false, [false]],
    ["_noCopy", false, [false]]
];

if (isNull _veh) exitWith { [] };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _pathCache = AIC_ns get "turretPathsClasses";
if (isNil "_pathCache") then {
    _pathCache = createHashMap;
    AIC_ns set ["turretPathsClasses", _pathCache];
};
private _class = typeOf _veh;
if !(_class in _pathCache) then {
    _pathCache set [_class, [[-1]] + (allTurrets [_veh, false])];
};
private _paths = _pathCache get _class;

private _rawWeapons = _paths apply { _veh weaponsTurret _x };
private _sig = [_rawWeapons, getPylonMagazines _veh];
private _vCache = _veh getVariable ["AIC_weaponCache", []];
if (
    !(_vCache isEqualType [])
    || { count _vCache < 4 }
    || { (_vCache select 0) isNotEqualTo _sig }
) then {
    private _realCache = AIC_ns get "realWeaponClasses";
    if (isNil "_realCache") then {
        _realCache = createHashMap;
        AIC_ns set ["realWeaponClasses", _realCache];
    };
    private _ignored = ["horn", "smoke", "flare", "searchlight", "laserdesignator", "fakeweapon", "fake_weapon"];
    private _turrets = [];
    {
        private _path = _x;
        private _real = (_rawWeapons select _forEachIndex) select {
            if !(_x in _realCache) then {
                private _w = toLowerANSI _x;
                _realCache set [_x, (_ignored findIf { (_w find _x) >= 0 }) < 0];
            };
            _realCache get _x
        };
        if (_real isNotEqualTo []) then { _turrets pushBack [_path, _real]; };
    } forEach _paths;
    _vCache = [_sig, _turrets, -1, -1];
    _veh setVariable ["AIC_weaponCache", _vCache];

    private _tClassCache = AIC_ns get "turretWeaponsClasses";
    if (isNil "_tClassCache") then {
        _tClassCache = createHashMap;
        AIC_ns set ["turretWeaponsClasses", _tClassCache];
    };
    if !(_class in _tClassCache) then {
        private _pylonCfg = configOf _veh >> "Components" >> "TransportPylonsComponent" >> "Pylons";
        private _cfgPylons = if (isClass _pylonCfg) then {
            (configProperties [_pylonCfg, "isClass _x", true]) apply { toLowerANSI getText (_x >> "attachment") }
        } else {
            []
        };
        if (((_sig select 1) apply { toLowerANSI _x }) isEqualTo _cfgPylons) then {
            _tClassCache set [_class, +_turrets];
        };
    };
};

private _turrets = _vCache select 1;
if (_mannedOnly) then {
    _turrets = _turrets select {
        private _path = _x select 0;
        private _operator = if (_path isEqualTo [-1]) then { driver _veh } else { _veh turretUnit _path };
        !isNull _operator && { alive _operator }
    };
};

if (_withPaths) exitWith { if (_noCopy) then { _turrets } else { +_turrets } };

private _weapons = [];
{ _weapons append (_x select 1); } forEach _turrets;

_weapons
