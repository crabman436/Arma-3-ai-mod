/*
 * Name: AIC_fnc_nightVisionShare
 * Description:
 *   How many of the men on foot of some groups can see at night: the share
 *   that wears night vision goggles (hmd).
 *
 * Parameters:
 *   0: ARRAY - groups
 *
 * Returns:
 *   NUMBER - 0..1, -1 when nobody of them is on foot
 *
 * Example:
 *   if (([[_group]] call AIC_fnc_nightVisionShare) < 0.5) then { ... };
 */

params [["_groups", [], [[]]]];

private _men = 0;
private _see = 0;
{
    {
        if (alive _x && {isNull objectParent _x}) then {
            _men = _men + 1;
            if ((hmd _x) isNotEqualTo "") then {_see = _see + 1};
        };
    } forEach (units _x);
} forEach _groups;
if (_men == 0) exitWith {-1};
_see / _men
