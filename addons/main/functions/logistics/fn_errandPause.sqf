/*
 * Name: AIC_fnc_errandPause
 * Description:
 *   A truck on an errand was lost or had to turn back: for AIC_ERRAND_PAUSE s
 *   no other of that kind is sent to the same place (within
 *   AIC_ERRAND_PAUSE_NEAR m), or one after the other would drive into the same
 *   trouble, which nobody has seen. Commander key "errandPauses":
 *   [[kind, position, until], ...].
 *   Used by AIC_fnc_squadAmmoCycle (kind "AMMO").
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - kind of errand (AIC_fnc_errandStart)
 *   2: ARRAY   - where it was going, or is to go
 *   3: BOOL    - (optional) true: one was lost or turned back now, default false
 * Returns: BOOL - nobody is sent there for now
 * Example: if ([_cmd, "AMMO", _pos] call AIC_fnc_errandPause) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_kind", "", [""]], ["_pos", [], [[]]], ["_failed", false, [false]]];

if (count _pos < 2) exitWith {false};
private _pauses = (_cmd getOrDefault ["errandPauses", []]) select {(_x select 2) > time};
if (_failed) then {
    _pauses = _pauses select {(_x select 0) isNotEqualTo _kind || {((_x select 1) distance2D _pos) >= AIC_ERRAND_PAUSE_NEAR}};
    _pauses pushBack [_kind, [_pos select 0, _pos select 1, 0], time + AIC_ERRAND_PAUSE];
};
_cmd set ["errandPauses", _pauses];
(_pauses findIf {(_x select 0) isEqualTo _kind && {((_x select 1) distance2D _pos) < AIC_ERRAND_PAUSE_NEAR}}) >= 0
