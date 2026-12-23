/*
 * Name: AIC_fnc_oursComing
 * Description:
 *   Is a vehicle of the commander's groups on its way past a spot: does the
 *   straight line from it to where its group is going lead by there (and has
 *   it not passed yet)? Roads wind, so the line is taken wide.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position
 *   2: NUMBER  - (optional) m from the line that still count, default 400
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _road] call AIC_fnc_oursComing) then {"no mines yet"};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]], ["_wide", 400, [0]]];

if (count _pos < 2) exitWith {false};
((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
    private _rec = _x;
    private _group = if (_rec isEqualType createHashMap) then {_rec getOrDefault ["group", grpNull]} else {grpNull};
    private _to = if (isNull _group) then {[]} else {_rec getOrDefault ["taskPos", []]};
    private _v = vehicle (leader _group);
    count _to >= 2 && {alive _v} && {_v isKindOf "LandVehicle"} && {!(_v isKindOf "StaticWeapon")} && {canMove _v} && {
        private _way = _v distance2D _to;
        private _d = _v distance2D _pos;
        private _off = (_v getDir _pos) - (_v getDir _to);
        private _along = _d * cos _off;
        // (one that goes a few metres only is parking)
        _way > 100 && {_along > -AIC_MINE_OPEN} && {_along < _way + AIC_MINE_OPEN} && {abs (_d * sin _off) < _wide}
    }
}) >= 0
