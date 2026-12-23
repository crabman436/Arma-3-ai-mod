/*
 * Name: AIC_fnc_mortarNeeds
 * Description:
 *   Whether a manned mortar (a static weapon of the artillery kind) needs an
 *   ammunition truck (setting "supplyMortars"): its high explosive is below
 *   AIC_SUPPLY_AMMO_LOW (AIC_fnc_vehicleNeeds), or it came with smoke and has
 *   less left than one point of a screen takes (asked again only
 *   AIC_TOPUP_PAUSE s after it last got ammunition: a gun whose smoke cannot be
 *   brought back would empty the store). Nothing else can fill it up:
 *   it does not drive to a supply point, and without this it is silent for
 *   the rest of the battle once its first load is gone.
 *
 * Parameters:
 *   0: OBJECT - static weapon
 *
 * Returns:
 *   ARRAY - ["ammo"] or []; always [] for a static weapon that is no mortar
 *
 * Example:
 *   private _needs = [_mortar] call AIC_fnc_mortarNeeds;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_gun", objNull, [objNull]]];

if (isNull _gun || {!alive _gun} || {!(_gun isKindOf "StaticWeapon")} || {getNumber (configOf _gun >> "artilleryScanner") != 1}) exitWith {[]};
if ("ammo" in ([_gun] call AIC_fnc_vehicleNeeds)) exitWith {["ammo"]};
if ((time - ((_gun getVariable ["AIC_topUp", createHashMap]) getOrDefault ["ammo", -1e6])) < AIC_TOPUP_PAUSE) exitWith {[]};
private _fnc_smoke = {([_this, "SMOKE"] call AIC_fnc_artilleryMagScore) >= 0};
private _came = (("true" configClasses (configOf _gun >> "Turrets")) findIf {
    ((getArray (_x >> "magazines")) findIf {_x call _fnc_smoke}) >= 0
}) >= 0;
if (!_came) exitWith {[]};
private _left = 0;
{if ((_x select 0) call _fnc_smoke) then {_left = _left + (_x select 2)}} forEach (magazinesAllTurrets _gun);
[[], ["ammo"]] select (_left < AIC_SMOKE_ROUNDS)
