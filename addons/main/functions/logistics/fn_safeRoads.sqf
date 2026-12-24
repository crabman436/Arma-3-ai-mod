/*
 * Name: AIC_fnc_safeRoads
 * Description:
 *   Leads a vehicle round the places the enemy holds on its way (server;
 *   setting "safeRoads"). Called right after a longer drive was ordered: rides
 *   (AIC_fnc_orderTransport), vehicles on their way to an attack or a place
 *   to defend and home (AIC_fnc_issueOrder), trucks on an errand or with
 *   supplies (AIC_fnc_errandStart, AIC_fnc_supplyCycle), towers there and back
 *   (AIC_fnc_towCycle), vehicles on their way to a supply point
 *   (AIC_fnc_resupplyCycle).
 *   Nothing happens when no such place may lie on the road
 *   (AIC_fnc_roadDangers); the way round keeps clear of all the others he
 *   holds as well. Else the drive goes on a list (commander key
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
 *              and has come AIC_ROAD_LEAST m, and walks the rest; with setting
 *              "safeWaiting" farther back on that road, where the enemy does not
 *              see it or not reach it (AIC_fnc_getOffSpot) (record
 *              "roadWalk": [where it gets off, position and objective of its
 *              order, time]: AIC_fnc_issueOrder gives it no new ride there).
 *              A tank, APC or gun car on its way to an attack (setting
 *              "shutRoads"; launchers reach 600 m, and alone on that road it is
 *              lost) assembles where the road is still safe, when that is near
 *              the target: off the road, hidden from the target if there is such
 *              a place, each at one of its own (assault "roadSpots"), and goes
 *              in from that side (record "roadSide": [assault key, direction]).
 *              Too far away for that, it gives the order back: the commander
 *              sends something else and has the vehicle for another job, such
 *              as the place in the way (record "roadShut", AIC_fnc_roadShut).
 *              A job that can wait does (setting "safeWaiting"): a truck gives its
 *              errand up and is not sent there again for a while
 *              (AIC_fnc_roadClosed), unless a man would die; a vehicle on its
 *              way home or to a place that nobody attacks stays where it stood
 *              until the road is open (AIC_fnc_roadHolds), an armed one on its
 *              way home is free for other jobs there. Not with others aboard.
 *              Everybody else drives on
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
        // (so has a supply truck: AIC_fnc_supplyCycle)
        if (_key isEqualTo "supplyWp" && {count _errand == 0}) then {_rec set ["supplyExtra", (_m / 8 - AIC_SUPPLY_TIMEOUT * 0.6) max 0]};
        // (and a vehicle that goes to a supply point: AIC_fnc_resupplyCycle)
        if ((_rec getOrDefault ["task", ""]) isEqualTo "RESUPPLY" && {"resupply" in _rec}) then {(_rec get "resupply") set ["extra", (_m / 8 - AIC_RESUPPLY_TIMEOUT * 0.6) max 0]};
    };
    // the squad gets off there: true when it does
    private _stops = [];
    private _noWay = [];
    private _fnc_stop = {
        params ["_d", "_way"];
        private _stop = _way select 0;
        private _g = _d get "group";
        private _rec = _d get "rec";
        private _from = _d get "from";
        private _out = _stop distance2D _from;
        if ((_d get "key") isNotEqualTo "wpUnload" || {_out < AIC_ROAD_LEAST} || {(_stop distance2D (_d get "goal")) > AIC_ROAD_WALK}
            || {!([_d] call _fnc_waits) && {((_d get "veh") distance2D _from) > _out - 200}}) exitWith {false};
        // (that point lies in the open 300 m from the edge of the place, where machine guns reach the truck)
        if (([_cmd, "safeWaiting"] call AIC_fnc_getSetting) isEqualTo true) then {
            // (only where it still has to come to. And the squad is to get to the town as well: AIC_ROAD_AFOOT m to its
            // edge at most, or AIC_ROAD_MORE m more than from that point when the town lies behind others)
            private _past = if ([_d] call _fnc_waits) then {0} else {((_d get "veh") distance2D _from) + 200};
            private _final = (([_d] call _fnc_cargo) param [0, createHashMap]) getOrDefault ["final", createHashMap];
            private _to = _final getOrDefault ["pos", _d get "goal"];
            private _id = _final getOrDefault ["objective", ""];
            private _r = ([_cmd, _id] call AIC_fnc_getObjective) getOrDefault ["radius", 0];
            // (the way on foot as the squad will ask for it itself, AIC_fnc_walkRound: to its assembly area, and then the
            // target is a place in the way like the others)
            private _walk = [];
            if (([_cmd, "walkRound"] call AIC_fnc_getSetting) isEqualTo true) then {
                private _stage = if ((_final getOrDefault ["task", ""]) isEqualTo "ATTACK") then {
                    ((_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap]) getOrDefault ["stage", []]
                } else {[]};
                private _all = _stage isNotEqualTo [] && {([_cmd, "safeAssembly"] call AIC_fnc_getSetting) isEqualTo true};
                _walk = [[_stage, _d get "goal"] select (_stage isEqualTo []), "", [[_cmd, AIC_FOOT_OFF, [_id, ""] select _all] call AIC_fnc_enemyPlaces]];
            };
            // (where the rides of earlier answers set theirs down, too: the same road gives the same spot)
            private _taken = _stops + (((_cmd getOrDefault ["drops", []]) select {(time - (_x select 1)) < AIC_DROP_MEMORY && {(_x select 2) isNotEqualTo _g}}) apply {_x select 0});
            {
                private _p = _y getOrDefault ["dropPos", []];
                if ((_y getOrDefault ["task", ""]) isEqualTo "TRANSPORT" && {(_y getOrDefault ["group", grpNull]) isNotEqualTo _g} && {count _p >= 2}) then {_taken pushBack _p};
            } forEach (_cmd getOrDefault ["groupData", createHashMap]);
            private _ask = [_cmd, _way select {(_x distance2D _from) >= (AIC_ROAD_LEAST max _past)}, typeOf (_d get "veh"), _taken,
                [[_to, (_r + AIC_ROAD_AFOOT) max ((_stop distance2D _to) + AIC_ROAD_MORE)], [_d get "goal", AIC_ROAD_WALK]],
                _walk];
            private _spot = _ask call AIC_fnc_getOffSpot;
            // (all of them taken: rather a hidden spot beside another truck than one in the open)
            if (_spot isEqualTo [] && {_taken isNotEqualTo []}) then {_ask set [3, []]; _spot = _ask call AIC_fnc_getOffSpot};
            if (_spot isNotEqualTo []) then {_stop = _spot};
            // (told in the log: from there they walk straight on, close past him)
            if (_walk isNotEqualTo [] && {((([_cmd, _stop] + _walk) call AIC_fnc_footWay) select 0) isEqualTo "NONE"}) then {_noWay pushBack mapGridPosition _stop};
        };
        _stops pushBack +_stop;
        // (it takes the place of the drop chosen before: AIC_fnc_dropApart)
        if (([_cmd, "dropsApart"] call AIC_fnc_getSetting) isEqualTo true) then {
            _cmd set ["drops", ((_cmd getOrDefault ["drops", []]) select {(_x select 2) isNotEqualTo _g}) + [[+_stop, time, _g]]];
        };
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

    // tanks, APCs and gun cars with no road to their attack but past the enemy (setting "shutRoads"):
    // "NEAR" it assembles where the road is still safe, "FREE" it gives the order back, "" it drives on
    // (_dangers: all places the enemy holds, _inWay: those that may lie on the direct road)
    private _dangers = [];
    private _inWay = [];
    private _fnc_shut = {
        params ["_d", "_stop", "_m"];
        private _rec = _d get "rec";
        private _id = _rec getOrDefault ["objective", ""];
        private _staged = (_rec getOrDefault ["staged", false]) isEqualTo true;
        // (no way at all, _m 0: the engine gave no answer. The last stretch round the target is AIC_fnc_orderAssault's)
        if ((_d get "key") isNotEqualTo "" || {_m <= 0} || {_id isEqualTo ""} || {(_rec getOrDefault ["task", ""]) isNotEqualTo "ATTACK"}
            || {!((_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"])}
            || {!(([_cmd, "shutRoads"] call AIC_fnc_getSetting) isEqualTo true)}
            || {!_staged && {((_d get "from") distance2D (_d get "goal")) < AIC_ROAD_WALK}}) exitWith {""};
        private _g = _d get "group";
        private _obj = [_cmd, _id] call AIC_fnc_getObjective;
        private _at = _obj getOrDefault ["pos", _d get "goal"];
        private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap];
        // (the place at whose edge the safe road ends: only if that is the target itself. Behind
        // another one the rest of the way would lead past him when they go in)
        private _edge = [];
        private _edgeM = 1e9;
        if (_stop isNotEqualTo []) then {
            {
                private _m = (_stop distance2D (_x select 0)) - (_x select 1);
                if (_m < _edgeM) then {_edgeM = _m; _edge = _x select 0};
            } forEach _dangers;
        };
        private _others = [_cmd, AIC_ROAD_OFF, _id] call AIC_fnc_enemyPlaces;
        private _dist = 0.5 * (_obj getOrDefault ["radius", 300]) + AIC_ASSAULT_STAGE;
        if (_staged && {_edge isEqualTo _at} && {count _assault > 0} && {(_stop distance2D _at) < _dist + AIC_ROAD_NEAR}
            && {(_others findIf {(_stop distance2D (_x select 0)) < (_x select 1) - 50}) < 0}) exitWith {
            private _spots = _assault getOrDefault ["roadSpots", [], true];
            private _back = _at getDir _stop;
            private _n = count _spots;
            // (as far out as vehicles stand at an assembly area, AIC_fnc_orderAssault: they wait
            // there for the squads, out of reach of most launchers)
            private _c = _at getPos [((_stop distance2D _at) + 60) max (_dist + 120), _back];
            if (surfaceIsWater _c || {(_others findIf {(_c distance2D (_x select 0)) < (_x select 1)}) >= 0}) then {_c = _stop getPos [60, _back]};
            _c = _c getPos [70 * (ceil (_n / 2)) * ([1, -1] select (_n % 2 == 0)), _back + 90];
            private _spot = if (([_cmd, "safeWaiting"] call AIC_fnc_getSetting) isEqualTo true) then {[_cmd, _c, _back, typeOf (_d get "veh"), _spots] call AIC_fnc_waitSpot} else {[]};
            if (_spot isEqualTo []) then {{
                private _p = [_c, 80, "2*forest + trees + hills - 3*houses - 10*sea", 7, [], _x] call AIC_fnc_bestPlace;
                if (_p isNotEqualTo [] && {(_spots findIf {(_x distance2D _p) < 40}) < 0}) exitWith {_spot = _p};
            } forEach [_at, []]};
            if (_spot isEqualTo []) then {_spot = _c findEmptyPosition [0, 50, typeOf (_d get "veh")]};
            if (_spot isEqualTo [] || {surfaceIsWater _spot}) then {_spot = _stop};
            _spot = [_spot select 0, _spot select 1, 0];
            _spots pushBack _spot;
            [_g] call AIC_fnc_clearWaypoints;
            private _wps = ["MOVE", "HOLD"] apply {
                private _w = _g addWaypoint [_spot, 0];
                _w setWaypointType _x;
                _w setWaypointBehaviour "AWARE";
                _w setWaypointCombatMode "YELLOW";
                _w setWaypointSpeed "NORMAL";
                _w setWaypointFormation "WEDGE";
                _w setWaypointCompletionRadius 40;
                _w
            };
            [_g, "setCurrentWaypoint", _wps select 0] call AIC_fnc_do;
            _rec set ["stagePos", +_spot];
            _rec set ["roadSide", [_assault getOrDefault ["key", ""], _back]];
            "NEAR"
        };
        private _in = (_inWay select {(_x select 0) isNotEqualTo _at}) apply {+(_x select 0)};
        (_rec getOrDefault ["roadShut", createHashMap, true]) set [_id, [_in, time]];
        // (an assault nobody is left in for this reason has not failed, AIC_fnc_assaultCycle)
        if (count _assault > 0) then {_assault set ["roadShut", true]};
        [_rec, true] call AIC_fnc_setIdle;
        [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        [_g, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
        _rec set ["lastMoveTime", time];
        "FREE"
    };

    // jobs that can wait (setting "safeWaiting"): "HOME" the truck gives its errand up, "HOLD" it
    // waits where it stood, "" it drives on
    private _fnc_rest = {
        params ["_d", "_m"];
        private _rec = _d get "rec";
        private _g = _d get "group";
        private _veh = _d get "veh";
        private _task = _rec getOrDefault ["task", ""];
        // (with others aboard it does not wait: perhaps they are wounded)
        if (_m <= 0 || {(_d get "key") isEqualTo "wpUnload"} || {!(([_cmd, "safeWaiting"] call AIC_fnc_getSetting) isEqualTo true)}
            || {((crew _veh) findIf {alive _x && {(group _x) isNotEqualTo _g}}) >= 0}) exitWith {""};
        private _in = _inWay apply {+(_x select 0)};
        if (_task isEqualTo "SUPPLY") exitWith {
            private _errand = _rec getOrDefault ["errand", createHashMap];
            // (a convoy looks for its road itself: AIC_fnc_convoyCycle)
            if ((_errand getOrDefault ["kind", ""]) isEqualTo "CONVOY" || {(_errand getOrDefault ["urgent", false]) isEqualTo true}) exitWith {""};
            [_cmd, _rec, _d get "goal", _in, _d get "from"] call AIC_fnc_roadClosed;
            // (squads it was to pick up: no other truck gets to them either)
            {
                private _r = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _x, createHashMap];
                if (count _r > 0) then {_r set ["aheadTried", time]};
            } forEach (_errand getOrDefault ["squads", []]);
            [_g] call AIC_fnc_clearWaypoints;
            // (without a vehicle to go to AIC_fnc_supplyCycle sends it home)
            if (count _errand > 0) then {[_cmd, _rec, _rec getOrDefault ["frontHome", ""]] call AIC_fnc_errandEnd} else {_rec set ["supplyTarget", objNull]};
            "HOME"
        };
        private _objective = _rec getOrDefault ["objective", ""];
        if (!(_task in ["RTB", "DEFEND", "REINFORCE", "PATROL"]) || {_objective isNotEqualTo "" && {[_cmd, _objective] call AIC_fnc_placeAttacked}}
            || {([_cmd, getPosATL _veh, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) exitWith {""};
        [_cmd, _rec, _d get "goal", _in, _d get "from"] call AIC_fnc_roadClosed;
        // (an armed one is no use to anybody while it drives home: the commander may have it)
        if (_task isEqualTo "RTB" && {!((_rec getOrDefault ["transportOnly", false]) isEqualTo true)}) exitWith {
            [_rec, true] call AIC_fnc_setIdle;
            "HOLD"
        };
        // (a new number: this ends the order as it was)
        private _token = [_g] call AIC_fnc_clearWaypoints;
        private _wps = ["MOVE", "HOLD"] apply {
            private _w = _g addWaypoint [_d get "from", 0];
            _w setWaypointType _x;
            _w setWaypointCompletionRadius 40;
            _w
        };
        [_g, "setCurrentWaypoint", _wps select 0] call AIC_fnc_do;
        _rec set ["roadHold", [_token, _in, time]];
        "HOLD"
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
    private _answer = ["WAIT", [], 0];
    private _fnc_apply = {
        _answer params ["_state", "_points", "_m"];
        private _round = [];
        private _off = [];
        private _on = [];
        private _near = [];
        private _free = [];
        private _home = [];
        private _hold = [];
        _stops = [];
        _noWay = [];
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
                switch ([_d, _points param [0, []], _m] call _fnc_shut) do {
                    case "NEAR": {_near pushBack _name};
                    case "FREE": {_free pushBack _name};
                    case "": {
                        switch ([_d, _m] call _fnc_rest) do {
                            case "HOME": {_home pushBack _name};
                            case "HOLD": {_hold pushBack _name};
                            default {([_on, _off] select (_points isNotEqualTo [] && {[_d, _points] call _fnc_stop})) pushBack _name};
                        };
                    };
                };
            };
        } forEach _with;
        _cmd set ["roadsAsked", (_cmd getOrDefault ["roadsAsked", []]) select {!(_x get "answered")}];
        private _places = (((_cmd getOrDefault ["objectives", []]) + ([_cmd] call AIC_fnc_enemyBases)) select {private _p = _x getOrDefault ["pos", []]; (_inWay findIf {(_x select 0) isEqualTo _p}) >= 0}) apply {_x getOrDefault ["name", _x get "id"]};
        _places = _places arrayIntersect _places;
        if (_round isNotEqualTo []) then {["%1: %2 round the enemy (%3) by way of %4, %5 m", [_side, _round, _places, mapGridPosition (_points select 0), round _m]] call AIC_fnc_log};
        if (_off isNotEqualTo []) then {["%1: every road leads past the enemy (%2): the squads of %3 get off before it at %4%5", [_side, _places, _off, (_stops apply {mapGridPosition _x}) joinString ", ",
            if (_noWay isEqualTo []) then {""} else {format [" (no way round on foot from %1)", _noWay joinString ", "]}]] call AIC_fnc_log};
        if (_near isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 assemble where it is still safe, near %4", [_side, _places, _near, mapGridPosition (_points select 0)]] call AIC_fnc_log};
        if (_free isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 cannot join this attack, they are free for something else", [_side, _places, _free]] call AIC_fnc_log};
        if (_home isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 do not go there, the errand can wait", [_side, _places, _home]] call AIC_fnc_log};
        if (_hold isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 wait where they are until one is open", [_side, _places, _hold]] call AIC_fnc_log};
        if (_on isNotEqualTo []) then {["%1: every road leads past the enemy (%2): %3 on all the same", [_side, _places, _on]] call AIC_fnc_log};
    };

    while {(_cmd getOrDefault ["enabled", true]) isEqualTo true} do {
        // (in one piece: an order that arrives in between would be overwritten)
        isNil {call _fnc_next};
        if (_with isEqualTo []) exitWith {};
        private _first = _with select 0;
        _inWay = [_cmd, _first get "from", _first get "goal"] call AIC_fnc_roadDangers;
        _dangers = [_cmd, _first get "from", _first get "goal", true] call AIC_fnc_roadDangers;
        _answer = [["WAIT", [], 0], ["DIRECT", [], 0]] select (_inWay isEqualTo []);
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
