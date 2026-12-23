/*
 * Name: AIC_fnc_freeVehicles
 * Description:
 *   Frees ground vehicles that are stuck (server; setting
 *   "freeStuckVehicles"; once per commander cycle, before
 *   AIC_fnc_monitorOrders). AI drivers do not see small solid things
 *   (runway lights, bollards, low walls) and stand in front of them with the
 *   engine running for good; the same order again does not help. Right
 *   beside one the engine finds no way at all, passes over the waypoint and
 *   never sets out.
 *   Stuck: an AI driver who is under way (a planned move of more than
 *   AIC_JAM_FAR m, free to move) and has not got
 *   AIC_JAM_MOVE m further for AIC_JAM_TIME s (some rock to and fro in
 *   front of it). A truck on a supply job whose driver has given up its way
 *   short of the place counts too, and the leader's vehicle of a group that
 *   AIC_fnc_monitorOrders has found stuck. Not: in combat, engaged in
 *   the last minute, with a player aboard, towed or towing, settled near its
 *   post (AIC_fnc_monitorVehiclePosts left it where it stopped), stopped
 *   behind its squad (AIC_fnc_followWatch), or waiting
 *   behind another vehicle that is under way (a column, a crossing): one
 *   that moves, or has not stood still for longer than AIC_JAM_WAIT s (two
 *   that meet nose to nose would wait for each other for good).
 *   What is done, one step per cycle:
 *     1.-2. it backs off a few metres (not with something behind it) and
 *           its driver plans the way again,
 *     3.-5. with no player within AIC_JAM_PLAYER m it is set on clear, level
 *           ground near by on the side it wants to go, farther each time (up
 *           to AIC_JAM_SHIFT m); on the road where there is none (a town),
 *     6.    after that on the nearest road within AIC_JAM_ROAD m, farther
 *           along each time.
 *           With players near by it backs off again instead.
 *   Vehicles a headless client runs are judged by their waypoint, as their
 *   driver's plan is not known here.
 *   Vehicle variable "AIC_jam" = [position, since, steps, where the first
 *   step was taken]; the steps start afresh once it is AIC_JAM_CLEAR m away
 *   from there. A contact, or a driver without a plan for a while, does not
 *   make them start afresh.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - vehicles helped
 *
 * Example:
 *   [_cmd] call AIC_fnc_freeVehicles;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
if !(([_cmd, "freeStuckVehicles"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];

// where the driver is heading ([] = nowhere)
private _fnc_aim = {
    params ["_v", "_grp", "_rec"];
    private _d = driver _v;
    if (local _d) exitWith {
        if ((stopped _d) || {!(_d checkAIFeature "MOVE")} || {!(_d checkAIFeature "PATH")}) exitWith {[]};
        // (it has arrived and holds: a MOVE ends up to its completion radius short of
        // the place, the HOLD behind it keeps the vehicle there)
        private _cur = currentWaypoint _grp;
        if (_cur < count (waypoints _grp) && {(waypointType [_grp, _cur]) isEqualTo "HOLD"}
            && {((waypointPosition [_grp, _cur]) distance2D _v) < (waypointCompletionRadius [_grp, _cur]) + AIC_JAM_FAR}) exitWith {[]};
        (expectedDestination _d) params ["_p", "_mode"];
        if (_mode in ["DoNotPlan", "DoNotPlanFormation"]) exitWith {
            // (no plan at all: only a truck on a supply job still has to go somewhere, and the
            // vehicle of a group AIC_fnc_monitorOrders has found standing short of its goal)
            private _to = _rec getOrDefault ["taskPos", []];
            private _near = (_rec getOrDefault ["errand", createHashMap]) getOrDefault ["radius", AIC_SUPPLY_REACH];
            if (count _to >= 2 && {
                if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {(_to distance2D _v) > _near + AIC_JAM_FAR} else {
                    (_rec getOrDefault ["stuckCount", 0]) > 0 && {_v isEqualTo (vehicle (leader _grp))} && {(_to distance2D _v) > AIC_JAM_POSTED}
                }
            }) then {
                [_to select 0, _to select 1, 0]
            } else {[]}
        };
        [_p select 0, _p select 1, 0]
    };
    private _i = currentWaypoint _grp;
    if (_i >= count (waypoints _grp) || {!((waypointType [_grp, _i]) in ["MOVE", "SAD", "GETOUT", "TR UNLOAD"])}) exitWith {[]};
    private _p = waypointPosition [_grp, _i];
    [_p select 0, _p select 1, 0]
};

private _helped = 0;
private _seen = [];
{
    private _rec = _y;
    if !(_rec isEqualType createHashMap) then {continue};
    private _grp = _rec getOrDefault ["group", grpNull];
    if (isNull _grp) then {continue};
    private _hit = _rec getOrDefault ["lastEngaged", -1e6];
    private _busy = behaviour (leader _grp) isEqualTo "COMBAT" || {_hit isEqualType 0 && {(time - _hit) < 60}};
    {
        private _v = objectParent _x;
        if (isNull _v || {_v in _seen}) then {continue};
        if (_x isNotEqualTo (driver _v)) then {continue};
        _seen pushBack _v;
        if (!alive _x || {isPlayer _x} || {!(_v isKindOf "LandVehicle")}) then {continue};
        // (men are climbing in: it waits for them, some way short of the pickup)
        private _loading = (_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORT"
            && {((assignedCargo _v) findIf {alive _x && {isNull objectParent _x} && {(_x distance2D _v) < AIC_PICKUP_AT_ROAD}}) >= 0};
        private _aim = if (_busy || _loading || {!canMove _v} || {(fuel _v) <= 0} || {!simulationEnabled _v}
            || {!isNull (attachedTo _v)} || {!isNull (ropeAttachedTo _v)} || {(ropeAttachedObjects _v) isNotEqualTo []}
            || {((crew _v) findIf {isPlayer _x}) >= 0} || {_v getVariable ["AIC_followHeld", false]} || {_v getVariable ["AIC_columnHeld", false]} || {!isNil {_v getVariable "AIC_mineHeld"}}
            || {(_v getVariable ["AIC_vehPosted", false]) && {(_v distance2D ((_v getVariable ["AIC_vehPost", [_v]]) select 0)) < AIC_JAM_POSTED}}) then {[]} else {[_v, _grp, _rec] call _fnc_aim};
        if (_aim isEqualTo [] || {(_aim distance2D _v) < AIC_JAM_FAR}) then {
            // a contact, or a driver without a plan for a moment: the steps taken
            // here still count, the time starts afresh
            private _old = _v getVariable ["AIC_jam", []];
            _v setVariable ["AIC_jam", if (_aim isEqualTo [] && {_old isNotEqualTo []} && {(_old select 2) > 0} && {((_old select 3) distance2D _v) < AIC_JAM_CLEAR}
                && {!(_v getVariable ["AIC_vehPosted", false])}) then {[getPosATL _v, time, _old select 2, _old select 3]} else {nil}];
            continue;
        };
        private _pos = getPosATL _v;
        private _jam = _v getVariable ["AIC_jam", []];
        if (_jam isEqualTo [] || {((_jam select 0) distance2D _pos) > AIC_JAM_MOVE}) then {
            private _near = _jam isNotEqualTo [] && {((_jam select 3) distance2D _pos) < AIC_JAM_CLEAR};
            _v setVariable ["AIC_jam", [_pos, time, if (_near) then {_jam select 2} else {0}, if (_near) then {_jam select 3} else {_pos}]];
            continue;
        };
        _jam params ["", "_since", "_step", "_first"];
        if ((time - _since) < AIC_JAM_TIME) then {continue};
        // (in the queue behind one that waits for mines to be cleared: AIC_fnc_mineHold)
        // (or behind one that waits in that queue itself)
        if (((_v nearEntities [["LandVehicle"], 80]) findIf {
            _x isNotEqualTo _v && {!isNil {_x getVariable "AIC_mineHeld"} || {(time - (_x getVariable ["AIC_mineQueue", -1e6])) < 60}}
        }) >= 0) then {
            // (two at the end of it do not keep each other there for good)
            if (((_v nearEntities [["LandVehicle"], 3 * AIC_MINE_HOLD]) findIf {!isNil {_x getVariable "AIC_mineHeld"}}) >= 0) then {_v setVariable ["AIC_mineQueue", time]};
            _v setVariable ["AIC_jam", nil];
            continue;
        };

        // behind another one that is under way: it waits, it is not stuck
        private _dir = getDir _v;
        private _len = ((boundingBoxReal _v) select 1 select 1) max 3;
        private _others = ((_v getPos [_len + 5, _dir]) nearEntities [["LandVehicle"], 7]) - [_v];
        if ((_others findIf {
            private _j = _x getVariable ["AIC_jam", []];
            alive (driver _x) && {_x getVariable ["AIC_columnHeld", false]
                || {isEngineOn _x && {(abs (speed _x)) > 3 || {_j isNotEqualTo [] && {(_j select 2) == 0} && {(time - (_j select 1)) < AIC_JAM_WAIT}}}}}
        }) >= 0) then {continue};

        private _done = "";
        private _players = ((allPlayers - entities "HeadlessClient_F") findIf {(_x distance2D _v) < AIC_JAM_PLAYER}) >= 0;
        if (_step >= 2 && {!_players}) then {
            // clear ground near by, on the side it wants to go
            private _to = _v getDir _aim;
            private _size = ((boundingBoxReal _v) select 2) * 0.4 max 4;
            private _spot = [];
            private _road = objNull;
            // (a piece of road on a bridge: height 0 is under it)
            private _fnc_bridge = {(getRoadInfo _this) param [8, false]};
            private _fnc_road = {
                // (the same piece of road again leads into the same dead end)
                private _best = AIC_JAM_ROAD;
                private _least = 10 + 15 * ((_step - 5) max 0);
                {
                    private _d = _x distance2D _v;
                    if (_d < _best && {_d > _least} && {!(_x call _fnc_bridge)} && {((getPosATL _x) nearEntities [["LandVehicle", "Man"], 10]) isEqualTo []}
                        && {((getPosATL _x) nearEntities [["Air"], AIC_HELI_ROOM]) isEqualTo []}) then {_best = _d; _road = _x};
                } forEach (_v nearRoads AIC_JAM_ROAD);
                if (!isNull _road) then {_spot = getPosATL _road; _spot set [2, 0]};
            };
            if (_step >= 5) then {call _fnc_road};
            if (_spot isEqualTo []) then {{
                private _r = _x;
                {
                    private _p = _v getPos [_r, _to + _x];
                    _p = [_p select 0, _p select 1, 0];
                    if (!surfaceIsWater _p && {(_p isFlatEmpty [_size, -1, 0.4, _size, 0, false, _v]) isNotEqualTo []}
                        && {(nearestTerrainObjects [_p, [], _size + 1, false, true]) isEqualTo []}
                        && {((_p nearRoads 20) findIf {_x call _fnc_bridge}) < 0}
                        && {(_p nearEntities [["Air"], AIC_HELI_ROOM]) isEqualTo []}
                        && {((nearestObjects [_p, [], _size + 1]) findIf {_x isNotEqualTo _v && {!(_x isKindOf "Logic")} && {(sizeOf typeOf _x) > 0}
                            && {((boundingBoxReal _x) select 1 select 2) > 0.1}}) < 0}) exitWith {_spot = _p};
                } forEach [0, 30, -30, 60, -60, 90, -90, 135, -135, 180];
                if (_spot isNotEqualTo []) exitWith {};
            } forEach ([12, 18, AIC_JAM_SHIFT] select [((_step - 2) min 2), 3])};
            if (_spot isEqualTo [] && {_step < 5}) then {call _fnc_road};
            if (_spot isEqualTo []) exitWith {};
            _v setVehiclePosition [_spot, [], 0, "NONE"];
            [_v, "setVelocity", [0, 0, 0]] call AIC_fnc_do;
            if (!isNull _road) then {
                private _next = (roadsConnectedTo _road) param [0, objNull];
                if (!isNull _next) then {[_v, "setDir", _road getDir _next] call AIC_fnc_do};
            };
            _done = format ["is set on %1 %2 m away", ["the road", "clear ground"] select (isNull _road), round (_pos distance2D _spot)];
        };
        if (_done isEqualTo "") then {
            private _behind = _v getPos [_len + 4, _dir + 180];
            if (((_behind nearEntities [["LandVehicle", "Man", "Air"], 5]) - (crew _v) - [_v]) isEqualTo []) then {
                [_v] spawn {
                    params ["_v"];
                    for "_i" from 1 to 8 do {
                        if (!alive _v) exitWith {};
                        [_v, "setVelocity", ((vectorDir _v) vectorMultiply -3) vectorAdd [0, 0, 0.2]] call AIC_fnc_do;
                        sleep 0.25;
                    };
                };
                _done = "backs off";
            };
        };
        // the way is planned again from there (a waypoint passed over on the
        // spot: back to it, the one after it only holds)
        private _i = currentWaypoint _grp;
        if (_v isEqualTo (vehicle (leader _grp)) && {_i < count (waypoints _grp)}) then {
            if (_i > 0 && {(waypointType [_grp, _i]) isEqualTo "HOLD"} && {(waypointType [_grp, _i - 1]) isEqualTo "MOVE"}
                && {((waypointPosition [_grp, _i - 1]) distance2D _v) > AIC_JAM_FAR}) then {_i = _i - 1};
            [_grp, "setCurrentWaypoint", [_grp, _i]] call AIC_fnc_do;
        } else {
            [_v, "doMove", _aim] call AIC_fnc_do;
        };
        // (measured from here on; the last step again after three pauses)
        _v setVariable ["AIC_jam", [getPosATL _v, [time, time + 3 * AIC_JAM_TIME] select (_step >= 5), _step + 1, _first]];
        if (_done isNotEqualTo "") then {
            _helped = _helped + 1;
            ["%1: %2 of group %3 is stuck at %4, it %5", [_side, typeOf _v, groupId _grp, _pos apply {round _x}, _done]] call AIC_fnc_log;
        };
    } forEach (units _grp);
} forEach (_cmd getOrDefault ["groupData", createHashMap]);

_helped
