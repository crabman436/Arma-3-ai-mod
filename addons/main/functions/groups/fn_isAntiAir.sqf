/*
 * Name: AIC_fnc_isAntiAir
 * Description:
 *   Tells whether a ground vehicle is an anti-air vehicle: it has real
 *   weapons or pylon ordnance, and its editor subcategory is an anti-air
 *   one (modded vehicles usually follow the vanilla "EdSubcat_AAs" name),
 *   or one of its weapons / pylons fires ammunition made only for air
 *   targets (airLock >= 2). Cached per vehicle loadout in "AIC_weaponCache"
 *   (and per weapon class in AIC_ns "weaponAntiAirClasses", plus class
 *   default in "antiAirClasses").
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   BOOL - true for an anti-air ground vehicle (false for objNull and aircraft)
 *
 * Example:
 *   if ([_veh] call AIC_fnc_isAntiAir) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]]];

if (isNull _veh || { !(_veh isKindOf "LandVehicle") }) exitWith { false };

private _turrets = [_veh, false, true, true] call AIC_fnc_vehicleWeapons;
private _vCache = _veh getVariable ["AIC_weaponCache", []];
if (_vCache isEqualType [] && { count _vCache >= 4 } && { (_vCache select 3) >= 0 }) exitWith {
    (_vCache select 3) == 1
};

private _pylonMags = (getPylonMagazines _veh) select { _x isNotEqualTo "" };
private _result = false;
if (_turrets isNotEqualTo [] || { _pylonMags isNotEqualTo [] }) then {
    _result = ((toLowerANSI getText (configOf _veh >> "editorSubcategory")) find "_aa") >= 0;
    if (!_result) then {
        private _fnc_hasAA = {
            params ["_mags"];
            (_mags findIf {
                private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
                getNumber (configFile >> "CfgAmmo" >> _ammo >> "airLock") >= 2
            }) >= 0
        };
        private _fnc_cfgHasAA = {
            params ["_cfg"];
            if ([getArray (_cfg >> "magazines")] call _fnc_hasAA) exitWith { true };
            private _found = false;
            {
                private _wellCfg = configFile >> "CfgMagazineWells" >> _x;
                if (isClass _wellCfg) then {
                    {
                        if ([getArray _x] call _fnc_hasAA) exitWith { _found = true; };
                    } forEach (configProperties [_wellCfg, "isArray _x", true]);
                };
                if (_found) exitWith {};
            } forEach (getArray (_cfg >> "magazineWell"));
            _found
        };

        private _wCache = AIC_ns get "weaponAntiAirClasses";
        if (isNil "_wCache") then {
            _wCache = createHashMap;
            AIC_ns set ["weaponAntiAirClasses", _wCache];
        };
        {
            {
                private _wep = _x;
                if !(_wep in _wCache) then {
                    private _wCfg = configFile >> "CfgWeapons" >> _wep;
                    private _isAA = [_wCfg] call _fnc_cfgHasAA;
                    if (!_isAA) then {
                        {
                            if ((toLowerANSI _x) isNotEqualTo "this" && { [_wCfg >> _x] call _fnc_cfgHasAA }) exitWith {
                                _isAA = true;
                            };
                        } forEach (getArray (_wCfg >> "muzzles"));
                    };
                    _wCache set [_wep, _isAA];
                };
                if (_wCache get _wep) exitWith { _result = true; };
            } forEach (_x select 1);
            if (_result) exitWith {};
        } forEach _turrets;

        if (!_result && { _pylonMags isNotEqualTo [] }) then {
            _result = [_pylonMags] call _fnc_hasAA;
        };
    };
};

if (_vCache isEqualType [] && { count _vCache >= 4 }) then {
    _vCache set [3, [0, 1] select _result];
};
private _classCache = AIC_ns get "antiAirClasses";
if (isNil "_classCache") then {
    _classCache = createHashMap;
    AIC_ns set ["antiAirClasses", _classCache];
};
private _class = typeOf _veh;
if !(_class in _classCache) then {
    private _pylonCfg = configOf _veh >> "Components" >> "TransportPylonsComponent" >> "Pylons";
    private _cfgPylons = if (isClass _pylonCfg) then {
        (configProperties [_pylonCfg, "isClass _x", true]) apply { toLowerANSI getText (_x >> "attachment") }
    } else {
        []
    };
    if (((getPylonMagazines _veh) apply { toLowerANSI _x }) isEqualTo _cfgPylons) then {
        _classCache set [_class, _result];
    };
};

_result
