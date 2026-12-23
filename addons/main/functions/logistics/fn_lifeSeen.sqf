/*
 * Name: AIC_fnc_lifeSeen
 * Description:
 *   Is a player near enough to see the life of a base at this place? True
 *   with setting "baseLife" on and a living player within
 *   "garrisonLifeRange" m (0: always).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, getPosATL _veh] call AIC_fnc_lifeSeen) then {...};
 */

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

if (count _cmd == 0 || {count _pos < 2} || {!(([_cmd, "baseLife"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
private _range = [_cmd, "garrisonLifeRange"] call AIC_fnc_getSetting;
_range <= 0 || {((allPlayers - (entities "HeadlessClient_F")) findIf {alive _x && {(_x distance2D _pos) < _range}}) >= 0}
