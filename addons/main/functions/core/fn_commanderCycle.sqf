/*
    Function: AIC_fnc_commanderCycle

    Description:
        One full think step of a commander, in contract order:
        register groups, hand ground groups to headless clients
        (AIC_fnc_hcBalance), update groups, drain due orders
        (AIC_fnc_drainOrders), gather intel, cluster threats, update
        objectives, Jev advice (AIC_fnc_jevAdvisor), determine stance, score
        objectives, garrison homes (AIC_fnc_garrisonCycle homes only),
        allocate forces and queue the plan's orders (AIC_fnc_queueOrder:
        they reach the groups after "orderDelay", drained right after via
        AIC_fnc_drainOrders), garrison distribution, transports, broken-group
        recovery (AIC_fnc_recoverCycle), airlifts (AIC_fnc_airliftCycle),
        supply trucks, fortifications (AIC_fnc_fortifyCycle), monitor
        orders, assaults, squad merges, garbage cleanup, dynamic simulation
        (park / wake), unit caching, support, plane rearming
        (AIC_fnc_rearmCycle), debug markers and player reports.

        Profiling (AIC_ns "profile" true): the time of every step
        (diag_tickTime, so in the scheduled loop it includes the frames the
        step waited for) is added to the commander key "profile" (HashMap step
        -> [calls, total s, max s]) and the cycle's steps are logged.

    Parameters:
        0: HASHMAP - commander

    Returns:
        Nothing

    Example:
        [_cmd] call AIC_fnc_commanderCycle;
*/

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {};
if (count _cmd == 0) exitWith {};
if !(_cmd getOrDefault ["enabled", false]) exitWith {};

// per-step timing, only while profiling (one variable check per step otherwise)
private _prof = !isNil "AIC_ns" && { (AIC_ns getOrDefault ["profile", false]) isEqualTo true };
private _profLast = diag_tickTime;
private _profStart = _profLast;
private _profSteps = [];
private _fnc_prof = {
    params ["_name"];
    if (_prof) then {
        private _n = diag_tickTime;
        _profSteps pushBack [_name, _n - _profLast];
        _profLast = _n;
    };
};

// 1-2. own forces
[_cmd] call AIC_fnc_registerGroups; ["registerGroups"] call _fnc_prof;
// 1a. ground groups to connected headless clients (their AI runs there)
[_cmd] call AIC_fnc_hcBalance; ["hcBalance"] call _fnc_prof;
[_cmd] call AIC_fnc_updateGroups; ["updateGroups"] call _fnc_prof;

// 2a. orders of earlier plans that fell due during the sleep (after the
// group refresh: dead and broken groups are dropped from the queue)
[_cmd] call AIC_fnc_drainOrders; ["drainOrders"] call _fnc_prof;

// 3-5. picture of the battlefield
[_cmd] call AIC_fnc_gatherIntel; ["gatherIntel"] call _fnc_prof;
[_cmd] call AIC_fnc_clusterThreats; ["clusterThreats"] call _fnc_prof;
[_cmd] call AIC_fnc_updateObjectives; ["updateObjectives"] call _fnc_prof;

// 6. the staff officer first: last cycle's Jev answers become "advice" so the
// stance, the scores and the planner all act on the same batch; the next batch
// of questions goes out (answers arrive asynchronously, consumed next cycle)
[_cmd] call AIC_fnc_jevAdvisor; ["jevAdvisor"] call _fnc_prof;

// 6-7. strategy
[_cmd] call AIC_fnc_determineStance; ["determineStance"] call _fnc_prof;
[_cmd] call AIC_fnc_scoreObjectives; ["scoreObjectives"] call _fnc_prof;

// 8. plan and orders. Garrison homes first (homes only, no orders), so the
// planner sees which groups hold a garrison even on the very first cycle
[_cmd, true] call AIC_fnc_garrisonCycle; ["garrisonHomes"] call _fnc_prof;
private _plan = [_cmd] call AIC_fnc_allocateForces;
if (isNil "_plan" || { !(_plan isEqualType []) }) then {
    _plan = _cmd getOrDefault ["plan", []];
};
["allocateForces"] call _fnc_prof;
_cmd set ["lastPlanTime", time];

// Infantry first: vehicles look cheap to the planner and are staffed first, so
// in plan order an APC would be gone before the squad next to it asks for a ride
private _planData = _cmd getOrDefault ["groupData", createHashMap];
private _infPlan = [];
private _otherPlan = [];
{
    if !(_x isEqualType createHashMap) then { continue };
    private _g = _x getOrDefault ["group", grpNull];
    if (!isNull _g && { ((_planData getOrDefault [hashValue _g, createHashMap]) getOrDefault ["type", ""]) isEqualTo "INF" }) then {
        _infPlan pushBack _x;
    } else {
        _otherPlan pushBack _x;
    };
} forEach _plan;
_infPlan append _otherPlan;

{
    private _group = _x getOrDefault ["group", grpNull];
    private _task = _x getOrDefault ["task", ""];
    if (isNull _group || { _task isEqualTo "" }) then { continue };
    if ({ alive _x } count units _group == 0) then { continue };

    private _pos = _x getOrDefault ["pos", []];
    if !(_pos isEqualType []) then { _pos = []; };
    private _objective = _x getOrDefault ["objective", ""];
    if !(_objective isEqualType "") then { _objective = ""; };

    // a plan reaches the groups after the staff work ("orderDelay"; 0 = at once)
    [_cmd, _group, _task, _pos, _objective] call AIC_fnc_queueOrder;
} forEach _infPlan;
[_cmd] call AIC_fnc_drainOrders; ["queue+drain"] call _fnc_prof;

// 9. logistics: garrisons between owned objectives / bases, then transports
[_cmd] call AIC_fnc_garrisonCycle; ["garrisonCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_transportCycle; ["transportCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_recoverCycle; ["recoverCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_airliftCycle; ["airliftCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_supplyCycle; ["supplyCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_fortifyCycle; ["fortifyCycle"] call _fnc_prof;

// 10. follow up on running orders
[_cmd] call AIC_fnc_monitorOrders; ["monitorOrders"] call _fnc_prof;
[_cmd] call AIC_fnc_assaultCycle; ["assaultCycle"] call _fnc_prof;

// 10a. split squads back together, remnants into groups with room
[_cmd] call AIC_fnc_teamCycle; ["teamCycle"] call _fnc_prof;
[_cmd] call AIC_fnc_spreadCycle; ["spreadCycle"] call _fnc_prof;

// 10b. garbage: old bodies / wrecks queued by the Killed handlers
[_cmd] call AIC_fnc_cleanupCycle; ["cleanupCycle"] call _fnc_prof;

// 11. park idle garrisons / wake groups that are needed or threatened
[_cmd] call AIC_fnc_dynSimCycle; ["dynSimCycle"] call _fnc_prof;
// 11a. far from everybody: parked squads stored as data (AIC_fnc_cacheCycle)
[_cmd] call AIC_fnc_cacheCycle; ["cacheCycle"] call _fnc_prof;

// 12. fire support / CAS
[_cmd] call AIC_fnc_supportCycle; ["supportCycle"] call _fnc_prof;
// 12a. planes out of ammunition or fuel land at a held airfield to rearm
[_cmd] call AIC_fnc_rearmCycle; ["rearmCycle"] call _fnc_prof;

// 13. presentation
if (([_cmd, "debugMarkers"] call AIC_fnc_getSetting) isEqualTo true) then {
    [_cmd] call AIC_fnc_updateDebugMarkers;
} else {
    private _markers = _cmd getOrDefault ["markers", []];
    if (count _markers > 0) then {
        { deleteMarker _x; } forEach _markers;
        _cmd set ["markers", []];
    };
};

[_cmd] call AIC_fnc_report;
["debug+report"] call _fnc_prof;

if (_prof) then {
    private _stats = _cmd getOrDefault ["profile", createHashMap];
    _cmd set ["profile", _stats];
    {
        _x params ["_name", "_dt"];
        private _e = _stats getOrDefault [_name, [0, 0, 0]];
        _stats set [_name, [(_e select 0) + 1, (_e select 1) + _dt, (_e select 2) max _dt]];
    } forEach _profSteps;
    // (sorted as [time, index]: never a string pair)
    private _top = [];
    { _top pushBack [_x select 1, _forEachIndex]; } forEach _profSteps;
    _top sort false;
    ["profile %1: cycle %2 ms, top %3", [_cmd getOrDefault ["side", sideUnknown], round ((diag_tickTime - _profStart) * 1000),
        (_top select [0, 6]) apply { format ["%1 %2", (_profSteps select (_x select 1)) select 0, round ((_x select 0) * 1000)] }]] call AIC_fnc_log;
};
