/*
 * Name: AIC_fnc_enemyWithin
 * Description:
 *   Is a living enemy of a side near a position, known to it or not? On the
 *   ground or on the water; not who flies over, has given up or is out of
 *   action. For the work of the mod itself, never for what a commander knows.
 *
 * Parameters:
 *   0: SIDE   - side
 *   1: ARRAY  - position
 *   2: NUMBER - m around it
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   [west, _pos, 1000] call AIC_fnc_enemyWithin;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_side", sideUnknown, [sideUnknown]], ["_pos", [], [[]]], ["_range", 1000, [0]]];

if (count _pos < 2) exitWith {false};
private _fnc_enemy = {
    params ["_man"];
    private _s = side group _man;
    alive _man && {_s in [west, east, independent]} && {_s isNotEqualTo _side} && {(_side getFriend _s) < AIC_HOSTILE_FRIEND}
        && {!captive _man} && {(_man getVariable ["AIC_down", -1]) < 0} && {(lifeState _man) isNotEqualTo "INCAPACITATED"}
};
((_pos nearEntities [["CAManBase", "LandVehicle", "Ship"], _range]) findIf {
    if (_x isKindOf "CAManBase") then {
        [_x] call _fnc_enemy
    } else {
        // nearEntities leaves out the occupants. The driver may have given up while others still fight.
        ((crew _x) findIf {[_x] call _fnc_enemy}) >= 0
    }
}) >= 0
