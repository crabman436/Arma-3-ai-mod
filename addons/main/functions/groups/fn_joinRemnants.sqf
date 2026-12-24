/*
    Function: AIC_fnc_joinRemnants

    Description:
        What is left of two broken squads that wait at the same rally spot
        becomes one squad (setting "fallBackTogether", called by
        AIC_fnc_recoverCycle for a squad in phase WAIT). The squad joins when
        it has lost half of its men or more, and the other one, waiting there
        as well and no smaller, stays within its own full strength (or the
        strength of this one, if that was bigger). One lift takes them home
        then, and one squad is filled up there instead of two. Not while one of
        them is in contact, nor with a group that has "AIC_noSplit". A squad that
        has just taken others in ("joinedAt") is left alone for AIC_JOIN_SETTLE s:
        on a headless client its men are counted right only after a moment.

    Parameters:
        0: HASHMAP - commander
        1: HASHMAP - group record of the waiting squad

    Returns:
        BOOL - true when its men have joined another squad

    Example:
        if ([_cmd, _rec] call AIC_fnc_joinRemnants) then { continue };
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

private _group = _rec getOrDefault ["group", grpNull];
private _rc = _rec getOrDefault ["recover", createHashMap];
private _spot = _rc getOrDefault ["spot", []];
private _full = _rec getOrDefault ["initialSize", 0];
private _size = [_rec] call AIC_fnc_squadSize;
if (!isServer || { isNull _group } || { count _spot < 2 } || { _size < 1 } || { _size > _full / 2 }) exitWith { false };
if (((units _group) findIf { isPlayer _x || { alive _x && { !isNull objectParent _x } } }) >= 0) exitWith { false };
// who can join or be joined now: calm, not set apart by the mission, his men counted right
private _fnc_free = {
    params ["_r"];
    !((_r get "group") getVariable ["AIC_noSplit", false])
    && { [_r get "group"] call AIC_fnc_mayTake } // (told to stay: its last men go back to their post)
    && { !("crewLost" in _r) } // (a crew without its vehicle is no squad)
    && { !([_r] call AIC_fnc_ownerMoves) }
    && { (time - (_r getOrDefault ["lastEngaged", -1e6])) > 60 }
    && { (time - (_r getOrDefault ["joinedAt", -1e6])) > AIC_JOIN_SETTLE }
};
if !([_rec] call _fnc_free) exitWith { false };
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith { false };

private _best = createHashMap;
private _most = 0;
{
    private _g = _x getOrDefault ["group", grpNull];
    private _his = _x getOrDefault ["recover", createHashMap];
    if (isNull _g || { _g isEqualTo _group } || { count _his == 0 } || { (_his getOrDefault ["phase", ""]) isNotEqualTo "WAIT" }
        || { (_x getOrDefault ["type", ""]) isNotEqualTo "INF" } || { (_x getOrDefault ["task", ""]) isNotEqualTo "DEFEND" }
        || { !([_x] call _fnc_free) }) then { continue };
    private _s = _his getOrDefault ["spot", []];
    if (count _s < 2 || { (_s distance2D _spot) > 50 }) then { continue };
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || { (_l distance2D _leader) > AIC_RECOVER_ARRIVE } || { (groupOwner _g) isNotEqualTo (groupOwner _group) }
        || { ((units _g) findIf { isPlayer _x || { alive _x && { !isNull objectParent _x } } }) >= 0 }) then { continue };
    private _n = [_x] call AIC_fnc_squadSize;
    if (_n < _size || { _n <= _most } || { _n + _size > ((_x getOrDefault ["initialSize", 0]) max _full) }) then { continue };
    _most = _n;
    _best = _x;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
if (count _best == 0) exitWith { false };

private _to = _best get "group";
private _name = groupId _group; // (gone once its men have joined)
// (parked or stored: awake, with all their men)
{ [_cmd, _x, false] call AIC_fnc_setGroupSim } forEach [_group, _to];
private _men = (units _group) select { alive _x };
// the emptied group is no loss (AIC_fnc_groupEvent "Empty")
_rec set ["merged", true];
_rec deleteAt "recover";
_rec deleteAt "rejoin";
_rec set ["teamId", 0];
[_group] call AIC_fnc_clearWaypoints;
if (_group getVariable ["AIC_marching", false]) then { [_group, false] call AIC_fnc_setMarch };
[_men, "joinSilent", _to] call AIC_fnc_do;
[_men, "doFollow", [_to, false] call AIC_fnc_groupLeader] call AIC_fnc_do;
_best set ["joinedAt", time];
// (what holds for the newcomers holds for the squad: until when they are out of the fight, and the assault
// they broke in. AIC_fnc_backToFight looks at it afresh)
private _rcTo = _best get "recover";
if ("from" in _rcTo && { ([_cmd, "backInTheFight"] call AIC_fnc_getSetting) isEqualTo true }) then {
    { (_rcTo get "from") pushBackUnique _x } forEach (_rc getOrDefault ["from", []]);
    _best set ["brokenUntil", (_best getOrDefault ["brokenUntil", -1]) max (_rec getOrDefault ["brokenUntil", -1])];
    { _rcTo deleteAt _x } forEach ["fit", "fitSince", "fitLate"];
};
_best set ["initialSize", (_best getOrDefault ["initialSize", 0]) max _full];
_best set ["morale", (_best getOrDefault ["morale", 1]) min (_rec getOrDefault ["morale", 1])];
// positions again, so that the newcomers get one as well
[_cmd, _to, "DEFEND", _spot, _best getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder;
["recover: %1 what is left of %2 (%3 men) joins %4 (%5 men) at %6", [
    _cmd getOrDefault ["side", sideUnknown], _name, count _men, groupId _to, _most, mapGridPosition _spot
]] call AIC_fnc_log;
true
