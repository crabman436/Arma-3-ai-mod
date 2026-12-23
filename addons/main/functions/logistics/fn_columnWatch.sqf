/*
 * Name: AIC_fnc_columnWatch
 * Description:
 *   Leads one column of vehicles (spawned by AIC_fnc_joinColumn, which lists
 *   its keys; every AIC_COLUMN_PERIOD s).
 *     1. FORM: vehicles without a squad to carry and rides with everybody
 *        aboard wait where they are. It leaves when all are ready and nobody
 *        has joined for AIC_COLUMN_JOIN s, AIC_COLUMN_WAIT s after the first
 *        squad was aboard, or AIC_COLUMN_WAIT_MAX s after it began (while it
 *        waits its road is looked at: AIC_fnc_safeRoads); at once
 *        when the assault it is for has started or has its hour (AIC_fnc_hHour).
 *        Who is not ready then goes with the next one; once the assault has
 *        its hour nobody waits any more and he goes by himself.
 *     2. GO: armour first (two of a pair one behind the other, AIC_fnc_armourPair),
 *        then armed vehicles, then trucks. Each sets out
 *        when the one before it is on its way, and keeps about AIC_COLUMN_GAP m
 *        behind it. The first goes at AIC_COLUMN_SPEED km/h, slower while the
 *        column is stretched. One that stands behind a standing one waits; one
 *        that is stuck or loses touch is left to itself.
 *     3. Within AIC_COLUMN_END m of where it is going, with another order or a
 *        player at the wheel a vehicle is out of it. Under fire the whole
 *        column breaks up: everybody drives on as he can.
 *   The assault's "columnsDue" (column id -> time) says when it will be there
 *   (kept when it got there: AIC_fnc_hHour gives its men time to get out).
 *   Vehicle variable "AIC_columnHeld": it waits for its turn (AIC_fnc_freeVehicles,
 *   AIC_fnc_mineHold); "AIC_columnSpeed": speed limit set here (km/h).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - column
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _column] spawn AIC_fnc_columnWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_column", createHashMap, [createHashMap]]];

if (!isServer || {count _column == 0}) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _objective = _column get "objective";
private _home = _objective isEqualTo "";
private _what = if (_home) then {"home"} else {format ["for '%1'", _objective]};
private _assault = createHashMap;
private _widest = 0;
private _slowSince = -1;
private _end = "";

// the land vehicles of a member, the leader's first
private _fnc_vehicles = {
    params ["_m"];
    private _list = [_m get "veh"];
    {
        private _v = [_x] call AIC_fnc_vehicleOf;
        if (alive _x && {!isNull _v} && {alive _v} && {_v isKindOf "LandVehicle"} && {([_v] call AIC_fnc_driverOf) isEqualTo _x}) then {_list pushBackUnique _v};
    } forEach (units (_m get "group"));
    _list
};
private _fnc_hold = {
    params ["_m"];
    private _held = _m getOrDefault ["held", [], true];
    {
        if !(_x getVariable ["AIC_columnHeld", false]) then {
            _x setVariable ["AIC_columnHeld", true];
            [_x, "forceSpeed", 0] call AIC_fnc_do;
            _held pushBackUnique _x;
        };
    } forEach ([_m] call _fnc_vehicles);
    // (waiting is no standstill: AIC_fnc_transportCycle, AIC_fnc_monitorOrders)
    // (and for the assault its squads are on their way)
    private _rec = _m get "rec";
    _rec set ["lastMoveTime", time];
    if (_m get "ride") then {
        private _groupData = _cmd getOrDefault ["groupData", createHashMap];
        {
            private _r = if (_x isEqualType grpNull && {!isNull _x}) then {_groupData get (hashValue _x)} else {nil};
            if (!isNil "_r") then {_r set ["lastMoveTime", time]};
        } forEach ([_rec getOrDefault ["transport", grpNull]] + (_rec getOrDefault ["riders", []]));
    };
};
private _fnc_go = {
    params ["_m"];
    {
        private _v = _x;
        _v setVariable ["AIC_columnHeld", nil];
        // (not one that stands for another reason)
        if (alive _v && {isNil {_v getVariable "AIC_mineHeld"}} && {(["AIC_followHeld", "AIC_vehHeld", "AIC_restHeld"] findIf {_v getVariable [_x, false]}) < 0}) then {
            [_v, "forceSpeed", -1] call AIC_fnc_do;
        };
    } forEach (_m getOrDefault ["held", []]);
    _m set ["held", []];
};
private _fnc_pace = {
    params ["_m", "_kmh"];
    private _v = _m get "veh";
    if ((abs ((_v getVariable ["AIC_columnSpeed", -100]) - _kmh)) < 4) exitWith {};
    _v setVariable ["AIC_columnSpeed", _kmh];
    [_v, "limitSpeed", _kmh] call AIC_fnc_do;
};
private _fnc_free = {
    params ["_m"];
    [_m] call _fnc_go;
    private _v = _m get "veh";
    if (isNull _v || {isNil {_v getVariable "AIC_columnSpeed"}}) exitWith {};
    _v setVariable ["AIC_columnSpeed", nil];
    // (back to the limit another script has set: AIC_fnc_followWatch, AIC_fnc_vehiclePostWatch, AIC_fnc_setMarch)
    private _limit = switch (true) do {
        case ((_v getVariable ["AIC_followSpeed", 0]) > 0): {_v getVariable "AIC_followSpeed"};
        case (_v getVariable ["AIC_vehSlow", false]): {AIC_VEHPOST_SLOW_KMH};
        case (_v getVariable ["AIC_marchSpeed", false]): {AIC_CONVOY_SPEED};
        default {2 * ((getNumber (configOf _v >> "maxSpeed")) max 100)};
    };
    [_v, "limitSpeed", _limit] call AIC_fnc_do;
};
private _fnc_on = {
    params ["_m"];
    private _v = _m get "veh";
    private _g = _m get "group";
    private _d = [_v] call AIC_fnc_driverOf;
    !isNull _g && {(hashValue _g) in (_cmd getOrDefault ["groupData", createHashMap])} && {alive _v} && {canMove _v} && {alive _d} && {!isPlayer _d} && {(group _d) isEqualTo _g}
    && {(_g getVariable ["AIC_orderToken", 0]) isEqualTo (_m get "token")}
    && {!(_m get "ride") || {((_m get "rec") getOrDefault ["task", ""]) isEqualTo "TRANSPORT"}}
    && {(_v distance2D (_m get "goal")) > AIC_COLUMN_END}
};
// everybody it waits for is aboard (AIC_fnc_orderTransport)
private _fnc_loaded = {
    params ["_m"];
    private _v = _m get "veh";
    ((_v getVariable ["AIC_loadCargo", []]) findIf {!isNull _x && {((units _x) findIf {alive _x && {(objectParent _x) isNotEqualTo _v}}) >= 0}}) < 0
};

// m it still has to go, by way of the point on the road round the enemy (AIC_fnc_safeRoads)
private _fnc_left = {
    params ["_m"];
    private _v = _m get "veh";
    private _goal = _m get "goal";
    ((_m get "rec") getOrDefault ["roadVia", []]) params [["_token", -1], ["_via", []]];
    if (_via isEqualTo [] || {_token isNotEqualTo (_m get "token")} || {_m getOrDefault ["round", false]}) exitWith {_v distance2D _goal};
    private _p = _via select 0;
    if ((_v distance2D _p) < 2 * AIC_ROAD_POINT) then {_m set ["round", true]};
    (_v distance2D _p) + (_p distance2D _goal)
};

private _fnc_form = {
    private _members = _column get "members";
    if (_members isEqualTo []) exitWith {_end = "nobody left"};
    private _ready = [];
    private _late = [];
    {([_late, _ready] select (!(_x get "ride") || {[_x] call _fnc_loaded})) pushBack _x} forEach _members;
    {[_x] call _fnc_hold} forEach _ready;
    {[_x] call _fnc_go} forEach _late;
    if ((_column get "loaded") < 0 && {(_ready findIf {_x get "ride"}) >= 0}) then {_column set ["loaded", time]};
    private _loaded = _column get "loaded";
    private _on = (_assault getOrDefault ["state", ""]) isEqualTo "GO" || {"hHour" in _assault};
    private _asked = (_cmd getOrDefault ["roadsAsked", []]) apply {_x get "group"};
    if !(_on || {_late isEqualTo [] && {(time - (_column get "joined")) > AIC_COLUMN_JOIN} && {(_members findIf {(_x get "group") in _asked}) < 0}} || {_loaded >= 0 && {(time - _loaded) > AIC_COLUMN_WAIT}}
        || {(time - (_column get "time")) > AIC_COLUMN_WAIT_MAX}) exitWith {};

    // the next column (not once the assault is on: its first look would find the
    // same and make another one, and so on until everybody is aboard)
    if (_late isNotEqualTo [] && {!_on}) then {
        private _number = (_cmd getOrDefault ["columnCounter", 0]) + 1;
        _cmd set ["columnCounter", _number];
        private _next = createHashMapFromArray [["objective", _objective], ["start", _column get "start"], ["goal", _column get "goal"], ["state", "FORM"], ["id", _number], ["time", time], ["joined", time], ["loaded", -1], ["members", _late]];
        (_cmd getOrDefault ["columns", [], true]) pushBack _next;
        [_cmd, _next] spawn AIC_fnc_columnWatch;
    };
    // who drives where in it
    private _order = [];
    {
        private _r = _x get "rec";
        private _weight = switch (_r getOrDefault ["type", ""]) do {
            // (not with a squad on it)
            case "ARMOR": {parseNumber (_x get "ride")};
            case "MECH": {1};
            default {[2, 3] select ((_r getOrDefault ["transportOnly", false]) isEqualTo true)};
        };
        _order pushBack [_weight, (_x get "veh") distance2D (_x get "goal"), _forEachIndex];
    } forEach _ready;
    _order sort true;
    private _pairs = (_assault getOrDefault ["armour", []]) apply {_x get "groups"};
    _order = _order apply {_ready select (_x select 2)};
    _ready = [];
    private _placed = [];
    {
        private _g = _x get "group";
        if (_g in _placed) then {continue};
        private _i = _pairs findIf {_g in _x};
        private _two = [_g] + (if (_i < 0) then {[]} else {(_pairs select _i) - [_g]});
        {
            private _g2 = _x;
            private _k = _order findIf {(_x get "group") isEqualTo _g2};
            if (_k >= 0) then {_ready pushBack (_order select _k); _placed pushBack _g2};
        } forEach _two;
    } forEach _order;
    _column set ["members", _ready];
    _column set ["state", "GO"];
    _column set ["left", time];
    if (count _ready > 1) then {
        ["%1: column of %2 leaves %3 %4 after %5 s: %6%7", [_side, count _ready, mapGridPosition (_column get "start"), _what, round (time - (_column get "time")),
            (_ready apply {getText (configOf (_x get "veh") >> "displayName")}) joinString ", ", if (_late isEqualTo []) then {""} else {format ["; %1 not ready", count _late]}]] call AIC_fnc_log;
    };
};

private _fnc_march = {
    private _members = _column get "members";
    _column set ["size", (count _members) max (_column getOrDefault ["size", 0])];
    if (count _members < 2 && {!_home || {(time - (_column get "time")) > AIC_COLUMN_HOME_TIME}}) exitWith {_end = "there"};
    // the next one sets out when the one before it has passed and is some way off
    private _i = _members findIf {(_x get "out") < 0};
    if (_i >= 0) then {
        private _m = _members select _i;
        private _v = _m get "veh";
        private _go = _i == 0;
        if (!_go) then {
            private _p = _members select (_i - 1);
            private _pv = _p get "veh";
            private _since = time - (_p get "out");
            _go = _since > AIC_COLUMN_TURN || {(_pv distance2D _v) > 0.7 * AIC_COLUMN_GAP && {([_p] call _fnc_left) < ([_m] call _fnc_left) - 20}};
        };
        if (_go) then {
            _m set ["out", time];
            _m set ["moved", time];
            [_m] call _fnc_go;
        };
    };

    private _prev = createHashMap;
    private _stretch = 0;
    private _lead = createHashMap;
    private _lost = [];
    private _kept = [];
    {
        private _m = _x;
        private _v = _m get "veh";
        if ((_m get "out") < 0) then {[_m] call _fnc_hold; _kept pushBack _m; continue};
        private _mines = !isNil {_v getVariable "AIC_mineHeld"};
        if ((abs (speed _v)) > 5 || {_mines}) then {_m set ["moved", time]};
        // (it may have waited behind one that is out of the column now)
        if (count _prev == 0) then {_lead = _m; [_m] call _fnc_go} else {
            private _gap = 1e9;
            {_gap = _gap min (_x distance2D _v)} forEach ([_prev] call _fnc_vehicles);
            private _ahead = abs (speed (_prev get "veh"));
            if (_gap > AIC_COLUMN_LOST && {(time - (_m get "out")) > AIC_COLUMN_SLOW_TIME}) then {_lost pushBack _m; continue};
            _stretch = _stretch max _gap;
            // (one that stands in front of the one before it would only be in its way)
            private _behind = (abs ((((_v getDir (_prev get "veh")) - (getDir _v) + 540) % 360) - 180)) < 110;
            if (_gap < AIC_COLUMN_NEAR && {_ahead < 3} && {_behind}) then {[_m] call _fnc_hold; _m set ["moved", time]} else {
                [_m] call _fnc_go;
                [_m, if (_gap > AIC_COLUMN_FAR) then {1.5 * AIC_COLUMN_SPEED} else {((_ahead + 0.5 * (_gap - AIC_COLUMN_GAP)) max 8) min (1.5 * AIC_COLUMN_SPEED)}] call _fnc_pace;
            };
        };
        if ((time - (_m getOrDefault ["moved", time])) > AIC_COLUMN_STAND) then {_lost pushBack _m; continue};
        _prev = _m;
        _kept pushBack _m;
    } forEach _members;
    if (_i < 0) then {_widest = _widest max _stretch};
    // the first waits for the others at a walk, but not for good
    if (count _lead > 0) then {
        if (_i >= 0 || {_stretch <= AIC_COLUMN_FAR}) then {_slowSince = -1} else {if (_slowSince < 0) then {_slowSince = time}};
        [_lead, [AIC_COLUMN_SPEED, AIC_COLUMN_SLOW] select (_i >= 0 || {_slowSince >= 0 && {(time - _slowSince) < AIC_COLUMN_SLOW_TIME}})] call _fnc_pace;
    };
    {
        [_x] call _fnc_free;
        ["%1: %2 of the column %3 %4 at %5, the others go on", [_side, groupId (_x get "group"), _what,
            ["has lost touch", "is stuck"] select ((time - (_x getOrDefault ["moved", time])) > AIC_COLUMN_STAND), mapGridPosition (_x get "veh")]] call AIC_fnc_log;
    } forEach _lost;
    _members = _kept;

    // one that has passed the vehicle before it takes its place
    for "_k" from 1 to (count _members - 1) do {
        private _m = _members select _k;
        private _a = (_members select (_k - 1)) get "veh";
        private _b = _m get "veh";
        private _past = (_m get "out") >= 0 && {(speed _b) > 5} && {(_a distance2D _b) < AIC_COLUMN_FAR} && {(abs ((((_b getDir _a) - (getDir _b) + 540) % 360) - 180)) > 110};
        _m set ["past", if (_past) then {(_m getOrDefault ["past", 0]) + 1} else {0}];
        if ((_m get "past") >= 3) exitWith {
            _m set ["past", 0];
            _members set [_k, _members select (_k - 1)];
            _members set [_k - 1, _m];
        };
    };
    _column set ["members", _members];
};

private _fnc_step = {
    private _members = _column get "members";
    if (!_home) then {_assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap]};
    if ((_members findIf {(time - ((_x get "rec") getOrDefault ["lastHit", -1e6])) < 15}) >= 0) exitWith {_end = "under fire, it breaks up"};
    _column set ["members", _members select {
        private _on = [_x] call _fnc_on;
        if (!_on) then {[_x] call _fnc_free};
        _on
    }];
    private _form = (_column get "state") isEqualTo "FORM";
    if (_form) then {call _fnc_form} else {call _fnc_march};
    _members = _column get "members";
    if (count _assault == 0 || {_members isEqualTo []}) exitWith {};
    // when the first of it will be at the assembly area (a road is a third longer)
    private _m = _members select 0;
    private _wait = if (_form) then {(AIC_COLUMN_WAIT - (time - ([_column get "loaded", time] select ((_column get "loaded") < 0)))) max 0} else {0};
    (_assault getOrDefault ["columnsDue", createHashMap, true]) set [_column get "id", time + _wait + 1.3 * ([_m] call _fnc_left) / (AIC_COLUMN_SPEED / 3.6)];
};

while {_end isEqualTo "" && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}} do {
    // (in one piece: an order that arrives in between would be overwritten)
    isNil {call _fnc_step};
    if (_end isEqualTo "") then {sleep AIC_COLUMN_PERIOD};
};
isNil {
    {[_x] call _fnc_free} forEach (_column get "members");
    private _id = _column get "id";
    // (near its goal it is no column any more, but nobody is at the assembly area yet)
    if ("columnsDue" in _assault && {_end isNotEqualTo "there" || {(_column getOrDefault ["size", 0]) < 2}}) then {(_assault get "columnsDue") deleteAt _id};
    _cmd set ["columns", (_cmd getOrDefault ["columns", []]) select {(_x get "id") isNotEqualTo _id}];
};
if ((_column getOrDefault ["size", 0]) > 1) then {
    ["%1: column of %2 %3: %4 after %5 s, widest gap %6 m", [_side, _column get "size", _what, _end, round (time - (_column getOrDefault ["left", _column get "time"])), round _widest]] call AIC_fnc_log;
};
