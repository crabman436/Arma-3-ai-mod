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

#include "\z\aic\addons\main\script_component.hpp"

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

// the steps below, one after the other, always in this sequence:
//  - in the opening (AIC_fnc_commanderLoop) in a few pieces, each in one go, with a few frames between them (what the
//    orders started runs there)
//  - with setting "cycleSlice" they are only collected here (_todo) and run at the end, so many in each frame as fit
//    into so many s: time of the commander's own, that no other script shares (AIC_fnc_runSteps)
//  - else they just follow each other, in the 3 ms a frame that all scripts share
private _opening = canSuspend && { (_cmd getOrDefault ["opening", false]) isEqualTo true };
// (s of orders given in one go in the opening: with a large army all of them together would stop the server for seconds)
private _slice = if (_opening) then { [_cmd, "openingSlice"] call AIC_fnc_getSetting } else { 0 };
private _own = if (canSuspend && { !_opening }) then { ([_cmd, "cycleSlice"] call AIC_fnc_getSetting) min AIC_CYCLE_SLICE_MAX } else { 0 };
private _todo = [];
// (the steps that can stop half-way and go on in the next frame: when, and where they were. With "cycleSlice", and tradeBlocks and monitorOrders in the opening)
private _end = 0;
private _state = [];
private _infPlan = [];
private _fnc_steps = {
    if (_own > 0) exitWith { _todo append _this; };
    private _all = { { _x params ["_name", "_code"]; call _code; if (_prof) then { [_name] call _fnc_prof; }; } forEach _this; };
    if (_opening) then { private _list = _this; isNil { _list call _all; }; sleep 0.001; } else { _this call _all; };
};

[ // --- the first piece: the picture and the plan
// 1-2. own forces
["registerGroups", { [_cmd] call AIC_fnc_registerGroups }],
["updateGroups", { [_cmd, _end, _state] call AIC_fnc_updateGroups }],
// who was told to hold stays at its post
["holdPosts", { [_cmd] call AIC_fnc_holdPosts }],

// 2a. orders of earlier plans that fell due during the sleep (after the
// group refresh: dead and broken groups are dropped from the queue)
["drainOrders", { [_cmd, _end, _state] call AIC_fnc_drainOrders }],
// 2b. ground groups to connected headless clients (after updateGroups &
// drainOrders so transportOnly and newly drained RECON groups stay server-local)
["hcBalance", { [_cmd] call AIC_fnc_hcBalance }],

// 3-5. picture of the battlefield
["gatherIntel", { [_cmd, _end, _state] call AIC_fnc_gatherIntel }],
["clusterThreats", { [_cmd] call AIC_fnc_clusterThreats }],
["airDefenceCycle", { [_cmd] call AIC_fnc_airDefenceCycle }],
["unitPicture", { [_cmd, true] call AIC_fnc_unitPicture }],
["updateObjectives", { [_cmd] call AIC_fnc_updateObjectives }],
// a place just taken: who stays there is settled before anybody plans with the others
["settleIn", { [_cmd] call AIC_fnc_settleIn }],
["settleArmour", { [_cmd] call AIC_fnc_settleArmour }],
// the headquarters: is it still there?
["commandPost", { [_cmd] call AIC_fnc_commandPost }],

// 6. the staff officer first: last cycle's Jev answers become "advice" so the
// stance, the scores and the planner all act on the same batch; the next batch
// of questions goes out (answers arrive asynchronously, consumed next cycle)
["jevAdvisor", { [_cmd] call AIC_fnc_jevAdvisor }],

// 6-7. strategy
["determineStance", { [_cmd] call AIC_fnc_determineStance }],
["scoreObjectives", { [_cmd] call AIC_fnc_scoreObjectives }],

// each part of the front: attack, hold or pull back
["frontPostures", { [_cmd] call AIC_fnc_frontPostures }],

// one operation at a time: main attack, supporting attacks, reserve
["operationCycle", { [_cmd] call AIC_fnc_operationCycle }],
// a place just taken: vehicles go after the enemy who leaves it (before the planner uses them)
["pursuitCycle", { [_cmd] call AIC_fnc_pursuitCycle }],
// a weak enemy inside a place that has raised its alarm: two groups go after him, the others stay
["huntCycle", { [_cmd] call AIC_fnc_huntCycle }],

// the fight for a town, block by block: before the planner, which leaves its counter-attacks alone
["townDefence", { [_cmd] call AIC_fnc_townDefence }],

// help on its way to a place that falls or will not hold: together (before the planner)
["helpCycle", { [_cmd] call AIC_fnc_helpCycle }],

// 8. plan and orders. Garrison homes first (homes only, no orders), so the
// planner sees which groups hold a garrison even on the very first cycle
["garrisonHomes", { [_cmd, true] call AIC_fnc_garrisonCycle }],
// squads that wait close behind the front, and go in when the place there will not hold
["nearReserve", { [_cmd] call AIC_fnc_nearReserve }],
["allocateForces", {
    private _plan = [_cmd] call AIC_fnc_allocateForces;
    if (isNil "_plan" || { !(_plan isEqualType []) }) then {
        _plan = _cmd getOrDefault ["plan", []];
    };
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
}]
] call _fnc_steps;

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
    [["queue", {
        private _from = _state param [0, 0];
        _state resize 0;
        {
            if (_end > 0 && { _forEachIndex > 0 } && { diag_tickTime > _end }) then { _state pushBack (_from + _forEachIndex); break };
            [_x] call _fnc_order;
        } forEach (_infPlan select [_from, count _infPlan]);
    }]] call _fnc_steps;
};
// (outside a piece in the opening: one frame for each order)
private _drain = ["queue+drain", { [_cmd, _end, _state] call AIC_fnc_drainOrders }];
if (_opening) then { call (_drain select 1); if (_prof) then { ["queue+drain"] call _fnc_prof; }; } else { [_drain] call _fnc_steps; };

// --- the third: the garrisons
// 9. logistics: garrisons between owned objectives / bases, then transports
private _garrisons = ["garrisonCycle", { [_cmd] call AIC_fnc_garrisonCycle }];
// (in the opening it cuts its own orders into slices)
if (_opening && { _slice > 0 }) then { call (_garrisons select 1); if (_prof) then { ["garrisonCycle"] call _fnc_prof; }; } else { [_garrisons] call _fnc_steps; };

// one of these steps in the opening, in slices of "openingSlice" like the orders
private _fnc_sliced = {
    params ["_name", "_code"];
    // (never more slices than groups)
    for "_i" from 0 to (count (_cmd getOrDefault ["groupData", createHashMap])) do {
        isNil {
            _end = diag_tickTime + _slice;
            call _code;
        };
        sleep 0.001;
        if (_state isEqualTo []) then { break };
    };
    _end = 0;
    _state resize 0;
    if (_prof) then { [_name] call _fnc_prof; };
};

private _rest = [ // --- the fourth: everything else
// guns of a place under attack that lost their man
["manGuns", { [_cmd] call AIC_fnc_manGuns }],
// where it is quiet, half of the garrison is off duty
["garrisonLife", { [_cmd] call AIC_fnc_garrisonLife }],
// crews of parked vehicles rest beside them
["baseLife", { [_cmd] call AIC_fnc_baseLife }],
["transportCycle", { [_cmd] call AIC_fnc_transportCycle }],
// free trucks go to the squads that attack next, and pick up those on the march
["ridesAhead", { [_cmd] call AIC_fnc_ridesAhead }],
// in calm times one of them belongs to a place near the front
["frontTrucks", { [_cmd] call AIC_fnc_frontTrucks }],
// a place just taken: searched, faced the right way, worn-out squads relieved
["secureCycle", { [_cmd] call AIC_fnc_secureCycle }],
["recoverCycle", { [_cmd] call AIC_fnc_recoverCycle }],
["airliftCycle", { [_cmd] call AIC_fnc_airliftCycle }],
["towCycle", { [_cmd] call AIC_fnc_towCycle }],
["resupplyCycle", { [_cmd] call AIC_fnc_resupplyCycle }],
["woundedCycle", { [_cmd] call AIC_fnc_woundedCycle }],
["surrenderCycle", { [_cmd] call AIC_fnc_surrenderCycle }],
["squadAmmoCycle", { [_cmd] call AIC_fnc_squadAmmoCycle }],
["convoyCycle", { [_cmd] call AIC_fnc_convoyCycle }],
["supplyCycle", { [_cmd] call AIC_fnc_supplyCycle }],
// what the bases have in store, for everybody to see
["depotCycle", { [_cmd] call AIC_fnc_depotCycle }],
// who is short of what, for the log
["needCycle", { [_cmd] call AIC_fnc_needCycle }],
// (what the side holds when its commander starts is ready at once)
["readyStart", {
    if ((_cmd getOrDefault ["opening", false]) isEqualTo true) then {
        [_cmd] call AIC_fnc_readyStart;
        _cmd deleteAt "unitPicture"; // (it moves squads: look afresh)
    };
}],
["fortifyCycle", { [_cmd] call AIC_fnc_fortifyCycle }],
["ambushCycle", { [_cmd] call AIC_fnc_ambushCycle }],
// enemy mines on our roads: vehicles stop short, engineers clear them
["mineCycle", { [_cmd] call AIC_fnc_mineCycle }],
// lookouts on high ground outside the places near the enemy
["lookoutCycle", { [_cmd] call AIC_fnc_lookoutCycle }],
// scout drones over the place of the main attack and in front of threatened places
["droneCycle", { [_cmd] call AIC_fnc_droneCycle }],
["feintCycle", { [_cmd] call AIC_fnc_feintCycle }]
];
// squads sent into a town in this cycle: who is nearer to whose block?
private _trade = ["tradeBlocks", { [_cmd, _end, _state] call AIC_fnc_tradeBlocks }];
if (_opening && { _slice > 0 }) then {
    // (in the opening nearly every squad of a town gets a second order here)
    _rest call _fnc_steps;
    _trade call _fnc_sliced;
} else {
    (_rest + [_trade]) call _fnc_steps;
};

private _follow = [ // --- the fifth: what follows up on orders
// 10. follow up on running orders
["freeVehicles", { [_cmd] call AIC_fnc_freeVehicles }],
["monitorOrders", { [_cmd, _end, _state] call AIC_fnc_monitorOrders }]
];
if (_opening && { _slice > 0 }) then {
    // (every squad of the garrisons gets its places in the houses now: in slices, like the orders)
    [_follow select 0] call _fnc_steps;
    (_follow select 1) call _fnc_sliced;
} else {
    _follow call _fnc_steps;
};
[
["launcherPosts", { [_cmd] call AIC_fnc_launcherPosts }],
["assaultCycle", { [_cmd] call AIC_fnc_assaultCycle }],

// 10a. split squads back together, remnants into groups with room
["teamCycle", { [_cmd] call AIC_fnc_teamCycle }],
["spreadCycle", { [_cmd] call AIC_fnc_spreadCycle }],

// 10b. garbage: old bodies / wrecks queued by the Killed handlers
["cleanupCycle", { [_cmd] call AIC_fnc_cleanupCycle }],

// 11. park idle garrisons / wake groups that are needed or threatened
["dynSimCycle", { [_cmd] call AIC_fnc_dynSimCycle }],
// 11a. far from everybody: parked squads stored as data (AIC_fnc_cacheCycle)
["cacheCycle", { [_cmd] call AIC_fnc_cacheCycle; _cmd deleteAt "unitPicture"; }],

// 12. fire support / CAS
["counterBattery", { [_cmd] call AIC_fnc_counterBattery }],
["supportCycle", { [_cmd] call AIC_fnc_supportCycle }],
// at night: no lights near the enemy, flares for squads that cannot see
["nightCycle", { [_cmd] call AIC_fnc_nightCycle }],
// 12a. planes out of ammunition or fuel land at a held airfield to rearm
["rearmCycle", { [_cmd] call AIC_fnc_rearmCycle }],

// 13. presentation
["debug+report", {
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
}]
] call _fnc_steps;

// (all of them, with setting "cycleSlice")
if (_own > 0) then { _profSteps = [_cmd, _todo, _own, _infPlan, _fnc_order] call AIC_fnc_runSteps; };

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
