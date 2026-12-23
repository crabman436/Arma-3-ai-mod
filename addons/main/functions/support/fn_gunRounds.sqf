/*
 * Name: AIC_fnc_gunRounds
 * Description:
 *   Rounds a vehicle or gun still has on board, in all its magazines.
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *
 * Returns:
 *   NUMBER - rounds
 *
 * Example:
 *   private _left = [_mortar] call AIC_fnc_gunRounds;
 */

params [["_veh", objNull, [objNull]]];

private _n = 0;
{_n = _n + (_x select 2)} forEach (magazinesAllTurrets _veh);
_n
