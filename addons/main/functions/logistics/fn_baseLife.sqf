/*
 * Name: AIC_fnc_baseLife
 * Description:
 *   Crews of parked vehicles rest beside them (server; setting "baseLife";
 *   once per commander cycle, after AIC_fnc_garrisonLife). A group whose
 *   vehicles stand in their parking places (AIC_fnc_parkVehicles) where it
 *   has been quiet (AIC_fnc_placeCalm) gets out for AIC_LIFE_SHIFT s, all
 *   but the gunners, who keep watch; after AIC_LIFE_PAUSE s aboard they may
 *   go again. Trucks and other vehicles without a gunner stay manned. What
 *   the men do and how they get back in: AIC_fnc_crewWatch. Only with a
 *   player near enough (AIC_fnc_lifeSeen); nobody else would see it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups whose crews got out in this cycle
 *
 * Example:
 *   [_cmd] call AIC_fnc_baseLife;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "baseLife"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _now = time;
private _calm = createHashMap;
private _queued = createHashMap;
private _sent = 0;
{
    private _rec = _x;
    if (!(_rec isEqualType createHashMap) || {!((_rec getOrDefault ["inPark", false]) isEqualTo true)}
        || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"} || {!((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)}
        || {!((_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"])} || {(_rec getOrDefault ["antiAir", false]) isEqualTo true}
        || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []} || {count (_rec getOrDefault ["recover", createHashMap]) > 0}
        || {(_now - (_rec getOrDefault ["lastEngaged", -1e6])) < AIC_LIFE_CALM}
        || {(_now - (_rec getOrDefault ["lifeTime", -1e6])) < AIC_LIFE_PAUSE}) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {!isNull (_g getVariable ["AIC_life", scriptNull])} || {_g getVariable ["AIC_hold", false]}
        || {(_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo (_g getVariable ["AIC_orderToken", 0])}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {!simulationEnabled _l} || {(behaviour _l) isEqualTo "COMBAT"} || {!([_cmd, getPosATL _l] call AIC_fnc_lifeSeen)}) then {continue};
    private _id = _rec getOrDefault ["objective", ""];
    if !(_id in _calm) then {
        _calm set [_id, [_cmd, _id] call AIC_fnc_placeCalm];
        if (count _queued == 0) then {_queued = [_cmd] call AIC_fnc_queuedGroups};
    };
    if (!(_calm get _id) || {(hashValue _g) in _queued}) then {continue};

    // standing in their places, nothing broken or empty
    private _vehs = [];
    {
        private _v = objectParent _x;
        if (alive _x && {!isNull _v} && {_v getVariable ["AIC_vehHeld", false]} && {_v getVariable ["AIC_vehPosted", false]} && {!isNull (gunner _v)}) then {_vehs pushBackUnique _v};
    } forEach (units _g);
    _vehs = _vehs select {([_x] call AIC_fnc_vehicleNeeds) isEqualTo []};
    if (_vehs isEqualTo []) then {continue};
    _g setVariable ["AIC_life", [_cmd, _g, _vehs, AIC_LIFE_SHIFT, _g getVariable ["AIC_orderToken", 0]] spawn AIC_fnc_crewWatch];
    _sent = _sent + 1;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

if (_sent > 0) then {["%1: the crews of %2 parked groups rest beside their vehicles", [_cmd getOrDefault ["side", sideUnknown], _sent]] call AIC_fnc_log};
_sent
