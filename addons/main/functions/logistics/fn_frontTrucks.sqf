/*
 * Name: AIC_fnc_frontTrucks
 * Description:
 *   In calm times a truck stands near the front instead of at the main base (server;
 *   settings "ridesForAttack" and "manageGarrisons"; every commander cycle): its way
 *   to the squads takes longer than all the rest of a ride. With two transport
 *   trucks or more one, with four or more two (AIC_FRONT_TRUCKS), and the main
 *   base always keeps one.
 *   Where: with the reserve of the operation, else with a quick-reaction force
 *   that is not at the main base, else at the place with the most squads (two
 *   at least; of equal ones the one nearest to the enemy), since help comes from
 *   there. Only a place that is ours, quiet (AIC_fnc_placeCalm) and more than
 *   "transportMinDistance" from the main base.
 *   The truck gets the record key "frontHome" (the place). AIC_fnc_garrisonCycle
 *   takes that as its home: it drives there and parks (AIC_fnc_parkVehicles),
 *   also after a ride. When the place is attacked, lost or given up, or the truck
 *   is pulled back because of its losses, it belongs to a base again.
 *   A truck told to stay (group variable "AIC_hold") gets no such place, and
 *   one that has it keeps it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - trucks that belong to a place at the front
 *
 * Example:
 *   [_cmd] call AIC_fnc_frontTrucks;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _on = (["ridesForAttack", "useTransport", "manageGarrisons"] findIf {!(([_cmd, _x] call AIC_fnc_getSetting) isEqualTo true)}) < 0;

private _trucks = [];
{
    private _front = _x getOrDefault ["frontHome", ""];
    private _g = _x get "group";
    if (_g getVariable ["AIC_hold", false]) then {continue};
    private _v = [[_g, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    private _fit = (_x getOrDefault ["transportOnly", false]) isEqualTo true && {!isNull _v} && {_v isKindOf "LandVehicle"} && {alive _v} && {canMove _v}
        && {alive (driver _v)} && {(damage _v) < 0.5} && {(_x getOrDefault ["task", ""]) isNotEqualTo "RETREAT"} && {([_v] call AIC_fnc_supplyRoles) isEqualTo []} && {!(_g getVariable ["AIC_exclude", false])};
    if (_front isNotEqualTo "") then {
        private _obj = [_cmd, _front] call AIC_fnc_getObjective;
        if (!_on || {!_fit} || {(_obj getOrDefault ["owner", sideUnknown]) isNotEqualTo _side} || {(_obj getOrDefault ["givenUntil", -1]) > time} || {[_cmd, _front] call AIC_fnc_placeAttacked}) then {
            _x deleteAt "frontHome";
            ["%1: the truck of %2 does not stay at '%3' any more", [_side, groupId _g, _front]] call AIC_fnc_log;
        };
    };
    if (_fit) then {_trucks pushBack [_x, _v]};
} forEach _records;
if (!_on) exitWith {0};

private _have = _trucks select {"frontHome" in (_x select 0)};
private _want = switch (true) do {
    case (count _trucks >= 4): {AIC_FRONT_TRUCKS};
    case (count _trucks >= 2): {1};
    default {0};
};
// (others were lost: the main base gets one back)
while {count _have > _want} do {((_have deleteAt 0) select 0) deleteAt "frontHome"};
if (count _have >= _want) exitWith {count _have};
// nobody is moved while the trucks are needed
if ([_cmd, true] call AIC_fnc_ridesWanted || {([_cmd] call AIC_fnc_helpWanted) isNotEqualTo [[], []]}) exitWith {count _have};

private _hq = AIC_BASE_ID;
if ((([_cmd, _hq] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown]) isNotEqualTo _side) then {_hq = [_cmd, _cmd getOrDefault ["hq", []]] call AIC_fnc_nearestBase};
private _hqPos = ([_cmd, _hq] call AIC_fnc_getObjective) getOrDefault ["pos", []];
if (count _hqPos < 2) exitWith {count _have};
private _min = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;

// --- where -----------------------------------------------------------------------------------
private _places = _have apply {(_x select 0) get "frontHome"};
if ((_records findIf {(_x getOrDefault ["opReserve", false]) isEqualTo true}) >= 0) then {_places pushBack ((_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["place", ""])};
{if ((_x getOrDefault ["role", ""]) isEqualTo "QRF") then {_places pushBack (_x getOrDefault ["qrfBase", ""])}} forEach _records;
private _squads = createHashMap;
{
    private _home = _x getOrDefault ["home", ""];
    if ((_x getOrDefault ["type", ""]) isEqualTo "INF" && {_home isNotEqualTo ""} && {(_x getOrDefault ["brokenUntil", -1]) <= time}) then {_squads set [_home, (_squads getOrDefault [_home, 0]) + 1]};
} forEach _records;
private _enemy = ((_cmd getOrDefault ["objectives", []]) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
}) apply {_x get "pos"};
private _most = [];
{
    if (_y < 2) then {continue};
    private _p = ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["pos", []];
    if (count _p < 2) then {continue};
    private _to = 1e6;
    {_to = _to min (_p distance2D _x)} forEach _enemy;
    _most pushBack [-_y, _to, _x];
} forEach _squads;
_most sort true;
_places append (_most apply {_x select 2});
private _k = _places findIf {
    private _p = ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["pos", []];
    _x isNotEqualTo _hq && {count _p >= 2} && {(_p distance2D _hqPos) > _min} && {[_cmd, _x] call AIC_fnc_placeCalm}
        && {(([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["givenUntil", -1]) <= time}
};
if (_k < 0) exitWith {count _have};
private _place = _places select _k;
private _pos = ([_cmd, _place] call AIC_fnc_getObjective) get "pos";

// --- which one: the nearest that has nothing to do, not the last one of the main base ------------
private _atHq = {((_x select 0) getOrDefault ["home", ""]) isEqualTo _hq && {!("frontHome" in (_x select 0))}} count _trucks;
private _order = [];
{
    _x params ["_rec", "_v"];
    private _g = _rec get "group";
    if ("frontHome" in _rec || {!((_rec getOrDefault ["task", ""]) in ["IDLE", "DEFEND"])} || {"recover" in _rec} || {(fuel _v) < 0.3}
        || {((crew _v) findIf {(group _x) isNotEqualTo _g}) >= 0} || {_atHq < 2 && {(_rec getOrDefault ["home", ""]) isEqualTo _hq}}) then {continue};
    _order pushBack [_v distance2D _pos, _forEachIndex];
} forEach _trucks;
if (_order isEqualTo []) exitWith {count _have};
_order sort true;
(_trucks select ((_order select 0) select 1)) params ["_rec", "_v"];
_rec set ["frontHome", _place];
["%1: the truck of %2 (%3) stands at '%4' from now on, %5 m from it", [_side, groupId (_rec get "group"), typeOf _v, _place, round (_v distance2D _pos)]] call AIC_fnc_log;
count _have + 1
