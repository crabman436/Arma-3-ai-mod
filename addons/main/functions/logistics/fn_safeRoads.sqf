/*
 * Name: AIC_fnc_safeRoads
 * Description:
 *   Leads a vehicle round the places the enemy holds on its way (server;
 *   setting "safeRoads"). Called right after a longer drive was ordered: rides
 *   (AIC_fnc_orderTransport), vehicles on their way to an attack or a place
 *   to defend and home (AIC_fnc_issueOrder), trucks on an errand or with
 *   supplies (AIC_fnc_errandStart, AIC_fnc_supplyCycle).
 *   Nothing happens when no such place may lie on the road
 *   (AIC_fnc_roadDangers). Else the drive goes on a list (commander key
 *   "roadsAsked"), and one script per commander ("roadsJob") asks
 *   AIC_fnc_safeRoute about one after the other; vehicles that start and end
 *   within AIC_ROAD_SAME m of each other, a column, share the answer. They set
 *   out meanwhile; one more than AIC_ROAD_LATE m on its way when the answer
 *   comes asks again from there, twice at most. Called again for the same
 *   order (a ride with a new destination, AIC_fnc_helpCycle) it forgets the
 *   way to the old one.
 *     VIA    - it drives past that point: a waypoint before the goal (record
 *              key "roadVia": [order token, [position]]; an errand's "via")
 *     DIRECT - it drives as it would have
 *     NONE   - every road leads past the enemy: a squad gets off before the
 *              place when it has no more than AIC_ROAD_WALK m to go from there
 *              and has come AIC_ROAD_LEAST m, and walks the rest (record
 *              "roadWalk": [where it gets off, position and objective of its
 *              order, time]: AIC_fnc_issueOrder gives it no new ride there);
 *              everybody else drives on
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the vehicle group, its order already given
 *   2: ARRAY   - where it is going
 *   3: ARRAY   - (optional) where the way starts, default where it is
 *   4: STRING  - (optional) record key with the index of the waypoint at the
 *                goal ("wpUnload", "supplyWp"), default "": the point goes
 *                before the waypoint it is driving to
 *
 * Returns:
 *   BOOL - the road is being looked at
 *
 * Example:
 *   [_cmd, _tGroup, _dropPos, _pickupPos, "wpUnload"] call AIC_fnc_safeRoads;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_goal", [], [[]]], ["_from", [], [[]]], ["_key", "", [""]]];

if (!isServer || {count _cmd == 0} || {isNull _group} || {count _goal < 2}) exitWith {false};
if !(([_cmd, "safeRoads"] call AIC_fnc_getSetting) isEqualTo true) exitWith {false};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
// (a crew that still has to run back to its vehicle counts as aboard: AIC_fnc_crewBack)
private _veh = [leader _group] call AIC_fnc_vehicleOf;
private _driver = [_veh] call AIC_fnc_driverOf;
if (count _rec == 0 || {isNull _veh} || {!(_veh isKindOf "LandVehicle")} || {_veh isKindOf "StaticWeapon"} || {!canMove _veh}
    || {(group _driver) isNotEqualTo _group} || {isPlayer _driver}) exitWith {false};
if (count _from < 2) then {_from = getPosATL _veh};
// (another goal now: what was asked about the old one is void, and so is the way
// round to it; a ride still at the pickup has that point ahead of it)
{if ((_x get "group") isEqualTo _group) then {_x set ["group", grpNull]}} forEach (_cmd getOrDefault ["roadsAsked", []]);
if (((_rec getOrDefault ["roadVia", []]) param [0, -1]) isEqualTo (_group getVariable ["AIC_orderToken", 0])) then {
    private _i = if (_key isEqualTo "") then {-1} else {(_rec getOrDefault [_key, 0]) - 1};
    if (_i >= 0 && {_i < count (waypoints _group)}) then {[_group, _i] setWaypointPosition [_from, 0]};
};
_rec deleteAt "roadVia";
if ((_from distance2D _goal) < AIC_ROAD_LEAST || {([_cmd, _from, _goal] call AIC_fnc_roadDangers) isEqualTo []}) exitWith {false};

private _drive = createHashMapFromArray [
    ["group", _group], ["rec", _rec], ["veh", _veh], ["from", +_from], ["goal", +_goal], ["key", _key],
    ["token", _group getVariable ["AIC_orderToken", 0]], ["again", 0], ["answered", false]
];
private _script = {
    params ["_cmd"];
    private _side = _cmd getOrDefault ["side", sideUnknown];
    // the same order as when it asked, and nobody has led it round already
    private _fnc_on = {
        params ["_d"];
        private _g = _d get "group";
        private _veh = _d get "veh";
        if (isNull _g || {!alive _veh} || {!canMove _veh} || {(group ([_veh] call AIC_fnc_driverOf)) isNotEqualTo _g}) exitWith {false};
        private _rec = _d get "rec";
        private _key = _d get "key";
        private _token = _g getVariable ["AIC_orderToken", 0];
        private _i = if (_key isEqualTo "") then {0} else {_rec getOrDefault [_key, -1]};
        _token isEqualTo (_d get "token") && {((_rec getOrDefault ["roadVia", []]) param [0, -1]) isNotEqualTo _token}
        && {_i isEqualType 0} && {_i >= 0} && {_i < count (waypoints _g)}
    };
    // a ride whose squad is still getting on
    private _fnc_waits = {
        params ["_d"];
        (_d get "key") isEqualTo "wpUnload" && {(currentWaypoint (_d get "group")) <= ((_d get "rec") getOrDefault ["wpLoad", -1])}
    };
    // the records of the squads it carries
    private _fnc_cargo = {
        params ["_d"];
        if ((_d get "key") isNotEqualTo "wpUnload") exitWith {[]};
        private _groupData = _cmd getOrDefault ["groupData", createHashMap];
        private _rec = _d get "rec";
        (([_rec getOrDefault ["transport", grpNull]] + (_rec getOrDefault ["riders", []])) select {_x isEqualType grpNull && {!isNull _x} && {(hashValue _x) in _groupData}}) apply {_groupData get (hashValue _x)}
    };
    // the point an attack's group goes through to keep apart from the others (AIC_fnc_orderAssault), -1 none
    private _fnc_between = {
        params ["_d"];
        private _g = _d get "group";
        private _i = (currentWaypoint _g) max 0;
        if ((_d get "key") isEqualTo "" && {((_d get "rec") getOrDefault ["staged", false]) isEqualTo true} && {_i < count (waypoints _g)}
            && {((waypointPosition [_g, _i]) distance2D (_d get "goal")) > AIC_ROAD_SAME}) then {_i} else {-1}
    };
    private _fnc_round = {
        params ["_d", "_via", "_m"];
        private _g = _d get "group";
        private _rec = _d get "rec";
        private _key = _d get "key";
        private _i = [_d] call _fnc_between;
        if (_i >= 0) then {
            [_g, _i] setWaypointPosition [_via, 0];
            [_g, _i] setWaypointCompletionRadius AIC_ROAD_POINT;
        } else {
            _i = if (_key isEqualTo "") then {(currentWaypoint _g) max 0} else {_rec get _key};
            private _wait = [_d] call _fnc_waits;
            private _w = _g addWaypoint [_via, 0, _i];
            _w setWaypointType "MOVE";
            _w setWaypointCompletionRadius AIC_ROAD_POINT;
            if (_key isNotEqualTo "") then {_rec set [_key, _i + 1]};
            if (!_wait) then {[_g, "setCurrentWaypoint", [_g, _i]] call AIC_fnc_do};
        };
        _rec set ["roadVia", [_d get "token", [_via]]];
        // (a longer way takes longer)
        {_x set ["rideLimit", (_x getOrDefault ["rideLimit", AIC_RIDE_TIMEOUT]) max (round (2 * _m / 8 + 240))]} forEach ([_d] call _fnc_cargo);
        private _errand = _rec getOrDefault ["errand", createHashMap];
        if (count _errand > 0) then {
            _errand set ["via", [_via]];
            _errand set ["extra", (_errand getOrDefault ["extra", 0]) max (_m / 8 - AIC_CONVOY_TIMEOUT * 0.6)];
        };
    };
    // the squad gets off there: true when it does
    private _fnc_stop = {
        params ["_d", "_stop"];
        private _g = _d get "group";
        private _rec = _d get "rec";
        private _from = _d get "from";
        private _out = _stop distance2D _from;
        if ((_d get "key") isNotEqualTo "wpUnload" || {_out < AIC_ROAD_LEAST} || {(_stop distance2D (_d get "goal")) > AIC_ROAD_WALK}
            || {!([_d] call _fnc_waits) && {((_d get "veh") distance2D _from) > _out - 200}}) exitWith {false};
        [_g, _rec get "wpUnload"] setWaypointPosition [_stop, 0];
        {_rec set [_x, +_stop]} forEach ["dropPos", "taskPos"];
        {
            _x set ["dropPos", +_stop];
            private _final = _x getOrDefault ["final", createHashMap];
            _x set ["roadWalk", [+_stop, +(_final getOrDefault ["pos", _d get "goal"]), _final getOrDefault ["objective", ""], time]];
        } forEach ([_d] call _fnc_cargo);
        {
            {if ((_x get "group") isEqualTo _g) then {_x set ["goal", +_stop]}} forEach (_x get "members");
        } forEach (_cmd getOrDefault ["columns", []]);
        true
    };

    private _with = [];
    // the next question: the drives it is about
    private _fnc_next = {
        private _asked = (_cmd getOrDefault ["roadsAsked", []]) select {[_x] call _fnc_on};
        _cmd set ["roadsAsked", _asked];
        if (_asked isEqualTo []) exitWith {_with = []; _cmd set ["roadsJob", scriptNull]};
        private _first = _asked select 0;
        _with = _asked select {((_x get "from") distance2D (_first get "from")) < AIC_ROAD_SAME && {((_x get "goal") distance2D (_first get "goal")) < AIC_ROAD_SAME}};
    };
    private _dangers = [];
    private _answer = ["WAIT", [], 0];
    private _fnc_apply = {
        _answer params ["_state", "_points", "_m"];
        private _round = [];
        private _off = [];
        private _on = [];
        {
            private _d = _x;
            _d set ["answered", true];
            if !([_d] call _fnc_on) then {continue};
            if (!([_d] call _fnc_waits) && {((_d get "veh") distance2D (_d get "from")) > AIC_ROAD_LATE}) then {
                private _n = (_d get "again") + 1;
                _d set ["again", _n];
                _d set ["from", getPosATL (_d get "veh")];
                _d set ["answered", _n > 2 || {((_d get "from") distance2D (_d get "goal")) < AIC_ROAD_LEAST}];
                continue;
            };
            private _name = groupId (_d get "group");
            if (_state isEqualTo "VIA") then {[_d, _points select 0, _m] call _fnc_round; _round pushBack _name; continue};
            // (that point may lie in front of one of these places)
            private _i = [_d] call _fnc_between;
            if (_i >= 0) then {
                private _p = waypointPosition [_d get "group", _i];
                if ((_dangers findIf {(_p distance2D (_x select 0)) < (_x select 1)}) >= 0) then {[_d get "group", _i] setWaypointPosition [_d get "goal", 0]};
            };
            if (_state isEqualTo "NONE") then {
                ([_on, _off] select (_points isNotEqualTo [] && {[_d, _points select 0] call _fnc_stop})) pushBack _name;
            };
        } forEach _with;
        _cmd set ["roadsAsked", (_cmd getOrDefault ["roadsAsked", []]) select {!(_x get "answered")}];
        private _places = ((_cmd getOrDefault ["objectives", []]) select {private _p = _x getOrDefault ["pos", []]; (_dangers findIf {(_x select 0) isEqualTo _p}) >= 0}) apply {_x getOrDefault ["name", _x get "id"]};
        if (_round isNotEqualTo []) then {["%1: %2 round the enemy (%3) by way of %4, %5 m", [_side, _round, _places, mapGridPosition (_points select 0), round _m]] call AIC_fnc_log};
        if (_off isNotEqualTo []) then {["%1: every road leads past the enemy (%2): the squads of %3 get off before it at %4", [_side, _places, _off, mapGridPosition (_points select 0)]] call AIC_fnc_log};
        if (_on isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 on all the same", [_side, _places, _on]] call AIC_fnc_log};
    };

    while {(_cmd getOrDefault ["enabled", true]) isEqualTo true} do {
        // (in one piece: an order that arrives in between would be overwritten)
        isNil {call _fnc_next};
        if (_with isEqualTo []) exitWith {};
        private _first = _with select 0;
        _dangers = [_cmd, _first get "from", _first get "goal"] call AIC_fnc_roadDangers;
        _answer = [["WAIT", [], 0], ["DIRECT", [], 0]] select (_dangers isEqualTo []);
        private _until = time + AIC_ROAD_WAIT;
        while {(_answer select 0) isEqualTo "WAIT" && {time < _until}} do {
            _answer = [_cmd, _first get "from", _first get "goal", _dangers] call AIC_fnc_safeRoute;
            if ((_answer select 0) isEqualTo "WAIT") then {sleep 0.5};
        };
        isNil {call _fnc_apply};
        sleep 0.1;
    };
};
isNil {
    (_cmd getOrDefault ["roadsAsked", [], true]) pushBack _drive;
    if (scriptDone (_cmd getOrDefault ["roadsJob", scriptNull])) then {_cmd set ["roadsJob", [_cmd] spawn _script]};
};
true
