/*
 * Name: AIC_fnc_coverRetreat
 * Description:
 *   The neighbours of a squad that has just broken keep the enemy's heads
 *   down while it gets away (setting "fallBackTogether", called by
 *   AIC_fnc_updateGroups). Targets are the enemies on the ground seen within
 *   AIC_COVER_FRESH s and AIC_COVER_RANGE m of the squad. Up to AIC_COVER_SQUADS groups
 *   within AIC_COVER_NEAR m of it that are not broken themselves, nor led by
 *   or holding a player, fire at them for AIC_COVER_TIME s: machine guns
 *   first, AIC_COVER_MEN men of a squad (not its leader), or a vehicle's
 *   gun. AIC_fnc_suppressWatch does the firing, with its safety rules (nobody
 *   of ours near the target or in the line of fire); a new order ends it, an
 *   assault without a target of its own does not (the job is marked "COVER"). A
 *   group that already gives fire support goes on with that.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the broken group
 *
 * Returns:
 *   NUMBER - groups that give covering fire
 *
 * Example:
 *   [_cmd, _group] call AIC_fnc_coverRetreat;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (!isServer || {count _cmd == 0} || {isNull _group}) exitWith {0};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {0};
private _pos = getPosATL _leader;

// --- where the enemy is: the men and vehicles seen last, not the middle of a cluster
private _targets = [];
{
    if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["airborne", false]) isEqualTo true} || {(time - (_x getOrDefault ["lastSeen", -1e6])) > AIC_COVER_FRESH}) then {continue};
    private _at = _x getOrDefault ["pos", []];
    if (count _at < 2 || {(_at distance2D _pos) > AIC_COVER_RANGE}) then {continue};
    _targets pushBack [_at distance2D _pos, AGLToASL [_at select 0, _at select 1, 1]];
    {
        if (!isNull _x && {alive _x} && {(_x distance2D _pos) < AIC_COVER_RANGE}) then {
            _targets pushBack [_x distance2D _pos, (getPosASL ([_x, vehicle _x] select (_x isKindOf "CAManBase"))) vectorAdd [0, 0, 0.8]];
        };
    } forEach ((_x getOrDefault ["known", []]) select [0, 3]);
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_targets isEqualTo []) exitWith {0};
_targets sort true;
_targets = (_targets select [0, 6]) apply {_x select 1};

// --- who is near enough to help
private _near = [];
{
    private _rec = _x;
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {_g isEqualTo _group} || {!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"])}
        || {!((_rec getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE", "DEFEND", "PATROL", "IDLE"])}
        || {(_rec getOrDefault ["brokenUntil", -1]) > time} || {count (_rec getOrDefault ["recover", createHashMap]) > 0}
        || {dynamicSimulationEnabled _g} || {(_g getVariable ["AIC_suppress", []]) isNotEqualTo []}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {(_l distance2D _pos) > AIC_COVER_NEAR} || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
    _near pushBack [_l distance2D _pos, _forEachIndex, _g, _l];
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
_near sort true;

private _n = 0;
{
    if (_n >= AIC_COVER_SQUADS) exitWith {};
    _x params ["", "", "_g", "_l"];
    private _guns = [];
    private _men = [];
    {
        if (!alive _x || {(_x getVariable ["AIC_down", -1]) >= 0} || {_x getVariable ["AIC_helping", false]}) then {continue};
        private _v = objectParent _x;
        if (isNull _v) then {
            if (_x isEqualTo _l || {(primaryWeapon _x) isEqualTo ""}) then {continue};
            private _mg = (toLowerANSI getText (configFile >> "CfgWeapons" >> primaryWeapon _x >> "cursor")) isEqualTo "mg";
            _men pushBack [parseNumber !_mg, _forEachIndex, _x];
        } else {
            if (([_v] call AIC_fnc_vehicleWeapons) isNotEqualTo []) then {_guns pushBackUnique _v};
        };
    } forEach (units _g);
    _men sort true;
    private _shooters = _guns + ((_men select [0, AIC_COVER_MEN]) apply {_x select 2});
    if (_shooters isEqualTo []) then {continue};
    private _i = _n;
    private _jobs = _shooters apply {
        _i = _i + 1;
        [_x, _targets select (_i % count _targets)]
    };
    _g setVariable ["AIC_suppress", [_jobs, time + AIC_COVER_TIME, "COVER"]];
    if !(_g getVariable ["AIC_suppressWatch", false]) then {
        _g setVariable ["AIC_suppressWatch", true];
        [_g] spawn AIC_fnc_suppressWatch;
    };
    _n = _n + 1;
    ["%1: group %2 covers %3 while it falls back (%4 shooters)", [_cmd getOrDefault ["side", sideUnknown], groupId _g, groupId _group, count _shooters]] call AIC_fnc_log;
} forEach _near;
_n
