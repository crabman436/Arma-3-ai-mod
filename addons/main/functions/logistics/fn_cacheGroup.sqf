/*
    Function: AIC_fnc_cacheGroup

    Description:
        Caches a parked infantry group: every member but the leader is
        stored in the group record and deleted, so far from players and
        enemies they cost nothing at all (no AI, no physics, no network).
        The leader stays where he is (parked, frozen, damage off while
        cached), so the group and its record, home and orders stay valid and
        the planner keeps counting the group with its stored power and
        strength (AIC_fnc_updateGroups leaves a cached record alone).
        AIC_fnc_uncacheGroup brings the men back; AIC_fnc_cacheCycle decides
        when. Server only, a group local to the server.

        Record key "cache": one entry per stored man, [class, loadout,
        position ASL, direction, damage, skill, rank, unitPos, [unit
        variables], [traits]] (the garrison variables "AIC_garrisonSpot",
        "AIC_garrisonStance", "AIC_sentry", "AIC_buildingPos",
        "AIC_building", his magazines "AIC_mags" and his vehicle
        "AIC_ownVehicle"; the traits he has of AIC_TRAITS); "cacheTime".
        The leader holds the men's places in the buildings meanwhile
        (AIC_fnc_claimPos). Whoever counts a squad's men uses
        AIC_fnc_squadSize.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - the group

    Returns:
        NUMBER - men stored (0: nothing done)

    Example:
        [_cmd, _group] call AIC_fnc_cacheGroup;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (!isServer || { isNull _group }) exitWith { 0 };

// all checks, snapshot, deletion and record updates in one frame: no
// scheduled yield can delete a freshly woken/fighting squad or leave the
// leader invincible
private _stored = 0;
isNil {
    if (isNull _group || { !local _group } || { !dynamicSimulationEnabled _group }) exitWith {};
    private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
    if (count _rec == 0 || { (_rec getOrDefault ["cache", []]) isNotEqualTo [] }) exitWith {};
    private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
    if (_engaged isEqualType 0 && { (time - _engaged) <= AIC_CACHE_CALM }) exitWith {};

    private _leader = leader _group;
    private _allUnits = units _group;
    private _men = _allUnits select { alive _x && { _x isNotEqualTo _leader } };
    if (!alive _leader || { _men isEqualTo [] } || { (_allUnits findIf { isPlayer _x || { !isNull objectParent _x } }) >= 0 }) exitWith {};

    private _vars = ["AIC_garrisonSpot", "AIC_garrisonWatch", "AIC_garrisonStance", "AIC_sentry", "AIC_buildingPos", "AIC_building", "AIC_mags", "AIC_ownVehicle"];
    private _cache = _men apply {
        private _u = _x;
        [typeOf _u, getUnitLoadout _u, getPosASL _u, getDir _u, damage _u, skill _u, rank _u, unitPos _u,
            _vars apply { [_x, _u getVariable _x] } select { !isNil { _x select 1 } },
            AIC_TRAITS select { _u getUnitTrait _x }]
    };
    private _places = (_men select { (_x getVariable ["AIC_buildingPos", []]) isNotEqualTo [] }) apply {
        [_x getVariable ["AIC_building", objNull], _leader, _x getVariable "AIC_buildingPos"]
    };
    _leader setVariable ["AIC_storedPos", _places apply { _x select 2 }];
    { if (!isNull (_x select 0)) then { _x call AIC_fnc_claimPos; }; } forEach _places;
    { deleteVehicle _x; } forEach _men;
    _leader allowDamage false;
    _rec set ["cache", _cache];
    _rec set ["cacheTime", time];
    _stored = count _cache;
};
if (_stored > 0) then {
    ["cache: %1 stored %2 men of group %3", [_cmd getOrDefault ["side", sideUnknown], _stored, groupId _group]] call AIC_fnc_log;
};
_stored
