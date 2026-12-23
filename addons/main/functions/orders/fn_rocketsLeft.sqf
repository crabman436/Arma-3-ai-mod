/*
 * Name: AIC_fnc_rocketsLeft
 * Description:
 *   How many rockets or missiles a man has for his launcher, the one in it
 *   counted.
 *
 * Parameters:
 *   0: OBJECT - the man (local)
 *
 * Returns:
 *   NUMBER
 *
 * Example:
 *   if (([_man] call AIC_fnc_rocketsLeft) > 0) then { ... };
 */

params [["_man", objNull, [objNull]]];

private _tube = secondaryWeapon _man;
if (_tube isEqualTo "") exitWith {0};
private _fits = (compatibleMagazines _tube) apply {toLowerANSI _x};
(parseNumber ((_man ammo _tube) > 0)) + ({(toLowerANSI _x) in _fits} count (magazines _man))
