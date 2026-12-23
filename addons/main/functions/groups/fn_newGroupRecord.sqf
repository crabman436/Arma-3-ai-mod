/*
 * Name: AIC_fnc_newGroupRecord
 * Description:
 *   Builds a fresh, complete group record for a group that comes under
 *   command (see CONTRACT.md, "Group record"): type via
 *   AIC_fnc_classifyGroup, power via AIC_fnc_groupPower, task "IDLE" and
 *   every logistics key ("parked", "home", "transport", "final"). The one
 *   place a record is created, used by AIC_fnc_registerGroups,
 *   AIC_fnc_updateGroups and AIC_fnc_issueOrder, so no record can ever
 *   lack a key.
 *
 * Parameters:
 *   0: GROUP   - group
 *   1: HASHMAP - (optional) commander: the group forgets what a deleted
 *                group whose hash it got was in a running assault ("roles")
 *
 * Returns:
 *   HASHMAP - new group record
 *
 * Example:
 *   _groupData set [hashValue _grp, [_grp, _cmd] call AIC_fnc_newGroupRecord];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_cmd", createHashMap, [createHashMap]]
];

// (the engine gives a new group the hash of a deleted one)
private _key = hashValue _group;
{
    if (_y isEqualType createHashMap && {"roles" in _y} && {_key in (_y get "roles")}) then {(_y get "roles") deleteAt _key};
} forEach (_cmd getOrDefault ["assaults", createHashMap]);

private _alive = if (isNull _group) then { [] } else { (units _group) select {alive _x} };
// the crew of a vehicle and nobody else (a squad with a car is none, however few are left of it later).
// (The commander of an APC sits in a seat that fullCrew calls one to fire from, like a passenger's)
private _crewMen = _alive isNotEqualTo [] && {count _alive <= AIC_CREW_MEN} && {(_alive findIf {
    private _man = _x;
    private _veh = [_man] call AIC_fnc_vehicleOf;
    isNull _veh || {_veh isKindOf "StaticWeapon"} || {
        isNull (_man getVariable ["AIC_rest", objNull]) && {!(_man in [driver _veh, gunner _veh, commander _veh])} && {((fullCrew [_veh, "", false]) findIf {
            (_x select 0) isEqualTo _man && {(toLowerANSI (_x select 1)) isNotEqualTo "cargo"} && {!(_x param [4, false])}
        }) < 0}
    }
}) < 0};

createHashMapFromArray [
    ["group", _group],
    ["type", [_group] call AIC_fnc_classifyGroup],
    ["power", [_group] call AIC_fnc_groupPower],
    ["initialSize", (count _alive) max 1],
    // the men it was registered with, by class: AIC_fnc_refillGroup replaces its dead from it
    ["roster", _alive apply {typeOf _x}],
    // a crew: goes home without its vehicle (AIC_fnc_updateGroups)
    ["crewMen", _crewMen],
    // the leader at registration (AIC_fnc_groupEvent: "leaderLost" when he
    // falls; refreshed every cycle by AIC_fnc_updateGroups)
    ["leaderUnit", leader _group],
    ["strength", 1],
    ["task", "IDLE"],
    ["taskPos", []],
    ["taskTime", time],
    ["objective", ""],
    ["transportOnly", false],
    ["parked", false],
    ["home", ""],
    ["transport", grpNull],
    ["final", createHashMap],
    ["teamId", 0]
]
