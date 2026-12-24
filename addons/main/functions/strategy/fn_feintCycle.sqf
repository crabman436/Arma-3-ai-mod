/*
 * Name: AIC_fnc_feintCycle
 * Description:
 *   A feint for the operation (setting "feints"): once men are on their way
 *   to its main attack, one or two groups that can be spared show themselves
 *   at another enemy place, AIC_FEINT_APART_MIN to AIC_FEINT_APART_MAX m from
 *   the main attack, so the enemy looks there and sends his reserve the wrong
 *   way. One per operation. A place in the plan of the operation counts too, as
 *   long as nobody was sent to attack it. Besides groups their garrisons can
 *   spare up to one in AIC_FEINT_RESERVE of the operation's waiting reserve may
 *   go (the plan leaves nobody else over, as a rule); they are its reserve again
 *   afterwards. The groups (task "FEINT") drive or walk to
 *   AIC_FEINT_STANDOFF m from the edge of the place, fire at known enemies
 *   and at the buildings on that side (AIC_fnc_suppressWatch), the guns may
 *   lay a little smoke there as before an attack. They do not go in, and who is
 *   AIC_FEINT_CLOSER m nearer to the place than he should be is sent back: after
 *   AIC_FEINT_TIME s, with a quarter of the men lost (dead, badly wounded or
 *   taken prisoner), when the operation is over or a real attack goes there,
 *   they go home. While the main attack waits for its hour (AIC_fnc_hHour) they
 *   stay on, AIC_HHOUR_WAIT s at most, until it is in. Why there is none is
 *   logged once per operation and reason (operation key "feintWhy").
 *   Commander key "feint" (HashMap, empty = none): "n" (operation), "target"
 *   (objective id), "groups", "men", "state" ("GO", "SHOW"), "since",
 *   "reserve" (the groups that came from the reserve), "there" (those that
 *   have been at their place).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   HASHMAP - the feint, empty when there is none
 *
 * Example:
 *   [_cmd] call AIC_fnc_feintCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {createHashMap};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _op = _cmd getOrDefault ["operation", createHashMap];
private _feint = _cmd getOrDefault ["feint", createHashMap];
private _on = ([_cmd, "feints"] call AIC_fnc_getSetting) isEqualTo true;
private _now = time;
private _fnc_rec = {_groupData getOrDefault [hashValue _this, createHashMap]};
// there, and there they stay (without the second waypoint a gun car goes for what it sees)
private _fnc_to = {
    params ["_g", "_spot"];
    [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    private _wp = _g addWaypoint [_spot, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointCompletionRadius 30;
    [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    _wp = _g addWaypoint [_spot, 0];
    _wp setWaypointType "HOLD";
    _wp setWaypointCompletionRadius 40;
};

// ---------------------------------------------------------------- the one under way
if (count _feint > 0) exitWith {
    private _obj = [_cmd, _feint get "target"] call AIC_fnc_getObjective;
    private _groups = (_feint get "groups") select {!isNull _x && {((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "FEINT"}};
    private _men = _feint get "men";
    private _lost = ({!alive _x || {(_x getVariable ["AIC_down", -1]) >= 0} || {_x getVariable ["AIC_prisoner", false]}} count _men) / ((count _men) max 1);
    private _age = _now - (_feint get "since");
    private _show = (_feint get "state") isEqualTo "SHOW";
    // (the main attack is ready and waits for its hour, or has just gone in)
    private _mainA = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_op getOrDefault ["main", ""], createHashMap];
    private _stay = "hReady" in _mainA && {
        (_mainA getOrDefault ["state", ""]) isEqualTo "STAGE" || {(_now - (_mainA getOrDefault ["goTime", -1e6])) < 120}
    };
    private _why = switch (true) do {
        case (!_on): {"switched off"};
        case (_groups isEqualTo []): {"nobody left"};
        case (count _obj == 0 || {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side}): {"the place is ours"};
        case (count _op == 0 || {(_op get "n") != (_feint get "n")}): {"the operation is over"};
        case ((_feint get "target") in (_cmd getOrDefault ["assaults", createHashMap])): {"a real attack goes there now"};
        case (_lost >= AIC_FEINT_LOSSES): {"losses"};
        case (_show && {_age > (AIC_FEINT_TIME + ([0, AIC_HHOUR_WAIT] select _stay))}): {"done"};
        case (!_show && {_age > AIC_FEINT_WALK}): {"they did not get there"};
        default {""};
    };
    if (_why isNotEqualTo "") exitWith {
        // (the operation goes on and its reserve still waits: they belong to it again)
        private _reserve = if (count _op > 0 && {(_op get "n") == (_feint get "n")} && {(_op getOrDefault ["reserveTo", ""]) isEqualTo ""}) then {_feint getOrDefault ["reserve", []]} else {[]};
        {
            private _rec = _x call _fnc_rec;
            // (they fired at will: whoever only waits now does not go after everybody he sees)
            [_x, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            if (_x in _reserve) then {
                [_rec, true] call AIC_fnc_setIdle;
                _rec set ["opReserve", true];
                continue;
            };
            private _home = _rec getOrDefault ["home", ""];
            private _hObj = if (_home isEqualTo "") then {createHashMap} else {[_cmd, _home] call AIC_fnc_getObjective};
            if (count _hObj > 0 && {(_hObj getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {
                [_cmd, _x, "DEFEND", _hObj get "pos", _home, true] call AIC_fnc_issueOrder;
            } else {
                [_rec, true] call AIC_fnc_setIdle;
            };
        } forEach _groups;
        ["%1: the feint at '%2' ends: %3", [_side, _feint get "target", _why]] call AIC_fnc_log;
        _cmd set ["feint", createHashMap];
        createHashMap
    };
    _feint set ["groups", _groups];

    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _there = _feint getOrDefault ["there", [], true];
    {
        private _l = [_x] call AIC_fnc_groupLeader;
        private _spot = (_x call _fnc_rec) get "taskPos";
        if (_x in _there && {!isNull _l} && {(_l distance2D _pos) < (_spot distance2D _pos) - AIC_FEINT_CLOSER}) then {
            [_x] call AIC_fnc_clearWaypoints;
            [_x, _spot] call _fnc_to;
            ["%1: %2 is %3 m from '%4', nearer than a feint should be: back to its place", [_side, groupId _x, round (_l distance2D _pos), _feint get "target"]] call AIC_fnc_log;
        };
    } forEach _groups;
    private _friends = _groups select {
        private _l = [_x] call AIC_fnc_groupLeader;
        !isNull _l && {(_l distance2D ((_x call _fnc_rec) get "taskPos")) < 60}
    };
    {_there pushBackUnique _x} forEach _friends;
    if (_friends isEqualTo []) exitWith {_feint};
    if (!_show) then {
        _feint set ["state", "SHOW"];
        _feint set ["since", _now];
        ["%1: the feint at '%2' shows itself", [_side, _feint get "target"]] call AIC_fnc_log;
        // smoke on the edge, as before an attack
        if (([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "useSmoke"] call AIC_fnc_getSetting) isEqualTo true}) then {
            private _edge = _pos getPos [_radius, _pos getDir ([_friends select 0] call AIC_fnc_groupLeader)];
            // (the main attack's smoke does not wait for it)
            private _lastSmoke = _cmd getOrDefault ["lastSmokeTime", -1e6];
            {
                private _g = _y getOrDefault ["group", grpNull];
                if ((_y getOrDefault ["type", ""]) isEqualTo "ARTY" && {!isNull _g} && {!(_g getVariable ["AIC_gunsMoving", false])}
                    && {[_cmd, _g, _edge, AIC_SMOKE_ROUNDS, "SMOKE", false, 1] call AIC_fnc_fireMission}) exitWith {_cmd set ["lastSmokeTime", _lastSmoke]};
            } forEach _groupData;
        };
    };
    // what they fire at: enemies known there, else the houses on their side
    private _seen = [];
    {
        if ((_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_SUPPRESS_FRESH && {!(_x getOrDefault ["airborne", false])}
            && {((_x get "pos") distance2D _pos) < _radius + 200}) then {
            _seen pushBack (_x get "pos");
        };
    } forEach (_cmd getOrDefault ["knownEnemies", []]);
    {
        private _g = _x;
        private _l = [_g] call AIC_fnc_groupLeader;
        private _edge = _pos getPos [_radius * 0.9, _pos getDir _l];
        private _points = _seen select [0, 6];
        if (_points isEqualTo []) then {
            _points = ((nearestObjects [_edge, ["House"], 120, true]) select [0, 8]) apply {getPosATL _x};
            if (_points isEqualTo []) then {_points = [_edge, _edge getPos [40, 90], _edge getPos [40, 270]]};
        };
        private _shooters = [];
        {
            private _v = objectParent _x;
            if (!alive _x) then {continue};
            if (isNull _v) then {_shooters pushBack _x} else {
                if (([_v] call AIC_fnc_vehicleWeapons) isNotEqualTo []) then {_shooters pushBackUnique _v};
            };
        } forEach (units _g);
        private _jobs = [];
        {
            private _p = _points select (_forEachIndex % count _points);
            _jobs pushBack [_x, (AGLToASL [_p select 0, _p select 1, 0]) vectorAdd [0, 0, 1.2]];
        } forEach _shooters;
        // (they fire at will, but RED would let them go after the enemy as well)
        [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        _g setVariable ["AIC_suppress", [_jobs, _now + AIC_SUPPRESS_HOLD]];
        if !(_g getVariable ["AIC_suppressWatch", false]) then {
            _g setVariable ["AIC_suppressWatch", true];
            [_g] spawn AIC_fnc_suppressWatch;
        };
    } forEach _friends;
    _feint
};

// ---------------------------------------------------------------- a new one
if (!_on || {count _op == 0} || {_op getOrDefault ["feinted", false]}) exitWith {createHashMap};
private _main = _op get "main";
if (((_op get "men") getOrDefault [_main, []]) isEqualTo []) exitWith {createHashMap};
private _mainPos = ([_cmd, _main] call AIC_fnc_getObjective) getOrDefault ["pos", []];
if (count _mainPos < 2) exitWith {createHashMap};
private _fnc_none = {
    params ["_why"];
    private _said = _op getOrDefault ["feintWhy", [], true];
    if (_why in _said) exitWith {};
    _said pushBack _why;
    ["%1: operation %2: no feint yet, %3", [_side, _op get "n", _why]] call AIC_fnc_log;
};
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
private _taken = [_main] + ((_op get "supports") select {_x in _assaults || {((_op get "men") getOrDefault [_x, []]) isNotEqualTo []}});
private _places = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {
        private _owner = _x getOrDefault ["owner", sideUnknown];
        private _p = _x getOrDefault ["pos", []];
        _owner in [west, east, independent] && {_owner isNotEqualTo _side} && {(_side getFriend _owner) < AIC_HOSTILE_FRIEND}
            && {count _p >= 2} && {!((_x getOrDefault ["id", ""]) in _taken)}
            && {(_p distance2D _mainPos) >= AIC_FEINT_APART_MIN} && {(_p distance2D _mainPos) <= AIC_FEINT_APART_MAX}
    }
};
if (_places isEqualTo []) exitWith {["no other enemy place to show up at"] call _fnc_none; createHashMap};

// who can be spared, and where he could be soonest
private _best = [];
private _waits = (_op getOrDefault ["reserveTo", ""]) isEqualTo "";
private _held = 0; // groups in the reserve
{
    private _rec = _y;
    private _res = _rec isEqualType createHashMap && {(_rec getOrDefault ["opReserve", false]) isEqualTo true};
    if (_res) then {_held = _held + 1};
    if (!(_rec isEqualType createHashMap) || {!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH"])}
        || {!((_rec getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])} || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true}
        || {(_rec getOrDefault ["antiAir", false]) isEqualTo true} || {(_rec getOrDefault ["role", ""]) isEqualTo "QRF"} || {_res && {!_waits}}
        || {(_rec getOrDefault ["outpost", []]) isNotEqualTo []} || {(_rec getOrDefault ["brokenUntil", -1]) > _now} || {(_rec getOrDefault ["strength", 1]) < 0.7}
        || {(_rec getOrDefault ["ammo", 1]) < AIC_AMMO_LOW}) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {_g getVariable ["AIC_hold", false]}) then {continue};
    private _l = [_g, true] call AIC_fnc_groupLeader;
    if (isNull _l) then {continue};
    private _walks = (_rec get "type") isEqualTo "INF";
    {
        private _d = (_x get "pos") distance2D _l;
        if (_d > ([AIC_FEINT_DRIVE, AIC_FEINT_MARCH] select _walks)) then {continue};
        // (rather somebody who is not in the reserve)
        _best pushBack [_d * ([1, 2.5] select _walks) + ([0, 1500] select _res), count _best, _g, _x, _res];
    } forEach _places;
} forEach _groupData;
if (_best isEqualTo []) exitWith {["nobody free is near enough to another enemy place"] call _fnc_none; createHashMap};
_best sort true;

private _target = createHashMap;
private _groups = [];
private _reserve = [];
private _reserveMax = floor (_held / AIC_FEINT_RESERVE);
{
    _x params ["", "", "_g", "_place", "_res"];
    if (count _target > 0 && {_place isNotEqualTo _target}) then {continue};
    if (_res) then {
        if (count _reserve >= _reserveMax) then {continue};
        _reserve pushBack _g;
    } else {
        if !([_cmd, _g] call AIC_fnc_canLeaveGarrison) then {continue};
    };
    _target = _place;
    _groups pushBack _g;
    if (count _groups >= AIC_FEINT_GROUPS) exitWith {};
} forEach _best;
if (_groups isEqualTo []) exitWith {["nobody can be spared"] call _fnc_none; createHashMap};
{(_x call _fnc_rec) deleteAt "opReserve"} forEach _reserve;

private _pos = _target get "pos";
private _radius = _target getOrDefault ["radius", 300];
private _men = [];
{
    private _g = _x;
    private _rec = _g call _fnc_rec;
    [_cmd, _g, false] call AIC_fnc_setGroupSim;
    private _l = [_g] call AIC_fnc_groupLeader;
    private _walks = (_rec get "type") isEqualTo "INF";
    private _dir = (_pos getDir _l) + ([0, 30] select _forEachIndex);
    private _out = _radius + AIC_FEINT_STANDOFF;
    private _spot = [_pos getPos [_out, _dir], 60, "2*hills + trees - houses - 10*sea", [5, 0] select _walks, _pos] call AIC_fnc_bestPlace;
    if (_spot isEqualTo []) then {_spot = _pos getPos [_out, _dir]; _spot set [2, 0]};
    if (surfaceIsWater _spot) then {_spot = getPosATL _l};
    [_g] call AIC_fnc_clearWaypoints;
    [_g, false] call AIC_fnc_setMarch; // (nobody else ends it while the task is FEINT)
    [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
    [_g, "setSpeedMode", "FULL"] call AIC_fnc_do;
    [_g, _spot] call _fnc_to;
    {_rec set _x} forEach [
        ["task", "FEINT"], ["taskPos", _spot], ["taskTime", _now], ["objective", _target get "id"],
        ["lastPos", getPosATL _l], ["lastMoveTime", _now], ["vehPosts", false], ["inPark", false]
    ];
    _men append ((units _g) select {alive _x});
} forEach _groups;
_op set ["feinted", true];
_feint = createHashMapFromArray [
    ["n", _op get "n"], ["target", _target get "id"], ["groups", _groups], ["men", _men], ["state", "GO"], ["since", _now], ["reserve", _reserve]
];
_cmd set ["feint", _feint];
["%1: operation %2: %3 groups (%6 of the reserve) feint at '%4', %5 m from the main attack", [_side, _op get "n", count _groups, _target get "id", round (_pos distance2D _mainPos), count _reserve]] call AIC_fnc_log;

_feint
