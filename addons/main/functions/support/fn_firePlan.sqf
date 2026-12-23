/*
 * Name: AIC_fnc_firePlan
 * Description:
 *   What the guns fire at without an enemy to be seen there (setting
 *   "firePlan"), for AIC_fnc_supportCycle:
 *     - defensive fire: every place we hold has a planned target on each way
 *       in (AIC_fnc_wayIn, eight directions, worked out when it is first
 *       needed, objective "fireTargets"; without a road AIC_DEF_FIRE_OUT m
 *       outside it). It is fired at when the place's sentries have raised the
 *       alarm in the last AIC_DEF_FIRE_FRESH s, or enemies are known near it
 *       but not well enough to aim at them. Who is reported inside the
 *       planned target already is fired at where he was seen. Once per
 *       AIC_DEF_FIRE_AGAIN s and place (objective "defFire"). With enemies
 *       the guns can aim at near the report there is none: they are fired at
 *       themselves then, before others (the places are returned for it), or
 *       are too few for it.
 *     - lifted fire: when an assault the guns have prepared goes in, they
 *       move on to the road behind the place, where help would come from
 *       and the defenders would leave. Once per assault ("liftShot"), within
 *       AIC_LIFT_TIME s of GO.
 *   A target is a threat cluster without contacts ("pos", "power", "count",
 *   "contacts") with "plan" [record, key]: the time goes there once it has
 *   been fired at.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - [defensive targets, lifted targets, places we hold [[position, radius], ...]];
 *           all empty with the setting off or without guns
 *
 * Example:
 *   ([_cmd] call AIC_fnc_firePlan) params ["_defFires", "_liftFires", "_held"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (
    !isServer || {count _cmd == 0} || {!(([_cmd, "firePlan"] call AIC_fnc_getSetting) isEqualTo true)}
    || {!(([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true)}
    || {((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {_x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) isEqualTo "ARTY"}}) < 0}
) exitWith {[[], [], []]};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
// enemies on the ground seen lately: [position, more than a man or two, can the guns aim at them]
private _known = [];
{
    if !(_x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}) then {continue};
    private _fresh = (_x getOrDefault ["contacts", []]) select {
        _x isEqualType createHashMap && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE"])} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) <= 120}
    };
    if (_fresh isEqualTo []) then {continue};
    _known pushBack [_x get "pos", (_x getOrDefault ["power", 0]) >= 2, (_fresh findIf {(_x getOrDefault ["err", 0]) <= 500}) >= 0];
} forEach (_cmd getOrDefault ["threats", []]);

// a road that leads into a place from a direction, else a point outside it; [] = water
private _fnc_way = {
    params ["_pos", "_radius", "_dir"];
    private _p = ([_pos, _radius, _pos getPos [_radius + 1000, _dir]] call AIC_fnc_wayIn) param [0, []];
    if (_p isEqualTo []) then {_p = _pos getPos [_radius + AIC_DEF_FIRE_OUT, _dir]};
    if (surfaceIsWater _p) exitWith {[]};
    [_p select 0, _p select 1, 0]
};
private _fnc_target = {
    params ["_p", "_rec", "_key", "_rounds"];
    createHashMapFromArray [["pos", _p], ["power", 2], ["count", 0], ["contacts", []], ["plan", [_rec, _key]], ["planRounds", _rounds]]
};

// ---------------------------------------------------------------- the places we hold
private _held = [];
private _def = [];
{
    private _obj = _x;
    if !(_obj isEqualType createHashMap && {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {continue};
    private _pos = _obj getOrDefault ["pos", []];
    if (count _pos < 2) then {continue};
    private _radius = _obj getOrDefault ["radius", 300];
    _held pushBack [_pos, _radius];
    if ((_now - (_obj getOrDefault ["defFire", -1e6])) < AIC_DEF_FIRE_AGAIN) then {continue};
    private _from = [];
    if ((_now - (_obj getOrDefault ["alarmTime", -1e6])) <= AIC_DEF_FIRE_FRESH) then {_from = _obj getOrDefault ["alarmPos", []]};
    if (count _from < 2) then {
        // (nearest first does not matter: one report is enough)
        private _i = _known findIf {(_x select 1) && {!(_x select 2)} && {((_x select 0) distance2D _pos) < (_radius + AIC_OBJ_THREAT_RANGE)}};
        if (_i >= 0) then {_from = (_known select _i) select 0};
    };
    private _far = if (count _from < 2) then {-1} else {_from distance2D _pos};
    // (in the place itself nobody fires)
    if (_far < _radius || {_far > (_radius + 2 * AIC_OBJ_THREAT_RANGE)}) then {continue};
    if ((_known findIf {(_x select 2) && {((_x select 0) distance2D _from) < AIC_DEF_FIRE_NEAR}}) >= 0) then {continue};
    private _plan = _obj getOrDefault ["fireTargets", createHashMap, true];
    private _sector = (round ((_pos getDir _from) / 45)) % 8;
    if !(_sector in _plan) then {_plan set [_sector, [_pos, _radius, 45 * _sector] call _fnc_way]};
    private _p = +(_plan get _sector);
    // (our own mines lie there, AIC_fnc_wayIn chose both: who comes that way stops before them)
    if (_p isNotEqualTo [] && {((_cmd getOrDefault ["minefields", []]) findIf {((_x get "pos") distance2D _p) < 60}) >= 0}) then {
        _p = _p getPos [120, _pos getDir _p];
        _p set [2, 0];
    };
    if (_p isEqualTo [] || {_far < (_p distance2D _pos) - 50}) then {_p = [_from select 0, _from select 1, 0]};
    _def pushBack ([_p, _obj, "defFire", AIC_DEF_FIRE_ROUNDS] call _fnc_target);
} forEach (_cmd getOrDefault ["objectives", []]);

// ---------------------------------------------------------------- behind the places we assault
private _lift = [];
{
    if !(_y isEqualType createHashMap && {(_y getOrDefault ["state", ""]) isEqualTo "GO"} && {"prepShot" in _y} && {!("liftShot" in _y)}) then {continue};
    if ((_now - (_y getOrDefault ["goTime", -1e6])) > AIC_LIFT_TIME) then {continue};
    private _pos = _y getOrDefault ["pos", []];
    if (count _pos < 2) then {continue};
    private _radius = ([_cmd, _y getOrDefault ["id", ""]] call AIC_fnc_getObjective) getOrDefault ["radius", 300];
    private _p = [_pos, _radius, (_y getOrDefault ["dir", 0]) + 180] call _fnc_way;
    if (_p isEqualTo [] || {(_held findIf {((_x select 0) distance2D _p) < ((_x select 1) + 150)}) >= 0}) then {
        // (nothing to fire at there)
        _y set ["liftShot", _now];
        continue
    };
    _lift pushBack ([_p, _y, "liftShot", AIC_LIFT_ROUNDS] call _fnc_target);
} forEach (_cmd getOrDefault ["assaults", createHashMap]);

[_def, _lift, _held]
