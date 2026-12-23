/*
 * Name: AIC_fnc_pursuitCycle
 * Description:
 *   Pursuit (setting "pursuit"; once per commander cycle, after
 *   AIC_fnc_operationCycle). When a place has just been taken
 *   (objective key "takenTime", AIC_fnc_updateObjectives) and enemies are
 *   seen leaving it, up to AIC_PURSUE_GROUPS vehicle groups that are there go
 *   after them, if together they are AIC_PURSUE_ODDS times as strong as what
 *   is known of them. A squad has to be there to hold the place. How far and
 *   how long: AIC_fnc_pursueWatch. Once for each capture (objective key
 *   "pursued": the capture's time).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups sent after the enemy in this cycle
 *
 * Example:
 *   [_cmd] call AIC_fnc_pursuitCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "pursuit"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _taken = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
    && {(_now - (_x getOrDefault ["takenTime", -1e6])) < AIC_PURSUE_WINDOW}
    && {(_x getOrDefault ["pursued", -1]) isNotEqualTo (_x get "takenTime")}
};
if (_taken isEqualTo []) exitWith {0};

private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _sent = 0;
{
    private _obj = _x;
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _fleeing = [_cmd, _obj] call AIC_fnc_fleeingEnemies;
    if (_fleeing isEqualTo []) then {continue};
    private _their = 0;
    // (two men seen are seldom alone)
    {_their = _their + ((_x getOrDefault ["power", 0]) max ([0, AIC_PURSUE_LEAST] select ((_x getOrDefault ["type", ""]) isEqualTo "INF")))} forEach _fleeing;

    private _squadHere = false;
    private _order = [];
    {
        private _g = _x get "group";
        private _l = [_g, false] call AIC_fnc_groupLeader;
        if (isNull _l || {(_l distance2D _pos) > _radius + AIC_PURSUE_NEAR}) then {continue};
        private _task = _x getOrDefault ["task", ""];
        private _type = _x getOrDefault ["type", ""];
        if (_type isEqualTo "INF") then {
            if (isNull objectParent _l && {(_l distance2D _pos) < _radius} && {_task in ["ATTACK", "DEFEND", "REINFORCE", "SEARCH", "IDLE"]}) then {_squadHere = true};
            continue;
        };
        if (!(_type in ["MOTOR", "MECH", "ARMOR"]) || {!(_task in ["ATTACK", "DEFEND", "REINFORCE", "IDLE"])}
            || {!((_x getOrDefault ["objective", ""]) in [_id, ""])}
            || {(_x getOrDefault ["transportOnly", false]) isEqualTo true} || {(_x getOrDefault ["antiAir", false]) isEqualTo true}
            || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {_x getOrDefault ["opReserve", false]}
            || {(_x getOrDefault ["role", ""]) isEqualTo "QRF"} || {(_x getOrDefault ["strength", 1]) < AIC_PURSUE_STRENGTH}
            || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {count (_x getOrDefault ["recover", createHashMap]) > 0}
            || {_g getVariable ["AIC_hold", false]} || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
        private _v = vehicle _l;
        if (_v isEqualTo _l || {!canMove _v} || {(fuel _v) < 0.3} || {([_v, true] call AIC_fnc_vehicleWeapons) isEqualTo []}) then {continue};
        _order pushBack [_l distance2D (_fleeing select 0 get "pos"), _forEachIndex, _g, _x getOrDefault ["power", 0]];
    } forEach _records;
    if (!_squadHere || {_order isEqualTo []}) then {continue};
    _order sort true;
    _order = _order select [0, AIC_PURSUE_GROUPS];
    private _ours = 0;
    {_ours = _ours + (_x select 3)} forEach _order;
    if (_ours < AIC_PURSUE_ODDS * _their) then {continue};

    _obj set ["pursued", _obj get "takenTime"];
    private _groups = _order apply {_x select 2};
    {
        private _rec = (_cmd get "groupData") get (hashValue _x);
        [_cmd, _x, false] call AIC_fnc_setGroupSim;
        [_x] call AIC_fnc_clearWaypoints;
        [_x, false] call AIC_fnc_setMarch;
        [_x, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        [_x, "setCombatMode", "RED"] call AIC_fnc_do;
        [_x, "setSpeedMode", "FULL"] call AIC_fnc_do;
        {_rec set _x} forEach [
            ["task", "PURSUE"], ["taskPos", +_pos], ["taskTime", _now], ["objective", _id], ["lastPos", getPosATL (leader _x)], ["lastMoveTime", _now],
            ["vehPosts", false], ["inPark", false], ["overwatch", false], ["assaultRole", ""], ["garrisonToken", -1], ["garrisonDone", false]
        ];
        _rec deleteAt "hunt";
    } forEach _groups;
    [_cmd, _groups, _id] spawn AIC_fnc_pursueWatch;
    _sent = _sent + count _groups;
    ["%1: '%2' is taken, %3 go after the enemy (%4 seen leaving, strength %5 against %6)", [
        _side, _id, _groups apply {groupId _x}, count _fleeing, round _ours, round _their
    ]] call AIC_fnc_log;
} forEach _taken;

_sent
