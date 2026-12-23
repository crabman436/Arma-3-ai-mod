/*
 * Name: AIC_fnc_clearWaypoints
 * Description:
 *   Removes every waypoint of a group, increments the group variable
 *   "AIC_orderToken" (which invalidates the garrison state of the group
 *   record, see AIC_fnc_monitorGarrison), clears the group's order/watcher
 *   variables ("AIC_airLoiterWp", "AIC_suppress", "AIC_vehWatch"), clears
 *   the units' garrison and vehicle-post state ("AIC_garrisonPos",
 *   "AIC_buildingPos", "AIC_garrisonStance", "AIC_garrisonRetry",
 *   "AIC_garrisonSpot", "AIC_sentry", "AIC_dismounted", "AIC_driveOff"),
 *   releases posted vehicles (AIC_fnc_releaseVehicle), gets garrison gunners
 *   off their static weapons ("AIC_gunnerOf"), calls a crew that rests or
 *   works beside its vehicle back in (AIC_fnc_crewBack), lets a plane held on the
 *   ground go again ("AIC_parked", AIC_fnc_rearmCycle) and makes all units rejoin
 *   formation (doFollow), undoing doStop / doMove / doWatch from garrisons.
 *   With no waypoints left the group holds where it is. Order functions
 *   add their own waypoints afterwards and select the first one they
 *   created via setCurrentWaypoint (waypoint 0 may survive deletion).
 *
 * Parameters:
 *   0: GROUP  - group to clear
 *   1: NUMBER - (optional) the waypoints from this index on stay (AIC_fnc_zeusOrder),
 *               default -1: none
 *
 * Returns:
 *   NUMBER - the new order token of the group (-1 if group is null)
 *
 * Example:
 *   [_group] call AIC_fnc_clearWaypoints;
 */

params [["_group", grpNull, [grpNull]], ["_keep", -1, [0]]];

if (!isServer || {isNull _group}) exitWith {-1};

// A new order: the record's garrison state no longer belongs to it
private _token = (_group getVariable ["AIC_orderToken", 0]) + 1;
_group setVariable ["AIC_orderToken", _token];
// a crew beside its vehicle gets in (AIC_fnc_crewWatch sees to those who have to run)
[_group] call AIC_fnc_crewBack;
// the LOITER index of an air SUPPORT order (AIC_fnc_supportCycle) is gone with its waypoints
_group setVariable ["AIC_airLoiterWp", nil];
// support by fire ends with the order (AIC_fnc_suppressFor / AIC_fnc_suppressWatch)
_group setVariable ["AIC_suppress", nil];
// armour behind a squad (AIC_fnc_followWatch) is let go
if ((_group getVariable ["AIC_follow", []]) isNotEqualTo []) then {
    _group setVariable ["AIC_follow", nil];
    [_group, true] call AIC_fnc_followWatch;
};
// a plane held on the ground without a job (AIC_fnc_rearmCycle) may start up
if (_group getVariable ["AIC_parked", false]) then {
    _group setVariable ["AIC_parked", nil];
    [_group, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
};

// Delete waypoints back to front
private _count = count waypoints _group;
for "_i" from ((if (_keep < 0) then {_count} else {_keep min _count}) - 1) to 0 step -1 do {
    deleteWaypoint [_group, _i];
};

// Bring garrisoned / stopped units back into formation, with their
// pathfinding (AIC_fnc_garrisonPath)
[_group, true] call AIC_fnc_garrisonPath;
private _leader = [_group] call AIC_fnc_groupLeader;
private _hasLeader = !isNull _leader;
private _units = units _group;
// the vehicles with posts (AIC_fnc_garrisonVehicles): the crewed ones and
// the dismounted men's, noted before the men's variables are cleared
private _posted = [];
{
    if (_x isEqualType objNull && { !isNull _x } && { (_x getVariable ["AIC_vehPost", []]) isNotEqualTo [] }) then {
        _posted pushBackUnique _x;
    };
} forEach (_group getVariable ["AIC_postedVehicles", []]);
private _unassignGunners = [];
private _getOutGunners = [];
private _remountByVeh = createHashMap;
private _followResetUnits = [];
private _resetOnlyUnits = [];
{
    private _v = objectParent _x;
    private _av = assignedVehicle _x;
    private _dm = _x getVariable ["AIC_dismounted", objNull];
    private _pv = switch (true) do {
        case (!isNull _v): { _v };
        case (!isNull _av): { _av };
        default { _dm };
    };
    if (!isNull _pv && {(_pv getVariable ["AIC_vehPost", []]) isNotEqualTo []}) then {_posted pushBackUnique _pv};
    if (!isNull _dm && {(_dm getVariable ["AIC_vehPost", []]) isNotEqualTo []}) then {_posted pushBackUnique _dm};

    [_x, false] call AIC_fnc_postRun;
    _x setVariable ["AIC_garrisonPos", nil];
    _x setVariable ["AIC_buildingPos", nil];
    _x setVariable ["AIC_garrisonStance", nil];
    _x setVariable ["AIC_garrisonWatch", nil];
    _x setVariable ["AIC_garrisonRetry", nil];
    _x setVariable ["AIC_garrisonHalt", nil];
    _x setVariable ["AIC_garrisonMoves", nil];
    _x setVariable ["AIC_garrisonSpot", nil];
    _x setVariable ["AIC_sentry", nil];
    private _gun = _x getVariable ["AIC_gunnerOf", objNull];
    if (!isNull _gun) then {
        _x setVariable ["AIC_gunnerOf", nil];
        if ((_gun getVariable ["AIC_gunner", objNull]) isEqualTo _x) then {
            _gun setVariable ["AIC_gunner", nil];
        };
        if (alive _x) then {
            _unassignGunners pushBack _x;
            if ((objectParent _x) isEqualTo _gun) then {_getOutGunners pushBack _x};
        };
    };
    // a man let out at a vehicle post (AIC_fnc_monitorVehiclePosts) gets
    // back in (and no doFollow on top, which could override the get-in)
    // (nor for a crew on its way back to its seats)
    private _remount = !isNull (_x getVariable ["AIC_rest", objNull]);
    if (!isNull _dm) then {
        _x setVariable ["AIC_dismounted", nil];
        if (alive _x && {alive _dm} && {canMove _dm} && {(fuel _dm) >= 0.02} && {isNull objectParent _x}) then {
            private _vKey = hashValue _dm;
            private _entry = _remountByVeh get _vKey;
            if (isNil "_entry") then {
                _remountByVeh set [_vKey, [_dm, [_x]]];
            } else {
                (_entry select 1) pushBack _x;
            };
            _remount = true;
        };
    };
    if (alive _x) then {
        if (!_remount && {_hasLeader}) then {
            _followResetUnits pushBack _x;
        } else {
            _resetOnlyUnits pushBack _x;
        };
    };
} forEach _units;

if (_unassignGunners isNotEqualTo []) then {
    [_unassignGunners, "batch", [["unassignVehicle"], ["orderGetIn", false]]] call AIC_fnc_do;
};
if (_getOutGunners isNotEqualTo []) then {
    [_getOutGunners, "doGetOut"] call AIC_fnc_do;
};
{
    _y params ["_dmVeh", "_rUnits"];
    [_rUnits, "batch", [["assignAsCargo", _dmVeh], ["allowGetIn", true], ["orderGetIn", true]]] call AIC_fnc_do;
} forEach _remountByVeh;
if (_followResetUnits isNotEqualTo []) then {
    [_followResetUnits, "batch", [["doFollow", _leader], ["doWatch", objNull], ["setUnitPos", "AUTO"]]] call AIC_fnc_do;
};
if (_resetOnlyUnits isNotEqualTo []) then {
    [_resetOnlyUnits, "batch", [["doWatch", objNull], ["setUnitPos", "AUTO"]]] call AIC_fnc_do;
};

// the vehicles' posts are over with the order, their watcher with them
_group setVariable ["AIC_vehWatch", nil];
_group setVariable ["AIC_postedVehicles", nil];
{ [_x, _group, true] call AIC_fnc_releaseVehicle; } forEach _posted;
// a driver held on a post whose vehicle is gone drives again all the same
private _driveOff = [];
{
    if (_x getVariable ["AIC_driveOff", false]) then {
        _x setVariable ["AIC_driveOff", nil];
        _driveOff pushBack _x;
    };
} forEach _units;
if (_driveOff isNotEqualTo []) then {
    [_driveOff, "batch", [["enableAI", "MOVE"]]] call AIC_fnc_do;
};

_token
