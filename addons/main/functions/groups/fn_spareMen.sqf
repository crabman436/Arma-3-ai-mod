/*
 * Name: AIC_fnc_spareMen
 * Description:
 *   The men of a squad on foot who can be sent out while the others stay
 *   where they are (AIC_fnc_splitGroup with chosen men and its fifth
 *   argument). Not its leader, nobody at a static gun or on his way to one,
 *   nobody who is wounded, a prisoner or helping a wounded man, and no sentry
 *   unless asked for. A squad with a player or with anybody in a vehicle, or
 *   one that must not be split ("AIC_exclude", "AIC_noSplit"), spares nobody.
 *   The men of a stored squad (AIC_fnc_cacheGroup) are not there to be found.
 *
 * Parameters:
 *   0: GROUP - the squad
 *   1: BOOL  - (optional) sentries too, at the end of the list, default false
 *
 * Returns:
 *   ARRAY - men, in squad order
 *
 * Example:
 *   private _men = [_squad] call AIC_fnc_spareMen;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_sentries", false, [false]]];

if (isNull _group || {_group getVariable ["AIC_exclude", false]} || {_group getVariable ["AIC_noSplit", false]}) exitWith {[]};
private _men = (units _group) select {alive _x};
if ((_men findIf {isPlayer _x || {!isNull objectParent _x && {!((objectParent _x) isKindOf "StaticWeapon")}}}) >= 0) exitWith {[]};
private _spare = _men select {
    _x isNotEqualTo leader _group && {isNull objectParent _x} && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
    && {(_x getVariable ["AIC_down", -1]) < 0} && {(lifeState _x) isNotEqualTo "INCAPACITATED"} && {!captive _x} && {!(_x getVariable ["AIC_helping", false])}
};
private _posted = _spare select {_x getVariable ["AIC_sentry", false]};
(_spare - _posted) + ([[], _posted] select _sentries)
