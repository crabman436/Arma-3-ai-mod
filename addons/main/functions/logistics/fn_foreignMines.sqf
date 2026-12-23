/*
 * Name: AIC_fnc_foreignMines
 * Description:
 *   Of some mines those a commander has to deal with: live, and not one of
 *   those he leaves alone. These are the mines known when he took over
 *   (commander key "minesLeft"), the minefields of the commanders of his own
 *   and of friendly sides (AIC_fnc_layMines), and mines a man of those sides
 *   has laid himself, a player for example.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - mine objects
 *
 * Returns:
 *   ARRAY - mine objects
 *
 * Example:
 *   private _mines = [_cmd, nearestMines [_man, [], 25]] call AIC_fnc_foreignMines;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_mines", [], [[]]]];

if (_mines isEqualTo []) exitWith {[]};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _left = +(_cmd getOrDefault ["minesLeft", []]);
{
    private _c = [_x] call AIC_fnc_getCommander;
    {
        {_left pushBack (_x select 1)} forEach (_x getOrDefault ["mines", []]);
    } forEach (_c getOrDefault ["minefields", []]);
} forEach ([west, east, independent] select {_x isEqualTo _side || {(_side getFriend _x) >= AIC_HOSTILE_FRIEND}});
(_mines - _left) select {
    private _by = (getShotParents _x) param [1, objNull];
    mineActive _x && {isNull _by || {
        private _s = side group _by;
        _s isNotEqualTo _side && {(_side getFriend _s) < AIC_HOSTILE_FRIEND}
    }}
}
