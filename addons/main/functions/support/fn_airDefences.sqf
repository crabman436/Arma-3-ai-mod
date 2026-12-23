/*
 * Name: AIC_fnc_airDefences
 * Description:
 *   The enemy air defences aircraft have to stay away from now. With setting
 *   "airDefenceFirst" the commander remembers them (AIC_fnc_airDefenceCycle):
 *   every known site that is not held down by our fire, and contacts seen
 *   lately that are no site yet. Without it: contacts and threat clusters
 *   with anti-air weapons seen within the last _maxAge s.
 *   A caller that is kept away by a site and wants to fly there sets its
 *   record's "wanted" to time (the guns take it on next).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - (optional) s since a contact was seen, default 120
 *
 * Returns:
 *   ARRAY - [[position, level 1 shoulder launchers / 2 vehicles and guns, site record], ...]
 *
 * Example:
 *   private _zones = [_cmd] call AIC_fnc_airDefences;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_maxAge", 120, [0]]];

private _on = ([_cmd, "airDefenceFirst"] call AIC_fnc_getSetting) isEqualTo true;
private _sites = if (_on) then {_cmd getOrDefault ["airDefences", createHashMap]} else {createHashMap};
private _known = _cmd getOrDefault ["knownEnemies", []];
if (!_on) then {_known = (_cmd getOrDefault ["threats", []]) + _known};

private _out = [];
{
    if ((_y get "quietUntil") <= time) then {_out pushBack [_y get "pos", _y get "level", _y]};
} forEach _sites;
{
    if !(_x isEqualType createHashMap) then {continue};
    private _aa = _x getOrDefault ["aaLevel", 0];
    private _stamp = _x getOrDefault ["lastSeen", _x getOrDefault ["newestSeen", -1e6]];
    private _p = _x getOrDefault ["pos", []];
    if (!(_aa isEqualType 0) || {_aa < 1} || {!(_stamp isEqualType 0)} || {(time - _stamp) > _maxAge} || {!(_p isEqualType [])} || {count _p < 2}) then {continue};
    if (_on && {(hashValue (_x getOrDefault ["group", grpNull])) in _sites}) then {continue};
    _out pushBack [_p, _aa, createHashMap];
} forEach _known;

_out
