/*
 * Name: AIC_fnc_rallyPoint
 * Description:
 *   Where a group falls back to: the nearest objective or base the side
 *   holds that is not contested (owner is the own side, no threat cluster
 *   within its radius + AIC_OBJ_THREAT_RANGE) nor being given up
 *   ("givenUntil", AIC_fnc_frontPostures) and lies "behind" the group.
 *   The threat is the given position, else the nearest known threat
 *   (AIC_fnc_nearestThreat) within AIC_THREAT_RADIUS of the leader.
 *   With a threat, candidates whose bearing from the group is within
 *   AIC_RALLY_THREAT_CONE degrees of the bearing to the threat are only
 *   used when nothing else exists. Never the objective the group is
 *   retreating from: the one its leader stands in and the one its current
 *   task is about (record "objective"). A place whose way there passes a
 *   threat cluster counts as 2000 m farther per cluster.
 *   With no place behind, the commander "hq" comes before any place in
 *   front while the place there is the side's own (BASE_HQ, or the base or
 *   objective "hq" moved to while BASE_HQ is lost, AIC_fnc_updateObjectives)
 *   and it is not towards the threat, or the group stands in it - also when
 *   it is threatened or the group's current objective: a broken group is
 *   not sent through the enemy instead. A place in front replaces such an
 *   HQ only when an enemy is on the way to the HQ and none on the way to
 *   that place. Falls back to the "hq".
 *   Sticky: a group already on RETREAT keeps the rally objective it was
 *   given (record "rallyObj") while that place is still a valid rally
 *   point, and keeps the hq when the hq was its rally point (record
 *   "rallyHq" true) while the hq is the side's own and no enemy is on the
 *   way to it, so planners asking every cycle never flip the order
 *   between two places (AIC_fnc_issueOrder skips the identical order).
 *   Side effect: writes the record's "rallyObj" (objective id, "" = hq) and
 *   "rallyHq" (true when the hq was picked). Both only mean something while
 *   the group's task is RETREAT; AIC_fnc_monitorOrders clears them when the
 *   retreat ends.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group that falls back
 *   2: ARRAY   - (optional) threat position to get away from, default []
 *
 * Returns:
 *   ARRAY - rally position [x, y, 0], or [] if neither an objective nor
 *           the hq is known
 *
 * Example:
 *   private _rally = [_cmd, _grp, _threatPos] call AIC_fnc_rallyPoint;
 *   [_cmd, _grp, "RETREAT", _rally, "", true] call AIC_fnc_issueOrder;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_threatPos", [], [[]]]
];

if (count _cmd == 0) exitWith {[]};

private _hq = _cmd getOrDefault ["hq", []];
if (!(_hq isEqualType []) || {count _hq < 2}) then {_hq = []} else {_hq = [_hq select 0, _hq select 1, 0]};
private _ldr = [_group, false] call AIC_fnc_groupLeader;
if (isNull _group || { isNull _ldr }) exitWith { _hq };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) then {_groupData = createHashMap};
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _gPos = getPosATL _ldr;

if (count _threatPos < 2) then {
    _threatPos = [_cmd, _gPos, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat;
};
private _threatDir = if (count _threatPos >= 2) then {_gPos getDir _threatPos} else {-1};

private _threatCentres = ((_cmd getOrDefault ["threats", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}
}) apply {_x get "pos"};

private _fnc_segDist = {
    params ["_p", "_a", "_b"];
    private _vx = (_b select 0) - (_a select 0);
    private _vy = (_b select 1) - (_a select 1);
    private _lenSq = _vx * _vx + _vy * _vy;
    if (_lenSq < 1e-4) exitWith { _p distance2D _a };
    private _wx = (_p select 0) - (_a select 0);
    private _wy = (_p select 1) - (_a select 1);
    private _t = ((_wx * _vx + _wy * _vy) / _lenSq) max 0 min 1;
    _p distance2D [(_a select 0) + _t * _vx, (_a select 1) + _t * _vy, 0]
};

// is an enemy on the way to a place: within 400 m of the line to it and not
// behind the group (the threat it falls back from included, at any distance)
private _enemies = if (count _threatPos >= 2) then {_threatCentres + [_threatPos]} else {_threatCentres};
private _fnc_blocked = {
    params ["_p"];
    private _dir = _gPos getDir _p;
    (_enemies findIf {
        ([_x, _gPos, _p] call _fnc_segDist) < 400
        && {(abs (((_gPos getDir _x) - _dir + 540) % 360 - 180)) < 90}
    }) >= 0
};

// a held, uncontested place the general is not just clearing
private _fnc_valid = {
    params ["_obj"];
    private _p = _obj getOrDefault ["pos", []];
    private _r = _obj getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then {_r = 300};
    (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side
    && {(_obj getOrDefault ["givenUntil", -1]) <= time}
    && {_p isEqualType []} && {count _p >= 2}
    && {(_threatCentres findIf {(_x distance2D _p) < (_r + AIC_OBJ_THREAT_RANGE)}) < 0}
};

// --- the places it is retreating from, and the HQ --------------------------------
private _fromIds = [];
private _curObj = _rec getOrDefault ["objective", ""];
if (_curObj isEqualType "" && {_curObj isNotEqualTo ""}) then {_fromIds pushBack _curObj};

// the place at the "hq": not always BASE_HQ, the "hq" moves when that is lost
private _hqObj = createHashMap;
if (_hq isNotEqualTo []) then {
    private _objs = _cmd getOrDefault ["objectives", []];
    private _i = _objs findIf {
        _x isEqualType createHashMap && {
            private _p = _x getOrDefault ["pos", []];
            _p isEqualType [] && {count _p >= 2} && {(_p distance2D _hq) < 2}
        }
    };
    if (_i >= 0) then {_hqObj = _objs select _i};
};
private _hqRad = if (count _hqObj > 0) then {
    private _hr = _hqObj getOrDefault ["radius", 300];
    if (_hr isEqualType 0 && { _hr > 0 }) then { _hr } else { 300 }
} else { 300 };
private _hqOurs = _hq isNotEqualTo [] && { count _hqObj == 0 || { (_hqObj getOrDefault ["owner", sideUnknown]) isEqualTo _side } };

// --- sticky while retreating -------------------------------------------------
private _retreating = (_rec getOrDefault ["task", ""]) isEqualTo "RETREAT";
if (_retreating && {(_rec getOrDefault ["rallyHq", false]) isEqualTo true} && {_hqOurs} && {!([_hq] call _fnc_blocked)}) exitWith {_hq};
private _keep = _rec getOrDefault ["rallyObj", ""];
if !(_keep isEqualType "") then {_keep = ""};
if (_retreating && {_keep isNotEqualTo ""}) then {
    private _obj = [_cmd, _keep] call AIC_fnc_getObjective;
    if (count _obj > 0 && {[_obj] call _fnc_valid}) then {
        private _p = _obj get "pos";
        _keep = [_p select 0, _p select 1, 0];
    } else {
        _keep = "";
    };
} else {
    _keep = "";
};
if (_keep isEqualType []) exitWith {_keep};

// --- candidates: penalize retreat corridors passing near threat clusters ------
private _entries = [];
private _behindKeys = [];
private _frontKeys = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _id = _x getOrDefault ["id", ""];
    if (_id in _fromIds) then {continue};
    if !([_x] call _fnc_valid) then {continue};
    private _p = _x get "pos";
    private _r = _x getOrDefault ["radius", 300];
    if !(_r isEqualType 0) then {_r = 300};
    private _d = _gPos distance2D _p;
    // standing in it: that is the place it falls back from
    if (_d < _r) then {continue};
    private _corridorThreats = { (_x distance2D _gPos) > 300 && { ([_x, _gPos, _p] call _fnc_segDist) < 400 } } count _threatCentres;
    private _score = _d + 2000 * _corridorThreats;
    private _idx = _entries pushBack [_id, [_p select 0, _p select 1, 0]];
    if (_threatDir >= 0 && {(abs (((_gPos getDir _p) - _threatDir + 540) % 360 - 180)) < AIC_RALLY_THREAT_CONE}) then {
        _frontKeys pushBack [_score, _idx];
    } else {
        _behindKeys pushBack [_score, _idx];
    };
} forEach (_cmd getOrDefault ["objectives", []]);

private _pick = [];
if (_behindKeys isNotEqualTo []) then {
    _behindKeys sort true;
    _pick = _entries select ((_behindKeys select 0) select 1);
} else {
    // nothing behind: our HQ if it is not towards the threat (standing in it,
    // the bearing to its centre means nothing), else the best place in front
    private _hqBehind = _hqOurs && {
        _threatDir < 0
        || {(_gPos distance2D _hq) < _hqRad}
        || {(abs (((_gPos getDir _hq) - _threatDir + 540) % 360 - 180)) >= AIC_RALLY_THREAT_CONE}
    };
    _frontKeys sort true;
    private _at = if (!_hqBehind) then {0} else {
        // only a clear way in front beats a blocked way back
        if ([_hq] call _fnc_blocked) then {
            _frontKeys findIf {!([(_entries select (_x select 1)) select 1] call _fnc_blocked)}
        } else {-1}
    };
    if (_at >= 0 && {_at < count _frontKeys}) then {
        _pick = _entries select ((_frontKeys select _at) select 1);
    };
};

if (_pick isEqualTo []) exitWith {
    if (count _rec > 0) then {
        _rec set ["rallyObj", ""];
        _rec set ["rallyHq", _hq isNotEqualTo []];
    };
    _hq
};
if (count _rec > 0) then {
    _rec set ["rallyObj", _pick select 0];
    _rec set ["rallyHq", false];
};
_pick select 1
