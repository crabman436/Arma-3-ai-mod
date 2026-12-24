/*
 * Name: AIC_fnc_holdOut
 * Description:
 *   A squad that has had enough in the houses of its own place (setting
 *   "holdHouses"): it broke (AIC_fnc_updateGroups), or it is down to
 *   "retreatThreshold" (AIC_fnc_allocateRetreats). Out in the open it would
 *   be shot down, so it leaves only when the way is free, and is asked again
 *   every commander cycle until then. While it stays its record has
 *   "holdOut" = {"objective", "since", "quietSince", "ammo", "giveUp"}, it
 *   counts as broken (nobody gives it another job) and does not flee.
 *     - It gets into this only while AIC_fnc_inHouses says so and an enemy is
 *       within AIC_HOLDOUT_RANGE m or has shot at it in the last two minutes.
 *     - The place is still its side's and no such enemy is left: it is over,
 *       the squad is an ordinary part of the garrison again.
 *     - It leaves when nobody has shot at it for 30 s, no enemy on the ground is known within
 *       AIC_HOLDOUT_CLEAR m of it and none within AIC_HOLDOUT_WAY m of the
 *       first kilometre to where it would gather, and no enemy aircraft
 *       within AIC_HOLDOUT_AIR m. In the dark half these distances do, and
 *       aircraft do not count.
 *     - Else, under fire with an enemy within 200 m, it takes the next block
 *       of the town (AIC_fnc_takeNextBlock), every AIC_FALLBACK_PAUSE s at
 *       most, or stays at its posts when there is none.
 *     - The place is lost and for AIC_HOLDOUT_QUIET s the squad has neither
 *       fired nor been fired at: in the dark it slips away, by day it gives
 *       up when an enemy is near (AIC_fnc_surrenderCycle, "giveUp"), so a
 *       few men in a cellar do not keep a whole force busy for good.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: HASHMAP - its record
 *
 * Returns:
 *   BOOL - true: it stays in the place, no retreat for it; false: it falls
 *          back as every other squad
 *
 * Example:
 *   if ([_cmd, _group, _rec] call AIC_fnc_holdOut) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]]
];

private _hold = _rec getOrDefault ["holdOut", createHashMap];
private _in = count _hold > 0;
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader || {!(([_cmd, "holdHouses"] call AIC_fnc_getSetting) isEqualTo true)}
    || {((units _group) findIf {alive _x && {isPlayer _x}}) >= 0}) exitWith {_rec deleteAt "holdOut"; false};
// somebody gave it another job meanwhile: that counts
if (_in && {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND" || {(_rec getOrDefault ["objective", ""]) isNotEqualTo (_hold get "objective")}}) exitWith {
    _rec deleteAt "holdOut";
    true
};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _obj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
if (count _obj == 0) exitWith {_rec deleteAt "holdOut"; false};
private _lp = getPosATL _leader;
private _enemies = [];
private _air = [];
{
    if (!(_x isEqualType createHashMap) || {(_now - (_x getOrDefault ["lastSeen", -1e6])) >= AIC_EST_FRESH}) then {continue};
    private _p = _x getOrDefault ["pos", []];
    private _pw = _x getOrDefault ["power", 0];
    if (count _p < 2 || {_pw <= 0}) then {continue};
    if ((_x getOrDefault ["airborne", false]) isEqualTo true || {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE"]}) then {
        _air pushBack _p;
    } else {
        if ((_x getOrDefault ["type", ""]) isNotEqualTo "NAVAL") then {_enemies pushBack [[_p select 0, _p select 1, 0], _pw]};
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
private _fnc_enemyIn = {params ["_r"]; (_enemies findIf {((_x select 0) distance2D _lp) < _r}) >= 0};
private _hitAgo = _now - (_rec getOrDefault ["lastHit", -1e6]);
private _fought = _hitAgo < 120 || {[AIC_HOLDOUT_RANGE] call _fnc_enemyIn};

if (!_in && {!_fought || {(_obj getOrDefault ["givenUntil", -1]) > _now} || {!([_cmd, _group, _rec] call AIC_fnc_inHouses)}}) exitWith {false};

private _owner = _obj getOrDefault ["owner", sideUnknown];
private _lost = !(_owner isEqualTo _side || {_owner isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}});
if (!_lost && {!_fought}) exitWith {
    _rec deleteAt "holdOut";
    _rec set ["brokenUntil", -1];
    ["%1: group %2 has held out in '%3', nobody attacks it any more", [_side, groupId _group, _obj get "id"]] call AIC_fnc_log;
    true
};

private _dark = ([] call AIC_fnc_timeToNight) isEqualTo 0;
private _part = [1, 0.5] select _dark;
private _fnc_leave = {
    params ["_why"];
    _rec deleteAt "holdOut";
    ["%1: group %2 (%3 men) leaves '%4', %5", [_side, groupId _group, {alive _x} count (units _group), _obj get "id", _why]] call AIC_fnc_log;
    false
};

// --- the last ones in a lost place ---------------------------------------------------------
private _ammo = [_group] call AIC_fnc_squadAmmo;
if (_hitAgo < 30 || {_ammo < (_hold getOrDefault ["ammo", 1])}) then {_hold set ["quietSince", _now]};
_hold set ["ammo", _ammo];
private _over = _in && {_lost} && {(_now - (_hold getOrDefault ["quietSince", _now])) > AIC_HOLDOUT_QUIET};
private _giveUp = _over && {!_dark} && {([_cmd, "surrender"] call AIC_fnc_getSetting) isEqualTo true} && {[AIC_SURRENDER_RANGE] call _fnc_enemyIn};
if (_over && {!_giveUp}) exitWith {["it has been quiet for long"] call _fnc_leave};
_hold set ["giveUp", _giveUp];

// --- is the way out free? ------------------------------------------------------------------
private _free = _hitAgo > 30 && {!([AIC_HOLDOUT_CLEAR * _part] call _fnc_enemyIn)} && {_dark || {(_air findIf {(_x distance2D _lp) < AIC_HOLDOUT_AIR}) < 0}};
if (_free && {_enemies isNotEqualTo []}) then {
    private _threat = [_cmd, _lp, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat;
    private _to = if (([_cmd, "recoverBroken"] call AIC_fnc_getSetting) isEqualTo true) then {
        ([_cmd, _group, _threat] call AIC_fnc_rallySpot) param [0, []]
    } else {
        [_cmd, _group, _threat] call AIC_fnc_rallyPoint
    };
    if (count _to >= 2) then {
        private _dir = _lp getDir _to;
        private _way = (_lp distance2D _to) min 1000;
        for "_d" from 0 to _way step 100 do {
            private _q = _lp getPos [_d, _dir];
            if ((_enemies findIf {((_x select 0) distance2D _q) < AIC_HOLDOUT_WAY * _part}) >= 0) exitWith {_free = false};
        };
    };
};
if (_free) exitWith {["the way out is free"] call _fnc_leave};

// --- it stays --------------------------------------------------------------------------------
if (!_in) then {
    {_hold set _x} forEach [["objective", _obj get "id"], ["since", _now], ["quietSince", _now]];
    _rec set ["holdOut", _hold];
    ["%1: group %2 (%3 men) holds out in the houses of '%4'", [_side, groupId _group, {alive _x} count (units _group), _obj get "id"]] call AIC_fnc_log;
};
_rec set ["brokenUntil", (_rec getOrDefault ["brokenUntil", -1]) max (_now + AIC_HOLDOUT_BROKEN)];
if (_hitAgo < 60 && {!_giveUp} && {(_now - (_rec getOrDefault ["fallbackTime", -1e6])) >= AIC_FALLBACK_PAUSE} && {[200] call _fnc_enemyIn}) then {
    private _to = [_cmd, _group, _rec, _obj, _enemies] call AIC_fnc_takeNextBlock;
    if (_to isNotEqualTo "") then {
        ["%1: group %2 gets out of its houses to block %3 of '%4'", [_side, groupId _group, _to, _obj get "id"]] call AIC_fnc_log;
    };
};
// (they stay in the houses: running is what kills them)
[_group, "allowFleeing", 0] call AIC_fnc_do;
_rec set ["fleeing", [0, _rec getOrDefault ["taskTime", -1]]];
true
