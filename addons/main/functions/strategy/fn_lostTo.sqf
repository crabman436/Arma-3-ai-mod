/*
 * Name: AIC_fnc_lostTo
 * Description:
 *   How much power the enemy has at least in a place he took from us lately,
 *   whatever little is seen of him there: who sizes the counter-attack for the
 *   three men in sight sends one squad after the other into the force that has
 *   just beaten the garrison.
 *     - Setting "carefulCounters": as much as the garrison he beat had when its
 *       fight began (objective "guardMost", AIC_fnc_garrisonStatus), half of it
 *       after AIC_EST_HALF_LIFE s, a quarter after twice that, nothing after
 *       three times that: his main force moves on.
 *     - Setting "helpTogether" (needs "stagedAssaults"): AIC_WALKIN_GARRISON for
 *       AIC_EST_HALF_LIFE s, so no single squad goes there.
 *   Once a scout has watched it for his whole time since the loss (objective
 *   "reconTime", "reconContacts" 0 or more, "reconWatched") it is 0: then what
 *   he saw counts. One who came back with the first enemies he saw, or was shot
 *   at, tells only who is there at least: AIC_LOST_TO_SEEN of the garrison still
 *   counts, and AIC_WALKIN_GARRISON does not. A scout who was lost or driven off
 *   without a report ("reconContacts" -1) changes nothing.
 *   Used by AIC_fnc_buildTargets and AIC_fnc_helpCycle. The planner sends a scout
 *   to such a place first (AIC_fnc_allocateForces).
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective
 * Returns: NUMBER - power, 0 when nothing is to be assumed
 * Example: _known = _known max ([_cmd, _obj] call AIC_fnc_lostTo);
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_obj", createHashMap, [createHashMap]]];

private _lostAt = _obj getOrDefault ["lostTime", -1e6];
private _age = time - _lostAt;
if (_age >= AIC_LOST_TO_TIME) exitWith { 0 };
private _reported = (_obj getOrDefault ["reconContacts", 0]) >= 0 && { (_obj getOrDefault ["reconTime", -1e6]) >= _lostAt };
if (_reported && { (_obj getOrDefault ["reconWatched", false]) isEqualTo true }) exitWith { 0 };

private _power = 0;
if (!_reported && { _age < AIC_EST_HALF_LIFE } && { ([_cmd, "helpTogether"] call AIC_fnc_getSetting) isEqualTo true } && { ([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isEqualTo true }) then {
    _power = AIC_WALKIN_GARRISON;
};
if (([_cmd, "carefulCounters"] call AIC_fnc_getSetting) isEqualTo true) then {
    _power = _power max ((_obj getOrDefault ["guardMost", 0]) * (0.5 ^ (_age / AIC_EST_HALF_LIFE)) * ([1, AIC_LOST_TO_SEEN] select _reported));
};
_power
