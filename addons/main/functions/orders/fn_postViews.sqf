/*
 * Name: AIC_fnc_postViews
 * Description:
 *   How far a man who stands at a position of a building sees, all round:
 *   one distance per 360 / AIC_VIEW_DIRS degrees, from north on, up to
 *   AIC_VIEW_FAR m, at eye height, the walls of the building itself
 *   included. Buildings do not move: worked out once per position and kept
 *   in the AIC_ns key "postViews" (building hash -> position -> distances).
 *
 * Parameters:
 *   0: OBJECT - building
 *   1: ARRAY  - one of its positions (ATL)
 *
 * Returns:
 *   ARRAY - AIC_VIEW_DIRS distances (m)
 *
 * Example:
 *   private _north = ([_house, _position] call AIC_fnc_postViews) select 0;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_building", objNull, [objNull]], ["_pos", [], [[]]]];

if (isNull _building || {count _pos < 3}) exitWith {[]};
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _known = (AIC_ns getOrDefault ["postViews", createHashMap, true]) getOrDefault [hashValue _building, createHashMap, true];
private _key = str _pos;
if (_key in _known) exitWith {_known get _key};

private _eye = (AGLToASL _pos) vectorAdd [0, 0, AIC_VIEW_EYE];
private _views = [];
for "_i" from 0 to (AIC_VIEW_DIRS - 1) do {
    private _dir = _i * 360 / AIC_VIEW_DIRS;
    private _hits = lineIntersectsSurfaces [_eye, _eye vectorAdd [AIC_VIEW_FAR * sin _dir, AIC_VIEW_FAR * cos _dir, 0], objNull, objNull, true, 1, "VIEW", "NONE"];
    // (men and vehicles go away again)
    _views pushBack (if (_hits isEqualTo [] || {((_hits select 0) select 2) isKindOf "AllVehicles"}) then {AIC_VIEW_FAR} else {_eye distance ((_hits select 0) select 0)});
};
_known set [_key, _views];
_views
