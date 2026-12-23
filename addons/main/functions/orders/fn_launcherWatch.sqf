/*
 * Name: AIC_fnc_launcherWatch
 * Description:
 *   Sees to it that an anti-tank man fires at the vehicle he was sent for
 *   (AIC_fnc_launcherPosts; scheduled). Once he is at his place he stays
 *   there, is shown the vehicle whenever nothing stands between them, and
 *   told every AIC_TUBE_AGAIN s to aim at it: some take the launcher out and
 *   put it away again. He aims only at what he sees (smoke counts), and who
 *   has not fired AIC_TUBE_AIM s after the first order to aim does not stand
 *   there any longer: it sees him too. Over with the shot (unit variable "AIC_tubeSpot": where
 *   he fired from), when the vehicle is destroyed or out of sight for
 *   AIC_TUBE_LOST s, when he is hit or gets another order, or after
 *   AIC_TUBE_TIME s. After the shot, or without one, he ducks until he gets
 *   another place, AIC_TUBE_FRESH s at most.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: OBJECT  - the man (unit variable "AIC_tankPost" is the vehicle)
 *   2: OBJECT  - the vehicle
 *   3: ARRAY   - position he goes to (ATL), [] when he stays where he is
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_cmd, _man, _tank, _position] spawn AIC_fnc_launcherWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_man", objNull, [objNull]], ["_v", objNull, [objNull]], ["_p", [], [[]]]];

if (!canSuspend || {isNull _man}) exitWith {};
private _group = group _man;
private _token = _group getVariable ["AIC_orderToken", 0];
private _had = [_man] call AIC_fnc_rocketsLeft;
private _start = time;
private _seen = -1;   // when he last saw it from his place
private _told = -1e6;
private _aims = -1;   // since when he aims
private _held = false;
private _why = "";
while {_why isEqualTo ""} do {
    sleep 1;
    private _there = _p isEqualTo [] || {((ASLToAGL getPosASL _man) distance _p) < 3 && {(abs (speed _man)) < 1}};
    if (_there && {_seen < 0}) then {_seen = time};
    _why = switch (true) do {
        case (!alive _man || {(_man getVariable ["AIC_down", -1]) >= 0} || {captive _man}): {"he is hit"};
        case (([_man] call AIC_fnc_rocketsLeft) < _had): {"fired"};
        case (!alive _v || {((crew _v) findIf {alive _x}) < 0}): {"it is destroyed"};
        // (a leader is not held)
        case ((group _man) isNotEqualTo _group || {_man isEqualTo (leader _group)} || {(_group getVariable ["AIC_orderToken", 0]) isNotEqualTo _token} || {!local _man} || {!isNull objectParent _man}
            || {_man getVariable ["AIC_helping", false]}): {"other orders"};
        // (AIC_fnc_nextPost sent him somewhere else)
        case (_p isNotEqualTo [] && {(_man getVariable ["AIC_buildingPos", []]) isNotEqualTo _p}): {"he cannot get there"};
        case ((time - _start) > AIC_TUBE_TIME): {"long enough"};
        case (_aims >= 0 && {(time - _aims) > AIC_TUBE_AIM}): {"does not fire"};
        case (_there && {(time - _seen) > AIC_TUBE_LOST}): {"out of sight"};
        default {""};
    };
    if (_why isNotEqualTo "" || {!_there}) then {continue};
    if !(_man getVariable ["AIC_pathOff", false]) then {
        // (the mark of AIC_fnc_garrisonPath: a new order gives it back, and so does the first shot at the squad: held again)
        _man setVariable ["AIC_pathOff", true];
        _group setVariable ["AIC_pathHeld", true];
        [_man, "disableAI", "PATH"] call AIC_fnc_do;
        if (_p isNotEqualTo []) then {[_man, "setUnitPos", "UP"] call AIC_fnc_do};
        _held = true;
    };
    private _to = (getPosASL _v) vectorAdd [0, 0, 1.5];
    if ((_v distance _man) < 1.2 * AIC_TUBE_FAR && {([_man, "VIEW", _v] checkVisibility [eyePos _man, _to]) > AIC_TUBE_VIEW}) then {
        _seen = time;
        if (_aims < 0) then {_aims = time};
        if ((time - _told) > AIC_TUBE_AGAIN) then {
            _told = time;
            [_man, "reveal", [_v, 4]] call AIC_fnc_do;
            [_man, "doTarget", _v] call AIC_fnc_do;
        };
    };
};
if (isNull _man) exitWith {};
_man setVariable ["AIC_tankPost", nil];
// (with a new order in the same second his stance is no business of this one)
private _duck = alive _man && {_why in ["fired", "does not fire"]} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token};
if (_duck) then {
    _man setVariable ["AIC_tubeSpot", ASLToAGL getPosASL _man];
    [_man, "setUnitPos", "MIDDLE"] call AIC_fnc_do;
};
// (held again by AIC_fnc_monitorGarrison once it is calm)
if (_held && {alive _man} && {_man getVariable ["AIC_pathOff", false]}) then {
    _man setVariable ["AIC_pathOff", nil];
    [_man, "enableAI", "PATH"] call AIC_fnc_do;
};
if (alive _man && {_why isNotEqualTo "fired"}) then {[_man, "doTarget", objNull] call AIC_fnc_do};
["%1: the anti-tank man of %2 and the %3: %4 after %5 s", [_cmd getOrDefault ["side", sideUnknown], groupId _group, typeOf _v, _why, round (time - _start)]] call AIC_fnc_log;
if (!_duck) exitWith {};
// nobody has sent him anywhere since: up again
private _post = _man getVariable ["AIC_buildingPos", []];
sleep AIC_TUBE_FRESH;
if (alive _man && {isNull (_man getVariable ["AIC_tankPost", objNull])} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {_post isNotEqualTo []} && {(_man getVariable ["AIC_buildingPos", []]) isEqualTo _post}) then {
    [_man, "setUnitPos", _man getVariable ["AIC_garrisonStance", "UP"]] call AIC_fnc_do;
};
