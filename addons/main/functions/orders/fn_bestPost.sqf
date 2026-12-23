/*
 * Name: AIC_fnc_bestPost
 * Description:
 *   The position of a building for the next man of a garrison (setting
 *   "windowPosts"): high up, near the threat, and with a view to the side
 *   the squad watches or to one nobody else in the house looks out of
 *   (AIC_fnc_postView). One metre of height is worth AIC_VIEW_TURN degrees
 *   and 10 m less to the threat. Of those with a view only the AIC_VIEW_TRY
 *   best by height and distance are compared; one with nothing but walls
 *   comes only when the building has no other.
 *
 * Parameters:
 *   0: OBJECT - building
 *   1: ARRAY  - its free positions (ATL, AIC_fnc_freePositions)
 *   2: NUMBER - the side the squad watches (bearing), used without a threat
 *   3: ARRAY  - (optional) position of the nearest threat, default [] (none)
 *   4: ARRAY  - (optional) bearings others in the house watch, default []
 *
 * Returns:
 *   ARRAY - [position, bearing he watches or -1 when he sees nothing but
 *           walls]; [] without a free position
 *
 * Example:
 *   ([_house, [_house] call AIC_fnc_freePositions, 90] call AIC_fnc_bestPost) params ["_pos", "_dir"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_building", objNull, [objNull]], ["_free", [], [[]]], ["_side", 0, [0]], ["_threatPos", [], [[]]], ["_others", [], [[]]]];

if (_free isEqualTo []) exitWith {[]};
private _hasThreat = count _threatPos >= 2;
private _order = [];
{_order pushBack [(if (_hasThreat) then {(_x distance2D _threatPos) / 10} else {0}) - (_x select 2) + random 1, _forEachIndex]} forEach _free;
_order sort true;
private _best = [_free select ((_order select 0) select 1), -1];
private _bestCost = 1e9;
private _seen = 0;
{
    _x params ["_base", "_i"];
    // (nothing after this one can be better)
    if (_seen >= AIC_VIEW_TRY || {_base >= _bestCost}) exitWith {};
    private _pos = _free select _i;
    ([_building, _pos, if (_hasThreat) then {_pos getDir _threatPos} else {_side}, _others] call AIC_fnc_postView) params ["_dir", "_cost"];
    if (_dir < 0) then {continue};
    _seen = _seen + 1;
    if (_base + _cost < _bestCost) then {_bestCost = _base + _cost; _best = [_pos, _dir]};
} forEach _order;
_best
