/*
 * Name: AIC_fnc_treatMan
 * Description:
 *   A soldier goes to a wounded man and treats him (server, scheduled;
 *   AIC_fnc_woundedCycle). A medic gets him back on his feet
 *   (AIC_fnc_manUp). Anybody else can only stop the bleeding (entry state
 *   "STABLE") and then carries him back (AIC_fnc_carryMan): to the road if
 *   there is one within AIC_WOUND_CARRY m, where a truck can pick him up,
 *   else as far away from the enemy.
 *   He gives up when he is hit himself, or cannot get there in 60 s.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - entry of the commander's "wounded" list
 *   2: OBJECT  - the soldier
 *   3: BOOL    - he is a medic
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_cmd, _entry, _medic, true] spawn AIC_fnc_treatMan;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_entry", createHashMap, [createHashMap]], ["_h", objNull, [objNull]], ["_medic", false, [false]]];

private _u = _entry getOrDefault ["unit", objNull];
private _was = _entry getOrDefault ["state", "BLEED"];
_entry set ["state", "TREAT"];
_entry set ["treatAt", time];
_h setVariable ["AIC_helping", true];
private _from = getPosATL _h;
private _pathOff = _h getVariable ["AIC_pathOff", false];
private _token = (group _h) getVariable ["AIC_orderToken", 0];
private _same = {((group _h) getVariable ["AIC_orderToken", 0]) isEqualTo _token};
if (_pathOff) then {[_h, "enableAI", "PATH"] call AIC_fnc_do};
private _able = {alive _h && {alive _u} && {(_h getVariable ["AIC_down", -1]) < 0} && {isNull objectParent _h}};

[_h, "doMove", getPosATL _u] call AIC_fnc_do;
private _t = time;
waitUntil {sleep 1; !(call _able) || {(_h distance _u) < 3} || {(time - _t) > 60}};
private _state = _was;
if (call _able && {(_h distance _u) < 3.5}) then {
    [_h, "doStop"] call AIC_fnc_do;
    [_h, "setDir", _h getDir _u] call AIC_fnc_do;
    [_h, "playActionNow", "medicStart"] call AIC_fnc_do;
    sleep ([14, 8] select _medic);
    if (alive _h) then {[_h, "playActionNow", "medicStop"] call AIC_fnc_do};
    if (call _able) then {
        _state = "STABLE";
        _entry set ["since", time];
        if (_medic && {[_cmd, _entry, 0.25] call AIC_fnc_manUp}) then {
            _state = "UP";
        } else {
            sleep 2;
            private _p = getPosATL _u;
            private _road = [_p, AIC_WOUND_CARRY] call AIC_fnc_roadPos;
            private _onRoad = (_p nearRoads 12) isNotEqualTo [];
            if (!_onRoad) then {
                private _to = if ((_road distance2D _p) > 1) then {_road} else {
                    private _threat = [_cmd, _p, 600] call AIC_fnc_nearestThreat;
                    if (_threat isEqualTo []) then {[]} else {_p getPos [AIC_WOUND_CARRY * 0.5, _threat getDir _p]}
                };
                if (_to isNotEqualTo []) then {[_h, _u, _to] call AIC_fnc_carryMan};
            };
        };
    };
};
if (_state isNotEqualTo "UP") then {
    _entry set ["state", _state];
    _entry set ["tryAt", time];
};
if (!alive _h || {(_h getVariable ["AIC_down", -1]) >= 0}) exitWith {_h setVariable ["AIC_helping", nil]};
if (_pathOff && {call _same}) then {
    // back to the post he was put at, unless his squad gets another order
    [_h, "doMove", _from] call AIC_fnc_do;
    _t = time;
    waitUntil {sleep 1; !alive _h || {!(call _same)} || {(_h distance _from) < 2} || {(time - _t) > 40}};
    if !(call _same) exitWith {[_h, "doFollow", leader _h] call AIC_fnc_do};
    if (_h getVariable ["AIC_pathOff", false]) then {[_h, "disableAI", "PATH"] call AIC_fnc_do};
} else {
    [_h, "doFollow", leader _h] call AIC_fnc_do;
};
_h setVariable ["AIC_helping", nil];
