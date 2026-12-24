/*
 * Name: AIC_fnc_finishMission
 * Description:
 *   Sees to it that a gun fires all rounds of its mission (scheduled, started
 *   by AIC_fnc_fireMission for every gun). The engine ends an artillery order
 *   when the loaded magazine is empty: a mortar with one round left fires one
 *   of six. Once it has been silent for AIC_GUN_SILENT s the rest is ordered
 *   again, twice at most, unless it has got another mission meanwhile (gun
 *   variable "AIC_gunMission", a running number). An assault waiting for its
 *   preparatory fire ("prepFired") waits for the rest too.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: OBJECT  - gun
 *   2: ARRAY   - target (ATL)
 *   3: STRING  - magazine class
 *   4: NUMBER  - rounds
 *   5: NUMBER  - time of flight in s
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   [_cmd, _gun, _aim, _mag, 6, 25] spawn AIC_fnc_finishMission;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_gun", objNull, [objNull]], ["_aim", [], [[]]], ["_mag", "", [""]], ["_rounds", 0, [0]], ["_eta", 0, [0]]];

if (!isServer || {isNull _gun} || {_rounds < 2}) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _nr = _gun getVariable ["AIC_gunMission", 0];
private _left = [_gun] call AIC_fnc_gunRounds;
private _rest = _rounds;
private _last = time;
private _tries = 0;
while {_rest > 0 && {alive _gun} && {alive gunner _gun} && {(_gun getVariable ["AIC_gunMission", 0]) == _nr}} do {
    sleep 2;
    // (another mission since then: that one must not be overwritten)
    if (!alive _gun || {(_gun getVariable ["AIC_gunMission", 0]) != _nr}) exitWith {};
    private _now = [_gun] call AIC_fnc_gunRounds;
    if (_now < _left) then {
        _rest = _rest - (_left - _now);
        _last = time;
    };
    // (rearmed in between: that is no shot)
    _left = _now;
    if (_rest <= 0) exitWith {};
    private _silent = time - _last;
    // not one round so far: it is still turning, or cannot fire at all
    if (_rest == _rounds && {_silent < 90}) then {continue};
    if (_silent < AIC_GUN_SILENT) then {continue};
    if (_rest == _rounds || {_tries >= 2} || {_now < 1}) exitWith {};
    // our own men have got there meanwhile
    if (([_mag, "HE"] call AIC_fnc_artilleryMagScore) >= 0 && {
        ((_aim nearEntities [["CAManBase", "LandVehicle"], 150]) findIf {alive _x && {(side group effectiveCommander _x) isEqualTo _side}}) >= 0
    }) exitWith {};
    // (the assault there has gone in: AIC_fnc_supportCycle, setting "firePlan")
    if (([_mag, "HE"] call AIC_fnc_artilleryMagScore) >= 0 && {[_cmd, _aim] call AIC_fnc_fireLifted}) exitWith {};
    _tries = _tries + 1;
    _last = time;
    [_gun, "doArtilleryFire", [_aim, _mag, _rest]] call AIC_fnc_do;
    if (([_mag, "HE"] call AIC_fnc_artilleryMagScore) >= 0) then {(gunner _gun) setVariable ["AIC_shelling", time + AIC_SHELLED_TIME]};
    _gun setVariable ["AIC_gunBusy", (_gun getVariable ["AIC_gunBusy", -1]) max (time + 15 + 4 * _rest)];
    ["finishMission (%1): %2 has reloaded, %3 of %4 rounds are still to come", [_side, typeOf _gun, _rest, _rounds]] call AIC_fnc_log;
    private _prep = _cmd getOrDefault ["prepFired", []];
    if (count _prep == 3 && {((_prep select 0) distance2D _aim) < 700} && {(time - (_prep select 1)) < 180}) then {
        _prep set [2, (_prep select 2) max (time - (_prep select 1) + 5 + (_eta max 0) + 4 * _rest)];
    };
};
