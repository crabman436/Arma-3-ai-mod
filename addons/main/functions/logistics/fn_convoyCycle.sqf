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
 *     2. Convoys under way (errands of kind "CONVOY" with "to", "from" and
 *        "load": AIC_fnc_errandStart): at the base they go to they unload
 *        for AIC_CONVOY_UNLOAD s and drive home. A truck that is lost is
 *        lost with its load. One that had better turn round
 *        (AIC_fnc_errandState) brings its load back.
 *     3. New ones: a base with less than AIC_CONVOY_LOW of something gets a
 *        convoy when none is on its way: a free truck of the main base
 *        (AIC_fnc_errandTruck) takes up to AIC_CONVOY_LOAD of what the base
 *        can hold of each thing it lacks. Past enemies or places where a
 *        convoy was attacked (AIC_fnc_dangerSpot) it takes another road when
 *        there is one (AIC_fnc_safeRoute, setting "convoyEscorts"). Without
 *        one, a way with enemies near it is not driven: the road is cut, and
 *        that base has to make do. Looked at is the road that is driven
 *        (AIC_fnc_roadLine), not the straight line; while it is not known
 *        yet and an enemy may be on it, the convoy waits a cycle.
 *        One new convoy per cycle, to the base that lacks most; with
 *        "supplyDepots" on first to one where most is all but gone, such as
 *        a base just taken. An armed vehicle of the main base goes
 *        with it if one can be spared (AIC_fnc_escortFor); without one it
 *        is not sent past a place where convoys were attacked.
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

private _fnc_endAll = {
    {if (((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "CONVOY") then {[_cmd, _x, (_x get "errand") get "from"] call AIC_fnc_errandEnd}} forEach _records;
    _cmd deleteAt "shortOf";
    _cmd deleteAt "convoys";
};
if !(([_cmd, "limitedSupplies"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    call _fnc_endAll;
    0
};

private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true}
    && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {count (_x getOrDefault ["pos", []]) >= 2}
};
if (_bases isEqualTo []) exitWith {
    call _fnc_endAll;
    0
};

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

// may one of the enemies we know of be on the road between them? (a road AIC_ROAD_BENT times as long as the straight line)
private _fnc_enemyBetween = {
    params ["_a", "_b"];
    private _longest = AIC_ROAD_BENT * (_a distance2D _b) + 2 * AIC_CONVOY_DANGER;
    (["threats", "knownEnemies"] findIf {
        ((_cmd getOrDefault [_x, []]) findIf {
            private _p = _x getOrDefault ["pos", []];
            count _p >= 2 && {(_p distance2D _a) + (_p distance2D _b) < _longest}
        }) >= 0
    }) >= 0
};

// enemies near the road (looked for every 300 m of it)
private _fnc_enemiesNear = {
    private _near = [];
    private _last = [];
    private _end = (count _this) - 1;
    {
        if (_last isNotEqualTo [] && {(_x distance2D _last) < 300} && {_forEachIndex < _end}) then {continue};
        _last = _x;
        private _p = [_cmd, _x, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat;
        if (_p isNotEqualTo []) then {_near pushBackUnique _p};
    } forEach _this;
    _near
};

// ---------------------------------------------------------------------------
// 2. convoys under way
// ---------------------------------------------------------------------------
private _running = 0;
private _coming = createHashMap;
// group hash -> [where it goes, truck]: a truck that dies with its crew leaves no record behind
private _sent = _cmd getOrDefault ["convoys", createHashMap];
private _convoys = createHashMap;
private _fnc_lost = {
    params ["_to", "_why", ["_at", []]];
    ["%1: the convoy to '%2' is lost: %3", [_side, _to, _why]] call AIC_fnc_log;
    // (the next ones keep away from there)
    if (count _at >= 2) then {[_cmd, _at] call AIC_fnc_dangerSpot};
    _cmd set ["convoyLost", [_now, _to]];
};
{
    private _rec = _x;
    private _c = _rec getOrDefault ["errand", createHashMap];
    if ((_c getOrDefault ["kind", ""]) isNotEqualTo "CONVOY") then {continue};
    private _key = hashValue (_rec get "group");
    _sent deleteAt _key;
    private _to = [_cmd, _c get "to"] call AIC_fnc_getObjective;
    ([_cmd, _rec] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "LOST") then {
        _rec deleteAt "errand";
        [_c get "to", _detail, if (_detail isEqualTo "destroyed") then {_rec getOrDefault ["lastPos", []]} else {[]}] call _fnc_lost;
        if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_rec, true] call AIC_fnc_setIdle};
        continue;
    };
    if ((_to getOrDefault ["owner", sideUnknown]) isNotEqualTo _side) then {_state = "BACK"; _detail = "the base is not ours any more"};
    if (_state isEqualTo "BACK") then {
        ["%1: the convoy to '%2' turns back: %3", [_side, _c get "to", _detail]] call AIC_fnc_log;
        // (what it carries goes back into the store it came from)
        {[_cmd, _main, _x, -_y] call AIC_fnc_baseStock} forEach (_c get "load");
        [_cmd, _rec, _c get "from"] call AIC_fnc_errandEnd;
        continue;
    };
    _running = _running + 1;
    _coming set [_c get "to", true];
    if (_state isEqualTo "GO" || {_detail < AIC_CONVOY_UNLOAD}) then {_convoys set [_key, [_c get "to", [[_rec get "group", false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf]]; continue};
    {[_cmd, _to, _x, -_y] call AIC_fnc_baseStock} forEach (_c get "load");
    private _load = _c get "load";
    ["%1: a convoy reached '%2' with %3", [_side, _c get "to", (keys _load) apply {format ["%1 %2", round (_load get _x), _x]}]] call AIC_fnc_log;
    [_cmd, _rec, _c get "from"] call AIC_fnc_errandEnd;
} forEach _records;
{
    _y params ["_to", "_truck"];
    // (not one that is no longer commanded, with a player in it for example)
    if (!alive _truck || {((crew _truck) findIf {alive _x}) < 0}) then {[_to, "destroyed with its crew", if (isNull _truck) then {[]} else {getPosATL _truck}] call _fnc_lost};
} forEach _sent;
_cmd set ["convoys", _convoys];

// ---------------------------------------------------------------------------
// 3. a new one
// ---------------------------------------------------------------------------
private _short = createHashMap;
private _wanting = [];
private _depots = ([_cmd, "supplyDepots"] call AIC_fnc_getSetting) isEqualTo true;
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
    if (!_isMain && {_lack isNotEqualTo []} && {!(_id in _coming)}) then {
        private _empty = if (_depots) then {count (_short getOrDefault [_id, []])} else {0};
        _wanting pushBack [-_empty, -(count _lack), (_base get "pos") distance2D _mainPos, _id, _lack];
    };
} forEach _bases;
_cmd set ["shortOf", _short];
if (_wanting isEqualTo []) exitWith {_running};
_wanting sort true;

// a free truck at the main base
([_cmd, _mainPos, 1.5 * (_main getOrDefault ["radius", 300])] call AIC_fnc_errandTruck) params [["_rec", createHashMap], ["_truck", objNull]];
if (isNull _truck) exitWith {_running};

private _cut = _cmd getOrDefault ["roadsCut", createHashMap];
private _escorts = ([_cmd, "convoyEscorts"] call AIC_fnc_getSetting) isEqualTo true;
// where convoys were attacked
private _spots = if (_escorts) then {[_cmd] call AIC_fnc_dangerSpot} else {[]};
{
    _x params ["", "", "", "_id", "_lack"];
    private _base = [_cmd, _id] call AIC_fnc_getObjective;
    private _pos = _base get "pos";
    // the road there, asked for only when something may be on it
    private _road = [_cmd, _mainPos, _pos, false] call AIC_fnc_roadLine;
    if (_road isEqualTo [] && {_spots isNotEqualTo [] || {[_mainPos, _pos] call _fnc_enemyBetween}}) then {
        [_cmd, _mainPos, _pos] call AIC_fnc_roadLine;
        continue;
    };
    private _enemies = _road call _fnc_enemiesNear;
    private _attacked = _spots select {
        private _spot = _x;
        (_road findIf {(_x distance2D _spot) < AIC_CONVOY_DANGER}) >= 0
    };
    // another road that does not come near any of them
    private _via = [];
    private _long = 0;
    if (_escorts && {_enemies isNotEqualTo [] || {_attacked isNotEqualTo []}}) then {
        private _dangers = +_enemies;
        {_dangers pushBackUnique _x} forEach _spots;
        // (round the places the enemy holds as well, if there is such a road; if not, past
        // those on the direct one, but never on a way round through another)
        private _all = [];
        private _places = [];
        if (([_cmd, "safeRoads"] call AIC_fnc_getSetting) isEqualTo true) then {
            _all = [_cmd, _mainPos, _pos, true] call AIC_fnc_roadDangers;
            _places = [_cmd, _mainPos, _pos] call AIC_fnc_roadDangers;
        };
        private _answer = [_cmd, _mainPos, _pos, _dangers + _all] call AIC_fnc_safeRoute;
        if ((_answer select 0) isEqualTo "NONE" && {_places isNotEqualTo []}) then {_answer = [_cmd, _mainPos, _pos, _dangers + (_all select {!(_x in _places)})] call AIC_fnc_safeRoute};
        _answer params ["_state", "_points", "_m"];
        if (_state isEqualTo "WAIT") then {continue};
        if (_state in ["DIRECT", "VIA"]) then {
            _via = _points;
            _long = _m;
            _enemies = [];
            _attacked = [];
        };
    };
    if (_enemies isNotEqualTo []) then {
        if ((_now - (_cut getOrDefault [_id, -1e6])) > 600) then {
            _cut set [_id, _now];
            ["%1: no convoy to '%2', enemies near the road", [_side, _id]] call AIC_fnc_log;
        };
        continue;
    };
    // past a place where convoys were attacked only with an escort
    if (_attacked isNotEqualTo [] && {isNull ([_cmd, _rec, _main, true] call AIC_fnc_escortFor)}) then {
        if ((_now - (_cut getOrDefault [_id, -1e6])) > 600) then {
            _cut set [_id, _now];
            ["%1: no convoy to '%2', convoys were attacked on that road and no escort can be spared", [_side, _id]] call AIC_fnc_log;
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
    if !([_cmd, _rec, "CONVOY", _pos, (_base getOrDefault ["radius", 300]) max 150, [["to", _id], ["from", _mainId], ["load", _load], ["via", _via], ["extra", (_long / 8 - AIC_CONVOY_TIMEOUT * 0.6) max 0]]] call AIC_fnc_errandStart) then {
        {[_cmd, _main, _x, -_y] call AIC_fnc_baseStock} forEach _load;
        break;
    };
    _convoys set [hashValue (_rec get "group"), [_id, _truck]];
    _running = _running + 1;
    private _escort = [_cmd, _rec, _main] call AIC_fnc_escortFor;
    ["%1: a convoy (%2%6) leaves '%3' for '%4'%7 with %5", [
        _side, typeOf _truck, _mainId, _id, (keys _load) apply {format ["%1 %2", round (_load get _x), _x]},
        if (isNull _escort) then {""} else {format [", escort %1", groupId _escort]},
        if (_via isEqualTo []) then {""} else {format [" by way of %1", mapGridPosition (_via select 0)]}
    ]] call AIC_fnc_log;
    break;
} forEach _wanting;
_cmd set ["roadsCut", _cut];

_running
