/*
 * Name: AIC_fnc_isAntiAir
 * Description:
 *   Tells whether a ground vehicle is an anti-air vehicle: it has real
 *   weapons or combat pylon ordnance, and its editor subcategory is an anti-air
 *   one (modded vehicles usually follow the vanilla "EdSubcat_AAs" name),
 *   or one of its weapons / pylons fires ammunition made only for air
 *   targets (airLock >= 2) that the vehicle really has (aboard now, or in the
 *   magazines of its own config: an APC whose missile launcher could take
 *   anti-air missiles but carries anti-tank ones, such as the Gorgon and the
 *   Kamysh, is none), or its CfgVehicles threat air rating (>= 0.8)
 *   strictly dominates soft/armor ratings while carrying an airLock >= 1 weapon
 *   (radar/gun AAA such as Praetorian 1C, Shilka, Gepard). Cached per vehicle
 *   loadout in "AIC_weaponCache" (and per weapon class in AIC_ns
 *   "weaponAntiAirClasses").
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

private _pylonMags = (getPylonMagazines _veh) select { _x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag } };
private _result = false;
if (_turrets isNotEqualTo [] || { _pylonMags isNotEqualTo [] }) then {
    _result = ((toLowerANSI getText (configOf _veh >> "editorSubcategory")) find "_aa") >= 0;
    if (!_result) then {
        private _fnc_hasAA = {
            params ["_mags", ["_minLock", 2, [0]]];
            (_mags findIf {
                private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
                getNumber (configFile >> "CfgAmmo" >> _ammo >> "airLock") >= _minLock
            }) >= 0
        };
        private _fnc_cfgHasAA = {
            params ["_cfg", ["_minLock", 2, [0]]];
            if ([getArray (_cfg >> "magazines"), _minLock] call _fnc_hasAA) exitWith { true };
            private _found = false;
            {
                private _wellCfg = configFile >> "CfgMagazineWells" >> _x;
                if (isClass _wellCfg) then {
                    {
                        if ([getArray _x, _minLock] call _fnc_hasAA) exitWith { _found = true; };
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
        // what it has aboard, and what it comes with (a launcher shot empty)
        private _fnc_cfgMags = {
            params ["_cfg"];
            private _all = +(getArray (_cfg >> "magazines"));
            { _all append ([_x] call _fnc_cfgMags); } forEach (configProperties [_cfg >> "Turrets", "isClass _x", true]);
            _all
        };
        private _ownMags = ((magazinesAllTurrets _veh) apply { _x select 0 }) + ([configOf _veh] call _fnc_cfgMags);
        private _hasAirMags = [_ownMags arrayIntersect _ownMags, 2] call _fnc_hasAA;
        {
            if (!_hasAirMags) exitWith {};
            {
                private _wep = _x;
                if !(_wep in _wCache) then {
                    private _wCfg = configFile >> "CfgWeapons" >> _wep;
                    private _isAA = [_wCfg, 2] call _fnc_cfgHasAA;
                    if (!_isAA) then {
                        {
                            if ((toLowerANSI _x) isNotEqualTo "this" && { [_wCfg >> _x, 2] call _fnc_cfgHasAA }) exitWith {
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
            _result = [_pylonMags, 2] call _fnc_hasAA;
        };

        // Gun/radar AAA fallback (e.g. CIWS / ZSU-23 / Gepard with airLock 1)
        if (!_result) then {
            private _th = getArray (configOf _veh >> "threat");
            if (count _th >= 3 && { (_th select 2) >= 0.8 } && { (_th select 2) > (_th select 0) } && { (_th select 2) > (_th select 1) }) then {
                {
                    {
                        private _wCfg = configFile >> "CfgWeapons" >> _x;
                        if (getNumber (_wCfg >> "airLock") >= 1 || { [_wCfg, 1] call _fnc_cfgHasAA }) exitWith { _result = true; };
                    } forEach (_x select 1);
                    if (_result) exitWith {};
                } forEach _turrets;
                if (!_result && { _pylonMags isNotEqualTo [] }) then {
                    _result = [_pylonMags, 1] call _fnc_hasAA;
                };
            };
        };
    };
};

if (_vCache isEqualType [] && { count _vCache >= 4 }) then {
    _vCache set [3, parseNumber _result];
};

_result
