/*
 * Name: AIC_fnc_vehiclePostWatch
 * Description:
 *   Brings the vehicles of a garrison to a halt on their posts (spawned by
 *   AIC_fnc_orderDefend when a vehicle group gets posts of its own,
 *   AIC_fnc_garrisonVehicles; once more by AIC_fnc_monitorVehiclePosts for
 *   a vehicle that left its post). A vehicle sent to a spot with doMove
 *   drives through it and turns back into the leader's formation the
 *   moment the move is done, and the commander cycle (every 30 s) is far
 *   too slow to catch it there, so this watcher looks every second:
 *     - within AIC_VEHPOST_SLOW m of its post the vehicle is slowed
 *       (limitSpeed AIC_VEHPOST_SLOW_KMH, vehicle variable "AIC_vehSlow");
 *     - within AIC_VEHPOST_HOLD m it is held (AIC_fnc_holdVehicle: crew
 *       stopped, the driver's movement off, the speed limit lifted), it
 *       watches out along its facing and, once it stands, its engine is
 *       stopped; the vehicle is posted ("AIC_vehPosted").
 *   The leader's vehicle is not touched: it holds by the group's waypoint.
 *   The watcher ends when every other vehicle is posted, when the order
 *   changes (group variable "AIC_orderToken"), when the group variable
 *   "AIC_vehWatch" is cleared (AIC_fnc_garrisonPath on: an engagement, a
 *   handover to a headless client, the group released from command), when
 *   the group or its leader is gone, or after AIC_VEHPOST_TIMEOUT s
 *   (AIC_fnc_monitorVehiclePosts then posts what is left where it stands).
 *   On its way out it lifts the speed limit of the vehicles it slowed and
 *   did not hold. A held driver drives again with the next order
 *   (AIC_fnc_clearWaypoints) or AIC_fnc_garrisonPath (AIC_fnc_releaseVehicle).
 *
 * Parameters:
 *   0: GROUP  - vehicle group
 *   1: NUMBER - the order token the posts belong to
 *   2: ARRAY  - (optional) position of the nearest threat, default [] (none)
 *   3: NUMBER - (optional) which watch this is: it ends when "AIC_vehWatchId" of
 *               the group is no longer this number (default: its number now)
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   _group setVariable ["AIC_vehWatch", true];
 *   [_group, _group getVariable ["AIC_orderToken", 0], _threatPos] spawn AIC_fnc_vehiclePostWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_token", 0, [0]], ["_threatPos", [], [[]]], ["_watchId", -1, [0]]];

if (!isServer || {isNull _group}) exitWith {};
if (_watchId < 0) then {_watchId = _group getVariable ["AIC_vehWatchId", 0]};
private _hasThreat = count _threatPos >= 2;
private _t0 = time;
private _stopping = []; // vehicles halted, waiting to stand still for the engine
private _slowed = []; // vehicles slowed on the approach, not held yet

private _fnc_live = {
    !isNull _group
    && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {(_group getVariable ["AIC_vehWatchId", 0]) isEqualTo _watchId}
    && {_group getVariable ["AIC_vehWatch", false]}
    && {(time - _t0) < AIC_VEHPOST_TIMEOUT}
    && {!isNull ([_group, false] call AIC_fnc_groupLeader)}
};

private _vehicles = [];
{
    private _v = objectParent _x;
    if (alive _x && {!isNull _v} && {alive _v} && {(_v getCargoIndex _x) < 0} && {!(_v in _vehicles)} && {(_v getVariable ["AIC_vehPost", []]) isNotEqualTo []}) then {
        _vehicles pushBack _v;
    };
} forEach (units _group);

while {call _fnc_live} do {
    private _ldr = [_group, false] call AIC_fnc_groupLeader;
    if (isNull _ldr) exitWith {};
    private _leaderVeh = [_ldr] call AIC_fnc_vehicleOf;
    // vehicles that died, lost their post, or lost their crew from this group drop out
    _vehicles = _vehicles select {
        private _vCheck = _x;
        alive _vCheck
        && {(_vCheck getVariable ["AIC_vehPost", []]) isNotEqualTo []}
        && {((crew _vCheck) findIf {alive _x && {(group _x) isEqualTo _group} && {(_vCheck getCargoIndex _x) < 0}}) >= 0}
    };
    // pick up any non-cargo vehicles newly crewed with a post by this group
    {
        private _v = objectParent _x;
        if (alive _x && {!isNull _v} && {alive _v} && {(_v getCargoIndex _x) < 0} && {!(_v in _vehicles)} && {(_v getVariable ["AIC_vehPost", []]) isNotEqualTo []}) then {
            _vehicles pushBack _v;
        };
    } forEach (units _group);
    _stopping = _stopping select {alive _x && {_x in _vehicles}};
    _slowed = _slowed select {alive _x};
    private _open = 0;
    {
        private _v = _x;
        if (_v isEqualTo _leaderVeh) then {
            private _sIdx = _stopping find _v;
            if (_sIdx >= 0) then {_stopping deleteAt _sIdx};
            continue;
        };
        if (_v getVariable ["AIC_vehPosted", false]) then {
            // halted: the engine goes off once it stands (while no threat is known)
            if (_v in _stopping && {(abs (speed _v)) < 1}) then {
                if (!_hasThreat) then {[_v, "engineOn", false] call AIC_fnc_do};
                _stopping deleteAt (_stopping find _v);
            };
            continue;
        };
        _open = _open + 1;
        (_v getVariable "AIC_vehPost") params ["_p", "_dir"];
        private _d = _v distance2D _p;
        if (_d < AIC_VEHPOST_HOLD) then {
            // (the order may have changed since the top of this tick)
            if !(call _fnc_live) then { break };
            [_v, _group] call AIC_fnc_holdVehicle;
            _slowed deleteAt (_slowed find _v);
            [_v, "doWatch", if (_hasThreat) then {_threatPos} else {_p getPos [300, _dir]}] call AIC_fnc_do;
            _v setVariable ["AIC_vehPosted", true];
            private _cmd = [side _group] call AIC_fnc_getCommander;
            [_cmd, (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap], _v] call AIC_fnc_vehPostLog;
            _stopping pushBack _v;
            _open = _open - 1;
        } else {
            if (_d < AIC_VEHPOST_SLOW && {!(_v getVariable ["AIC_vehSlow", false])}) then {
                _v setVariable ["AIC_vehSlow", true];
                _slowed pushBackUnique _v;
                [_v, "limitSpeed", AIC_VEHPOST_SLOW_KMH] call AIC_fnc_do;
            };
        };
    } forEach _vehicles;
    if !(call _fnc_live) exitWith {};
    // the leader took over a held vehicle (his own was lost): let its driver drive
    if (!isNull _leaderVeh) then {
        private _sIdx = _stopping find _leaderVeh;
        if (_sIdx >= 0) then {_stopping deleteAt _sIdx};
        // (not one held in its parking place: AIC_fnc_monitorVehiclePosts)
        if (_leaderVeh getVariable ["AIC_vehHeld", false] && {_hasThreat || {(_group getVariable ["AIC_holdDir", 0]) isNotEqualTo -1}}) then {
            [_leaderVeh, _group] call AIC_fnc_releaseVehicle;
        };
    };
    if (_open == 0 && {_stopping isEqualTo []}) exitWith {};
    sleep 1;
};

// a vehicle still on its way keeps no speed limit from here (only for this order token or when the group died)
if (isNull _group || {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}) then {
    {
        if (alive _x && {_x getVariable ["AIC_vehSlow", false]} && {!isNull _group || {!(_x getVariable ["AIC_vehHeld", false])}}) then {
            _x setVariable ["AIC_vehSlow", nil];
            [_x, "limitSpeed", (2 * getNumber (configOf _x >> "maxSpeed")) max 200] call AIC_fnc_do;
        };
    } forEach _slowed;
    if (!isNull _group && {(_group getVariable ["AIC_vehWatchId", 0]) isEqualTo _watchId}) then {
        _group setVariable ["AIC_vehWatch", nil];
    };
};
