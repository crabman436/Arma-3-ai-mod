/*
 * Name: AIC_fnc_stopsCars
 * Description:
 *   Does a man take on a lorry or a car without armour without being told to?
 *   The AI of the game uses each kind of ammunition only against what its
 *   config names (aiAmmoUsageFlags: 64 men, 128 vehicles, 512 armour). That of
 *   rifles in 5.56 and 6.5 mm is for men only, that of the light machine guns
 *   in these calibres as well: such a squad lets a lorry drive by. 7.62 mm and
 *   more, and rockets, are for vehicles too.
 *
 * Parameters:
 *   0: OBJECT - the man
 *
 * Returns:
 *   NUMBER - 2 with his main weapon, 1 with a launcher only (not one against
 *            aircraft, and he has a rocket for it), 0 not at all
 *
 * Example:
 *   if (([_man] call AIC_fnc_stopsCars) > 0) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_man", objNull, [objNull]]];

if (isNull _man) exitWith {0};
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _cache = AIC_ns getOrDefault ["carRounds", createHashMap, true];
private _fnc_for = {
    private _mag = toLowerANSI _x;
    if !(_mag in _cache) then {
        private _entry = configFile >> "CfgAmmo" >> getText (configFile >> "CfgMagazines" >> _mag >> "ammo") >> "aiAmmoUsageFlags";
        // (a number or a sum as text: "64 + 128 + 256")
        private _flags = if (isText _entry) then {
            private _sum = 0;
            {_sum = _sum + parseNumber _x} forEach ((getText _entry) splitString " +");
            _sum
        } else {getNumber _entry};
        _cache set [_mag, (floor (_flags / 128)) mod 2 == 1];
    };
    _cache get _mag
};
if (((primaryWeaponMagazine _man) findIf _fnc_for) >= 0) exitWith {2};
parseNumber (([_man] call AIC_fnc_rocketsLeft) > 0 && {([group _man, [_man]] call AIC_fnc_airDefence) == 0})
