/*
 * Name: AIC_fnc_isRealWeapon
 * Description:
 *   Whether a vehicle weapon can hurt anybody. Not real: horns, smoke
 *   launchers, countermeasures, searchlights, laser designators and fake
 *   weapons (by their names), and every weapon that takes no magazine with
 *   combat ammunition (AIC_fnc_isCombatMag). Other mods hang such weapons on
 *   unarmed trucks and helicopters: a master arm switch, a jammer, the
 *   launcher of a smoke system, a laser rangefinder. One answer per class
 *   (AIC_ns "realWeaponClasses").
 *
 * Parameters:
 *   0: STRING - weapon class name
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   private _armed = ((weapons _veh) findIf { [_x] call AIC_fnc_isRealWeapon }) >= 0;
 */

params [["_weapon", "", [""]]];

if (_weapon isEqualTo "") exitWith { false };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _cache = AIC_ns getOrDefault ["realWeaponClasses", createHashMap, true];
private _known = _cache get _weapon;
if (!isNil "_known") exitWith { _known };

private _low = toLowerANSI _weapon;
private _real = (["horn", "smoke", "flare", "searchlight", "laserdesignator", "fakeweapon", "fake_weapon"] findIf { (_low find _x) >= 0 }) < 0
    && { ((compatibleMagazines _weapon) findIf { [_x] call AIC_fnc_isCombatMag }) >= 0 };

_cache set [_weapon, _real];
_real
