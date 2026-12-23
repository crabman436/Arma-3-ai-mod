/*
 * Name: AIC_fnc_squadAmmoCycle
 * Description:
 *   Squads run low on ammunition and are filled up again (server; setting
 *   "squadAmmo"; once per commander cycle). Record key "ammo": what is left,
 *   0..1 (AIC_fnc_squadAmmo), looked at again after every contact and at
 *   most every AIC_AMMO_CHECK s while the contact lasts (every second cycle
 *   with the usual 30 s: a squad is known to be low up to 30 s later).
 *     1. Low squads (below AIC_AMMO_TOPUP) not in contact for 60 s are
 *        filled up at a held base (out of its store, AIC_fnc_baseStock) or
 *        within AIC_AMMO_REACH m of a supply point with ammunition
 *        (AIC_fnc_supplyPoints).
 *     2. A squad below AIC_AMMO_LOW with neither gets an ammunition truck
 *        sent (AIC_fnc_errandStart, kind "AMMO"), one new one per cycle; it
 *        fills up every squad of ours within AIC_AMMO_REACH m.
 *   A stored squad (AIC_fnc_cacheGroup) keeps what it had left and is brought
 *   back when it is filled up.
 *   A squad with little left counts for less (record "power",
 *   AIC_fnc_updateGroups), and below AIC_AMMO_OUT it is sent into no attack
 *   (AIC_fnc_availableGroups).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - squads filled up
 *
 * Example:
 *   [_cmd] call AIC_fnc_squadAmmoCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _on = ([_cmd, "squadAmmo"] call AIC_fnc_getSetting) isEqualTo true;
if (!_on) exitWith {
    {
        _x deleteAt "ammo";
        if (((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AMMO") then {[_cmd, _x] call AIC_fnc_errandEnd};
    } forEach _records;
    0
};

private _filled = 0;
private _fnc_fill = {
    params ["_rec", "_from"];
    private _g = _rec get "group";
    [_cmd, _g] call AIC_fnc_uncacheGroup;
    [_g, true] call AIC_fnc_squadAmmo;
    ["%1: group %2 fills up its ammunition (%3 %4 left) %5", [_side, groupId _g, round (100 * (_rec getOrDefault ["ammo", 1])), "%", _from]] call AIC_fnc_log;
    _rec set ["ammo", 1];
    _rec set ["ammoAt", _now];
    _filled = _filled + 1;
};

// ---------------------------------------------------------------------------
// who is low
// ---------------------------------------------------------------------------
private _low = [];
{
    if (!((_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH"]) || {(_x getOrDefault ["transportOnly", false]) isEqualTo true}) then {continue};
    private _engaged = _x getOrDefault ["lastEngaged", -1e6];
    // (looked at once to note what the men carry, then only after contacts; not while they are stored)
    // (while the shooting goes on in every second cycle only: every magazine of every man is counted)
    if ((_x getOrDefault ["cache", []]) isEqualTo [] && {!("ammoAt" in _x) || {_engaged > (_x get "ammoAt") - 60 && {(_now - (_x get "ammoAt")) >= AIC_AMMO_CHECK}}}) then {
        _x set ["ammo", [_x get "group"] call AIC_fnc_squadAmmo];
        _x set ["ammoAt", _now];
    };
    if ((_x getOrDefault ["ammo", 1]) < AIC_AMMO_TOPUP && {(_now - _engaged) > 60}) then {_low pushBack _x};
} forEach _records;

// ---------------------------------------------------------------------------
// 1. filled up where they are
// ---------------------------------------------------------------------------
private _wanting = [];
if (_low isNotEqualTo []) then {
    private _points = ([_cmd] call AIC_fnc_supplyPoints) select {"ammo" in (_x select 1)};
    private _bases = (_cmd getOrDefault ["objectives", []]) select {
        _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
    };
    {
        private _rec = _x;
        private _l = [_rec get "group", false] call AIC_fnc_groupLeader;
        if (isNull _l) then {continue};
        private _need = AIC_AMMO_SQUAD * (1 - (_rec get "ammo"));
        private _i = _bases findIf {((_x get "pos") distance2D _l) < ((_x getOrDefault ["radius", 300]) max 150)};
        if (_i >= 0 && {([_cmd, _bases select _i, "ammo", _need] call AIC_fnc_baseStock) > 0.5 * _need}) then {
            [_rec, format ["at '%1'", (_bases select _i) get "id"]] call _fnc_fill;
            continue;
        };
        _i = _points findIf {((_x select 0) distance2D _l) < AIC_AMMO_REACH};
        if (_i >= 0) then {
            private _src = (_points select _i) select 2;
            if (!isNull _src && {((_points select _i) select 3) isEqualTo "TRUCK"}) then {[_src, "ammo", (([_src] call AIC_fnc_truckCargo) select 2) - _need] call AIC_fnc_truckCargo};
            [_rec, "at a supply point"] call _fnc_fill;
            continue;
        };
        if ((_rec get "ammo") < AIC_AMMO_LOW && {(_rec getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]}) then {_wanting pushBack [_rec get "ammo", _forEachIndex]};
    } forEach _low;
};

// ---------------------------------------------------------------------------
// 2. trucks with ammunition
// ---------------------------------------------------------------------------
private _going = [];
{
    private _rec = _x;
    private _errand = _rec getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "AMMO") then {continue};
    ([_cmd, _rec] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "LOST") then {
        _rec deleteAt "errand";
        if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_rec, true] call AIC_fnc_setIdle};
        continue;
    };
    if (_state isEqualTo "BACK") then {
        ["%1: the ammunition truck turns back: %2", [_side, _detail]] call AIC_fnc_log;
        [_cmd, _rec] call AIC_fnc_errandEnd;
        continue;
    };
    _going pushBack (_errand get "pos");
    if (_state isEqualTo "GO" || {_detail < AIC_SUPPLY_WORK_TIME}) then {continue};
    private _truck = objectParent ([_rec get "group", false] call AIC_fnc_groupLeader);
    private _cargo = ([_truck] call AIC_fnc_truckCargo) select 2;
    {
        private _l = [_x get "group", false] call AIC_fnc_groupLeader;
        if (isNull _l || {(_l distance2D _truck) > AIC_AMMO_REACH} || {(_x getOrDefault ["ammo", 1]) >= AIC_AMMO_TOPUP}) then {continue};
        private _need = AIC_AMMO_SQUAD * (1 - (_x get "ammo"));
        if (_cargo < 0.5 * _need) exitWith {};
        _cargo = (_cargo - _need) max 0;
        [_x, "from the truck"] call _fnc_fill;
    } forEach _low;
    [_truck, "ammo", _cargo] call AIC_fnc_truckCargo;
    [_cmd, _rec] call AIC_fnc_errandEnd;
} forEach _records;

if (_wanting isNotEqualTo []) then {
    _wanting sort true;
    {
        private _rec = _low select (_x select 1);
        private _l = [_rec get "group", false] call AIC_fnc_groupLeader;
        private _pos = getPosATL _l;
        if ((_going findIf {(_x distance2D _pos) < AIC_AMMO_REACH}) >= 0 || {([_cmd, _pos, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {continue};
        ([_cmd, _pos, AIC_EVAC_RANGE, "ammo"] call AIC_fnc_errandTruck) params [["_tRec", createHashMap], ["_truck", objNull]];
        if (isNull _truck) exitWith {};
        if ([_cmd, _tRec, "AMMO", _pos, 60] call AIC_fnc_errandStart) then {
            ["%1: %2 takes ammunition to group %3, %4 m away", [_side, typeOf _truck, groupId (_rec get "group"), round (_truck distance2D _pos)]] call AIC_fnc_log;
        };
        break;
    } forEach _wanting;
};

_filled
