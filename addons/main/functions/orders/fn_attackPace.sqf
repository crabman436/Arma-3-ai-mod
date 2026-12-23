/*
 * Name: AIC_fnc_attackPace
 * Description:
 *   The pace of an infantry squad on ATTACK, REINFORCE or SUPPORT (setting
 *   "steadyAssaults"; spawned by AIC_fnc_issueOrder, one per order). In
 *   COMBAT the men lie down, take cover and move one at a time: that saves
 *   lives when there is an enemy (measured against four men in position:
 *   squads that ran on 20 s after the last shot lost more than three times as
 *   many), but they do it just the same with nobody there, and then stand in
 *   an empty town for minutes. So the squad's waypoints ask for AWARE, and
 *   every AIC_PACE_PERIOD s:
 *     - on its way in (a SAD waypoint, or all of them done: it stands in the
 *       place and nobody has given it a new order yet) it goes into COMBAT, RED when
 *         "shot at"  somebody has shot at it in the last AIC_PACE_CALM s
 *                    (records "lastHit" and "lastPassed"; one gun that
 *                    fires once a minute keeps it there, until the assault's
 *                    own time limits end it),
 *         "known"    an enemy on the ground was seen in the last
 *                    AIC_PACE_FRESH s within AIC_PACE_NEAR m of it or of its
 *                    waypoint (commander key "knownEnemies"),
 *         "place"    it comes within AIC_PACE_EDGE m of an objective the enemy
 *                    owns: the first burst comes from there. Only for
 *                    AIC_PACE_GUESS s after it got there (record "paceGuess";
 *                    for all orders to the same objective together): with
 *                    nobody met by then it is a guess that keeps squads
 *                    standing in an empty town. A squad that did meet somebody
 *                    and was thrown back out of the place is as careful again
 *                    the next time;
 *     - it is AWARE, YELLOW again when none of that is true any more, it has
 *       been in COMBAT for AIC_PACE_CALM s and its leader has seen nobody for
 *       as long.
 *   What this does not mend: after a contact the engine's leader often keeps
 *   himself and his men on the attack after an enemy who is gone
 *   (currentCommand "ATTACK"), and such a squad hardly comes nearer to its
 *   goal, AWARE or not. Six ways to call the men back were measured,
 *   enableAttack among them; none helped.
 *   The engine also puts it into COMBAT by itself when it sees somebody
 *   ("sight"). A squad that fires in support or covers another one is left
 *   alone (record "overwatch", group variable "AIC_suppress"). Ends with the
 *   order, or when the squad is no longer the commander's (a player leads it,
 *   the mission has taken it), and logs how often the squad changed, and why.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - infantry squad
 *   2: HASHMAP - its group record
 *   3: NUMBER  - (optional) order token of the order it belongs to (group
 *                variable "AIC_orderToken"), default the current one. Two
 *                orders in one frame would both take the second one's
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, _record, _group getVariable ["AIC_orderToken", 0]] spawn AIC_fnc_attackPace;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]],
    ["_token", -1, [0]]
];

if (!isServer || {isNull _group} || {count _rec == 0}) exitWith {};

if (_token < 0) then {_token = _group getVariable ["AIC_orderToken", 0]};
private _side = side _group;
private _start = time;
private _name = groupId _group;
private _was = [];
private _since = time;
private _changes = [];
private _fnc_on = {
    !isNull _group && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {(_rec getOrDefault ["task", ""]) in ["ATTACK", "REINFORCE", "SUPPORT"]}
    // (AIC_fnc_registerGroups looks once a cycle: a player may lead it before that)
    && {(hashValue _group) in (_cmd getOrDefault ["groupData", createHashMap])} && {!isPlayer (leader _group)}
    && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}
    && {((units _group) findIf {alive _x}) >= 0}
};
// at (or in) the place it attacks, and that is the enemy's
private _fnc_edge = {
    private _obj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    private _at = _obj getOrDefault ["pos", []];
    count _at >= 2 && {_owner in [west, east, independent]} && {(_side getFriend _owner) < AIC_HOSTILE_FRIEND}
        && {(_at distance2D (leader _group)) <= (_obj getOrDefault ["radius", 0]) + AIC_PACE_EDGE}
};
// one look (in one piece: an order that arrives in between would be overwritten)
private _fnc_look = {
    if !(call _fnc_on) exitWith {};
    private _i = currentWaypoint _group;
    private _done = _i >= count (waypoints _group);
    if ((!_done && {(waypointBehaviour [_group, _i]) isNotEqualTo "AWARE"})
        || {(_rec getOrDefault ["overwatch", false]) isEqualTo true}
        || {(_group getVariable ["AIC_suppress", []]) isNotEqualTo []}) exitWith {};
    private _l = leader _group;
    private _fights = (behaviour _l) isEqualTo "COMBAT";
    private _in = _done || {(waypointType [_group, _i]) isEqualTo "SAD"};
    // (what it is in at the first look is no change)
    if (_was isEqualTo []) then {_was = _fights};
    if (_fights isNotEqualTo _was) then {
        _was = _fights;
        _since = time;
        _changes pushBack (["calm", "sight"] select _fights);
    };
    // [objective, when it got there, somebody met there]
    private _edge = call _fnc_edge;
    private _guess = _rec getOrDefault ["paceGuess", ["", -1e6, false]];
    private _same = (_guess select 0) isEqualTo (_rec getOrDefault ["objective", ""]);
    if (_edge && {_in} && {!_same || {(time - (_guess select 1)) > AIC_PACE_AGAIN}}) then {
        _guess = [_rec getOrDefault ["objective", ""], time, false];
        _rec set ["paceGuess", _guess];
    };
    if (!_edge && {_same} && {_guess select 2}) then {_rec deleteAt "paceGuess"};
    if (!_fights && {!_in}) exitWith {};

    private _goal = if (_done) then {getPosATL _l} else {waypointPosition [_group, _i]};
    private _why = switch (true) do {
        case ((time - ((_rec getOrDefault ["lastHit", -1e6]) max (_rec getOrDefault ["lastPassed", -1e6]))) < AIC_PACE_CALM): {"shot at"};
        case (((_cmd getOrDefault ["knownEnemies", []]) findIf {
            _x isEqualType createHashMap && {(time - (_x getOrDefault ["lastSeen", -1e6])) < AIC_PACE_FRESH}
            && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}
            && {private _p = _x getOrDefault ["pos", []]; count _p >= 2 && {(_p distance2D _l) < AIC_PACE_NEAR || {(_p distance2D _goal) < AIC_PACE_NEAR}}}
        }) >= 0): {"known"};
        case (_in && {_edge} && {(time - (_guess select 1)) < AIC_PACE_GUESS}): {"place"};
        default {""};
    };
    if (_why isNotEqualTo "") exitWith {
        if (!_in) exitWith {};
        if (_edge && {_why isNotEqualTo "place"}) then {_guess set [2, true]};
        if (!_fights) then {
            [_group, "setBehaviourStrong", "COMBAT"] call AIC_fnc_do;
            _was = true;
            _since = time;
            _changes pushBack _why;
        };
        if ((combatMode _group) isNotEqualTo "RED") then {
            [_group, "setCombatMode", "RED"] call AIC_fnc_do;
        };
    };
    // (what a leader on a headless client sees comes with its report)
    private _fnc_sees = {
        private _rows = if (local _group) then {[_l, _side, AIC_PACE_NEAR] call AIC_fnc_hostileTargets} else {
            ((([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0) select {((_x select 0) distance2D _l) < AIC_PACE_NEAR}
        };
        (_rows findIf {(time - (_x select 6)) < AIC_PACE_CALM}) >= 0
    };
    if (_fights && {(time - _since) >= AIC_PACE_CALM} && {!(call _fnc_sees)}) then {
        [_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        _was = false;
        _since = time;
        _changes pushBack "calm";
    };
};

while {sleep AIC_PACE_PERIOD; call _fnc_on} do {
    isNil {call _fnc_look; true};
};
if (_changes isNotEqualTo []) then {
    ["%1: pace of %2: %3 changes in %4 s (%5)", [_side, _name, count _changes, round (time - _start), _changes joinString ", "]] call AIC_fnc_log;
};
