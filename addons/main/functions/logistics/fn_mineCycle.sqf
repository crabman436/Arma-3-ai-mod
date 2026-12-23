/*
 * Name: AIC_fnc_mineCycle
 * Description:
 *   Enemy mines (setting "clearMines"; once per commander cycle). A side
 *   learns of mines when its men see them (engine: detectedMines) or when a
 *   vehicle is blown up or left immobile with more of them around it.
 *   Those on a road or in a place of ours become a mined spot (commander key
 *   "mineSpots", HashMaps: "pos", "mines", "since", "team", "again"). While
 *   there is one, vehicles stop short of it (AIC_fnc_mineHold), and the
 *   nearest squad with an engineer sends him with two men to clear it
 *   (task "CLEAR", AIC_fnc_clearMines), unless enemies are near. A small
 *   group, or one on a headless client, goes as a whole, a stored squad
 *   (AIC_fnc_cacheGroup) is brought back for it. Without an engineer
 *   in reach any squad does it, which takes AIC_CLEAR_SLOW times as long.
 *   Left alone: mines known when the commander took over (the mission's
 *   own), and those of his own and of friendly sides (AIC_fnc_foreignMines).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - mined spots known
 *
 * Example:
 *   [_cmd] call AIC_fnc_mineCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
if !("minesLeft" in _cmd) then {_cmd set ["minesLeft", detectedMines _side]};
private _spots = _cmd getOrDefault ["mineSpots", []];
if !(([_cmd, "clearMines"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    if (_spots isNotEqualTo []) then {_cmd set ["mineSpots", []]};
    0
};

private _now = time;

// a vehicle that ran onto one: the men look around it
{
    if ((_x getVariable ["AIC_side", sideUnknown]) isNotEqualTo _side || {canMove _x} || {!(_x isKindOf "LandVehicle")} || {_x isKindOf "StaticWeapon"}
        || {_x getVariable ["AIC_mineLooked", false]}) then {continue};
    _x setVariable ["AIC_mineLooked", true];
    private _more = [_cmd, nearestMines [_x, [], AIC_MINE_LOOK]] call AIC_fnc_foreignMines;
    if (_more isEqualTo []) then {continue};
    {_side revealMine _x} forEach _more;
    ["%1: %2 is lost or stands still among mines at %3", [_side, typeOf _x, mapGridPosition _x]] call AIC_fnc_log;
} forEach vehicles;

// new ones that are in our way
private _seen = (_cmd getOrDefault ["minesSeen", []]) select {!isNull _x};
private _all = (detectedMines _side) - _seen;
private _new = [_cmd, _all] call AIC_fnc_foreignMines;
// (one that is in nobody's way now is looked at again when a place there is ours)
private _later = [];
private _ours = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}};
_spots = _spots select {
    _x set ["mines", (_x get "mines") select {!isNull _x && {mineActive _x}}];
    (_x get "mines") isNotEqualTo []
};
{
    private _mine = _x;
    private _i = _spots findIf {((_x get "pos") distance2D _mine) < AIC_MINE_LOOK};
    if (_i >= 0) then {((_spots select _i) get "mines") pushBack _mine; continue};
    if (count _spots >= AIC_MINE_SPOTS || {!isOnRoad (getPosATL _mine) && {(_mine nearRoads 12) isEqualTo []}
        && {(_ours findIf {((_x get "pos") distance2D _mine) < (_x getOrDefault ["radius", 300])}) < 0}}) then {_later pushBack _mine; continue};
    private _p = getPosATL _mine;
    _spots pushBack (createHashMapFromArray [["pos", [_p select 0, _p select 1, 0]], ["mines", [_mine]], ["since", _now], ["team", grpNull], ["again", -1]]);
    ["%1: mines at %2", [_side, mapGridPosition _mine]] call AIC_fnc_log;
} forEach _new;
_cmd set ["minesSeen", _seen + (_all - _later)];
_cmd set ["mineSpots", _spots];
if (_spots isEqualTo []) exitWith {0};
if (scriptDone (_cmd getOrDefault ["mineHold", scriptNull])) then {_cmd set ["mineHold", [_cmd] spawn AIC_fnc_mineHold]};

// who clears them
if (({!isNull (_x get "team")} count _spots) >= AIC_CLEAR_TEAMS) exitWith {count _spots};
private _open = _spots select {
    isNull (_x get "team") && {(_x get "again") <= _now} && {([_cmd, _x get "pos", AIC_CLEAR_THREAT] call AIC_fnc_nearestThreat) isEqualTo []}
};
if (_open isEqualTo []) exitWith {count _spots};
private _fnc_trained = {_this getUnitTrait "explosiveSpecialist" || {_this getUnitTrait "engineer"}};
// the man of a group who does it: anybody when all of it goes, else one who can leave his post
private _fnc_man = {
    params ["_g", "_whole"];
    private _fit = if (_whole) then {
        (units _g) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x} && {!(_x getVariable ["AIC_helping", false])}}
    } else {[_g, true] call AIC_fnc_spareMen};
    _fit param [(_fit findIf {_x call _fnc_trained}) max 0, objNull]
};
// the squads that may go at all, asked once for all the places
private _squads = (values (_cmd getOrDefault ["groupData", createHashMap])) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) isEqualTo "INF"} && {(_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"]}
    && {(_x getOrDefault ["outpost", []]) isEqualTo []} && {(_x getOrDefault ["teamId", 0]) <= 0}
    && {!(_x getOrDefault ["opReserve", false])} && {count (_x getOrDefault ["recover", createHashMap]) == 0}
    && {(_x getOrDefault ["role", ""]) isNotEqualTo "QRF"} && {(_x getOrDefault ["brokenUntil", -1]) <= _now} && {(_now - (_x getOrDefault ["lastEngaged", -1e6])) >= 90}
    && {private _g = _x getOrDefault ["group", grpNull]; !isNull _g && {!(_g getVariable ["AIC_hold", false])} && {!(_g getVariable ["AIC_exclude", false])}}
};
// (a place nobody can get to does not keep the others waiting)
private _spot = createHashMap;
private _pos = [];
private _who = [];
{
    _spot = _x;
    _pos = _spot get "pos";
    private _best = AIC_CLEAR_RANGE;
    {
        private _g = _x get "group";
        private _d = (leader _g) distance2D _pos;
        if (_d > _best) then {continue};
        private _men = (units _g) select {alive _x};
        private _n = [_x] call AIC_fnc_squadSize;
        private _whole = _g getVariable ["AIC_noSplit", false] || {_n < AIC_CLEAR_MEN + AIC_TEAM_MIN_SIZE};
        private _cache = _x getOrDefault ["cache", []];
        // (one that mans static guns can spare some, but does not leave them)
        if (_n < 2 || {(_men findIf {isPlayer _x || {_whole && {!isNull objectParent _x}}}) >= 0}
            || {!_whole && {_cache isEqualTo []} && {count ([_g, true] call AIC_fnc_spareMen) < AIC_CLEAR_MEN}}) then {continue};
        private _man = [_g, _whole] call _fnc_man;
        if (isNull _man && {_cache isEqualTo []}) then {continue};
        // (a trained man from farther away before any other)
        private _trained = !isNull _man && {_man call _fnc_trained} || {(_cache findIf {"engineer" in (_x select 9) || {"explosiveSpecialist" in (_x select 9)}}) >= 0};
        if (!_trained) then {_d = _d + AIC_CLEAR_RANGE / 2};
        if (_d < _best) then {
            _best = _d;
            _who = [_x, _whole];
        };
    } forEach _squads;
    if (_who isNotEqualTo []) exitWith {};
} forEach _open;
if (_who isEqualTo []) exitWith {count _spots};

_who params ["_rec", "_whole"];
// (a squad on a headless client cannot be split there: next cycle)
if (!_whole && {!([_rec, 300] call AIC_fnc_callHome)}) exitWith {count _spots};
private _squad = _rec get "group";
private _order = [_rec getOrDefault ["task", ""], +(_rec getOrDefault ["taskPos", []]), _rec getOrDefault ["objective", ""]];
_spot set ["again", _now + AIC_CLEAR_AGAIN];
[_cmd, _squad, false] call AIC_fnc_setGroupSim;
private _man = [_squad, _whole] call _fnc_man;
if (isNull _man) exitWith {count _spots};
private _g = _squad;
if (_whole) then {
    [_squad] call AIC_fnc_clearWaypoints;
} else {
    private _with = (([_squad, true] call AIC_fnc_spareMen) - [_man]) apply {
        [parseNumber (_x getVariable ["AIC_sentry", false]), parseNumber (_x getUnitTrait "medic") + parseNumber (secondaryWeapon _x isNotEqualTo ""), random 1, _x]
    };
    _with sort true;
    // (the others go on with what they were doing, at their posts and guns)
    _g = ([_cmd, _squad, 2, [_man] + ((_with select [0, AIC_CLEAR_MEN - 1]) apply {_x select 3}), true] call AIC_fnc_splitGroup) param [0, grpNull];
};
if (isNull _g) exitWith {count _spots};
private _newRec = (_cmd get "groupData") getOrDefault [hashValue _g, createHashMap];
{_newRec set _x} forEach [
    ["task", "CLEAR"], ["taskPos", _pos], ["taskTime", _now], ["objective", _order select 2], ["lastPos", getPosATL leader _g], ["lastMoveTime", _now],
    ["vehPosts", false], ["garrisonToken", -1], ["garrisonDone", false], ["clearMan", _man]
];
_spot set ["team", _g];
[_cmd, _g, _spot, _man, _order] spawn AIC_fnc_clearMines;
["%1: %2 men of %3 go to clear the mines at %4 (%5 m)", [_side, count units _g, groupId _squad, mapGridPosition _pos, round (_man distance2D _pos)]] call AIC_fnc_log;

count _spots
