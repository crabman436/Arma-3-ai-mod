/*
 * Name: AIC_fnc_crewWatch
 * Description:
 *   The crew of a group's vehicles outside for a while (spawned by
 *   AIC_fnc_baseLife and AIC_fnc_repairStart; group variable "AIC_life" is
 *   its script). They get out (AIC_fnc_crewOut) and
 *     - rest: walk to the free side of their vehicle and sit down together;
 *     - work (with a damaged vehicle): kneel beside it and work until it is
 *       repaired.
 *   Back in (AIC_fnc_crewBack): when the time is over or the work is done,
 *   and running when the group or its place meets the enemy or a new order
 *   comes. Whoever is not in his seat AIC_CREW_IN s later (more when he has
 *   further to go) is put there. A parked vehicle is held again afterwards.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the crew's group
 *   2: ARRAY   - its vehicles
 *   3: NUMBER  - how long at most, s
 *   4: NUMBER  - the group's order token when it was spawned
 *   5: OBJECT  - (optional) the vehicle they work on, default objNull (they rest)
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _group, [_tank], AIC_LIFE_SHIFT, _group getVariable ["AIC_orderToken", 0]] spawn AIC_fnc_crewWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_vehs", [], [[]]], ["_time", AIC_LIFE_SHIFT, [0]], ["_token", 0, [0]], ["_work", objNull, [objNull]]];

if (!isServer || {isNull _group}) exitWith {};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _obj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
private _rest = isNull _work;
private _start = time;
private _fnc_same = {!isNull _group && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}};
private _fnc_alarm = {
    (behaviour (leader _group)) isEqualTo "COMBAT"
    || {((_rec getOrDefault ["lastEngaged", -1e6]) max (_obj getOrDefault ["alarmTime", -1e6]) max (_obj getOrDefault ["alertTime", -1e6])) > _start}
};

// (a truck that has just come rolls to a stop first)
waitUntil {sleep 0.5; (_vehs findIf {alive _x && {(abs (speed _x)) > 1}}) < 0 || {(time - _start) > 15}};

// each man: himself, his place, what he faces, 0 gets out / 1 walks / 2 there, until when
private _men = [];
isNil {
    if (!(call _fnc_same) || {call _fnc_alarm}) exitWith {};
    {
        private _v = _x;
        private _out = [_group, _v, !_rest] call AIC_fnc_crewOut;
        if (_out isEqualTo []) then {continue};
        private _at = if (_rest) then {_v} else {_work};
        (boundingBoxReal [_at, "Geometry"]) params ["_lo", "_hi"];
        private _half = ((_hi select 0) - (_lo select 0)) / 2;
        private _long = ((_hi select 1) - (_lo select 1)) / 2;
        // the free side of it
        private _side = 1;
        private _least = 1e9;
        {
            private _p = _at modelToWorld [_x * (_half + 2.2), 0, 0];
            _p set [2, 0];
            private _in = count (nearestTerrainObjects [_p, [], 2.5, false, true])
                + count ((nearestObjects [_p, ["CAManBase", "LandVehicle", "Static", "Thing"], 3]) - _out - [_at, _v])
                + (if (isOnRoad _p) then {2} else {0}) + (if (surfaceIsWater _p) then {20} else {0});
            if (_in < _least) then {_least = _in; _side = _x};
        } forEach [1, -1];
        private _n = count _out;
        {
            private _p = [];
            private _face = getPosATL _at;
            if (_rest) then {
                private _c = _at modelToWorld [_side * (_half + 2.2), 0, 0];
                _c set [2, 0];
                _p = if (_n == 1) then {_c} else {_face = _c; _c getPos [0.9, _forEachIndex * 360 / _n]};
            } else {
                // its own crew at the front, the men of the truck at the back
                private _along = _long * ([-0.5, 0.45] select (_v isEqualTo _at)) - 1.2 * _forEachIndex;
                _p = _at modelToWorld [_side * (_half + 0.7), _along, 0];
                _face = _at modelToWorld [0, _along, 0];
            };
            _p set [2, 0];
            _men pushBack [_x, _p, _face, 0, time + 12];
        } forEach _out;
    } forEach _vehs;
};

private _on = _men isNotEqualTo [];
while {_on} do {
    sleep 1;
    {
        _x params ["_man", "_p", "_face", "_state", "_until"];
        if (!alive _man) then {continue};
        switch (_state) do {
            case 0: {
                if (isNull objectParent _man) then {
                    [_man, "doMove", _p] call AIC_fnc_do;
                    _x set [3, 1];
                    _x set [4, time + 30 + (_man distance2D _p)];
                } else {
                    if (time > _until) then {
                        [_man, "moveOut"] call AIC_fnc_do;
                        _x set [4, time + 12];
                    };
                };
            };
            case 1: {
                if ((_man distance2D _p) > 1.3 && {time < _until}) exitWith {};
                [_man, "doStop"] call AIC_fnc_do;
                [_man, "setDir", _man getDir _face] call AIC_fnc_do;
                [_man, "playActionNow", ["medicStart", "SitDown"] select _rest] call AIC_fnc_do;
                _x set [3, 2];
                _x set [4, time + 5];
            };
            default {
                // (the movement of the hands ends by itself now and then)
                if (!_rest && {time > _until} && {!("medic" in (toLowerANSI (animationState _man)))}) then {
                    [_man, "playActionNow", "medicStart"] call AIC_fnc_do;
                    _x set [4, time + 5];
                };
            };
        };
    } forEach _men;
    _on = call _fnc_same && {(time - _start) < _time} && {!(call _fnc_alarm)}
        && {(_men findIf {alive (_x select 0)}) >= 0}
        && {(_vehs findIf {!alive _x || {!isNil {_x getVariable "AIC_restCall"}}}) < 0}
        && {if (_rest) then {
            (_rec getOrDefault ["inPark", false]) isEqualTo true && {(_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"}
        } else {
            alive _work && {(damage _work) > 0.02 || {!canMove _work}}
        }};
};

// --- back in
private _alarm = _men isNotEqualTo [] && {!isNull _group} && {call _fnc_alarm};
if (!_rest) then {
    {if ((_x select 3) == 2 && {alive (_x select 0)}) then {[_x select 0, "playActionNow", "medicStop"] call AIC_fnc_do}} forEach _men;
};
private _far = 0;
{
    private _man = _x select 0;
    private _v = _man getVariable ["AIC_rest", objNull];
    if (!isNull _v) then {_far = _far max (_man distance2D _v)};
} forEach _men;
private _t = time;
private _left = 0;
isNil {_left = [_group] call AIC_fnc_crewBack};
if (_alarm) then {["%1: alarm, the crews of %2 man their vehicles", [_cmd getOrDefault ["side", sideUnknown], groupId _group]] call AIC_fnc_log};
while {_left > 0 && {(time - _t) < AIC_CREW_IN + _far}} do {
    sleep 1;
    isNil {_left = [_group] call AIC_fnc_crewBack};
};
isNil {
    if (_left > 0) then {[_group, true] call AIC_fnc_crewBack};
    // whoever has left the group meanwhile only gets his pace back
    {
        private _man = _x select 0;
        if (!alive _man || {isNull (_man getVariable ["AIC_rest", objNull])}) then {continue};
        _man setVariable ["AIC_rest", nil];
        [_man, "batch", [["setCombatBehaviour", "AWARE"], ["forceWalk", false], ["allowGetIn", true]]] call AIC_fnc_do;
    } forEach _men;
    {
        if (isNull _x) then {continue};
        _x setVariable ["AIC_restCrew", nil];
        _x setVariable ["AIC_restCall", nil];
        // (whoever went down on his way back is no longer in the group, so AIC_fnc_crewBack did not come to his vehicle
        // again: it would stand for good, whoever drives it next)
        if (_x getVariable ["AIC_restHeld", false]) then {
            _x setVariable ["AIC_restHeld", nil];
            if (alive _x && {isNil {_x getVariable "AIC_mineHeld"}} && {!(_x getVariable ["AIC_vehHeld", false])} && {!(_x getVariable ["AIC_followHeld", false])} && {!(_x getVariable ["AIC_columnHeld", false])}) then {
                [_x, "forceSpeed", -1] call AIC_fnc_do;
            };
        };
        // back in its parking place it is held as before
        if (alive _x && {_x getVariable ["AIC_vehHeld", false]} && {call _fnc_same}) then {
            [_x, _group] call AIC_fnc_holdVehicle;
        } else {
            private _aboard = (crew _x) select {alive _x && {(group _x) isEqualTo _group} && {!isPlayer _x}};
            if (_aboard isEqualTo []) then {continue};
            private _post = _x getVariable ["AIC_vehPost", []];
            if (_post isEqualTo [] || {_x getVariable ["AIC_vehPosted", false]} || {(leader _group) in _aboard}) then {
                [_aboard, "doFollow", leader _group] call AIC_fnc_do;
            } else {
                // (a new order has given it a post of its own: AIC_fnc_orderDefend could not send it off without a driver)
                [_aboard, "doStop"] call AIC_fnc_do;
                [_x, "doMove", _post select 0] call AIC_fnc_do;
            };
        };
    } forEach _vehs;
    if (isNull _group) exitWith {};
    // its way goes on (a crew that worked on its own vehicle)
    if (!_rest && {_men isNotEqualTo []} && {call _fnc_same} && {(currentWaypoint _group) < count (waypoints _group)}) then {
        [_group, "setCurrentWaypoint", [_group, currentWaypoint _group]] call AIC_fnc_do;
    };
    _rec set ["lifeTime", time];
    _group setVariable ["AIC_life", nil];
};
