/*
 * Name: AIC_fnc_convoyCycle
 * Description:
 *   Keeps the bases supplied (server; setting "limitedSupplies"; once per
 *   commander cycle, before AIC_fnc_supplyCycle; stores:
 *   AIC_fnc_baseStock).
 *     1. The main base (commander key "mainBase": the held base nearest to
 *        the HQ) gets supplies from outside: AIC_STOCK_ARRIVE of what it can
 *        hold every hour, by sea, air or a road off the map. No other base
 *        does.
 *     2. Convoys under way (task "SUPPLY", record "convoy": HashMap "to",
 *        "from", "load", "phase"): at the base they go to they unload for
 *        AIC_CONVOY_UNLOAD s and drive home. A truck that is lost is lost
 *        with its load. Enemies known within AIC_CONVOY_DANGER m of its
 *        way: it turns back with it. Not there in AIC_CONVOY_TIMEOUT s: the
 *        same.
 *     3. New ones: a base with less than AIC_CONVOY_LOW of something gets a
 *        convoy when none is on its way: the nearest free truck of the main
 *        base (one without cargo of its own first, a supply truck only when
 *        there is another of its kind) takes up to AIC_CONVOY_LOAD of what
 *        the base can hold of each thing it lacks. A way with enemies near
 *        it is not driven: the road is cut, and that base has to make do.
 *        One new convoy per cycle.
 *   The commander key "shortOf" (base id -> [things]) keeps what is all but
 *   gone, for AIC_fnc_report.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - convoys under way
 *
 * Example:
 *   [_cmd] call AIC_fnc_convoyCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _things = ["fuel", "ammo", "repair", "men"];
private _records = (values _groupData) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};

private _fnc_home = {
    params ["_rec", "_baseId"];
    _rec deleteAt "convoy";
    private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
    private _p = _base getOrDefault ["pos", []];
    if (count _p < 2 || {!([_cmd, _rec get "group", "RTB", _p, _baseId, true] call AIC_fnc_issueOrder)}) then {[_rec, true] call AIC_fnc_setIdle};
};
if !(([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    {if (count (_x getOrDefault ["convoy", createHashMap]) > 0) then {[_x, (_x get "convoy") get "from"] call _fnc_home}} forEach _records;
    _cmd deleteAt "shortOf";
    0
};

private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true}
    && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {count (_x getOrDefault ["pos", []]) >= 2}
};
if (_bases isEqualTo []) exitWith {0};

// ---------------------------------------------------------------------------
// 1. the main base and what reaches it from outside
// ---------------------------------------------------------------------------
private _hq = _cmd getOrDefault ["hq", (_bases select 0) get "pos"];
private _mainId = _cmd getOrDefault ["mainBase", ""];
if ((_bases findIf {(_x get "id") isEqualTo _mainId}) < 0) then {
    _mainId = [_cmd, _hq] call AIC_fnc_nearestBase;
    _cmd set ["mainBase", _mainId];
    ["%1: '%2' is the main base, supplies arrive there", [_side, _mainId]] call AIC_fnc_log;
};
private _main = [_cmd, _mainId] call AIC_fnc_getObjective;
private _mainPos = _main get "pos";
private _last = _cmd getOrDefault ["stockTime", _now];
_cmd set ["stockTime", _now];
private _hours = ((_now - _last) max 0) / 3600;
if (_hours > 0) then {
    {
        private _cap = AIC_STOCK_MAIN * ([AIC_STOCK_LOADS, AIC_STOCK_MEN] select (_x isEqualTo "men"));
        [_cmd, _main, _x, -(_cap * AIC_STOCK_ARRIVE * _hours)] call AIC_fnc_baseStock;
    } forEach _things;
};

// is the way clear? (every 300 m of the line, the roads run near it)
private _fnc_wayClear = {
    params ["_a", "_b"];
    private _d = _a distance2D _b;
    private _dir = _a getDir _b;
    private _clear = true;
    for "_s" from 0 to _d step 300 do {
        if (([_cmd, _a getPos [_s, _dir], AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []) exitWith {_clear = false};
    };
    _clear
};

// ---------------------------------------------------------------------------
// 2. convoys under way
// ---------------------------------------------------------------------------
private _running = 0;
private _coming = createHashMap;
{
    private _rec = _x;
    private _c = _rec getOrDefault ["convoy", createHashMap];
    if (count _c == 0) then {continue};
    private _grp = _rec get "group";
    private _l = [_grp, false] call AIC_fnc_groupLeader;
    private _truck = if (isNull _l) then {objNull} else {objectParent _l};
    // (another order: it is no convoy any more; what it carried is lost with it)
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY" || {isNull _truck} || {!alive _truck} || {!canMove _truck}) then {
        _rec deleteAt "convoy";
        ["%1: the convoy to '%2' is lost", [_side, _c get "to"]] call AIC_fnc_log;
        _cmd set ["convoyLost", [_now, _c get "to"]];
        if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_rec, true] call AIC_fnc_setIdle};
        continue;
    };
    private _to = [_cmd, _c get "to"] call AIC_fnc_getObjective;
    private _held = (_to getOrDefault ["owner", sideUnknown]) isEqualTo _side;
    private _toPos = _to getOrDefault ["pos", _mainPos];
    private _there = (_truck distance2D _toPos) < ((_to getOrDefault ["radius", 300]) max 150);
    private _back = switch (true) do {
        case (!_held): {"the base is not ours any more"};
        case (_there): {""};
        case ((_now - (_rec getOrDefault ["taskTime", _now])) > AIC_CONVOY_TIMEOUT): {"it does not get there"};
        case (([_cmd, getPosATL _truck, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []): {"enemies on the road"};
        default {""};
    };
    if (_back isNotEqualTo "") then {
        ["%1: the convoy to '%2' turns back: %3", [_side, _c get "to", _back]] call AIC_fnc_log;
        // (what it carries goes back into the store it came from)
        {[_cmd, _main, _x, -_y] call AIC_fnc_baseStock} forEach (_c get "load");
        [_rec, _c get "from"] call _fnc_home;
        continue;
    };
    _running = _running + 1;
    _coming set [_c get "to", true];
    if (!_there) then {continue};
    private _at = _c getOrDefault ["at", _now, true];
    if (_now - _at < AIC_CONVOY_UNLOAD) then {continue};
    {[_cmd, _to, _x, -_y] call AIC_fnc_baseStock} forEach (_c get "load");
    ["%1: a convoy reached '%2' with %3", [_side, _c get "to", (keys (_c get "load")) apply {format ["%1 %2", round ((_c get "load") get _x), _x]}]] call AIC_fnc_log;
    [_rec, _c get "from"] call _fnc_home;
} forEach _records;

// ---------------------------------------------------------------------------
// 3. a new one
// ---------------------------------------------------------------------------
private _short = createHashMap;
private _wanting = [];
{
    private _base = _x;
    private _id = _base get "id";
    private _isMain = _id isEqualTo _mainId;
    private _lack = [];
    {
        private _cap = ([1, AIC_STOCK_MAIN] select _isMain) * ([AIC_STOCK_LOADS, AIC_STOCK_MEN] select (_x isEqualTo "men"));
        private _has = [_cmd, _base, _x, 0] call AIC_fnc_baseStock;
        if (_has < 0.1 * _cap) then {_short set [_id, (_short getOrDefault [_id, []]) + [_x]]};
        if (_has < AIC_CONVOY_LOW * _cap) then {_lack pushBack _x};
    } forEach _things;
    if (!_isMain && {_lack isNotEqualTo []} && {!(_id in _coming)}) then {_wanting pushBack [-(count _lack), (_base get "pos") distance2D _mainPos, _id, _lack]};
} forEach _bases;
_cmd set ["shortOf", _short];
if (_wanting isEqualTo []) exitWith {_running};
_wanting sort true;

// the free trucks at the main base: those with nothing to give first
private _trucks = [];
private _kinds = createHashMap;
{
    if !((_x getOrDefault ["transportOnly", false]) isEqualTo true) then {continue};
    private _l = [_x get "group", false] call AIC_fnc_groupLeader;
    private _v = if (isNull _l) then {objNull} else {objectParent _l};
    if (isNull _v || {!(_v isKindOf "Truck_F")} || {!alive _v} || {!canMove _v} || {(fuel _v) < 0.3} || {!alive (driver _v)}) then {continue};
    private _roles = [_v] call AIC_fnc_supplyRoles;
    {_kinds set [_x, (_kinds getOrDefault [_x, 0]) + 1]} forEach _roles;
    if (!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND"]) || {(_v distance2D _mainPos) > 1.5 * (_main getOrDefault ["radius", 300])}
        || {((crew _v) findIf {isPlayer _x || {(group _x) isNotEqualTo (group (driver _v))}}) >= 0}) then {continue};
    _trucks pushBack [_x, _v, _roles];
} forEach _records;
_trucks = _trucks select {private _r = _x select 2; _r isEqualTo [] || {(_r findIf {(_kinds get _x) < 2}) < 0}};
if (_trucks isEqualTo []) exitWith {_running};
private _order = [];
{_order pushBack [count (_x select 2), (_x select 1) distance2D _mainPos, _forEachIndex]} forEach _trucks;
_order sort true;
(_trucks select ((_order select 0) select 2)) params ["_rec", "_truck"];

private _cut = _cmd getOrDefault ["roadsCut", createHashMap];
{
    _x params ["", "", "_id", "_lack"];
    private _base = [_cmd, _id] call AIC_fnc_getObjective;
    private _pos = _base get "pos";
    if !([_mainPos, _pos] call _fnc_wayClear) then {
        if ((_now - (_cut getOrDefault [_id, -1e6])) > 600) then {
            _cut set [_id, _now];
            ["%1: no convoy to '%2', enemies near the road", [_side, _id]] call AIC_fnc_log;
        };
        continue;
    };
    private _load = createHashMap;
    {
        private _want = AIC_CONVOY_LOAD * ([AIC_STOCK_LOADS, AIC_STOCK_MEN] select (_x isEqualTo "men"));
        private _got = [_cmd, _main, _x, if (_x isEqualTo "men") then {floor _want} else {_want}] call AIC_fnc_baseStock;
        if (_got > 0) then {_load set [_x, _got]};
    } forEach _lack;
    if (count _load == 0) then {continue};
    private _grp = _rec get "group";
    [_cmd, _grp, false] call AIC_fnc_setGroupSim;
    [_grp] call AIC_fnc_clearWaypoints;
    if ((leader _grp) isNotEqualTo (driver _truck)) then {[_grp, "selectLeader", (driver _truck)] call AIC_fnc_do};
    [_grp, "setBehaviour", "SAFE"] call AIC_fnc_do;
    [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_grp, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    private _road = [_pos, (_base getOrDefault ["radius", 300]) * 0.5] call AIC_fnc_roadPos;
    if (count _road < 2) then {_road = _pos};
    private _wp = _grp addWaypoint [[_road select 0, _road select 1, 0], 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointCompletionRadius 30;
    [_grp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    {_rec set _x} forEach [
        ["task", "SUPPLY"], ["taskPos", [_road select 0, _road select 1, 0]], ["taskTime", _now], ["objective", ""],
        ["lastPos", getPosATL _truck], ["lastMoveTime", _now], ["garrisonToken", -1], ["garrisonDone", false],
        ["defendPost", []], ["defendPostR", 0], ["vehPosts", false], ["inPark", false],
        ["supplyTarget", objNull], ["supplyWp", _wp select 1], ["supplyArrive", -1],
        ["convoy", createHashMapFromArray [["to", _id], ["from", _mainId], ["load", _load]]]
    ];
    _rec deleteAt "parkTry";
    _running = _running + 1;
    ["%1: a convoy (%2) leaves '%3' for '%4' with %5", [_side, typeOf _truck, _mainId, _id, (keys _load) apply {format ["%1 %2", round (_load get _x), _x]}]] call AIC_fnc_log;
    break;
} forEach _wanting;
_cmd set ["roadsCut", _cut];

_running
