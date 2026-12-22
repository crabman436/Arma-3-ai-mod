/*
 * Name: AIC_fnc_hasCombatAmmo
 * Description:
 *   Checks whether an alive vehicle still holds at least one lethal combat
 *   magazine (AIC_fnc_isCombatMag) with remaining rounds (> 0) on any of its
 *   armed turrets (AIC_fnc_vehicleWeapons) or mounted combat pylons. Smoke,
 *   flare, chaff, laser battery, and non-lethal magazines are ignored so an
 *   aircraft or combat vehicle with only countermeasures or utility ordnance
 *   left is treated as out of combat ammunition (R01). With optional
 *   _groundOnly true, air-to-air-only magazines (airLock >= 2) are ignored so
 *   CAS jets with only AA missiles left rearm instead of flying dry ground runs.
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: BOOL   - (optional) exclude air-to-air-only ordnance (airLock >= 2), default false
 *
 * Returns:
 *   BOOL - true if at least one armed turret holds > 0 combat rounds
 *
 * Example:
 *   if !([_plane] call AIC_fnc_hasCombatAmmo) then { ... };
 *   if !([_plane, true] call AIC_fnc_hasCombatAmmo) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_veh", objNull, [objNull]], ["_groundOnly", false, [false]]];

if (isNull _veh || { !alive _veh }) exitWith { false };

private _armedTurrets = [_veh, false, true] call AIC_fnc_vehicleWeapons;
private _pylonLow = [];
{
    if (_x isNotEqualTo "" && { [_x, _groundOnly] call AIC_fnc_isCombatMag }) then {
        _pylonLow pushBackUnique (toLowerANSI _x);
    };
} forEach (getPylonMagazines _veh);
if (_armedTurrets isEqualTo [] && { _pylonLow isEqualTo [] }) exitWith { false };

private _armedPaths = _armedTurrets apply { _x select 0 };

(magazinesAllTurrets _veh) findIf {
    (_x select 2) > 0
    && {
        private _mag = _x select 0;
        private _m = toLowerANSI _mag;
        (_m in _pylonLow)
            || {
                _armedPaths isNotEqualTo []
                && {
                    private _p = _x select 1;
                    // Some turret/pylon magazines report [] instead of [-1] or turret path;
                    // accept [] whenever the vehicle has at least one armed turret.
                    (_p isEqualTo [] || { _p in _armedPaths })
                    && { [_mag, _groundOnly] call AIC_fnc_isCombatMag }
                }
            }
    }
} >= 0
