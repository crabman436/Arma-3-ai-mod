/*
 * Name: AIC_fnc_helpCycle
 * Description:
 *   Help for a place of ours comes together and in time (setting
 *   "helpTogether", needs "stagedAssaults"). Looks at the groups that are on
 *   their way to a place of ours to hold it or to reinforce it, on foot, in
 *   their own vehicles or riding (task, or "final" of the ride, DEFEND or
 *   REINFORCE), and are not there yet:
 *     - The place has fallen: nobody goes on to it one by one. With at least
 *       AIC_HELP_LEAST of what an assault on it needs all of them get the order
 *       to retake it: they gather at one assembly area and go in together
 *       (AIC_fnc_assaultFor, AIC_fnc_assaultCycle, which waits for more or
 *       turns round when they are too weak). With less, or when the last
 *       attack on it has just failed or it was given up on purpose
 *       ("givenUntil"), those who ride are taken to the nearest place we hold;
 *       the others are the planner's. (Until a scout has looked, more is
 *       assumed there than the few enemies seen: AIC_fnc_lostTo.)
 *     - It is being fought over (no owner, ours before) and its men will not
 *       last until the group is there: that group does not go in by itself, it
 *       gathers at the assembly area and goes in with the others, if all of
 *       them and the men still in there are what an assault takes (with setting
 *       "carefulCounters" one on as many as its garrison had, as it is counted
 *       once the place has fallen). With fewer
 *       nobody waits outside: they go in as they come. How long
 *       the men last follows from how fast their number fell in
 *       the last AIC_HELP_TREND s (objective "holders": [[time, men], ...]).
 *       As soon as somebody is too late the planner is asked for all that an
 *       assault takes (objective "helpNeed", AIC_fnc_allocateForces), not only
 *       for the usual help.
 *       As long as the place is fought over the group has the record key
 *       "helpFor" (the place): the planner counts it as help on its way there
 *       and gives it nothing else to do (AIC_fnc_availableGroups). So has
 *       everybody else with the order to attack it: a man his truck left
 *       behind (AIC_fnc_leaveBehind), the teams of a squad that was split for
 *       its rides (AIC_fnc_splitForRide).
 *     - A vehicle group with no road there but past another place the enemy
 *       holds (AIC_fnc_safeRoads, setting "shutRoads") does not gather in either
 *       case: it would give that order back. It keeps the one it has.
 *   The assault they gather for has the key "help": it is no attack of the
 *   operation and takes nothing from it (AIC_fnc_allocateForces,
 *   AIC_fnc_operationCycle). When the place falls and all of them are less
 *   than AIC_HELP_LEAST of what it takes now, or the place is given up on
 *   purpose, it is called off.
 *   A ride goes on with a new destination, the squad stays aboard: a vehicle
 *   stops AIC_DROP_OFFSET_GROUND m from the assembly area, behind it as seen from the place
 *   (setting "dropBehind", AIC_fnc_dropBehind), and asks for a road
 *   round the enemy again (AIC_fnc_safeRoads), a helicopter gets a landing zone there (AIC_fnc_transportRelocateLz). One that is landing
 *   already, a plane and a vehicle on ropes under a helicopter keep theirs, only
 *   the order for afterwards changes. A quick-reaction force goes home as it
 *   does on foot (AIC_fnc_monitorOrders). The reserve of the operation (record
 *   "opReserve") is no help: it stays the reserve, and rides to the place where
 *   it waits now (operation "place", AIC_fnc_operationCycle). Either goes to
 *   the nearest place we hold if that one is lost. A group told to stay
 *   (AIC_fnc_mayTake) is no help either; riding there it goes to the nearest
 *   place we hold.
 *   Runs after AIC_fnc_updateObjectives and before AIC_fnc_allocateForces.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups that got another order
 *
 * Example:
 *   [_cmd] call AIC_fnc_helpCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _on = ([_cmd, "helpTogether"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isEqualTo true};
private _records = (values _groupData) select {
    _x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])} && {((units (_x get "group")) findIf {alive _x}) >= 0}
};
private _objectives = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}};
private _places = createHashMap;
{_places set [_x getOrDefault ["id", ""], _x]} forEach _objectives;

// what a group is to do in the end: [task, objective id]
private _fnc_job = {
    params ["_rec"];
    private _task = _rec getOrDefault ["task", ""];
    if (_task isNotEqualTo "TRANSPORTED") exitWith {[_task, _rec getOrDefault ["objective", ""]]};
    private _final = _rec getOrDefault ["final", createHashMap];
    [_final getOrDefault ["task", ""], _final getOrDefault ["objective", ""]]
};
private _fnc_fought = {
    params ["_obj"];
    (_obj getOrDefault ["owner", _side]) isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}
};
// given up on purpose (AIC_fnc_frontPostures)
private _fnc_given = {
    params ["_obj"];
    (_obj getOrDefault ["givenUntil", -1]) > time
};

// it is decided, or the group has something else to do: the planner's again
{
    private _for = _x getOrDefault ["helpFor", ""];
    if (_for isEqualTo "") then {continue};
    if (!_on || {([_x] call _fnc_job) isNotEqualTo ["ATTACK", _for]} || {!([_places getOrDefault [_for, createHashMap]] call _fnc_fought)}
        || {[_places getOrDefault [_for, createHashMap]] call _fnc_given}
        || {!(_for in (_cmd getOrDefault ["assaults", createHashMap]))}) then {_x deleteAt "helpFor"};
} forEach _records;
if (!_on) exitWith {
    {_x deleteAt "helpNeed"} forEach _objectives;
    0
};

// --- who is on his way where ---------------------------------------------------
private _byPlace = createHashMap;
{
    ([_x] call _fnc_job) params ["_task", "_id"];
    if (!(_task in ["DEFEND", "REINFORCE"]) || {!(_id in _places)} || {!((_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"])}) then {continue};
    if (count (_x getOrDefault ["recover", createHashMap]) > 0 || {(_x getOrDefault ["transportOnly", false]) isEqualTo true}
        || {(_x getOrDefault ["antiAir", false]) isEqualTo true} || {(_x getOrDefault ["brokenUntil", -1]) > time}) then {continue};
    private _leader = [_x get "group"] call AIC_fnc_groupLeader;
    if (isNull _leader) then {continue};
    (_byPlace getOrDefault [_id, [], true]) pushBack [_leader distance2D ((_places get _id) get "pos"), _forEachIndex];
} forEach _records;

private _goRatio = (linearConversion [0.5, 1, [_cmd, "aggression"] call AIC_fnc_getSetting, AIC_ATTACK_RATIO, 1, true]) min (AIC_ATTACK_RATIO * 0.75 / AIC_ASSAULT_ENOUGH);
private _seen = (_cmd getOrDefault ["objThreats", []]) param [2, createHashMap];
// what an assault on it needs (as AIC_fnc_buildTargets has it, "attackNeed")
private _fnc_need = {
    params ["_obj", ["_least", 0]];
    private _known = _least max (_obj getOrDefault ["estPower", 0]) max ((_seen getOrDefault [_obj get "id", []]) param [2, 0]);
    if ((_obj getOrDefault ["owner", _side]) isNotEqualTo sideUnknown) then {_known = _known max ([_cmd, _obj] call AIC_fnc_lostTo)};
    _known * ([1, 1.25] select ((_obj getOrDefault ["urban", false]) isEqualTo true)) * _goRatio
};
// (a squad counts for more in a town, a vehicle for less: AIC_fnc_assaultCycle)
private _fnc_power = {
    params ["_obj", "_rec"];
    private _town = (_obj getOrDefault ["urban", false]) isEqualTo true;
    (_rec getOrDefault ["power", 0]) * (switch (_rec getOrDefault ["type", ""]) do {
        case "INF": {[0.8, 1.3] select _town};
        case "MOTOR": {[1, 0.9] select _town};
        case "MECH": {[1.2, 1] select _town};
        default {[1.3, 0.7] select _town};
    })
};
private _fnc_powerOf = {
    params ["_obj", "_recs"];
    private _sum = 0;
    {_sum = _sum + ([_obj, _x] call _fnc_power)} forEach _recs;
    _sum
};

private _changed = 0;
// --- the ride goes on to another place, with another order at its end ---------------
private _rides = [];
private _helis = [];
private _fnc_redirect = {
    params ["_rec", "_task", "_pos", "_id", "_dest"];
    private _final = createHashMapFromArray [["task", _task], ["pos", +_pos], ["objective", _id]];
    _rec set ["final", _final];
    _rec set ["taskPos", +_pos];
    _rec set ["objective", _id];
    _rec deleteAt "airAssault";
    private _tGrp = _rec getOrDefault ["transport", grpNull];
    private _tRec = if (isNull _tGrp) then {createHashMap} else {_groupData getOrDefault [hashValue _tGrp, createHashMap]};
    private _veh = _tRec getOrDefault ["transportVeh", objNull];
    private _drop = _tRec getOrDefault ["dropPos", []];
    if ("airlift" in _rec || {!alive _veh} || {count _drop < 2} || {(_tRec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT"}
        || {_veh isKindOf "Plane"} || {(_rec getOrDefault ["paraStarted", false]) isEqualTo true} || {(_rec getOrDefault ["aborting", false]) isEqualTo true}
        || {(_tRec getOrDefault ["ropeBusy", false]) isEqualTo true}) exitWith {};
    // (another squad aboard had its drop moved already)
    private _key = [_tRec getOrDefault ["rideId", -1], _dest];
    if ((_tRec getOrDefault ["helpDrop", []]) isEqualTo _key) exitWith {};
    private _heli = _veh isKindOf "Helicopter";
    private _riding = (_rec getOrDefault ["transportPhase", ""]) isEqualTo "RIDE";
    // (setting down already)
    if (_riding && {(_veh distance2D _drop) < ([AIC_HELP_LATE, 600] select _heli)}) exitWith {};
    _tRec set ["helpDrop", _key];
    private _from = [_tRec getOrDefault ["pickupPos", getPosATL _veh], getPosATL _veh] select _riding;
    if (_heli) exitWith {
        // (it waits for no hour: AIC_fnc_airHold)
        _tRec set ["airGone", time];
        // (should that attack be called off: AIC_fnc_airBack)
        if (_task isEqualTo "ATTACK") then {_tRec set ["airAttack", true]} else {_tRec deleteAt "airAttack"};
        if (_rides isEqualTo []) then {
            _rides = _records select {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORT"};
            _helis = (_rides apply {_x getOrDefault ["transportVeh", objNull]}) select {_x isKindOf "Helicopter"};
        };
        if ((_rec getOrDefault ["insert", "LAND"]) isEqualTo "ROPE") exitWith {
            [_cmd, _rec, _tRec, _tGrp, _veh, "hotRope", _helis, _rides, _groupData, _dest] call AIC_fnc_transportRelocateLz;
        };
        // (the search goes 400 m round the point: beyond the assembly area, off the enemy)
        private _out = [_dest getDir _from, _pos getDir _dest] select (_task isEqualTo "ATTACK");
        private _state = _tRec getOrDefault ["lzMoveState", []];
        if (count _state >= 2) then {_tRec set ["lzMoveState", [_state select 0, (_state select 1) - ["helpLz"]]]};
        {
            _rec deleteAt "helpLz";
            _rec deleteAt "helpLzTries";
            if ([_cmd, _rec, _tRec, _tGrp, _veh, "drop", _helis, _rides, _groupData, _dest getPos [_x, _out], "helpLz"] call AIC_fnc_transportRelocateLz) then {break};
        } forEach ([[0, 300, 600], [300, 600]] select (_task isEqualTo "ATTACK"));
        {if ((_x getOrDefault ["transport", grpNull]) isEqualTo _tGrp) then {_x set ["dropPos", +(_tRec get "dropPos")]}} forEach _records;
    };
    // a vehicle: on a road short of it (and no nearer to the enemy, if it is past that point)
    private _way = _from distance2D _dest;
    private _off = AIC_DROP_OFFSET_GROUND min (_way * 0.4);
    private _p = _dest getPos [_off, _dest getDir _from];
    // (an assembly area: behind it, not on the side towards the vehicle, which can be the edge of the place)
    if (_task isEqualTo "ATTACK" && {([_cmd, "dropBehind"] call AIC_fnc_getSetting) isEqualTo true}) then {
        _p = [_cmd, _dest, _pos, _from, _off, _id] call AIC_fnc_dropBehind;
    } else {
        private _nearest = if (_task isEqualTo "ATTACK") then {(_dest distance2D _pos) - 50} else {-1};
        if (surfaceIsWater _p || {(_p distance2D _pos) < _nearest}) then {_p = _dest};
        private _road = [[_p select 0, _p select 1, 0], 120] call AIC_fnc_roadPos;
        if (!surfaceIsWater _road && {(_road distance2D _pos) >= _nearest}) then {_p = _road};
    };
    _p = [_p select 0, _p select 1, 0];
    // (apart from the others that come to help)
    _p = [_cmd, _tGrp, _p, [_dest, _pos] select (_task isEqualTo "ATTACK"), [-1, (_dest distance2D _pos) min (_p distance2D _pos)] select (_task isEqualTo "ATTACK"), _id] call AIC_fnc_dropApart;
    private _limit = 2 * _way / 8 + 240;
    {
        if ((_x getOrDefault ["transport", grpNull]) isEqualTo _tGrp) then {
            _x set ["dropPos", +_p];
            _x set ["rideLimit", (_x getOrDefault ["rideLimit", 0]) max (time - (_x getOrDefault ["phaseTime", time]) + _limit)];
        };
    } forEach _records;
    _tRec set ["dropPos", +_p];
    _tRec set ["taskPos", +_p];
    private _i = _tRec getOrDefault ["wpUnload", -1];
    if (_i >= 0 && {_i < count waypoints _tGrp}) then {
        [_tGrp, _i] setWaypointPosition [_p, 0];
        // (under way to the old one)
        if (_riding) then {[_tGrp, "setCurrentWaypoint", [_tGrp, _i]] call AIC_fnc_do};
        [_cmd, _tGrp, _p, _from, "wpUnload"] call AIC_fnc_safeRoads;
    };
};
private _fnc_order = {
    params ["_rec", "_task", "_pos", "_id", "_dest"];
    if ((_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") exitWith {_this call _fnc_redirect};
    [_cmd, _rec get "group", _task, _pos, _id, true] call AIC_fnc_issueOrder;
};
// neither the quick-reaction force of a base nor the reserve of the operation is help, nor is a group told to stay
private _fnc_kept = {
    params ["_rec"];
    (_rec getOrDefault ["role", ""]) isEqualTo "QRF" || {(_rec getOrDefault ["opReserve", false]) isEqualTo true}
        || {!([_rec get "group"] call AIC_fnc_mayTake)}
};
// has no road there but past another place the enemy holds: ordered to gather it would
// give the order back, and get the next one from the planner (AIC_fnc_safeRoads). On a
// ride (a gun car under a helicopter) that does not matter
private _fnc_shutOut = {
    params ["_rec", "_id"];
    (_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" && {_id in ([_cmd, _rec] call AIC_fnc_roadShut)}
};
private _fnc_riding = {{(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"} count _this};

// a place we hold and keep
private _fnc_held = {
    params ["_obj"];
    (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side && {!([_obj] call _fnc_given)} && {(_obj getOrDefault ["id", ""]) isNotEqualTo ""}
};
// those who ride turn round: the first of these places that is held, or the
// nearest one we hold (or the HQ). Returns its id
private _fnc_back = {
    params ["_recs", ["_first", []]];
    private _to = _first findIf {[_places getOrDefault [_x, createHashMap]] call _fnc_held};
    private _id = if (_to >= 0) then {_first select _to} else {
        private _at = getPosATL ([(_recs select 0) get "group"] call AIC_fnc_groupLeader);
        private _near = (_objectives select {[_x] call _fnc_held}) apply {[(_x get "pos") distance2D _at, _x get "id"]};
        _near sort true;
        if (_near isEqualTo []) then {""} else {(_near select 0) select 1}
    };
    private _pos = if (_id isEqualTo "") then {_cmd getOrDefault ["hq", [0, 0, 0]]} else {(_places get _id) get "pos"};
    {[_x, "DEFEND", _pos, _id, _pos] call _fnc_redirect} forEach _recs;
    _changed = _changed + count _recs;
    _id
};
// the quick-reaction force of a base and the reserve have a place of their own
private _fnc_keptBack = {
    params ["_recs"];
    private _wait = (_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["place", ""];
    {
        private _own = switch (true) do {
            case ((_x getOrDefault ["role", ""]) isEqualTo "QRF"): {[_x getOrDefault ["qrfBase", ""], _wait]};
            case ((_x getOrDefault ["opReserve", false]) isEqualTo true): {[_wait]};
            default {[]};
        };
        [[_x], _own] call _fnc_back;
    } forEach (_recs select {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"});
};
// the assault they gather for ends (AIC_fnc_assaultCycle, no cooldown: "held")
private _fnc_callOff = {
    params ["_assault"];
    _assault set ["callOff", true];
    _assault set ["callOffWhy", "held"];
};

// the assembly area they gather at, [] if there is none
private _fnc_gather = {
    params ["_obj", "_first"];
    private _id = _obj get "id";
    private _assaults = _cmd getOrDefault ["assaults", createHashMap, true];
    private _was = _id in _assaults;
    // (it is no walk-in that met an enemy, AIC_fnc_allocateForces: it was ours)
    _obj set ["walkIn", false];
    _obj deleteAt "walkInContact";
    private _assault = [_cmd, _first get "group", _obj get "pos", _id] call AIC_fnc_assaultFor;
    private _stage = _assault getOrDefault ["stage", []];
    if (!_was) then {
        _assault set ["help", true];
        // (nowhere to gather: that is no help that comes together)
        if (_stage isEqualTo []) then {_assaults deleteAt _id};
    };
    _stage
};

{
    private _obj = _x;
    private _id = _obj getOrDefault ["id", ""];
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _owner = _obj getOrDefault ["owner", _side];
    // [m to it, record], the nearest first
    private _help = _byPlace getOrDefault [_id, []];
    _help sort true;
    _help = _help apply {[_x select 0, _records select (_x select 1)]};
    // those who gather for it already
    private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap];
    private _marked = (_assault getOrDefault ["help", false]) isEqualTo true && {!((_assault getOrDefault ["callOff", false]) isEqualTo true)};
    private _gathering = if (_marked) then {_records select {([_x] call _fnc_job) isEqualTo ["ATTACK", _id]}} else {[]};
    private _given = [_obj] call _fnc_given;
    if (_given && {_marked}) then {
        [_assault] call _fnc_callOff;
        _marked = false;
        ["%1: '%2' is given up, nobody gathers for it any more", [_side, _id]] call AIC_fnc_log;
    };
    _obj deleteAt "helpNeed";

    // --- fought over: who comes too late by himself waits for the others ------------
    if ([_obj] call _fnc_fought) then {
        if (_given) then {
            private _riders = (_help apply {_x select 1}) select {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"};
            [_riders select {[_x] call _fnc_kept}] call _fnc_keptBack;
            _riders = _riders select {!([_x] call _fnc_kept)};
            if (_riders isNotEqualTo []) then {[_riders] call _fnc_back};
            continue;
        };
        private _men = 0;
        private _in = 0; // (their power, as an assault counts it)
        {
            private _units = (units (_x get "group")) select {alive _x};
            private _n = {(_x distance2D _pos) < _radius} count _units;
            if (_n == 0) then {continue};
            _men = _men + _n;
            if ((_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]) then {_in = _in + ([_obj, _x] call _fnc_power) * _n / (count _units)};
        } forEach _records;
        private _holders = (_obj getOrDefault ["holders", []]) select {(time - (_x select 0)) <= AIC_HELP_TREND};
        _holders pushBack [time, _men];
        _obj set ["holders", _holders];
        (_holders select 0) params ["_t0", "_n0"];
        private _left = switch (true) do {
            case (_men < AIC_CAPTURE_MIN): {0};
            case (time - _t0 < AIC_HELP_LOOK || {_n0 <= _men}): {1e9};
            default {_men * (time - _t0) / (_n0 - _men)};
        };
        // (whoever is nearer than the assembly area goes in)
        private _late = (_help select {
            _x params ["_d", "_rec"];
            _d > _radius * 0.5 + AIC_ASSAULT_STAGE && {!([_rec] call _fnc_kept)} && {([_rec, _pos] call AIC_fnc_arrivalTime) > _left}
                && {!([_rec, _id] call _fnc_shutOut)}
        }) apply {_x select 1};
        // enough for an assault, with the men in there and those who go in now?
        private _need = [_obj] call _fnc_need;
        // (once it has fallen AIC_fnc_lostTo counts the garrison: too few for that would wait outside for nothing)
        private _after = [_obj, [0, _obj getOrDefault ["guardMost", 0]] select (([_cmd, "carefulCounters"] call AIC_fnc_getSetting) isEqualTo true)] call _fnc_need;
        // (each squad with its men who are still outside: the first one over the edge does not stop the others)
        private _coming = 0;
        {
            private _rec = _x select 1;
            if ([_rec] call _fnc_kept) then {continue};
            private _units = (units (_rec get "group")) select {alive _x};
            private _n = {(_x distance2D _pos) >= _radius} count _units;
            _coming = _coming + ([_obj, _rec] call _fnc_power) * _n / ((count _units) max 1);
        } forEach _help;
        private _enough = _marked || {_in + _coming >= AIC_ASSAULT_ENOUGH * _after};
        if (_late isNotEqualTo [] && {_enough}) then {
            private _stage = [_obj, _late select 0] call _fnc_gather;
            if (_stage isEqualTo []) exitWith {};
            {
                [_x, "ATTACK", _pos, _id, _stage] call _fnc_order;
                _x set ["helpFor", _id];
                _changed = _changed + 1;
            } forEach _late;
            ["%1: '%2' will not hold until its help is there (%3 men in it, %4 s): %5 groups (%6 riding) gather at %7 and go in together", [
                _side, _id, _men, round _left, count _late, _late call _fnc_riding, _stage apply {round _x}
            ]] call AIC_fnc_log;
        };
        if (_late isNotEqualTo [] && {!_enough} && {!("helpAlone" in _obj)}) then {
            _obj set ["helpAlone", true];
            ["%1: '%2' will not hold until its help is there (%3 men in it, %4 s), and all of it is too weak to retake it (power %5 of %6 needed): nobody waits outside", [
                _side, _id, _men, round _left, round (_in + _coming), round (AIC_ASSAULT_ENOUGH * _after)
            ]] call AIC_fnc_log;
        };
        private _now = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap];
        private _gathers = count _now > 0;
        // (records made since, also by these orders, are not in `_records`)
        if ((_now getOrDefault ["help", false]) isEqualTo true && {!((_now getOrDefault ["callOff", false]) isEqualTo true)}) then {
            {
                if (_x isEqualType createHashMap && {([_x] call _fnc_job) isEqualTo ["ATTACK", _id]} && {!([_x] call _fnc_kept)}) then {_x set ["helpFor", _id]};
            } forEach (values _groupData);
        };
        // together with those who are still in there
        if (_gathers) then {
            _obj set ["attackNeed", (_need - _in / AIC_ASSAULT_ENOUGH) max 0];
            // (what it is made of, for the log: AIC_fnc_needNote)
            private _factor = _goRatio * ([1, 1.25] select ((_obj getOrDefault ["urban", false]) isEqualTo true));
            _obj set ["needFrom", ["help", _need / _factor, (_seen getOrDefault [_id, []]) param [2, 0], _obj getOrDefault ["estPower", 0], _factor, _in / AIC_ASSAULT_ENOUGH]];
            _obj set ["attackFull", 0];
        };
        // the planner counts a squad as help at 1.2, an assault at 0.8, in a town at 1.3
        // (not while the help may still be there in time. As much as would be enough once it has fallen: with less nobody
        // could wait for the others)
        if (_gathers || {_late isNotEqualTo []}) then {
            _obj set ["helpNeed", AIC_ASSAULT_ENOUGH * _after * 1.2 / ([0.8, 1.3] select ((_obj getOrDefault ["urban", false]) isEqualTo true))];
        };
        continue;
    };
    {_obj deleteAt _x} forEach ["holders", "helpAlone"];

    // --- fallen: together, or not at all ----------------------------------------------
    if (_owner isEqualTo _side || {_owner isEqualTo sideUnknown} || {(_side getFriend _owner) >= AIC_HOSTILE_FRIEND}) then {continue};
    _help = (_help select {(_x select 0) > _radius}) apply {_x select 1};
    [_help select {[_x] call _fnc_kept}] call _fnc_keptBack;
    _help = _help select {!([_x] call _fnc_kept) && {!([_x, _id] call _fnc_shutOut)}};

    private _power = [_obj, _help + _gathering] call _fnc_powerOf;
    private _need = [_obj] call _fnc_need;
    // those who gathered while it was fought over: enough of them now that nobody is in there?
    if (_marked && {!("fell" in _assault)}) then {
        _assault set ["fell", true];
        if ((_assault getOrDefault ["state", ""]) isEqualTo "STAGE" && {_power < AIC_HELP_LEAST * _need}) then {
            [_assault] call _fnc_callOff;
            ["%1: '%2' fell, the help that gathered is too weak to retake it (power %3 of %4 needed)", [_side, _id, round _power, round _need]] call AIC_fnc_log;
        };
    };
    if (_help isEqualTo []) then {continue};

    private _strong = if (count _assault > 0) then {!((_assault getOrDefault ["callOff", false]) isEqualTo true)} else {
        _power >= AIC_HELP_LEAST * _need && {!_given} && {(_obj getOrDefault ["failedUntil", -1]) <= time}
    };
    private _stage = if (_strong) then {[_obj, _help select 0] call _fnc_gather} else {[]};
    if (_stage isNotEqualTo []) then {
        ((_cmd get "assaults") get _id) set ["fell", true];
        private _riding = _help call _fnc_riding;
        {[_x, "ATTACK", _pos, _id, _stage] call _fnc_order} forEach _help;
        _changed = _changed + count _help;
        ["%1: '%2' fell before its help was there: %3 groups (%4 riding, power %5 of %6 needed) gather at %7 to retake it together", [
            _side, _id, count _help, _riding, round _power, round _need, _stage apply {round _x}
        ]] call AIC_fnc_log;
        continue;
    };
    // too few: those who ride get off at a place of ours (the planner has the others)
    private _riders = _help select {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"};
    if (_riders isEqualTo []) then {continue};
    private _backId = [_riders] call _fnc_back;
    ["%1: '%2' fell before its help was there, too few to retake it (power %3 of %4 needed): %5 groups that ride there go to '%6'", [
        _side, _id, round _power, round _need, count _riders, _backId
    ]] call AIC_fnc_log;
} forEach _objectives;

_changed
