/*
 * Name: AIC_fnc_resettle
 * Description:
 *   After a change of owner: what keeps the men of an infantry garrison at
 *   their positions (doStop, stance, pathfinding off) is lost with the old
 *   machine, and they set off for their places in the formation at once.
 *   Everybody who has a position (reached or still on his way to it) is halted
 *   there again, or sent back to it (AIC_fnc_postWatch halts him when he gets
 *   there). AIC_fnc_monitorGarrison does the rest (stance, where he looks,
 *   pathfinding) in the next cycle. A leader without a post of his own is left
 *   to his HOLD waypoint, gunners to their guns.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *
 * Returns:
 *   BOOL - true when there was somebody to settle
 *
 * Example:
 *   [_cmd, _group] call AIC_fnc_resettle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (!isServer || {isNull _group}) exitWith {false};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _token = _group getVariable ["AIC_orderToken", 0];
// (not "garrisonDone": with one man still on his way the others would be left to walk off)
if ((_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND" || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"}
    || {(_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo _token} || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}) exitWith {false};
private _leader = [_group, false] call AIC_fnc_groupLeader;
private _men = (units _group) select {
    alive _x && {!isPlayer _x} && {isNull objectParent _x} && {!(_x getVariable ["AIC_helping", false])}
    && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
    && {_x isNotEqualTo _leader || {_x getVariable ["AIC_sentry", false]} || {(_x getVariable ["AIC_buildingPos", []]) isNotEqualTo []}}
    && {(_x getVariable ["AIC_garrisonPos", []]) isNotEqualTo [] || {(_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo []}}
};
if (_men isEqualTo []) exitWith {false};
[_cmd, _group, false] call AIC_fnc_setGroupSim;
// whoever is noted as held may not be held on the new machine: noted and held anew
[_group, true, [], true] call AIC_fnc_garrisonPath;
private _here = [];
private _far = 0;
{
    private _man = _x;
    private _pos = _man getVariable ["AIC_garrisonPos", []];
    if (_pos isEqualTo []) then {_pos = _man getVariable "AIC_garrisonSpot"};
    {_man setVariable _x} forEach [["AIC_garrisonPos", _pos], ["AIC_garrisonHalt", nil], ["AIC_garrisonRetry", nil], ["AIC_garrisonStill", nil]];
    private _d = (ASLToAGL getPosASL _man) distance _pos;
    if (_d < 3) then {
        _man setVariable ["AIC_garrisonHalt", _pos];
        _here pushBack _man;
    } else {
        _far = _far max _d;
        [_man, "doMove", _pos] call AIC_fnc_do;
    };
} forEach _men;
if (_here isNotEqualTo []) then {[_here, "doStop"] call AIC_fnc_do};
{_rec set _x} forEach [["garrisonDone", false], ["garrisonTime", time], ["garrisonWalk", 90 + _far]];
if (_far > 0) then {[_group] spawn AIC_fnc_postWatch};
true
