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
private _cmWords = ["smoke", "flare", "chaff", "laserbatteries"];
private _pylonLow = [];
{
    if (_x isNotEqualTo "") then {
        private _m = toLowerANSI _x;
        if ((_cmWords findIf { (_m find _x) >= 0 }) < 0) then {
            _pylonLow pushBackUnique _m;
        };
    };
} forEach (getPylonMagazines _veh);
if (_armedTurrets isEqualTo [] && { _pylonLow isEqualTo [] }) exitWith { false };

private _armedPaths = _armedTurrets apply { _x select 0 };

(magazinesAllTurrets _veh) findIf {
    (_x select 2) > 0
    && {
        private _m = toLowerANSI (_x select 0);
        (_cmWords findIf { (_m find _x) >= 0 }) < 0
        && {
            (_m in _pylonLow)
            || {
                _armedPaths isNotEqualTo [] && {
                    private _p = _x select 1;
                    // Some turret/pylon magazines report [] instead of [-1] or turret path;
                    // accept [] whenever the vehicle has at least one armed turret.
                    _p isEqualTo [] || { _p in _armedPaths }
                }
            }
        }
    }
} >= 0
