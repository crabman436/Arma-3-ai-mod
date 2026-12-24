/*
 * Name: AIC_fnc_setOutLater
 * Description:
 *   All who attack a place get to its assembly area at about the same time
 *   (server; setting "arriveTogether", needs "stagedAssaults"; asked by
 *   AIC_fnc_issueOrder before an unforced ATTACK is given). Own vehicles
 *   need a third of the time a squad needs on foot; without this they stand
 *   in front of the place for many minutes, alone, and are shot there.
 *   Reckoned with AIC_fnc_arrivalTime for every group that attacks the place, rides
 *   there or is planned for it: when can AIC_ASSAULT_READY of their power and
 *   half of their infantry be there? That is when the assault can start
 *   (AIC_fnc_assaultCycle). A group on foot or with its own vehicle that would
 *   be there more than AIC_TOGETHER_SPARE s before that stays where it is, with the
 *   task it has: it holds its post, fights whoever comes, may be called to
 *   the defence of the place it is in, and a vehicle with seats may take
 *   along a squad with the same target (AIC_fnc_queuedGroups). Its order goes back into
 *   the queue and asks again every AIC_WAVE_RETRY s (AIC_fnc_orderAgain).
 *   It sets out:
 *     - when it is time;
 *     - at once when the assault has begun or is shot at in its assembly area,
 *       or when nobody gathers (a place thought empty);
 *     - AIC_TOGETHER_SLIP s after the time first reckoned at the latest, however
 *       late the others are, and AIC_TOGETHER_MAX s after it was asked first;
 *     - so that it is there AIC_ASSAULT_MAX_WAIT s after the first group at the
 *       latest: the assault may start then.
 *   A group that has stood still for AIC_STUCK_TIMEOUT s on its way does not count
 *   until it moves again, nobody waits for it.
 *   A squad is reckoned on foot. One that then finds a ride goes at once, early or
 *   not: the vehicle has others to fetch after it.
 *   Not for a group with another job (only task IDLE, DEFEND, PATROL), and not for one
 *   that is not in the commander's plan: a team split off a squad that sets out.
 *   Record "rideWait" (AIC_fnc_waitForRide) as [time it began, time it last asked, m to
 *   go, objective, true: it wants no vehicle, time it leaves at the latest].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *   2: ARRAY   - objective position
 *   3: STRING  - objective id
 *
 * Returns:
 *   BOOL - true if it waits (its order is queued again), false: it sets out
 *
 * Example:
 *   if ([_cmd, _group, _pos, _objective] call AIC_fnc_setOutLater) exitWith {true};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_objective", "", [""]]
];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _rec = _groupData getOrDefault [hashValue _group, createHashMap];
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (!isServer || {count _rec == 0} || {isNull _leader} || {_objective isEqualTo ""} || {count _pos < 2}) exitWith {false};
if ((["arriveTogether", "stagedAssaults"] findIf {!(([_cmd, _x] call AIC_fnc_getSetting) isEqualTo true)}) >= 0) exitWith {false};
private _type = _rec getOrDefault ["type", ""];
if (!(_type in ["INF", "MOTOR", "MECH", "ARMOR"]) || {!((_rec getOrDefault ["task", "IDLE"]) in ["IDLE", "DEFEND", "PATROL"])}) exitWith {false};
private _onFoot = _type isEqualTo "INF";
// (aboard somebody's vehicle)
if (_onFoot && {!isNull objectParent _leader}) exitWith {false};
private _obj = [_cmd, _objective] call AIC_fnc_getObjective;
if ((_leader distance2D _pos) < (_obj getOrDefault ["radius", 0])) exitWith {false};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _wait = _rec getOrDefault ["rideWait", []];
private _waits = count _wait > 5 && {(_wait select 3) isEqualTo _objective} && {(time - (_wait select 1)) < (3 * AIC_WAVE_RETRY + 30)};
private _since = if (_waits) then {_wait select 0} else {time};
private _fnc_go = {
    params ["_why"];
    if (_waits) then {
        ["%1: group %2 (%3) sets out to '%4' after %5 s: %6", [_side, groupId _group, _type, _objective, round (time - _since), _why]] call AIC_fnc_log;
    };
    // (it may still wait for a ride: AIC_fnc_waitForRide counts from now, also when it waited for another place)
    if (count _wait > 5) then {_rec deleteAt "rideWait"};
    false
};

private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap];
if (count _assault == 0 && {(_obj getOrDefault ["walkIn", false]) isEqualTo true}) exitWith {["nobody gathers"] call _fnc_go};
if ((_assault getOrDefault ["state", "STAGE"]) isEqualTo "GO") exitWith {["the assault has begun"] call _fnc_go};
if ((_assault getOrDefault ["underFireSince", -1]) >= 0) exitWith {["those who are there are shot at"] call _fnc_go};
private _dest = _assault getOrDefault ["stage", []];
if (count _dest < 2) then {_dest = _pos};

// who else is to attack it: planned, or the order is still on its way
private _planned = createHashMap;
private _plan = _cmd getOrDefault ["plan", []];
{
    if (_x isEqualType createHashMap && {(_x getOrDefault ["task", ""]) isEqualTo "ATTACK"} && {(_x getOrDefault ["objective", ""]) isEqualTo _objective}) then {
        _planned set [hashValue (_x getOrDefault ["group", grpNull]), true];
    };
} forEach ([[], _plan] select (_plan isEqualType []));
// (not in the plan, e.g. a team just split off: AIC_fnc_drainOrders would drop its order, it would stay behind)
if ("plan" in _cmd && {_plan isEqualType []} && {!((hashValue _group) in _planned)}) exitWith {["it goes with the others"] call _fnc_go};
{
    if ((_y select 2) isEqualTo "ATTACK" && {(_y select 4) isEqualTo _objective}) then {_planned set [_x, true]};
} forEach ([_cmd] call AIC_fnc_queuedGroups);

// [s until it can be there, power, power of infantry]
private _rides = ([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true;
private _minRide = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;
private _all = 0;
private _allInf = 0;
private _list = [];
private _own = -1;
{
    if !(_y isEqualType createHashMap) then {continue};
    private _g = _y getOrDefault ["group", grpNull];
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _p = _y getOrDefault ["power", 0];
    if (isNull _l || {_p <= 0}) then {continue};
    private _task = _y getOrDefault ["task", ""];
    private _goes = _task isEqualTo "ATTACK" && {(_y getOrDefault ["objective", ""]) isEqualTo _objective};
    private _final = _y getOrDefault ["final", createHashMap];
    private _rode = _task isEqualTo "TRANSPORTED" && {(_final getOrDefault ["task", ""]) isEqualTo "ATTACK"} && {(_final getOrDefault ["objective", ""]) isEqualTo _objective};
    private _isIt = _g isEqualTo _group;
    if (!_goes && {!_rode} && {!_isIt} && {!(_x in _planned)}) then {continue};
    private _inf = (_y getOrDefault ["type", ""]) isEqualTo "INF";
    private _spot = _y getOrDefault ["stagePos", []];
    private _s = call {
        if (_goes && {(_y getOrDefault ["staged", false]) isEqualTo true} && {count _spot >= 2} && {(_l distance2D _spot) < 120}) exitWith {0};
        // (it does not get on: nobody waits for it)
        if (_goes && {(_y getOrDefault ["stuckCount", 0]) > 0 || {(time - (_y getOrDefault ["lastMoveTime", time])) > AIC_STUCK_TIMEOUT}}) exitWith {-1};
        if (_goes || _rode) exitWith {[_y, _dest] call AIC_fnc_arrivalTime};
        private _way = _l distance2D _dest;
        private _t = [_way, ["DRIVE", "FOOT"] select _inf] call AIC_fnc_travelTime;
        // (whether it will ride is not known yet: rather too early than too late)
        if (_inf && {!_isIt} && {_rides} && {_way > _minRide}) then {_t = _t min ([_way, "DRIVE", 0] call AIC_fnc_travelTime)};
        _t
    };
    if (_s < 0) then {continue};
    if (_isIt) then {_own = _s};
    private _pInf = [0, _p] select _inf;
    _all = _all + _p;
    _allInf = _allInf + _pInf;
    _list pushBack [_s, _p, _pInf];
} forEach _groupData;
if (_own < 0) exitWith {false};
_list sort true;

// when is enough of it there?
private _hour = 0;
private _sum = 0;
private _sumInf = 0;
{
    _x params ["_s", "_p", "_pInf"];
    _hour = _s;
    _sum = _sum + _p;
    _sumInf = _sumInf + _pInf;
    if (_sum >= AIC_ASSAULT_READY * _all && {_sumInf >= 0.5 * _allInf}) then {break};
} forEach _list;
private _first = _assault getOrDefault ["firstArrive", -1];
if (_first >= 0) then {_hour = _hour min ((_first + (_assault getOrDefault ["footLag", 0]) + AIC_ASSAULT_MAX_WAIT - time) max 0)};

private _left = _hour - _own - AIC_TOGETHER_SPARE;
if (_left <= ([AIC_WAVE_RETRY, 0] select _waits)) exitWith {[format ["%1 s to go, enough of the others are there in %2 s", round _own, round _hour]] call _fnc_go};
private _latest = if (_waits) then {_wait select 5} else {time + ((_left + AIC_TOGETHER_SLIP) min AIC_TOGETHER_MAX)};
if (time >= _latest) exitWith {[format ["the others are late, they need %1 s more", round _hour]] call _fnc_go};

if (!_waits) then {
    ["%1: group %2 (%3) sets out to '%4' later: it needs %5 s, enough of the others %6 s", [_side, groupId _group, _type, _objective, round _own, round _hour]] call AIC_fnc_log;
};
_rec set ["rideWait", [_since, time, _leader distance2D _pos, _objective, true, _latest]];
[_cmd, _group, _pos, _objective, _since] call AIC_fnc_orderAgain;
true
