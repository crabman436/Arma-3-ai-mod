/*
 * Name: AIC_fnc_droneCycle
 * Description:
 *   Scout drones (setting "scoutDrones"; once per commander cycle). A man
 *   with a small unarmed drone in his backpack (config "assembleTo": a
 *   helicopter to the engine that flies without a man aboard, such as the
 *   Darter) sends it up to look
 *     - at the place of the main attack (AIC_fnc_operationCycle; without
 *       operations at any place whose assault still gathers), until the
 *       assault goes in, then
 *     - in front of a place we hold that expects an attack: an alarm or a
 *       stand-to there, posture "HOLD" (AIC_fnc_frontPostures), or enemies
 *       on the ground within AIC_DRONE_FRONT m that are not in a place of
 *       their own. It looks at them, AIC_DRONE_AHEAD m outside at most.
 *   The man nearest to the place does it, from AIC_DRONE_RANGE m at most: on
 *   foot and unhurt, his squad at home or waiting in its assembly area, not
 *   hit for AIC_DRONE_CALM s, no enemy known within AIC_DRONE_CLEAR m of him.
 *   He stays with his squad (AIC_fnc_droneWatch does the rest). One drone a
 *   cycle and a place, AIC_DRONE_MAX in the air; the place and the squad rest
 *   AIC_DRONE_AGAIN s after a flight. Nobody is given a drone: a side whose
 *   men carry none has none.
 *   Commander key "drones": objective id -> HashMap "id", "man", "squad" (his
 *   group), "bag" (class), "class" (of the drone), "look" (where it looks),
 *   "veh", "grp" (its crew), "until" (time it is called back), "home" (true:
 *   on its way back), "ended".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - drones up
 *
 * Example:
 *   [_cmd] call AIC_fnc_droneCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _up = _cmd getOrDefault ["drones", createHashMap, true];
if !(([_cmd, "scoutDrones"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    // (switched off while one is up: it comes home)
    {_y set ["until", -1]} forEach _up;
    count _up
};
private _side = _cmd getOrDefault ["side", sideUnknown];
if (count _up >= AIC_DRONE_MAX || {(count (groups _side)) >= AIC_MAX_SIDE_GROUPS}) exitWith {count _up};

private _now = time;
private _objectives = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}
    && {!((_x getOrDefault ["id", ""]) in _up)} && {(_now - (_x getOrDefault ["droneAt", -1e6])) > AIC_DRONE_AGAIN}
};

// ------------------------------------------------------------ where to look
private _wanted = []; // [objective, position]
private _order = [];  // [0 main attack / 1 place of ours, distance of the enemy, index in _wanted]

private _assaults = _cmd getOrDefault ["assaults", createHashMap];
private _main = (_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""];
{
    private _id = _x getOrDefault ["id", ""];
    if ((_x getOrDefault ["owner", sideUnknown]) isEqualTo _side) then {continue};
    private _state = (_assaults getOrDefault [_id, createHashMap]) getOrDefault ["state", ""];
    if (_state isEqualTo "GO" || {_main isNotEqualTo "" && {_id isNotEqualTo _main}} || {_main isEqualTo "" && {_state isNotEqualTo "STAGE"}}) then {continue};
    (_x get "pos") params ["_px", "_py"];
    _order pushBack [0, 0, _wanted pushBack [_x, [_px, _py, 0]]];
} forEach _objectives;

// enemies on the ground seen lately outside their own places: they are on their way to somewhere
private _theirs = (((_cmd getOrDefault ["objectives", []]) + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND} && {count (_x getOrDefault ["pos", []]) >= 2}
}) apply {[_x get "pos", (_x getOrDefault ["radius", 300]) + 100]};
private _coming = [];
{
    private _p = _x getOrDefault ["pos", []];
    if (count _p < 2 || {_x getOrDefault ["airborne", false]} || {(_now - (_x getOrDefault ["lastSeen", -1e6])) > AIC_DRONE_FRESH}) then {continue};
    if ((_theirs findIf {(_p distance2D (_x select 0)) < (_x select 1)}) < 0) then {_coming pushBack _p};
} forEach (_cmd getOrDefault ["knownEnemies", []]);
{
    if ((_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side || {(_x getOrDefault ["givenUntil", -1]) > _now}) then {continue};
    private _pos = _x get "pos";
    private _near = AIC_DRONE_FRONT;
    private _from = [];
    {private _d = _x distance2D _pos; if (_d < _near) then {_near = _d; _from = _x}} forEach _coming;
    // (nobody seen out there, but the alarm was raised: where it was raised about, else the nearest enemy)
    if (_from isEqualTo []) then {
        private _alarm = (_now - (_x getOrDefault ["alarmTime", -1e6])) < AIC_ALARM_TIME;
        if (_alarm) then {_from = _x getOrDefault ["alarmPos", []]};
        if (_from isEqualTo [] && {_alarm || {(_now - (_x getOrDefault ["alertTime", -1e6])) < AIC_STANDTO_HOLD} || {(_x getOrDefault ["posture", ""]) isEqualTo "HOLD"}}) then {
            _from = [_cmd, _pos, AIC_DRONE_FRONT] call AIC_fnc_nearestThreat;
        };
        if (count _from >= 2) then {_near = _from distance2D _pos};
    };
    if (count _from < 2) then {continue};
    private _p = _pos getPos [_near min ((_x getOrDefault ["radius", 300]) + AIC_DRONE_AHEAD), _pos getDir _from];
    _order pushBack [1, _near, _wanted pushBack [_x, [_p select 0, _p select 1, 0]]];
} forEach _objectives;
if (_order isEqualTo []) exitWith {count _up};
_order sort true;

// ------------------------------------------------------------ who has one
if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _bags = AIC_ns getOrDefault ["droneBags", createHashMap, true];
private _fnc_drone = {
    params ["_bag"];
    if (_bag isEqualTo "") exitWith {""};
    if !(_bag in _bags) then {
        private _to = getText (configFile >> "CfgVehicles" >> _bag >> "assembleInfo" >> "assembleTo");
        // (a mortar, a designator or a turret is put together the same way)
        if (_to isNotEqualTo "" && {!(_to isKindOf "Helicopter") || {(getNumber (configFile >> "CfgVehicles" >> _to >> "isUav")) != 1}}) then {_to = ""};
        _bags set [_bag, _to];
    };
    _bags get _bag
};
private _busy = (values _up) apply {_x getOrDefault ["squad", grpNull]};
private _men = []; // [man, record]
{
    private _rec = _x;
    if !(_rec isEqualType createHashMap) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {_g in _busy} || {_g getVariable ["AIC_exclude", false]} || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}
        || {count (_rec getOrDefault ["recover", createHashMap]) > 0} || {(_rec getOrDefault ["brokenUntil", -1]) > _now}
        || {(_now - (_rec getOrDefault ["lastHit", -1e6])) < AIC_DRONE_CALM} || {(_now - (_rec getOrDefault ["droneAt", -1e6])) < AIC_DRONE_AGAIN}) then {continue};
    private _task = _rec getOrDefault ["task", ""];
    private _stage = _rec getOrDefault ["stagePos", []];
    private _waits = _task isEqualTo "ATTACK" && {(_rec getOrDefault ["staged", false]) isEqualTo true} && {count _stage >= 2} && {(_stage distance2D (leader _g)) < 150};
    if (!_waits && {!(_task in ["IDLE", "DEFEND", "PATROL"])}) then {continue};
    private _i = (units _g) findIf {
        alive _x && {([backpack _x] call _fnc_drone) isNotEqualTo ""} && {isNull objectParent _x} && {!isPlayer _x} && {!captive _x} && {(_x getVariable ["AIC_down", -1]) < 0}
    };
    if (_i >= 0) then {_men pushBack [(units _g) select _i, _rec]};
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
if (_men isEqualTo []) exitWith {count _up};

// ------------------------------------------------------------ one goes up
{
    (_wanted select (_x select 2)) params ["_obj", "_look"];
    private _near = AIC_DRONE_RANGE;
    private _best = [];
    {
        private _d = (_x select 0) distance2D _look;
        if (_d < _near && {([_cmd, getPosATL (_x select 0), AIC_DRONE_CLEAR] call AIC_fnc_nearestThreat) isEqualTo []}) then {_near = _d; _best = _x};
    } forEach _men;
    if (_best isEqualTo []) then {continue};
    _best params ["_man", "_rec"];
    private _id = _obj get "id";
    private _bag = backpack _man;
    _obj set ["droneAt", _now];
    _rec set ["droneAt", _now];
    private _drone = createHashMapFromArray [
        ["id", _id], ["man", _man], ["squad", group _man], ["bag", _bag], ["class", [_bag] call _fnc_drone], ["look", _look],
        ["veh", objNull], ["grp", grpNull], ["until", _now + AIC_DRONE_TIME], ["home", false], ["ended", false]
    ];
    _up set [_id, _drone];
    [_cmd, group _man, false] call AIC_fnc_setGroupSim;
    [_cmd, _drone] spawn AIC_fnc_droneWatch;
    ["%1: %2 sends up a drone to look at '%3' from %4 m", [_side, groupId (group _man), _id, round _near]] call AIC_fnc_log;
    break;
} forEach _order;

count _up
