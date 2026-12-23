/*
 * Name: AIC_fnc_dangerSpot
 * Description:
 *   The places where convoys were attacked (commander key "dangerSpots":
 *   [[position, time], ...], kept for AIC_DANGER_TIME s). With a position:
 *   remembers it (one within AIC_DANGER_NEAR m of a known one renews that).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - (optional) position to remember
 *
 * Returns:
 *   ARRAY - positions still remembered
 *
 * Example:
 *   private _spots = [_cmd] call AIC_fnc_dangerSpot;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]]];

private _spots = (_cmd getOrDefault ["dangerSpots", []]) select {(time - (_x select 1)) < AIC_DANGER_TIME};
if (count _pos >= 2) then {
    private _p = [_pos select 0, _pos select 1, 0];
    private _i = _spots findIf {((_x select 0) distance2D _p) < AIC_DANGER_NEAR};
    if (_i >= 0) then {(_spots select _i) set [1, time]} else {
        _spots pushBack [_p, time];
        ["%1: the way past %2 is dangerous", [_cmd getOrDefault ["side", sideUnknown], _p apply {round _x}]] call AIC_fnc_log;
    };
};
_cmd set ["dangerSpots", _spots];
_spots apply {_x select 0}
