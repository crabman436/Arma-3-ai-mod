/*
 * Name: AIC_fnc_postView
 * Description:
 *   Where a man at a position of a building should look: of the directions
 *   in which he sees AIC_VIEW_MIN m or more (AIC_fnc_postViews) the one
 *   nearest to the side he is there for; a longer view and a side nobody
 *   else in the house looks out of make up for some degrees.
 *
 * Parameters:
 *   0: OBJECT - building
 *   1: ARRAY  - one of its positions (ATL)
 *   2: NUMBER - the side he is there for (bearing)
 *   3: ARRAY  - (optional) bearings others in the house watch, default []
 *
 * Returns:
 *   ARRAY - [bearing, or -1 when he sees nothing but walls; what it costs:
 *           1 for AIC_VIEW_TURN degrees off that side, AIC_VIEW_BLIND for
 *           nothing but walls]
 *
 * Example:
 *   ([_house, _position, 90] call AIC_fnc_postView) params ["_dir", "_cost"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_building", objNull, [objNull]], ["_pos", [], [[]]], ["_side", 0, [0]], ["_others", [], [[]]]];

private _best = -1;
private _bestCost = AIC_VIEW_BLIND;
{
    if (_x < AIC_VIEW_MIN) then {continue};
    private _dir = _forEachIndex * 360 / AIC_VIEW_DIRS;
    private _cost = (abs (((_dir - _side + 540) % 360) - 180)) / AIC_VIEW_TURN + (AIC_VIEW_FAR - _x) / 20;
    if ((_others findIf {(abs (((_dir - _x + 540) % 360) - 180)) < 60}) >= 0) then {_cost = _cost + 3};
    if (_cost < _bestCost) then {_bestCost = _cost; _best = _dir};
} forEach ([_building, _pos] call AIC_fnc_postViews);
[_best, _bestCost]
