/*
 * Name: AIC_fnc_ridesWanted
 * Description:
 *   Does the attack need the trucks? True while the force of the next attack
 *   gathers (operation "gather"), for AIC_NEXT_RIDES s after it has left, and
 *   as long as squads wait for a ride (AIC_fnc_waitForRide). With the second
 *   parameter also before that: from the moment the next aim is known
 *   (operation "next") and while squads that took the last place still hold it
 *   (record "consolidateUntil"), since they are sent on soon.
 *   Called once per cycle by AIC_fnc_recoverCycle and by AIC_fnc_spareTruck.
 *   The commander key "ridesNeed" keeps [number of the operation the trucks are
 *   for, since when, last time].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: BOOL    - (optional) also when squads will need them soon, default false
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, true] call AIC_fnc_ridesWanted) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_early", false, [false]]];

private _op = _cmd getOrDefault ["operation", createHashMap];
private _next = (_op getOrDefault ["next", ""]) isNotEqualTo "";
private _waits = false;
private _holds = false;
{
    if !(_y isEqualType createHashMap) then {continue};
    // (not one that only sets out later, on foot)
    if (!_waits && {(time - ((_y getOrDefault ["rideWait", []]) param [1, -1e6])) < (3 * AIC_WAVE_RETRY + 30)} && {!((_y get "rideWait") param [4, false])}) then {_waits = true};
    // (it marches, and none was free for it)
    if (!_waits && {([_y] call AIC_fnc_lacksRide) > 0}) then {_waits = true};
    if (!_holds && {(_y getOrDefault ["type", ""]) isEqualTo "INF"} && {((_y getOrDefault ["consolidateUntil", -1]) max (_y getOrDefault ["rests", -1])) > time}) then {_holds = true};
    if (_waits && _holds) then {break};
} forEach (_cmd getOrDefault ["groupData", createHashMap]);

private _now = _waits || {"gather" in _op} || {(time - (_op getOrDefault ["left", -1e6])) < AIC_NEXT_RIDES};
private _soon = _now || {_next} || {_holds && {count _op > 0}};
if (_soon) then {
    private _for = (_op getOrDefault ["n", 0]) + parseNumber _next;
    (_cmd getOrDefault ["ridesNeed", [-1, time, time]]) params ["_was", "_since", "_last"];
    // (without operations: a new need when nobody has asked for a while)
    if (_for != _was || {count _op == 0 && {(time - _last) > AIC_NEXT_RIDES}}) then {_since = time};
    _cmd set ["ridesNeed", [_for, _since, time]];
};
[_now, _soon] select _early
