/*
 * Name: AIC_fnc_resupplyCycle
 * Description:
 *   Ground vehicles that run low drive to a supply point (server only,
 *   setting "supplyPoints"; points: AIC_fnc_supplyPoints). Once per
 *   commander cycle:
 *     1. Trucks without a job at their base go to a place of their own
 *        there: supply trucks to their supply spot, the others to a parking
 *        place (AIC_fnc_parkVehicles, through a DEFEND order at the base).
 *     2. Groups on their way or at a point (task "RESUPPLY", record key
 *        "resupply": HashMap "point", "since", "at", "veh", "back"): each of
 *        their vehicles that stands within AIC_RESUPPLY_REACH of the stop is
 *        served in turn, AIC_SUPPLY_WORK_TIME s each, with everything the
 *        point has. Then the next point for what is still needed, else back
 *        to the order they had. Contact, enemies near the point, a point
 *        that is gone or AIC_RESUPPLY_TIMEOUT s end it.
 *     3. New ones: groups of cars, APCs or tanks that hold, patrol or wait,
 *        were not in contact for two minutes and have a vehicle that needs
 *        something (AIC_fnc_vehicleNeeds) and all of whose vehicles can
 *        drive there. At most AIC_RESUPPLY_QUEUE groups per point, one at a
 *        time from a place that is not a base, AIC_RESUPPLY_PER_CYCLE a cycle.
 *   A vehicle that cannot drive, or has no point within AIC_RESUPPLY_RADIUS,
 *   and every aircraft gets a truck sent (AIC_fnc_supplyCycle).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - vehicles served
 *
 * Example:
 *   [_cmd] call AIC_fnc_resupplyCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _on = ([_cmd, "supplyPoints"] call AIC_fnc_getSetting) isEqualTo true;
private _records = (values _groupData) select {
    _x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}
};
private _now = time;
private _served = 0;

private _fnc_vehicles = {
    params ["_g"];
    private _vs = [];
    {
        private _v = objectParent _x;
        if (isNull _v) then {_v = _x getVariable ["AIC_dismounted", objNull]};
        if (isNull _v) then {_v = _x getVariable ["AIC_rest", objNull]};
        if (alive _x && {!isNull _v} && {alive _v} && {_v isKindOf "LandVehicle"} && {!(_v isKindOf "StaticWeapon")}) then {_vs pushBackUnique _v};
    } forEach units _g;
    _vs
};
private _fnc_back = {
    params ["_rec", "_why"];
    private _g = _rec get "group";
    (_rec get "resupply") getOrDefault ["back", []] params [["_task", "IDLE"], ["_pos", []], ["_objId", ""]];
    _rec deleteAt "resupply";
    _rec set ["resupplyTry", _now];
    ["%1: group %2 leaves the supply point: %3", [_side, groupId _g, _why]] call AIC_fnc_log;
    private _obj = if (_objId isEqualTo "") then {createHashMap} else {[_cmd, _objId] call AIC_fnc_getObjective};
    if (_task isEqualTo "IDLE" || {count _pos < 2} || {_objId isNotEqualTo "" && {(_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side}}
        || {!([_cmd, _g, _task, _pos, _objId, true] call AIC_fnc_issueOrder)}) then {[_rec, true] call AIC_fnc_setIdle};
};
private _fnc_go = {
    params ["_rec", "_point"];
    private _g = _rec get "group";
    private _bay = _point select 0;
    [_cmd, _g, false] call AIC_fnc_setGroupSim;
    [_g] call AIC_fnc_clearWaypoints;
    [_g, "setBehaviour", "SAFE"] call AIC_fnc_do;
    [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_g, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    private _wp = _g addWaypoint [_bay, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointFormation "COLUMN";
    _wp setWaypointCompletionRadius 8;
    [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    private _l = [_g, false] call AIC_fnc_groupLeader;
    {_rec set _x} forEach [
        ["task", "RESUPPLY"], ["taskPos", +_bay], ["taskTime", _now], ["objective", ""],
        ["lastPos", getPosATL _l], ["lastMoveTime", _now], ["garrisonToken", -1], ["garrisonDone", false],
        ["defendPost", []], ["defendPostR", 0], ["vehPosts", false], ["inPark", false]
    ];
    private _job = _rec getOrDefault ["resupply", createHashMap, true];
    {_job set _x} forEach [["point", _point], ["since", _now], ["at", -1], ["veh", objNull], ["extra", 0]];
    // (round the places the enemy holds)
    [_cmd, _g, _bay] call AIC_fnc_safeRoads;
};

// a job another order put an end to
{
    if ("resupply" in _x && {(_x getOrDefault ["task", ""]) isNotEqualTo "RESUPPLY"}) then {
        _x deleteAt "resupply";
        _x set ["resupplyTry", _now];
    };
} forEach _records;
if (!_on) exitWith {
    {if ("resupply" in _x) then {[_x, "supply points are off"] call _fnc_back}} forEach _records;
    0
};

// --- 1. trucks to their places --------------------------------------------------------------
private _sent = 0;
{
    if (_sent >= 4) exitWith {};
    private _rec = _x;
    if !((_rec getOrDefault ["transportOnly", false]) isEqualTo true && {(_rec getOrDefault ["task", ""]) isEqualTo "IDLE"}
        && {(_rec getOrDefault ["type", ""]) isEqualTo "MOTOR"}) then {continue};
    private _g = _rec get "group";
    if (!([_g] call AIC_fnc_mayTake)) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _v = objectParent _l;
    if (isNull _v || {!canMove _v} || {((crew _v) findIf {isPlayer _x || {(group _x) isNotEqualTo _g}}) >= 0}) then {continue};
    private _supply = ([_v] call AIC_fnc_supplyRoles) isNotEqualTo [];
    if (!_supply && {(_now - (_rec getOrDefault ["taskTime", 0])) < AIC_DEPOT_DELAY}) then {continue};
    if ((_now - (_rec getOrDefault ["parkTry", -1e6])) < AIC_RESUPPLY_PAUSE) then {continue};
    private _home = [_cmd, _rec getOrDefault ["home", ""]] call AIC_fnc_getObjective;
    if !((_home getOrDefault ["isBase", false]) isEqualTo true && {(_home getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {continue};
    if ((_v distance2D (_home get "pos")) > 1.5 * (_home getOrDefault ["radius", 300])) then {continue};
    _rec set ["parkTry", _now];
    if ([_cmd, _g, "DEFEND", _home get "pos", _home get "id", true] call AIC_fnc_issueOrder) then {_sent = _sent + 1};
} forEach _records;

private _points = [_cmd] call AIC_fnc_supplyPoints;
private _calm = createHashMap;
private _fnc_calm = {
    params ["_p"];
    private _k = format ["%1_%2", round (_p select 0), round (_p select 1)];
    if !(_k in _calm) then {_calm set [_k, ([_cmd, _p, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo []]};
    _calm get _k
};
private _busy = [];     // stops in use, one entry per group
private _fnc_pick = {
    params ["_from", "_needs", "_rec"];
    private _best = [];
    private _bestD = AIC_RESUPPLY_RADIUS;
    {
        private _p = _x;
        private _d = (_p select 0) distance2D _from;
        if (_d >= _bestD || {((_p select 1) arrayIntersect _needs) isEqualTo []}) then {continue};
        if (({(_x distance2D (_p select 0)) < 5} count _busy) >= AIC_RESUPPLY_QUEUE || {!([_p select 0] call _fnc_calm)}
            || {[_cmd, _rec, _p select 0] call AIC_fnc_roadClosed}) then {continue};
        _bestD = _d;
        _best = _p;
    } forEach _points;
    _best
};

// --- 2. groups under way or at a point --------------------------------------------------------
private _awayFrom = createHashMap;
{
    if !("resupply" in _x) then {continue};
    _busy pushBack ((((_x get "resupply") get "point")) select 0);
    private _from = ((_x get "resupply") getOrDefault ["back", []]) param [2, ""];
    _awayFrom set [_from, (_awayFrom getOrDefault [_from, 0]) + 1];
} forEach _records;
{
    private _rec = _x;
    if !("resupply" in _rec) then {continue};
    private _g = _rec get "group";
    private _job = _rec get "resupply";
    (_job get "point") params ["_bay", "_roles", "_src", "_kind"];
    private _vehs = [_g] call _fnc_vehicles;
    private _why = switch (true) do {
        case (_vehs isEqualTo []): {"no vehicle left"};
        case ((_now - (_rec getOrDefault ["lastEngaged", -1e6])) < 30): {"in contact"};
        case !([_bay] call _fnc_calm): {"enemies near the point"};
        case ((_now - (_job get "since")) > AIC_RESUPPLY_TIMEOUT + (_job getOrDefault ["extra", 0])): {"it takes too long"};
        case (_kind isEqualTo "TRUCK" && {!alive _src || {(_src distance2D _bay) > 60}}): {format ["the truck is gone (%1 m)", round (_src distance2D _bay)]};
        case (_kind isEqualTo "STATION" && {!alive _src}): {"the pump is gone"};
        default {""};
    };
    if (_why isNotEqualTo "") then {[_rec, _why] call _fnc_back; continue};

    private _here = _vehs select {(_x distance2D _bay) < AIC_RESUPPLY_REACH && {(abs (speed _x)) < 1}};
    if (_here isEqualTo []) then {continue};
    if ((_job get "at") < 0) then {_job set ["at", _now]};
    private _next = _here select {(([_x, true] call AIC_fnc_vehicleNeeds) arrayIntersect _roles) isNotEqualTo []};
    if (_next isEqualTo []) then {
        // the rest is still coming up, for a while
        if (count _here < count _vehs && {(_now - (_job get "at")) < 120}) then {continue};
        private _left = [];
        {{_left pushBackUnique _x} forEach ([_x] call AIC_fnc_vehicleNeeds)} forEach (_vehs select {canMove _x});
        private _more = [_bay, _left - _roles, _rec] call _fnc_pick;
        if (_more isEqualTo []) then {[_rec, "served"] call _fnc_back} else {[_rec, _more] call _fnc_go};
        continue;
    };
    private _v = _next select 0;
    if ((_job get "veh") isNotEqualTo _v) then {
        {_job set _x} forEach [["veh", _v], ["vehAt", _now], ["work", [_cmd, _v, ([_v, true] call AIC_fnc_vehicleNeeds) arrayIntersect _roles, [objNull, _src] select (_kind isEqualTo "TRUCK")] call AIC_fnc_repairStart]];
        continue;
    };
    if ((_now - (_job get "vehAt")) < (_job getOrDefault ["work", AIC_SUPPLY_WORK_TIME])) then {continue};
    private _todo = ([_v, true] call AIC_fnc_vehicleNeeds) arrayIntersect _roles;
    // at a base it comes out of the store, a quarter filling each, then out of
    // the truck (AIC_fnc_baseStock); what neither has is not done
    private _base = [_cmd, (_job get "point") param [4, ""]] call AIC_fnc_getObjective;
    if (_kind isNotEqualTo "STATION" && {(_base getOrDefault ["isBase", false]) isEqualTo true}) then {
        _todo = _todo select {
            private _ok = ([_cmd, _base, _x, 0.25] call AIC_fnc_baseStock) > 0.05;
            if (!_ok && {_kind isEqualTo "TRUCK"}) then {
                private _has = ([_src] call AIC_fnc_truckCargo) select (["repair", "fuel", "ammo"] find _x);
                _ok = _has > 0.05;
                if (_ok) then {[_src, _x, _has - 0.25] call AIC_fnc_truckCargo};
            };
            _ok
        };
        if (_todo isEqualTo []) then {[_rec, "nothing left in store"] call _fnc_back; continue};
    };
    [_v, _todo] call AIC_fnc_serviceVehicle;
    _job set ["veh", objNull];
    _served = _served + 1;
    ["%1: %2 of group %3 got %4 at the %5", [
        _side, typeOf _v, groupId _g, _todo joinString ", ",
        switch (_kind) do {case "TRUCK": {"supply spot"}; case "STATION": {"fuel station"}; default {"service point"}}
    ]] call AIC_fnc_log;
} forEach _records;

// --- 3. new ones -------------------------------------------------------------------------------
if (_points isEqualTo []) exitWith {_served};
private _new = 0;
{
    if (_new >= AIC_RESUPPLY_PER_CYCLE) exitWith {};
    private _rec = _x;
    if !((_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"] && {(_rec getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]}) then {continue};
    if ((_now - (_rec getOrDefault ["resupplyTry", -1e6])) < AIC_RESUPPLY_PAUSE
        || {(_now - (_rec getOrDefault ["lastEngaged", -1e6])) < 120}
        || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []}
        || {count (_rec getOrDefault ["recover", createHashMap]) > 0}) then {continue};
    private _g = _rec get "group";
    // (told to stay where it was placed: the truck comes to it, AIC_fnc_supplyCycle)
    if (!([_g] call AIC_fnc_mayTake)) then {continue};
    private _vehs = [_g] call _fnc_vehicles;
    if (_vehs isEqualTo [] || {(_vehs findIf {!canMove _x || {(fuel _x) < 0.04} || {!alive ([_x] call AIC_fnc_driverOf)}}) >= 0}
        || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
    // (its own supply spot is no reason to go anywhere)
    if ((_vehs findIf {([_x] call AIC_fnc_supplyRoles) isNotEqualTo []}) >= 0) then {continue};
    private _needs = [];
    {{_needs pushBackUnique _x} forEach ([_x] call AIC_fnc_vehicleNeeds)} forEach _vehs;
    if (_needs isEqualTo []) then {continue};
    private _objId = _rec getOrDefault ["objective", ""];
    private _isBase = (([_cmd, _objId] call AIC_fnc_getObjective) getOrDefault ["isBase", false]) isEqualTo true;
    if (_objId isNotEqualTo "" && {!_isBase} && {(_awayFrom getOrDefault [_objId, 0]) > 0}) then {continue};
    private _lp = getPosATL (_vehs select 0);
    if !([_lp] call _fnc_calm) then {continue};
    private _point = [_lp, _needs, _rec] call _fnc_pick;
    if (_point isEqualTo []) then {_rec set ["resupplyTry", _now - AIC_RESUPPLY_PAUSE + 60]; continue};
    _rec set ["resupply", createHashMapFromArray [["back", [_rec get "task", +(_rec getOrDefault ["taskPos", []]), _objId]]]];
    [_rec, _point] call _fnc_go;
    _busy pushBack (_point select 0);
    _awayFrom set [_objId, (_awayFrom getOrDefault [_objId, 0]) + 1];
    _new = _new + 1;
    ["%1: group %2 drives to a supply point (%3) for %4, %5 m", [_side, groupId _g, _point select 3, _needs joinString ", ", round (_lp distance2D (_point select 0))]] call AIC_fnc_log;
} forEach _records;

_served
