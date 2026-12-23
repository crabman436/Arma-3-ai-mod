/*
 * Name: AIC_fnc_armourPair
 * Description:
 *   Tanks and APCs of an assault in twos (setting "armourPairs"; server).
 *   The first call for a vehicle group (AIC_fnc_orderAssault) puts it
 *   together with the nearest one that is still alone, of its own type if
 *   there is one, and with the same part in the assault (its "roles"). They
 *   keep together until one of them is out of it: no vehicle left that
 *   drives, or another order. Then the other one looks for a new partner
 *   the next time this is called. A group with two or more vehicles that
 *   drive is a platoon of its own and stays by itself.
 *   The pairs are the assault's "armour", a list of HashMaps (missing: the
 *   setting is off): "groups" and "recs" (one or two), "range" (m from the
 *   middle of the objective within which only one of them moves at a time),
 *   and for AIC_fnc_followWatch "mover", "since", "from", "waits", "alone".
 *
 * Parameters:
 *   0: HASHMAP - the assault
 *   1: GROUP   - vehicle group
 *   2: HASHMAP - its record
 *
 * Returns:
 *   ARRAY - [pair, the other group, its record, true when this group is the
 *           second one], [] when it is alone
 *
 * Example:
 *   ([_assault, _group, _record] call AIC_fnc_armourPair) params [["_pair", createHashMap], ["_other", grpNull]];
 */

params [["_assault", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_record", createHashMap, [createHashMap]]];

private _list = _assault getOrDefault ["armour", -1];
if (!isServer || {isNull _group} || {!(_list isEqualType [])}) exitWith {[]};
private _id = _assault getOrDefault ["id", ""];
private _roles = _assault getOrDefault ["roles", createHashMap];

// one vehicle of its own that drives
private _fnc_one = {
    params ["_g"];
    private _vehs = [];
    {
        private _v = [_x] call AIC_fnc_vehicleOf;
        if (alive _x && {!isNull _v} && {_v isKindOf "LandVehicle"} && {([_v] call AIC_fnc_driverOf) isEqualTo _x} && {canMove _v}) then {_vehs pushBackUnique _v};
    } forEach (units _g);
    count _vehs == 1
};
// still in this assault
private _fnc_there = {
    params ["_g", "_r"];
    !isNull _g && {(_r getOrDefault ["task", ""]) isEqualTo "ATTACK"} && {(_r getOrDefault ["objective", ""]) isEqualTo _id} && {[_g] call _fnc_one}
};
private _fnc_result = {
    params ["_pair"];
    private _n = (_pair get "groups") find _group;
    [_pair, (_pair get "groups") select (1 - _n), (_pair get "recs") select (1 - _n), _n == 1]
};

private _i = _list findIf {_group in (_x get "groups")};
if (_i >= 0 && {count ((_list select _i) get "groups") == 2}) then {
    private _pair = _list select _i;
    private _n = 1 - ((_pair get "groups") find _group);
    if !([(_pair get "groups") select _n, (_pair get "recs") select _n] call _fnc_there) then {
        // the other one is out of it
        {(_pair get _x) deleteAt _n} forEach ["groups", "recs"];
    };
};
if (_i >= 0 && {count ((_list select _i) get "groups") == 2}) exitWith {[_list select _i] call _fnc_result};
if !([_group] call _fnc_one) exitWith {[]};

// alone: the nearest one that is alone too
private _role = _roles getOrDefault [hashValue _group, ""];
private _best = -1;
private _bestCost = 1e9;
{
    (_x get "groups") params [["_g", grpNull], ["_g2", grpNull]];
    private _r = (_x get "recs") param [0, createHashMap];
    if (!isNull _g2 || {_g isEqualTo _group} || {!([_g, _r] call _fnc_there)} || {(_roles getOrDefault [hashValue _g, ""]) isNotEqualTo _role}) then {continue};
    private _cost = ((leader _g) distance2D (leader _group)) + ([5000, 0] select ((_r getOrDefault ["type", ""]) isEqualTo (_record getOrDefault ["type", ""])));
    if (_cost < _bestCost) then {_bestCost = _cost; _best = _forEachIndex};
} forEach _list;
if (_best < 0) exitWith {
    if (_i < 0) then {_list pushBack createHashMapFromArray [["groups", [_group]], ["recs", [_record]]]};
    []
};
private _pair = _list select _best;
(_pair get "groups") pushBack _group;
(_pair get "recs") pushBack _record;
{_pair deleteAt _x} forEach ["mover", "waits", "alone"];
if (_i >= 0) then {_list deleteAt _i};
["armour: %1 and %2 stay together at '%3'", [groupId ((_pair get "groups") select 0), groupId _group, _id]] call AIC_fnc_log;
[_pair] call _fnc_result
