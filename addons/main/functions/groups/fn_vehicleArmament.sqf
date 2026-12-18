/*
 * Name: AIC_fnc_vehicleArmament
 * Description:
 *   How heavily a vehicle is armed, from its real weapons
 *   (AIC_fnc_vehicleWeapons: horns, smoke, flares, ... ignored) and dynamic
 *   pylons, cached per vehicle loadout in "AIC_weaponCache" (and per weapon
 *   class in AIC_ns "weaponArmamentClasses", plus class default in
 *   "armamentClasses"):
 *     0 - unarmed (truck, car, transport helicopter without guns)
 *     1 - machine guns only (door gunners, a roof MG)
 *     2 - a cannon, grenade launcher (GMG), rockets or missiles, or any tracked vehicle
 *   The one armament rule shared by AIC_fnc_findTransport (unarmed and
 *   lightly armed vehicles are taken for rides first), AIC_fnc_updateGroups
 *   (a group that only crews unarmed vehicles is transport-only) and
 *   AIC_fnc_supportCycle (machine-gun helicopters are transports, not CAS).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   NUMBER - 0, 1 or 2 (0 for objNull)
 *
 * Example:
 *   if (([_veh] call AIC_fnc_vehicleArmament) < 2) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]]];

if (isNull _veh) exitWith { 0 };

private _armedTurrets = [_veh, false, true, true] call AIC_fnc_vehicleWeapons;
private _vCache = _veh getVariable ["AIC_weaponCache", []];
if (_vCache isEqualType [] && { count _vCache >= 4 } && { (_vCache select 2) >= 0 }) exitWith {
    _vCache select 2
};

private _wCache = AIC_ns get "weaponArmamentClasses";
if (isNil "_wCache") then {
    _wCache = createHashMap;
    AIC_ns set ["weaponArmamentClasses", _wCache];
};
private _level = [0, 2] select (_veh isKindOf "Tank");
private _fnc_hasHeavy = {
    params ["_mags"];
    (_mags findIf {
        private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
        private _aCfg = configFile >> "CfgAmmo" >> _ammo;
        getNumber (_aCfg >> "explosive") > 0 && { getNumber (_aCfg >> "indirectHit") > 2 }
    }) >= 0
};
private _fnc_cfgHasHeavy = {
    params ["_cfg"];
    if ([getArray (_cfg >> "magazines")] call _fnc_hasHeavy) exitWith { true };
    private _found = false;
    {
        private _wellCfg = configFile >> "CfgMagazineWells" >> _x;
        if (isClass _wellCfg) then {
            {
                if ([getArray _x] call _fnc_hasHeavy) exitWith { _found = true; };
            } forEach (configProperties [_wellCfg, "isArray _x", true]);
        };
        if (_found) exitWith {};
    } forEach (getArray (_cfg >> "magazineWell"));
    _found
};

{
    {
        private _wep = _x;
        if !(_wep in _wCache) then {
            private _wCfg = configFile >> "CfgWeapons" >> _wep;
            private _sound = toLowerANSI getText (_wCfg >> "nameSound");
            private _wLow = toLowerANSI _wep;
            private _dLow = toLowerANSI getText (_wCfg >> "displayName");
            private _heavy = _sound in ["cannon", "rockets", "missiles", "gmg"]
                || { (_wLow find "gmg") >= 0 }
                || { (_dLow find "gmg") >= 0 }
                || { (_dLow find "grenade launcher") >= 0 && { (_dLow find "smoke") < 0 } }
                || { [_wCfg] call _fnc_cfgHasHeavy };
            if (!_heavy) then {
                {
                    if ((toLowerANSI _x) isNotEqualTo "this" && { [_wCfg >> _x] call _fnc_cfgHasHeavy }) exitWith {
                        _heavy = true;
                    };
                } forEach (getArray (_wCfg >> "muzzles"));
            };
            _wCache set [_wep, [1, 2] select _heavy];
        };
        _level = _level max (_wCache get _wep);
    } forEach (_x select 1);
} forEach _armedTurrets;

private _rawPylons = getPylonMagazines _veh;
if (_level < 2) then {
    private _pylonMags = _rawPylons select { _x isNotEqualTo "" };
    if ([_pylonMags] call _fnc_hasHeavy) then {
        _level = 2;
    };
};

if (_vCache isEqualType [] && { count _vCache >= 4 }) then {
    _vCache set [2, _level];
};
private _classCache = AIC_ns get "armamentClasses";
if (isNil "_classCache") then {
    _classCache = createHashMap;
    AIC_ns set ["armamentClasses", _classCache];
};
private _class = typeOf _veh;
if !(_class in _classCache) then {
    private _pylonCfg = configOf _veh >> "Components" >> "TransportPylonsComponent" >> "Pylons";
    private _cfgPylons = if (isClass _pylonCfg) then {
        (configProperties [_pylonCfg, "isClass _x", true]) apply { toLowerANSI getText (_x >> "attachment") }
    } else {
        []
    };
    if ((_rawPylons apply { toLowerANSI _x }) isEqualTo _cfgPylons) then {
        _classCache set [_class, _level];
    };
};

_level
