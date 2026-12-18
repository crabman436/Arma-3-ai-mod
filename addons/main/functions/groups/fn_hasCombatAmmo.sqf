/*
 * Name: AIC_fnc_hasCombatAmmo
 * Description:
 *   Checks whether an alive vehicle still holds at least one non-countermeasure
 *   magazine with remaining rounds (> 0) on any of its armed turrets
 *   (AIC_fnc_vehicleWeapons). Smoke, flare, chaff, and laser battery magazines
 *   are ignored so an aircraft or combat vehicle with only countermeasures left
 *   is treated as out of combat ammunition (R01).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   BOOL - true if at least one armed turret holds > 0 combat rounds
 *
 * Example:
 *   if !([_plane] call AIC_fnc_hasCombatAmmo) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]]];

if (isNull _veh || { !alive _veh }) exitWith { false };

private _armedTurrets = [_veh, false, true] call AIC_fnc_vehicleWeapons;
if (_armedTurrets isEqualTo []) exitWith { false };

private _armedPaths = _armedTurrets apply { _x select 0 };

(magazinesAllTurrets _veh) findIf {
    (_x select 2) > 0
    && {
        private _p = _x select 1;
        if (_p isEqualTo []) then { _p = [-1]; };
        _p in _armedPaths
    }
    && {
        private _m = toLowerANSI (_x select 0);
        (["smoke", "flare", "chaff", "laserbatteries"] findIf { (_m find _x) >= 0 }) < 0
    }
} >= 0
