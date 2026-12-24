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
 *     3. Before an attack (setting "ammoBeforeAttack") one is also sent to a
 *        squad below AIC_AMMO_LOW that waits at the assembly area, first of
 *        all, and to one below AIC_AMMO_TOPUP that holds a place just taken
 *        (record "consolidateUntil"), if it gets there while the squad is still
 *        there. Record "ammoDue": when the truck on its way to that squad will
 *        have filled it up (its turn is next: now); the assault waits for it if
 *        that is soon enough (AIC_fnc_assaultCycle).
 *     After a truck was lost or turned back no other goes to that place for
 *     AIC_ERRAND_PAUSE s (AIC_fnc_errandPause): the squad gets no "ammoDue",
 *     so its attack goes in without it. Commander key "ammoTrucks": the trucks
 *     on their way, to notice one that dies with its crew.
 *   A stored squad (AIC_fnc_cacheGroup) keeps what it had left and is brought
 *   back when it is filled up.
 *   A squad in one group with its tank is looked at too (more than
 *   AIC_CREW_MEN men for each of its vehicles), a tank crew alone is not.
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
    {_cmd deleteAt _x} forEach ["ammoTrucks", "errandPauses"];
    {
        _x deleteAt "ammo";
        if (((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AMMO") then {[_cmd, _x] call AIC_fnc_errandEnd};
    } forEach _records;
    0
};

private _before = ([_cmd, "ammoBeforeAttack"] call AIC_fnc_getSetting) isEqualTo true;
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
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
    _x deleteAt "ammoDue";
    private _type = _x getOrDefault ["type", ""];
    // (a tank with a squad in its group: more men than its crews)
    if (!(_type in ["INF", "MOTOR", "MECH"] || {_type isEqualTo "ARMOR" && {({alive _x} count (units (_x get "group"))) > AIC_CREW_MEN * ((count (_x getOrDefault ["ownVehicles", []])) max 1)}})
        || {(_x getOrDefault ["transportOnly", false]) isEqualTo true}) then {
        // (not looked at any more: what its rifles had left must not keep the tank out of attacks; a stored one keeps it)
        if ((_x getOrDefault ["cache", []]) isEqualTo []) then {_x deleteAt "ammo"; _x deleteAt "ammoAt"};
        continue;
    };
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
        private _dry = (_rec get "ammo") < AIC_AMMO_LOW;
        private _task = _rec getOrDefault ["task", ""];
        // [0 at the assembly area, 1 as always, 2 holding a place just taken, what is left, who, until when he is there]
        switch (true) do {
            case (_dry && {_task in ["IDLE", "DEFEND", "PATROL"]}): {_wanting pushBack [1, _rec get "ammo", _forEachIndex, 1e9]};
            case (!_before): {};
            case (_dry && {_task isEqualTo "ATTACK"} && {(_rec getOrDefault ["staged", false]) isEqualTo true}): {
                private _spot = _rec getOrDefault ["stagePos", []];
                // (not once the attack is on: its reserve waits there too)
                if (count _spot >= 2 && {(_l distance2D _spot) < 120}
                    && {((_assaults getOrDefault [_rec getOrDefault ["objective", ""], createHashMap]) getOrDefault ["state", ""]) isEqualTo "STAGE"}) then {
                    _wanting pushBack [0, _rec get "ammo", _forEachIndex, 1e9];
                };
            };
            case (_task in ["IDLE", "DEFEND"] && {((_rec getOrDefault ["consolidateUntil", -1]) max (_rec getOrDefault ["settles", -1]) max (_rec getOrDefault ["rests", -1])) > _now}): {
                _wanting pushBack [2, _rec get "ammo", _forEachIndex, (_rec getOrDefault ["consolidateUntil", -1]) max (_rec getOrDefault ["settles", -1]) max (_rec getOrDefault ["rests", -1])];
            };
            default {};
        };
    } forEach _low;
};

// ---------------------------------------------------------------------------
// 2. trucks with ammunition
// ---------------------------------------------------------------------------
private _going = [];
// group hash -> [where it goes, truck]: a truck that dies with its crew leaves no record behind (as in AIC_fnc_convoyCycle)
private _sentOut = _cmd getOrDefault ["ammoTrucks", createHashMap];
private _onWay = createHashMap;
private _fnc_failed = {
    params ["_to", "_why"];
    [_cmd, "AMMO", _to, true] call AIC_fnc_errandPause;
    ["%1: no ammunition truck to %2 for the next %3 s, the last one: %4", [_side, mapGridPosition _to, AIC_ERRAND_PAUSE, _why]] call AIC_fnc_log;
};
{
    private _rec = _x;
    private _errand = _rec getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "AMMO") then {continue};
    private _key = hashValue (_rec get "group");
    _sentOut deleteAt _key;
    ([_cmd, _rec] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "LOST") then {
        _rec deleteAt "errand";
        // (with another order nothing has happened to it)
        if (_detail isNotEqualTo "another order") then {[_errand get "pos", _detail] call _fnc_failed};
        if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_rec, true] call AIC_fnc_setIdle};
        continue;
    };
    if (_state isEqualTo "BACK") then {
        ["%1: the ammunition truck turns back: %2", [_side, _detail]] call AIC_fnc_log;
        [_errand get "pos", _detail] call _fnc_failed;
        [_cmd, _rec] call AIC_fnc_errandEnd;
        continue;
    };
    // (also while its driver stands beside it: with objNull a whole truck would count as lost below)
    private _truck = [[_rec get "group", false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    private _to = _errand get "pos";
    _going pushBack [_to, _now + AIC_SUPPLY_WORK_TIME + (if (_state isEqualTo "GO") then {(_truck distance2D _to) / AIC_AMMO_DRIVE} else {0})];
    if (_state isEqualTo "GO" || {_detail < AIC_SUPPLY_WORK_TIME}) then {_onWay set [_key, [_to, _truck]]; continue};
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

{
    _y params ["_to", "_truck"];
    // (not one that is no longer commanded, with a player in it for example)
    if (!alive _truck || {((crew _truck) findIf {alive _x}) < 0}) then {[_to, "destroyed with its crew"] call _fnc_failed};
} forEach _sentOut;

if (_wanting isNotEqualTo []) then {
    _wanting sort true;
    private _none = 0; // (no truck to be had: perhaps only the road to that one is closed)
    private _sent = false;
    {
        _x params ["_rank", "", "_i", "_until"];
        private _rec = _low select _i;
        private _l = [_rec get "group", false] call AIC_fnc_groupLeader;
        private _pos = getPosATL _l;
        private _k = _going findIf {((_x select 0) distance2D _pos) < AIC_AMMO_REACH};
        if (_k >= 0) then {_rec set ["ammoDue", (_going select _k) select 1]; continue};
        if (_none > 2 || {_sent && {_rank != 0}} || {([_cmd, _pos, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {continue};
        if ([_cmd, "AMMO", _pos] call AIC_fnc_errandPause) then {continue};
        // (one truck at a look: this one's turn is next)
        if (_sent) then {_rec set ["ammoDue", _now]; continue};
        ([_cmd, _pos, AIC_EVAC_RANGE, "ammo"] call AIC_fnc_errandTruck) params [["_tRec", createHashMap], ["_truck", objNull]];
        if (isNull _truck) then {_none = _none + 1; continue};
        private _due = _now + AIC_SUPPLY_WORK_TIME + (_truck distance2D _pos) / AIC_AMMO_DRIVE;
        if (_due > _until) then {continue};
        if ([_cmd, _tRec, "AMMO", _pos, 60] call AIC_fnc_errandStart) then {
            ["%1: %2 takes ammunition to group %3, %4 m away%5", [_side, typeOf _truck, groupId (_rec get "group"), round (_truck distance2D _pos), [" at its assembly area", "", " before it goes on"] select _rank]] call AIC_fnc_log;
            _going pushBack [_pos, _due];
            _onWay set [hashValue (_tRec get "group"), [_pos, _truck]];
            _rec set ["ammoDue", _due];
        };
        _sent = true;
    } forEach _wanting;
};
_cmd set ["ammoTrucks", _onWay];

_filled
