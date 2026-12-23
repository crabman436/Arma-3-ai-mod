/*
 * Name: AIC_fnc_needCycle
 * Description:
 *   Keeps account of what the side is short of, for the log and for whoever
 *   wants to know how its supply works (server; once per commander cycle,
 *   after all services). It only looks, it orders nothing. One line in the
 *   log when a vehicle or a squad first needs something and one when it has
 *   got it or is lost:
 *     - Vehicles of the squads and aircraft: ammunition, fuel, repair as in
 *       AIC_fnc_vehicleNeeds; those of a group are looked at every
 *       AIC_NEED_CHECK s, one in need in every cycle.
 *     - Squads on foot: below AIC_AMMO_LOW of their ammunition (record key
 *       "ammo", AIC_fnc_squadAmmoCycle), until they are above AIC_AMMO_TOPUP.
 *   Commander keys: "needs", HashMap hash -> HashMap "of" (vehicle or group),
 *   "group" (name), "what" (list), "since", "manned" (last seen with a crew of
 *   the side or under tow); "needLog", the last AIC_NEED_LOG_MAX that ended:
 *   [type of vehicle or "squad", group, what, since, until, "served" / "lost"].
 *   "served" says that nothing is below its limit any more, not that all is
 *   full; "lost" is also a vehicle left without a crew for AIC_NEED_LEFT s or
 *   taken by another side, and a squad that has joined another one.
 *   Nothing is looked at in the opening (that one runs in one piece).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - vehicles and squads in need now
 *
 * Example:
 *   [_cmd] call AIC_fnc_needCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _needs = _cmd getOrDefault ["needs", createHashMap, true];
private _log = _cmd getOrDefault ["needLog", [], true];
private _now = time;
if ((_cmd getOrDefault ["opening", false]) isEqualTo true) exitWith {count _needs};

private _fnc_where = {
    params ["_p"];
    private _base = [_cmd, [_cmd, _p] call AIC_fnc_nearestBase] call AIC_fnc_getObjective;
    if (count _base == 0) exitWith {format ["at %1", mapGridPosition _p]};
    format ["at %1, %2 m from '%3'", mapGridPosition _p, round (_p distance2D (_base get "pos")), _base getOrDefault ["name", ""]]
};
private _fnc_name = {
    params ["_of"];
    if (_of isEqualType objNull) then {typeOf _of} else {"squad"}
};

// --- those known to be in need ----------------------------------------------------------------
{
    private _key = _x;
    private _e = _needs get _key;
    private _of = _e get "of";
    private _end = "";
    if (_of isEqualType objNull) then {
        if (!isNull _of && {!isNull (_of getVariable ["AIC_towBy", grpNull])}) then {_e set ["manned", _now]};
        if (isNull _of || {!alive _of} || {(_now - (_e get "manned")) > AIC_NEED_LEFT}
            || {((crew _of) findIf {alive _x && {!captive _x} && {(side (group _x)) isNotEqualTo _side}}) >= 0}) then {_end = "lost"} else {
            private _what = [_of] call AIC_fnc_vehicleNeeds;
            if (_what isEqualTo []) then {_end = "served"} else {{(_e get "what") pushBackUnique _x} forEach _what};
        };
    } else {
        private _rec = if (isNull _of) then {createHashMap} else {(_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _of, createHashMap]};
        if (count _rec == 0) then {_end = "lost"} else {
            if ((_rec getOrDefault ["ammo", 1]) >= AIC_AMMO_TOPUP) then {_end = "served"};
        };
    };
    if (_end isEqualTo "") then {continue};
    _needs deleteAt _key;
    _log pushBack [_e get "type", _e get "group", _e get "what", _e get "since", _now, _end];
    ["%1: %2 of %3 %4 after %5 s (%6)", [_side, _e get "type", _e get "group", ["is lost", "has what it needed"] select (_end isEqualTo "served"),
        round (_now - (_e get "since")), (_e get "what") joinString ", "]] call AIC_fnc_log;
} forEach (keys _needs);
if (count _log > AIC_NEED_LOG_MAX) then {_log deleteRange [0, (count _log) - AIC_NEED_LOG_MAX]};

// --- new ones ---------------------------------------------------------------------------------------
{
    private _rec = _x;
    if (!(_rec isEqualType createHashMap) || {isNull (_rec getOrDefault ["group", grpNull])}) then {continue};
    private _g = _rec get "group";
    private _found = [];
    if ((_rec getOrDefault ["type", ""]) isEqualTo "INF") then {
        if ((_rec getOrDefault ["ammo", 1]) < AIC_AMMO_LOW) then {_found pushBack [_g, ["ammo"], format ["%1 %2 left", round (100 * (_rec get "ammo")), "%"]]};
    } else {
        if ((_now - (_rec getOrDefault ["needAt", -1e6])) < AIC_NEED_CHECK || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}) then {continue};
        _rec set ["needAt", _now];
        private _seen = [];
        {
            private _v = objectParent _x;
            if (isNull _v) then {_v = _x getVariable ["AIC_dismounted", objNull]};
            if (isNull _v) then {_v = _x getVariable ["AIC_rest", objNull]};
            if (isNull _v) then {_v = assignedVehicle _x};
            if (!alive _x || {isNull _v} || {!alive _v} || {_v isKindOf "StaticWeapon"} || {_v in _seen}) then {continue};
            _seen pushBack _v;
            if ((hashValue _v) in _needs) then {(_needs get (hashValue _v)) set ["manned", _now]; continue};
            private _what = [_v] call AIC_fnc_vehicleNeeds;
            if (_what isNotEqualTo []) then {_found pushBack [_v, _what, format ["fuel %1 %3, damage %2 %3", round (100 * fuel _v), round (100 * damage _v), "%"]]};
        } forEach (units _g);
    };
    {
        _x params ["_of", "_what", "_detail"];
        private _key = hashValue _of;
        if (_key in _needs) then {continue};
        private _type = [_of] call _fnc_name;
        _needs set [_key, createHashMapFromArray [["of", _of], ["type", _type], ["group", groupId _g], ["what", +_what], ["since", _now], ["manned", _now]]];
        private _l = [_g, false] call AIC_fnc_groupLeader;
        ["%1: %2 of %3 needs %4 (%5), %6, %7", [_side, _type, groupId _g, _what joinString ", ", _detail, _rec getOrDefault ["task", ""],
            [if (_of isEqualType objNull) then {getPosATL _of} else {getPosATL _l}] call _fnc_where]] call AIC_fnc_log;
    } forEach _found;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

count _needs
