/*
 * Name: AIC_fnc_settleArmour
 * Description:
 *   A place just taken keeps armour of its own (setting "settleArmour", off by default, needs "settleIn"): what comes to
 *   take it back brings vehicles, and in the battle final-long only vehicles stopped his IFVs. Each
 *   commander cycle, right after AIC_fnc_settleIn, for each place of ours taken less than AIC_SETTLE_TIME s
 *   ago, and on until AIC_SECURE_TIME s while enemies of AIC_BRIEF_ENEMY power have been seen near it in
 *   the last AIC_BRIEF_CALM s:
 *     - Of the groups with an IFV or a tank that are there and can fire, one stays; two if three or more
 *       are there in the first AIC_SETTLE_JOIN s. One that is the only one of the whole side goes on with
 *       the attack. IFVs before tanks, the nearest first. Nobody is fetched for it.
 *     - They get DEFEND at once and a post at the roads like every vehicle of a garrison
 *       (AIC_fnc_garrisonVehicles); records "settles", "settlesAt" (as in AIC_fnc_settleIn: no attack, no
 *       reserve, no transport) and "settlesArmour" (true).
 *     - One that is lost or gets another order is replaced by another one that is still there.
 *   Objective key "settleArmour" = [time of the capture, how many are to stay, the groups that do ([group,
 *   name] each), his first armed vehicle was seen (BOOL)]. The log says who stays, who leaves and why, and
 *   how many stood at a post when his first armed vehicle was seen within AIC_SETTLE_ARMOUR_SEEN m.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups that stay
 *
 * Example:
 *   [_cmd] call AIC_fnc_settleArmour;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _on = (["settleArmour", "settleIn", "manageGarrisons"] findIf {([_cmd, _x] call AIC_fnc_getSetting) isNotEqualTo true}) < 0;

// the vehicle of a group that can fight, objNull = none
private _fnc_vehicle = {
    private _vs = [];
    {private _v = objectParent _x; if (alive _x && {!isNull _v}) then {_vs pushBackUnique _v}} forEach units _this;
    private _i = _vs findIf {alive _x && {canFire _x} && {someAmmo _x} && {alive gunner _x} && {([_x, true] call AIC_fnc_vehicleWeapons) isNotEqualTo []}};
    if (_i < 0) then {objNull} else {_vs select _i}
};
// why a group no longer stays, "" = it does
private _fnc_gone = {
    params ["_g", "_id"];
    if (isNull _g || {({alive _x} count units _g) == 0}) exitWith {"it is lost"};
    private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
    if (isNull (_g call _fnc_vehicle)) exitWith {"its vehicle can no longer fight"};
    if ((_rec getOrDefault ["brokenUntil", -1]) > _now || {count (_rec getOrDefault ["recover", createHashMap]) > 0}) exitWith {"it falls back"};
    if ((_rec getOrDefault ["townJob", []]) isNotEqualTo []) exitWith {""};
    private _task = _rec getOrDefault ["task", ""];
    if ((_rec getOrDefault ["objective", ""]) isEqualTo _id && {_task in ["DEFEND", "PATROL", "PURSUE"]}) exitWith {""};
    format ["order %1 at '%2'", _task, _rec getOrDefault ["objective", ""]]
};
private _fnc_free = {{_this deleteAt _x} forEach ["settles", "settlesAt", "settlesArmour"]};

// ------------------------------------------------------------ places taken a short time ago
private _places = [];
private _marked = false;
{
    if !(_x isEqualType createHashMap) then {continue};
    private _state = _x getOrDefault ["settleArmour", []];
    if (_state isNotEqualTo []) then {_marked = true};
    private _ago = _now - (_x getOrDefault ["takenTime", -1e6]);
    if (_on && {_ago < AIC_SECURE_TIME} && {_ago < AIC_SETTLE_TIME || {_state isNotEqualTo []}} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
        && {(_x getOrDefault ["givenUntil", -1]) <= _now} && {count (_x getOrDefault ["pos", []]) >= 2}) then {_places pushBack _x};
} forEach (_cmd getOrDefault ["objectives", []]);
if (_places isEqualTo [] && {!_marked}) exitWith {0};

// his men and vehicles on the ground seen lately: [position, power, a vehicle with a gun]
private _seen = [];
{
    if (!(_x isEqualType createHashMap) || {(_now - (_x getOrDefault ["lastSeen", -1e6])) >= AIC_BRIEF_CALM} || {(_x getOrDefault ["airborne", false]) isEqualTo true}
        || {count (_x getOrDefault ["pos", []]) < 2}) then {continue};
    _seen pushBack [_x get "pos", _x getOrDefault ["power", 0], (_x getOrDefault ["type", ""]) in ["MECH", "ARMOR"] || {(_x getOrDefault ["type", ""]) isEqualTo "MOTOR" && {(_x getOrDefault ["power", 0]) >= 3}}];
} forEach (_cmd getOrDefault ["knownEnemies", []]);

// every group of the side with armour that can fight: hash values
private _armour = [];
{
    if (_y isEqualType createHashMap && {(_y getOrDefault ["type", ""]) in ["MECH", "ARMOR"]} && {!((_y getOrDefault ["transportOnly", false]) isEqualTo true)}
        && {!((_y getOrDefault ["antiAir", false]) isEqualTo true)} && {!isNull ((_y getOrDefault ["group", grpNull]) call _fnc_vehicle)}) then {_armour pushBack _x};
} forEach _groupData;
private _queued = [_cmd] call AIC_fnc_queuedGroups;

private _all = 0;
{
    private _obj = _x;
    private _id = _obj getOrDefault ["id", ""];
    private _name = _obj getOrDefault ["name", ""];
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _taken = _obj get "takenTime";
    private _ago = _now - _taken;
    private _state = _obj getOrDefault ["settleArmour", []];
    if (_state isEqualTo [] || {(_state select 0) isNotEqualTo _taken}) then {_state = [_taken, 0, [], false]};
    _state params ["", "_wants", "_stay", "_met"];

    // is anybody of his about? (after the first AIC_SETTLE_TIME s that alone keeps them there)
    private _near = 0;
    private _car = 1e9;
    {
        _x params ["_at", "_power", "_gun"];
        private _d = _at distance2D _pos;
        if (_d < _radius + AIC_OBJ_THREAT_RANGE) then {_near = _near + _power};
        if (_gun) then {_car = _car min _d};
    } forEach _seen;
    if (_ago >= AIC_SETTLE_TIME && {_near < AIC_BRIEF_ENEMY}) then {continue};

    _stay = _stay select {
        _x params ["_g", "_called"];
        private _why = [_g, _id] call _fnc_gone;
        if (_why isNotEqualTo "") then {
            ["%1: '%2': armour %3 leaves after %4 s: %5", [_side, _name, _called, round _ago, _why]] call AIC_fnc_log;
        };
        _why isEqualTo ""
    };
    private _groups = _stay apply {_x select 0};

    // who else is there: [tank, m, hash value]
    private _order = [];
    {
        private _rec = _groupData get _x;
        private _g = _rec get "group";
        if (_g in _groups || {(_rec getOrDefault ["objective", ""]) isNotEqualTo _id} || {!((_rec getOrDefault ["task", ""]) in ["ATTACK", "DEFEND", "PATROL"])}
            || {_x in _queued} || {(_rec getOrDefault ["opReserve", false]) isEqualTo true} || {(_rec getOrDefault ["role", ""]) isNotEqualTo ""}
            || {(_rec getOrDefault ["helpFor", ""]) isNotEqualTo ""} || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []} || {count (_rec getOrDefault ["recover", createHashMap]) > 0}
            || {(_rec getOrDefault ["brokenUntil", -1]) > _now} || {((units _g) findIf {isPlayer _x}) >= 0} || {!([_g] call AIC_fnc_mayTake)}) then {continue};
        private _d = (_g call _fnc_vehicle) distance2D _pos;
        if (_d < _radius * 1.5) then {_order pushBack [parseNumber ((_rec get "type") isEqualTo "ARMOR"), _d, _x]};
    } forEach _armour;
    _order sort true;

    // how many: by those there in the first minutes
    if (_ago < AIC_SETTLE_JOIN) then {
        private _there = count _stay + count _order;
        _wants = _wants max (switch (true) do {
            case (_there >= 3): {2};
            case (_there == 2 || {_there == 1 && {count _armour > 1}}): {1};
            default {0};
        });
    };
    {
        if (count _stay >= _wants) then {break};
        private _rec = _groupData get (_x select 2);
        private _g = _rec get "group";
        {_rec deleteAt _x} forEach ["rests", "restsAt", "briefed", "passes", "consolidateUntil"];
        if ((_rec get "task") isNotEqualTo "DEFEND") then {
            [_rec] call AIC_fnc_setIdle;
            [_cmd, _g, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder;
        };
        {_rec set _x} forEach [["home", _id], ["homeTime", _now]];
        _stay pushBack [_g, groupId _g];
        ["%1: '%2': armour %3 (%4) stays with the garrison, %5 s after the capture, %6 others are free", [
            _side, _name, groupId _g, typeOf (_g call _fnc_vehicle), round _ago, count _order - _forEachIndex - 1]] call AIC_fnc_log;
    } forEach _order;

    if (!_met && {_car < AIC_SETTLE_ARMOUR_SEEN}) then {
        _met = true;
        private _posted = {(((_x select 0) call _fnc_vehicle) getVariable ["AIC_vehPosted", false]) isEqualTo true} count _stay;
        ["%1: '%2': his first armed vehicle is seen %3 m away, %4 s after the capture: %5 of %6 armoured vehicles of the garrison stand at their posts", [
            _side, _name, round _car, round _ago, _posted, count _stay]] call AIC_fnc_log;
    };
    _all = _all + count _stay;
    _obj set ["settleArmour", [_taken, _wants, _stay, _met]];
    _obj set ["settleArmourAt", _now];
} forEach _places;

// ------------------------------------------------------------ the marks
private _holds = createHashMap; // hash value of a group -> [objective id, until when it is to stay]
{
    if !(_x isEqualType createHashMap) then {continue};
    private _state = _x getOrDefault ["settleArmour", []];
    if (_state isEqualTo []) then {continue};
    if ((_x getOrDefault ["settleArmourAt", -1]) isNotEqualTo _now) then {
        // (the time is over, or the place is lost)
        if ((_state select 1) > 0) then {["%1: '%2': its armour need not stay any more, %3 s after the capture", [_side, _x getOrDefault ["name", ""], round (_now - (_state select 0))]] call AIC_fnc_log};
        _x deleteAt "settleArmour";
        _x deleteAt "settleArmourAt";
        continue;
    };
    private _id = _x getOrDefault ["id", ""];
    private _until = ((_state select 0) + AIC_SETTLE_TIME) max (_now + AIC_SETTLE_ARMOUR_HOLD);
    {_holds set [hashValue (_x select 0), [_id, _until]]} forEach (_state select 2);
} forEach (_cmd getOrDefault ["objectives", []]);
{
    if !(_y isEqualType createHashMap) then {continue};
    private _rec = _y;
    if (_x in _holds) then {
        (_holds get _x) params ["_at", "_until"];
        {_rec set _x} forEach [["settles", _until], ["settlesAt", _at], ["settlesArmour", true]];
    } else {
        if ("settlesArmour" in _rec) then {_rec call _fnc_free};
    };
} forEach _groupData;

_all
