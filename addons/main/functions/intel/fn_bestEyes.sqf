/*
 * Name: AIC_fnc_bestEyes
 * Description:
 *   Which men of a squad at its posts look out over the country: those, AIC_EYES_MEN
 *   at most, who see the most of it between them. In a town the man with the
 *   field glasses often stands behind a wall while another at his window
 *   sees a kilometre far. Each man who stands still is tried against points
 *   AIC_EYES_NEAR and AIC_EYES_FAR m out, all round in AIC_EYES_DIRS directions; first comes who
 *   sees most of them, then who sees most of the rest. Only the ground and
 *   the houses count, never where an enemy is. The choice is kept (record
 *   key "bestEyes") for AIC_EYES_AGAIN s, or until one of them falls or leaves his post.
 *   Server only.
 *
 * Parameters:
 *   0: GROUP   - the squad
 *   1: HASHMAP - its record
 *   2: BOOL    - (optional) choose now if need be, default true; false: only
 *                a choice made before counts (one takes a while, and
 *                AIC_fnc_monitorOrders lets one squad a frame choose)
 *
 * Returns:
 *   ARRAY - the men, the one who sees most first; [] when none sees that far,
 *           or nobody has been chosen yet
 *
 * Example:
 *   private _eyes = [_group, _rec] call AIC_fnc_bestEyes;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_rec", createHashMap, [createHashMap]], ["_choose", true, [true]]];

private _men = (units _group) select {
    alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x} && {(vectorMagnitude velocity _x) < 0.5}
    && {isNil {_x getVariable "AIC_lifePost"}} // (off duty he sits by the house)
};
if (!isServer || {_men isEqualTo []}) exitWith {[]};

(_rec getOrDefault ["bestEyes", [-1e6, []]]) params ["_at", "_kept"]; // [time, [[man, where he stood], ...]]
if ((time - _at) < AIC_EYES_AGAIN && {(_kept findIf {!((_x select 0) in _men) || {((getPosASL (_x select 0)) distance (_x select 1)) > 3}}) < 0}) exitWith {
    _kept apply {_x select 0}
};
if (!_choose) exitWith {[]};

private _mid = getPosATL (_men select 0);
private _points = [];
for "_i" from 0 to (AIC_EYES_DIRS - 1) do {
    {
        private _p = _mid getPos [_x, _i * 360 / AIC_EYES_DIRS];
        _points pushBack [_p select 0, _p select 1, ((getTerrainHeightASL _p) max 0) + 1.5];
    } forEach [AIC_EYES_NEAR, AIC_EYES_FAR];
};
// what each of them sees (the hills first, that costs next to nothing)
private _views = _men apply {
    private _man = _x;
    private _eye = eyePos _man;
    private _sees = [];
    {
        if (!(terrainIntersectASL [_eye, _x]) && {([vehicle _man, "VIEW"] checkVisibility [_eye, _x]) >= 0.1}) then {_sees pushBack _forEachIndex};
    } forEach _points;
    _sees
};
private _eyes = [];
while {count _eyes < AIC_EYES_MEN} do {
    private _counts = _views apply {count _x};
    private _most = selectMax _counts;
    if (_most == 0) exitWith {};
    private _i = _counts find _most;
    _eyes pushBack (_men select _i);
    private _has = _views select _i;
    _views = _views apply {_x - _has};
};
_rec set ["bestEyes", [time, _eyes apply {[_x, getPosASL _x]}]];
_eyes
