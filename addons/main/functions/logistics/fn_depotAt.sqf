/*
 * Name: AIC_fnc_depotAt
 * Description:
 *   The depot of a base (server; setting "supplyDepots"): one for the place,
 *   whoever holds it. The commanders of both sides have a record of their own
 *   of that base, but it is the same store that changes hands with it
 *   (AIC_fnc_baseStock) and the same stacks that show it
 *   (AIC_fnc_depotCycle). Kept in AIC_ns "depots" and in the objective key
 *   "depot". Two records are the same place when the middle of one is inside
 *   the other. A HashMap with
 *     "pos"    - of the base, as the first who asked knows it,
 *     "radius" - of the base, also from him,
 *     "stock"  - "fuel", "ammo", "repair" in fillings (AIC_fnc_baseStock),
 *     "cap"    - fillings of each that are a full store for who holds it,
 *     "spots"  - thing -> places of its stacks (AIC_fnc_depotSpots),
 *     "stacks" - thing -> what stands at these places (objNull: nothing),
 *     "shown"  - thing -> stacks that stood at the last look,
 *     "due"    - thing -> time since when a change waits for nobody to see it.
 *
 * Parameters:
 *   0: HASHMAP - objective record of the base
 *
 * Returns:
 *   HASHMAP
 *
 * Example:
 *   private _depot = [_base] call AIC_fnc_depotAt;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_base", createHashMap, [createHashMap]]];

if ("depot" in _base) exitWith {_base get "depot"};
private _pos = _base getOrDefault ["pos", [0, 0, 0]];
private _radius = _base getOrDefault ["radius", 0];
private _depot = createHashMap;
// (in one piece: the other commander may ask for the same place just now)
isNil {
    private _all = AIC_ns getOrDefault ["depots", [], true];
    // (the headquarters of a side need not be in the middle of its base marker: as AIC_fnc_collectObjectives has it)
    private _near = 1e6;
    {
        private _d = (_x get "pos") distance2D _pos;
        if (_d < _near && {_d <= ((_x get "radius") max _radius max AIC_DEPOT_SAME)}) then {_near = _d; _depot = _x};
    } forEach _all;
    if (count _depot == 0) then {
        _depot = createHashMapFromArray [
            ["pos", [_pos select 0, _pos select 1, 0]], ["radius", _radius], ["stock", createHashMap],
            ["stacks", createHashMap], ["shown", createHashMap], ["due", createHashMap]
        ];
        _all pushBack _depot;
    };
    _base set ["depot", _depot];
};
_depot
