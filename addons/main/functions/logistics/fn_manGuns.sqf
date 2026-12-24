/*
 * Name: AIC_fnc_manGuns
 * Description:
 *   The static weapons of a place under attack stay manned (setting
 *   "keepGunsManned"). A gun whose gunner is dead, or whose squad has broken
 *   and left, gets another man (AIC_fnc_manGun): in every place of ours that
 *   stands to (objective "alertTime", AIC_fnc_garrisonStandTo), AIC_GUNS_AT_ONCE
 *   a cycle, the one nearest to the enemy first, from somebody within AIC_GUN_NEAR m
 *   of it. Nobody jumps into a seat in which somebody was hit just now: a gun has
 *   to be empty for AIC_GUN_WAIT s first (object variable "AIC_emptyAt").
 *   Where it is quiet (setting "keepPosts"): one gun a cycle, empty for AIC_GUN_QUIET s, by
 *   a man from anywhere in the place. A squad that left took its gunners with it. When
 *   AIC_GUN_TRIES men in a row have not got there it is left alone for AIC_GUN_REST s
 *   (object variable "AIC_gunTries": [men sent, when]).
 *   A gun at which two men were hit within a few minutes is left alone for a while
 *   (AIC_fnc_deadlyGun, setting "gunLossPause").
 *   In a place taken from the enemy (setting "takeOver") the guns he left behind count
 *   too, quiet or not: whoever is sent to one makes it ours ("AIC_fortSide"), and
 *   AIC_fnc_fortifyCycle builds on it instead of clearing it away.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - men sent
 *
 * Example:
 *   [_cmd] call AIC_fnc_manGuns;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {!(([_cmd, "keepGunsManned"] call AIC_fnc_getSetting) isEqualTo true)} || {!(([_cmd, "garrisonManStatics"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _keep = ([_cmd, "keepPosts"] call AIC_fnc_getSetting) isEqualTo true;
private _take = ([_cmd, "takeOver"] call AIC_fnc_getSetting) isEqualTo true;
private _sent = 0;
{
    private _obj = _x;
    private _pos = _obj getOrDefault ["pos", []];
    // (fought over: ours before, nobody's now)
    private _owner = _obj getOrDefault ["owner", sideUnknown];
    private _quiet = (time - (_obj getOrDefault ["alertTime", -1e6])) > AIC_STANDTO_HOLD;
    if (count _pos < 2 || {_quiet && {!(_keep || _take) || {_owner isNotEqualTo _side}}}
        || {_owner isNotEqualTo _side && {_owner isNotEqualTo sideUnknown || {(_obj getOrDefault ["prevOwner", sideUnknown]) isNotEqualTo _side}}}) then {continue};
    private _guns = (_pos nearEntities [["StaticWeapon"], (((_obj getOrDefault ["radius", 250]) min 200) max 30) + 50]) select {
        private _man = _x getVariable ["AIC_gunner", objNull];
        private _empty = alive _x && {!alive gunner _x} && {!alive _man || {(_man getVariable ["AIC_gunnerOf", objNull]) isNotEqualTo _x}
            // (his gunner lives, but has given up or lies wounded somewhere)
            || {_take && {_owner isEqualTo _side} && {(side group _man) isNotEqualTo _side}}};
        private _since = _x getVariable ["AIC_emptyAt", -1];
        // (asked every cycle: it notes whether the one who shot has been seen)
        private _deadly = [_cmd, _x] call AIC_fnc_deadlyGun;
        if (alive gunner _x) then {_x setVariable ["AIC_gunTries", nil]};
        (_x getVariable ["AIC_gunTries", [0, -1e6]]) params ["_tries", "_tried"];
        if (!_empty) then {if (_since >= 0) then {_x setVariable ["AIC_emptyAt", nil]}} else {if (_since < 0) then {_x setVariable ["AIC_emptyAt", time]}};
        _empty && {!_deadly} && {_since >= 0} && {(time - _since) >= ([AIC_GUN_WAIT, AIC_GUN_QUIET] select _quiet)}
            && {!_quiet || {_tries < AIC_GUN_TRIES} || {(time - _tried) >= AIC_GUN_REST}}
            && {(locked _x) != 2}
            && {if ((_x getVariable ["AIC_fortSide", _side]) isEqualTo _side) then {!_quiet || _keep || {_take && {_x getVariable ["AIC_takenOver", false]}}} else {_take && {_owner isEqualTo _side}}}
            && {getNumber (configOf _x >> "artilleryScanner") != 1}
            && {((magazinesAllTurrets _x) findIf {(_x select 2) > 0}) >= 0}
    };
    if (_guns isEqualTo []) then {continue};
    private _from = [_cmd, _pos] call AIC_fnc_nearestThreat;
    if (_from isEqualTo []) then {_from = [_cmd, _obj getOrDefault ["id", ""]] call AIC_fnc_alarmPos};
    if (_from isEqualTo []) then {_from = _pos};
    private _order = [];
    {_order pushBack [_x distance2D _from, _forEachIndex]} forEach _guns;
    _order sort true;
    private _n = 0;
    {
        private _gun = _guns select (_x select 1);
        if (_n >= ([AIC_GUNS_AT_ONCE, 1] select _quiet)) then {break};
        // (a dead man in the seat would be in the way)
        {if (!alive _x) then {[_x, "moveOut"] call AIC_fnc_do}} forEach crew _gun;
        private _man = [_cmd, _obj, _gun, false, [AIC_GUN_NEAR, 1e6] select _quiet, _quiet] call AIC_fnc_manGun;
        if (isNull _man) then {continue};
        if (_quiet) then {_gun setVariable ["AIC_gunTries", [((_gun getVariable ["AIC_gunTries", [0]]) select 0) + 1, time]]};
        if ((_gun getVariable ["AIC_fortSide", _side]) isNotEqualTo _side) then {
            _gun setVariable ["AIC_fortSide", _side, true];
            _gun setVariable ["AIC_takenOver", true];
        };
        _n = _n + 1;
        ["%1: a man of %2 takes over the empty %3 at '%4'", [_side, groupId group _man, typeOf _gun, _obj getOrDefault ["name", ""]]] call AIC_fnc_log;
    } forEach _order;
    _sent = _sent + _n;
} forEach ((_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap});
_sent
