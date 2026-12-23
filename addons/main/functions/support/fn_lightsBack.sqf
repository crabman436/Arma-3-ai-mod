/*
 * Name: AIC_fnc_lightsBack
 * Description:
 *   Drivers told to drive without lights (AIC_fnc_nightCycle, unit variable "AIC_dark")
 *   may use them again. Also before their group changes its machine: what is switched off
 *   on one machine counts again as soon as the man is back there, and by then it may be
 *   day. AIC_fnc_nightCycle tells him again on the new one while it is needed.
 *
 * Parameters:
 *   0: ARRAY - men (those who were not told are left alone)
 *
 * Returns:
 *   NUMBER - men who may use lights again
 *
 * Example:
 *   [units _group] call AIC_fnc_lightsBack;
 */

params [["_men", [], [[]]]];

_men = _men select {!isNull _x && {_x getVariable ["AIC_dark", false]}};
if (!isServer || {_men isEqualTo []}) exitWith {0};
{_x setVariable ["AIC_dark", nil]} forEach _men;
[_men, "batch", [["enableAI", "LIGHTS"]]] call AIC_fnc_do;
count _men
