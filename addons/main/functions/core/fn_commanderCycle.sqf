/*
    Function: AIC_fnc_commanderCycle

    Description:
        One full think step of a commander, in contract order:
        register groups, update groups, drain due orders
        (AIC_fnc_drainOrders), hand ground groups to headless clients
        (AIC_fnc_hcBalance), gather intel, cluster threats, enemy air
        defences (AIC_fnc_airDefenceCycle), update
        objectives, Jev advice (AIC_fnc_jevAdvisor), determine stance, score
        objectives, postures of the front (AIC_fnc_frontPostures), the
        operation (AIC_fnc_operationCycle), town defence
        (AIC_fnc_townDefence), garrison homes (AIC_fnc_garrisonCycle homes only),
        allocate forces and queue the plan's orders (AIC_fnc_queueOrder:
        they reach the groups after "orderDelay", drained right after via
        AIC_fnc_drainOrders), garrison distribution, empty guns of places under
        attack (AIC_fnc_manGuns), transports, broken-group
        recovery (AIC_fnc_recoverCycle), airlifts (AIC_fnc_airliftCycle),
        disabled vehicles towed home (AIC_fnc_towCycle),
        vehicles driving to supply points (AIC_fnc_resupplyCycle),
        the wounded (AIC_fnc_woundedCycle), squads that give up
        (AIC_fnc_surrenderCycle), the squads' ammunition
        (AIC_fnc_squadAmmoCycle), convoys (AIC_fnc_convoyCycle),
        supply trucks, depots (AIC_fnc_depotCycle), fortifications (AIC_fnc_readyStart,
        AIC_fnc_fortifyCycle), ambushes
        (AIC_fnc_ambushCycle), feints (AIC_fnc_feintCycle), stuck vehicles
        (AIC_fnc_freeVehicles), monitor
        orders, assaults, squad merges, garbage cleanup, dynamic simulation
        (park / wake), unit caching, answers to enemy guns
        (AIC_fnc_counterBattery), support, plane rearming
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
private _profLast = 0;
private _profStart = 0;
private _profSteps = [];
private _fnc_prof = {};
if (_prof) then {
    _profLast = diag_tickTime;
    _profStart = _profLast;
    _fnc_prof = {
        params ["_name"];
        private _n = diag_tickTime;
        _profSteps pushBack [_name, _n - _profLast];
        _profLast = _n;
    };
};

// pieces, one after the other: in the opening (AIC_fnc_commanderLoop) each runs in one go, with a
// few frames between them (what the orders started runs there); in every later cycle they just follow each other
private _opening = canSuspend && { (_cmd getOrDefault ["opening", false]) isEqualTo true };
// (s of orders given in one go in the opening: with a large army all of them together would stop the server for seconds)
private _slice = if (_opening) then { [_cmd, "openingSlice"] call AIC_fnc_getSetting } else { 0 };
private _infPlan = [];
private _fnc_piece = {
    params ["_piece"];
    if (_opening) then { isNil _piece; sleep 0.001; } else { call _piece; };
};

[{ // --- the first piece: the picture and the plan
// 1-2. own forces
[_cmd] call AIC_fnc_registerGroups; if (_prof) then { ["registerGroups"] call _fnc_prof; };
[_cmd] call AIC_fnc_updateGroups; if (_prof) then { ["updateGroups"] call _fnc_prof; };
// who was told to hold stays at its post
[_cmd] call AIC_fnc_holdPosts; if (_prof) then { ["holdPosts"] call _fnc_prof; };

// 2a. orders of earlier plans that fell due during the sleep (after the
// group refresh: dead and broken groups are dropped from the queue)
[_cmd] call AIC_fnc_drainOrders; if (_prof) then { ["drainOrders"] call _fnc_prof; };
// 2b. ground groups to connected headless clients (after updateGroups &
// drainOrders so transportOnly and newly drained RECON groups stay server-local)
[_cmd] call AIC_fnc_hcBalance; if (_prof) then { ["hcBalance"] call _fnc_prof; };

// 3-5. picture of the battlefield
[_cmd] call AIC_fnc_gatherIntel; if (_prof) then { ["gatherIntel"] call _fnc_prof; };
[_cmd] call AIC_fnc_clusterThreats; if (_prof) then { ["clusterThreats"] call _fnc_prof; };
[_cmd] call AIC_fnc_airDefenceCycle; if (_prof) then { ["airDefenceCycle"] call _fnc_prof; };
[_cmd, true] call AIC_fnc_unitPicture; if (_prof) then { ["unitPicture"] call _fnc_prof; };
[_cmd] call AIC_fnc_updateObjectives; if (_prof) then { ["updateObjectives"] call _fnc_prof; };
// a place just taken: who stays there is settled before anybody plans with the others
[_cmd] call AIC_fnc_settleIn; if (_prof) then { ["settleIn"] call _fnc_prof; };
[_cmd] call AIC_fnc_settleArmour; if (_prof) then { ["settleArmour"] call _fnc_prof; };
// the headquarters: is it still there?
[_cmd] call AIC_fnc_commandPost; if (_prof) then { ["commandPost"] call _fnc_prof; };

// 6. the staff officer first: last cycle's Jev answers become "advice" so the
// stance, the scores and the planner all act on the same batch; the next batch
// of questions goes out (answers arrive asynchronously, consumed next cycle)
[_cmd] call AIC_fnc_jevAdvisor; if (_prof) then { ["jevAdvisor"] call _fnc_prof; };

// 6-7. strategy
[_cmd] call AIC_fnc_determineStance; if (_prof) then { ["determineStance"] call _fnc_prof; };
[_cmd] call AIC_fnc_scoreObjectives; if (_prof) then { ["scoreObjectives"] call _fnc_prof; };

// each part of the front: attack, hold or pull back
[_cmd] call AIC_fnc_frontPostures; if (_prof) then { ["frontPostures"] call _fnc_prof; };

// one operation at a time: main attack, supporting attacks, reserve
[_cmd] call AIC_fnc_operationCycle; if (_prof) then { ["operationCycle"] call _fnc_prof; };
// a place just taken: vehicles go after the enemy who leaves it (before the planner uses them)
[_cmd] call AIC_fnc_pursuitCycle; if (_prof) then { ["pursuitCycle"] call _fnc_prof; };
// a weak enemy inside a place that has raised its alarm: two groups go after him, the others stay
[_cmd] call AIC_fnc_huntCycle; if (_prof) then { ["huntCycle"] call _fnc_prof; };

// the fight for a town, block by block: before the planner, which leaves its counter-attacks alone
[_cmd] call AIC_fnc_townDefence; if (_prof) then { ["townDefence"] call _fnc_prof; };

// help on its way to a place that falls or will not hold: together (before the planner)
[_cmd] call AIC_fnc_helpCycle; if (_prof) then { ["helpCycle"] call _fnc_prof; };

// 8. plan and orders. Garrison homes first (homes only, no orders), so the
// planner sees which groups hold a garrison even on the very first cycle
[_cmd, true] call AIC_fnc_garrisonCycle; if (_prof) then { ["garrisonHomes"] call _fnc_prof; };
// squads that wait close behind the front, and go in when the place there will not hold
[_cmd] call AIC_fnc_nearReserve; if (_prof) then { ["nearReserve"] call _fnc_prof; };
private _plan = [_cmd] call AIC_fnc_allocateForces;
if (isNil "_plan" || { !(_plan isEqualType []) }) then {
    _plan = _cmd getOrDefault ["plan", []];
};
if (_prof) then { ["allocateForces"] call _fnc_prof; };
_cmd set ["lastPlanTime", time];

// Infantry first: vehicles look cheap to the planner and are staffed first, so
// in plan order an APC would be gone before the squad next to it asks for a ride
private _planData = _cmd get "groupData";
if (isNil "_planData" || { !(typeName _planData isEqualTo "HASHMAP") }) then { _planData = createHashMap; };
private _otherPlan = [];
{
    if !(typeName _x isEqualTo "HASHMAP") then { continue };
    private _g = _x getOrDefault ["group", grpNull];
    if (isNull _g) then { continue };
    private _rec = _planData get (hashValue _g);
    if (!isNil "_rec" && { typeName _rec isEqualTo "HASHMAP" } && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" }) then {
        _infPlan pushBack _x;
    } else {
        _otherPlan pushBack _x;
    };
} forEach _plan;
_infPlan append _otherPlan;
}] call _fnc_piece;

// --- the second: the orders of the plan
private _fnc_order = {
    params ["_entry"];
    private _group = _entry getOrDefault ["group", grpNull];
    private _task = _entry getOrDefault ["task", ""];
    if (isNull _group || { _task isEqualTo "" }) exitWith {};
    if (!alive leader _group && { ((units _group) findIf { alive _x }) < 0 }) exitWith {};

    private _pos = _entry getOrDefault ["pos", []];
    if !(_pos isEqualType []) then { _pos = []; };
    private _objective = _entry getOrDefault ["objective", ""];
    if !(_objective isEqualType "") then { _objective = ""; };

    // a plan reaches the groups after the staff work ("orderDelay"; 0 = at once)
    [_cmd, _group, _task, _pos, _objective] call AIC_fnc_queueOrder;
};
if (_opening && { _slice > 0 }) then {
    // the same orders in the same sequence, as many in one go as fit into "openingSlice" (one at least)
    private _i = 0;
    while { _i < count _infPlan } do {
        isNil {
            private _end = diag_tickTime + _slice;
            while { _i < count _infPlan } do {
                [_infPlan select _i] call _fnc_order;
                _i = _i + 1;
                if (diag_tickTime >= _end) then { break };
            };
        };
        sleep 0.001;
    };
} else {
    [{ { [_x] call _fnc_order; } forEach _infPlan; }] call _fnc_piece;
};
[_cmd] call AIC_fnc_drainOrders; if (_prof) then { ["queue+drain"] call _fnc_prof; };

// --- the third: the garrisons
// 9. logistics: garrisons between owned objectives / bases, then transports
private _fnc_garrisons = { [_cmd] call AIC_fnc_garrisonCycle; if (_prof) then { ["garrisonCycle"] call _fnc_prof; }; };
// (in the opening it cuts its own orders into slices)
if (_opening && { _slice > 0 }) then { call _fnc_garrisons; } else { [_fnc_garrisons] call _fnc_piece; };

[{ // --- the fourth: everything else
// guns of a place under attack that lost their man
[_cmd] call AIC_fnc_manGuns; if (_prof) then { ["manGuns"] call _fnc_prof; };
// where it is quiet, half of the garrison is off duty
[_cmd] call AIC_fnc_garrisonLife; if (_prof) then { ["garrisonLife"] call _fnc_prof; };
// crews of parked vehicles rest beside them
[_cmd] call AIC_fnc_baseLife; if (_prof) then { ["baseLife"] call _fnc_prof; };
[_cmd] call AIC_fnc_transportCycle; if (_prof) then { ["transportCycle"] call _fnc_prof; };
// free trucks go to the squads that attack next, and pick up those on the march
[_cmd] call AIC_fnc_ridesAhead; if (_prof) then { ["ridesAhead"] call _fnc_prof; };
// in calm times one of them belongs to a place near the front
[_cmd] call AIC_fnc_frontTrucks; if (_prof) then { ["frontTrucks"] call _fnc_prof; };
// a place just taken: searched, faced the right way, worn-out squads relieved
[_cmd] call AIC_fnc_secureCycle; if (_prof) then { ["secureCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_recoverCycle; if (_prof) then { ["recoverCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_airliftCycle; if (_prof) then { ["airliftCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_towCycle; if (_prof) then { ["towCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_resupplyCycle; if (_prof) then { ["resupplyCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_woundedCycle; if (_prof) then { ["woundedCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_surrenderCycle; if (_prof) then { ["surrenderCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_squadAmmoCycle; if (_prof) then { ["squadAmmoCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_convoyCycle; if (_prof) then { ["convoyCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_supplyCycle; if (_prof) then { ["supplyCycle"] call _fnc_prof; };
// what the bases have in store, for everybody to see
[_cmd] call AIC_fnc_depotCycle; if (_prof) then { ["depotCycle"] call _fnc_prof; };
// who is short of what, for the log
[_cmd] call AIC_fnc_needCycle; if (_prof) then { ["needCycle"] call _fnc_prof; };
// (what the side holds when its commander starts is ready at once)
if ((_cmd getOrDefault ["opening", false]) isEqualTo true) then {
    [_cmd] call AIC_fnc_readyStart;
    _cmd deleteAt "unitPicture"; // (it moves squads: look afresh)
};
[_cmd] call AIC_fnc_fortifyCycle; if (_prof) then { ["fortifyCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_ambushCycle; if (_prof) then { ["ambushCycle"] call _fnc_prof; };
// enemy mines on our roads: vehicles stop short, engineers clear them
[_cmd] call AIC_fnc_mineCycle; if (_prof) then { ["mineCycle"] call _fnc_prof; };
// lookouts on high ground outside the places near the enemy
[_cmd] call AIC_fnc_lookoutCycle; if (_prof) then { ["lookoutCycle"] call _fnc_prof; };
// scout drones over the place of the main attack and in front of threatened places
[_cmd] call AIC_fnc_droneCycle; if (_prof) then { ["droneCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_feintCycle; if (_prof) then { ["feintCycle"] call _fnc_prof; };

// squads sent into a town in this cycle: who is nearer to whose block?
[_cmd] call AIC_fnc_tradeBlocks; if (_prof) then { ["tradeBlocks"] call _fnc_prof; };
}] call _fnc_piece;

[{ // --- the fifth: what follows up on orders
// 10. follow up on running orders
[_cmd] call AIC_fnc_freeVehicles; if (_prof) then { ["freeVehicles"] call _fnc_prof; };
[_cmd] call AIC_fnc_monitorOrders; if (_prof) then { ["monitorOrders"] call _fnc_prof; };
[_cmd] call AIC_fnc_launcherPosts; if (_prof) then { ["launcherPosts"] call _fnc_prof; };
[_cmd] call AIC_fnc_assaultCycle; if (_prof) then { ["assaultCycle"] call _fnc_prof; };

// 10a. split squads back together, remnants into groups with room
[_cmd] call AIC_fnc_teamCycle; if (_prof) then { ["teamCycle"] call _fnc_prof; };
[_cmd] call AIC_fnc_spreadCycle; if (_prof) then { ["spreadCycle"] call _fnc_prof; };

// 10b. garbage: old bodies / wrecks queued by the Killed handlers
[_cmd] call AIC_fnc_cleanupCycle; if (_prof) then { ["cleanupCycle"] call _fnc_prof; };

// 11. park idle garrisons / wake groups that are needed or threatened
[_cmd] call AIC_fnc_dynSimCycle; if (_prof) then { ["dynSimCycle"] call _fnc_prof; };
// 11a. far from everybody: parked squads stored as data (AIC_fnc_cacheCycle)
[_cmd] call AIC_fnc_cacheCycle; if (_prof) then { ["cacheCycle"] call _fnc_prof; };
_cmd deleteAt "unitPicture";

// 12. fire support / CAS
[_cmd] call AIC_fnc_counterBattery; if (_prof) then { ["counterBattery"] call _fnc_prof; };
[_cmd] call AIC_fnc_supportCycle; if (_prof) then { ["supportCycle"] call _fnc_prof; };
// at night: no lights near the enemy, flares for squads that cannot see
[_cmd] call AIC_fnc_nightCycle; if (_prof) then { ["nightCycle"] call _fnc_prof; };
// 12a. planes out of ammunition or fuel land at a held airfield to rearm
[_cmd] call AIC_fnc_rearmCycle; if (_prof) then { ["rearmCycle"] call _fnc_prof; };

// 13. presentation
if (([_cmd, "debugMarkers"] call AIC_fnc_getSetting) isEqualTo true) then {
    [_cmd] call AIC_fnc_updateDebugMarkers;
} else {
    private _markers = _cmd getOrDefault ["markers", []];
    if (count _markers > 0) then {
        { deleteMarker _x; } forEach _markers;
        _cmd set ["markers", []];
    };
    _cmd deleteAt "markerMap";
    _cmd deleteAt "markerState";
};

[_cmd] call AIC_fnc_report;
if (_prof) then { ["debug+report"] call _fnc_prof; };
}] call _fnc_piece;

if (_prof) then {
    private _stats = _cmd get "profile";
    if (isNil "_stats" || { !(typeName _stats isEqualTo "HASHMAP") }) then {
        _stats = createHashMap;
        _cmd set ["profile", _stats];
    };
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
