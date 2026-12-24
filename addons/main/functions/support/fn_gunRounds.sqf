/*
 * Name: AIC_fnc_gunRounds
 * Description:
 *   Rounds a vehicle or gun still has on board, in all its magazines or in
 *   those of one kind (AIC_fnc_artilleryMagScore).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: STRING - (optional) "HE", "SMOKE" or "ILLUM", default "" (all)
 *
 * Returns:
 *   NUMBER - rounds
 *
 * Example:
 *   private _left = [_mortar] call AIC_fnc_gunRounds;
 */

params [["_veh", objNull, [objNull]], ["_kind", "", [""]]];

private _n = 0;
{
    if (_kind isEqualTo "" || {([_x select 0, _kind] call AIC_fnc_artilleryMagScore) >= 0}) then {_n = _n + (_x select 2)};
} forEach (magazinesAllTurrets _veh);
_n
