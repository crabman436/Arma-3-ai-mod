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
 *   another place or the commander stops looking for AIC_TUBE_FRESH s.
 *   He holds fire while waiting for a new post and on the way there,
 *   including the first walk.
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

if (!isServer || {!canSuspend} || {isNull _man}) exitWith {};
private _group = group _man;
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _token = _group getVariable ["AIC_orderToken", 0];
private _had = [_man] call AIC_fnc_rocketsLeft;
private _ordered = _p;
private _walking = _ordered isNotEqualTo [];
private _start = time;
private _seen = -1;   // when he last saw it from his place
private _told = -1e6;
private _aims = -1;   // since when he aims
private _held = false;
private _why = "";
private _onDuty = {
    alive _man && {local _man} && {!isPlayer _man} && {group _man isEqualTo _group}
    && {_man isNotEqualTo leader _group} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {isNull objectParent _man} && {!(_man getVariable ["AIC_helping", false])}
    && {_cmd getOrDefault ["enabled", false]} && {(_rec getOrDefault ["group", grpNull]) isEqualTo _group}
    && {(_rec getOrDefault ["task", ""]) isEqualTo "DEFEND"}
    && {([_cmd, "launcherPosts"] call AIC_fnc_getSetting) isEqualTo true}
};
// The engine can restore the squad's combat mode just as a man takes aim.
// Also suspend target acquisition. Remember only the features we disabled.
private _holdFire = {
    if (isNil {_man getVariable "AIC_tubeHold"}) then {
        private _off = ["TARGET", "AUTOTARGET"] select {_man checkAIFeature _x};
        _man setVariable ["AIC_tubeHold", [unitCombatMode _man, combatMode _group, time, _off]];
        {_man disableAI _x} forEach _off;
        [_man, "doWatch", objNull] call AIC_fnc_do;
    };
    if (unitCombatMode _man isNotEqualTo "BLUE") then {_man setUnitCombatMode "BLUE"};
};
private _release = {
    private _saved = _man getVariable ["AIC_tubeHold", []];
    if (_saved isEqualTo []) exitWith {};
    _man setVariable ["AIC_tubeHold", nil];
    if (!alive _man || {!local _man} || {isPlayer _man}) exitWith {};
    _saved params ["_unitMode", "_groupMode", "", "_off"];
    private _now = combatMode (group _man);
    if (_now isEqualTo "BLUE" || {unitCombatMode _man isEqualTo "BLUE"}) then {
        _man setUnitCombatMode ([_now, _unitMode] select (_now isEqualTo _groupMode && {_now isNotEqualTo "BLUE"}));
    };
    if (!captive _man && {!(_man getVariable ["AIC_helping", false])}) then {
        {_man enableAI _x} forEach _off;
    };
};
if (_p isNotEqualTo [] && {call _onDuty}) then {call _holdFire};
while {_why isEqualTo ""} do {
    sleep AIC_POST_LOOK;
    // A pause on the stairs is not arrival. Wait for postWatch to halt the man or
    // monitorGarrison to finish the walk. Either can have found him a different window.
    if (_walking) then {_p = _man getVariable ["AIC_buildingPos", []]};
    private _here = ASLToAGL getPosASL _man;
    private _there = (!_walking || {_p isNotEqualTo [] && {(_here distance _p) < 3} && {(abs (speed _man)) < 1}
        && {(_man getVariable ["AIC_garrisonPos", []]) isEqualTo [] || {(_man getVariable ["AIC_garrisonHalt", []]) isEqualTo _p}}})
        && {(_here distance (_man getVariable ["AIC_tubeSpot", [0, 0, 0]])) > 3};
    if (_there && {_seen < 0}) then {_seen = time};
    _why = switch (true) do {
        case (!alive _man || {(_man getVariable ["AIC_down", -1]) >= 0} || {captive _man}): {"he is hit"};
        case (!(call _onDuty)): {"other orders"};
        case (([_man] call AIC_fnc_rocketsLeft) < _had): {"fired"};
        case (!alive _v || {((crew _v) findIf {alive _x}) < 0}): {"it is destroyed"};
        case (_walking && {_p isEqualTo []}): {"he cannot get there"};
        case ((time - _start) > AIC_TUBE_TIME): {"long enough"};
        case (_aims >= 0 && {(time - _aims) > AIC_TUBE_AIM}): {"does not fire"};
        case (_there && {(time - _seen) > AIC_TUBE_LOST}): {"out of sight"};
        default {""};
    };
    if (_why isNotEqualTo "") then {continue};
    if (!_there) then {call _holdFire; continue};
    if (!(_man getVariable ["AIC_pathOff", false]) && {_man checkAIFeature "PATH"}) then {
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
        // A squad ordered to hold fire still watches the vehicle for at most one aiming interval.
        if (combatMode _group isEqualTo "BLUE") then {call _holdFire; continue};
        call _release;
        if ((time - _told) > AIC_TUBE_AGAIN) then {
            _told = time;
            [_man, "reveal", [_v, 4]] call AIC_fnc_do;
            [_man, "doTarget", _v] call AIC_fnc_do;
        };
    };
};
if (isNull _man) exitWith {};
// (with a new order in the same second his stance is no business of this one)
private _duck = _why in ["fired", "does not fire"] && {call _onDuty};
// postWatch may have tried other positions and cleared the building claim.
// Do not immediately send him back to the same unreachable window.
private _retry = _walking && {_why in ["he cannot get there", "long enough", "out of sight"]} && {call _onDuty};
if (_retry) then {_man setVariable ["AIC_tubeMiss", [_ordered, time]]};
if (_duck) then {
    // A failed aim must not make the last firing position available again.
    private _here = ASLToAGL getPosASL _man;
    if (_why isEqualTo "fired") then {
        _man setVariable ["AIC_tubeSpot", _here];
        _man setVariable ["AIC_tubeMiss", nil];
    } else {
        _man setVariable ["AIC_tubeMiss", [_here, time]];
    };
    [_man, "setUnitPos", "MIDDLE"] call AIC_fnc_do;
};
// (held again by AIC_fnc_monitorGarrison once it is calm)
if (_held && {alive _man} && {local _man} && {!isPlayer _man} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token} && {_man getVariable ["AIC_pathOff", false]}) then {
    _man setVariable ["AIC_pathOff", nil];
    [_man, "enableAI", "PATH"] call AIC_fnc_do;
};
if ((_duck || {_retry}) && {([_man] call AIC_fnc_rocketsLeft) > 0}) then {
    call _holdFire;
    (_man getVariable "AIC_tubeHold") set [2, time];
} else {
    call _release;
    if (call _onDuty) then {[_man, "doWatch", objNull] call AIC_fnc_do};
};
_man setVariable ["AIC_tankPost", nil];
["%1: the anti-tank man of %2 and the %3: %4 after %5 s", [_cmd getOrDefault ["side", sideUnknown], groupId _group, typeOf _v, _why, round (time - _start)]] call AIC_fnc_log;
if (!_duck && {!_retry}) exitWith {};
// nobody has sent him anywhere since: up again
private _post = _man getVariable ["AIC_buildingPos", []];
private _ended = time;
waitUntil {
    sleep 1;
    // A fresh search with no free post renews the hold. A lost contact cannot keep him waiting.
    private _lastTry = (_man getVariable ["AIC_tubeHold", []]) param [2, _ended];
    !isNull (_man getVariable ["AIC_tankPost", objNull]) || {(time - _lastTry) >= AIC_TUBE_FRESH}
    || {!(call _onDuty)} || {captive _man} || {(_man getVariable ["AIC_down", -1]) >= 0}
    || {!alive _v} || {((crew _v) findIf {alive _x}) < 0}
};
// Once reassigned, the new watch owns the hold through arrival.
if (!isNull (_man getVariable ["AIC_tankPost", objNull])) exitWith {};
call _release;
if (!_duck || {!(call _onDuty)} || {captive _man} || {(_man getVariable ["AIC_down", -1]) >= 0}) exitWith {};
if (alive _man && {isNull (_man getVariable ["AIC_tankPost", objNull])} && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}
    && {_post isNotEqualTo []} && {(_man getVariable ["AIC_buildingPos", []]) isEqualTo _post}) then {
    [_man, "setUnitPos", _man getVariable ["AIC_garrisonStance", "UP"]] call AIC_fnc_do;
};
