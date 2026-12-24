/*
 * Name: AIC_fnc_callHome
 * Description:
 *   Brings a group from a headless client to the server and keeps it there
 *   for a while (record "serverUntil", AIC_fnc_hcBalance): for work that
 *   needs its men local, such as splitting it. The caller waits for the
 *   next cycle while this returns false. A squad on the march is taken off it:
 *   only its next order puts it on again.
 *
 * Parameters:
 *   0: HASHMAP - group record
 *   1: NUMBER  - s it stays (default 180)
 *
 * Returns:
 *   BOOL - true when it is on the server
 *
 * Example:
 *   if !([_rec, 300] call AIC_fnc_callHome) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]], ["_seconds", 180, [0]]];

private _group = _rec getOrDefault ["group", grpNull];
if (!isServer || {isNull _group}) exitWith {false};
private _was = _rec getOrDefault ["serverUntil", -1];
_rec set ["serverUntil", time + _seconds];
// (on its way to a client just now, AIC_fnc_hcSettle: it counts as local until it is there)
if (_group getVariable ["AIC_resettle", false]) exitWith {false};
if (local _group) exitWith {true};
// (a man who carries a wounded one has his AI features off on that machine: they come on again only
// where he is then, AIC_fnc_carryMan. The caller asks again; until then it is not on its way: AIC_fnc_ownerMoves)
if (((units _group) findIf {_x getVariable ["AIC_helping", false]}) >= 0) exitWith {
    _rec set ["serverUntil", _was]; // (an earlier call may still be bringing it)
    false
};
// (as before a hand-over; AIC_fnc_registerGroups puts the rest right once it is here)
[_group, false] call AIC_fnc_setMarch;
[_group, true] call AIC_fnc_garrisonPath;
{[_x, false] call AIC_fnc_postRun} forEach (units _group);
[units _group] call AIC_fnc_lightsBack;
_group setGroupOwner 2;
false
