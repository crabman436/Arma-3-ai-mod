/*
 * Name: AIC_fnc_manHit
 * Description:
 *   "HandleDamage" of the men under command, where they are local (setting
 *   "woundedCare": the server sets the group variable "AIC_wounds",
 *   AIC_fnc_attachGroupEHs). Of the hits that would kill a man on foot,
 *   AIC_WOUND_SHARE leave him badly wounded on the ground instead
 *   (AIC_fnc_manDown); one of AIC_WOUND_FATAL or more kills in any case.
 *   What hits him in the AIC_WOUND_GRACE s after that (the rest of the
 *   burst) does nothing; after that he can be killed like anybody. The
 *   enemy leaves men who are down alone (they are captives to the engine).
 *   Not for players.
 *   (The handler must be { _this call AIC_fnc_manHit }: a value given back
 *   with exitWith in the handler's own code is ignored by the engine.)
 *
 * Parameters: the arguments of "HandleDamage"
 *
 * Returns:
 *   NUMBER - damage of the part hit, or nothing (left to the engine)
 *
 * Example:
 *   _unit addEventHandler ["HandleDamage", { _this call AIC_fnc_manHit }];
 */

#include "\z\aic\addons\main\script_component.hpp"

params ["_u", "_part", "_dmg", ["_source", objNull], "", ["_index", -1], ["_instigator", objNull], "", "", ["_context", -1]];

private _downAt = _u getVariable ["AIC_down", -1];
if (_downAt < 0 && {_dmg < 0.95}) exitWith {};
private _was = if (_index < 0) then {damage _u} else {_u getHitIndex _index};
if (_downAt >= 0) exitWith {
    if ((time - _downAt) < AIC_WOUND_GRACE) then {_was min 0.8} else {_dmg}
};
// (context 2: the part hit last once more, limbs do not kill)
if (_context == 2 || {_part in ["arms", "hands", "legs"]} || {!local _u} || {isPlayer _u} || {!alive _u} || {!isNull objectParent _u}
    || {!((group _u) getVariable ["AIC_wounds", false])}) exitWith {};

// one decision for everything a hit reports
(_u getVariable ["AIC_fate", [-1, false]]) params ["_at", "_lives"];
if ((time - _at) > 0.5 || {_at < 0}) then {
    _lives = _dmg < AIC_WOUND_FATAL && {random 1 < AIC_WOUND_SHARE};
    _u setVariable ["AIC_fate", [time, _lives]];
};
if (!_lives) exitWith {};
_u setVariable ["AIC_down", time];
[_u, [_instigator, _source] select (isNull _instigator)] spawn AIC_fnc_manDown;
_was min 0.8
