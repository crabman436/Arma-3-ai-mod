/*
 * Name: AIC_fnc_sentryWatch
 * Description:
 *   The alarm. Each cycle the sentries of a garrisoned infantry group (unit
 *   variable "AIC_sentry", posted by AIC_fnc_garrisonBuildings) are asked
 *   what they know within AIC_SENTRY_RANGE (AIC_fnc_hostileTargets; for a group on a
 *   headless client its leader's reported targets within that range of the
 *   sentry, AIC_fnc_hcKnown). The first target
 *   a sentry has recognised as a hostile side raises the alarm for the
 *   place the group defends (AIC_fnc_raiseAlarm). One alarm per place per AIC_ALARM_REPEAT seconds.
 *   It has to be news: in the last AIC_SENTRY_FRESH s a man of the group saw him or
 *   was shot at by him, and that since the place's last alarm, or no alarm has been
 *   about him yet. An enemy they only remember is none, nor is a vehicle with
 *   nobody alive in it. One they know of but never saw (heard, or told of) rings once.
 *   A group without a place (gathering or resting in the field) raises it for
 *   its home only while it stands there.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - infantry group on DEFEND with its garrison in place
 *   2: HASHMAP - its group record
 *
 * Returns:
 *   BOOL - true if an alarm was raised
 *
 * Example:
 *   [_cmd, _group, _rec] call AIC_fnc_sentryWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]]
];

if (!isServer || {isNull _group} || {count _rec == 0}) exitWith {false};

private _id = _rec getOrDefault ["objective", ""];
private _noPlace = !(_id isEqualType "") || {_id isEqualTo ""};
if (_noPlace) then {_id = _rec getOrDefault ["home", ""]};
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj == 0) exitWith {false};
// (a broken squad 1.5 km out must not stand its base to: the reach of AIC_fnc_raiseAlarm)
private _objR = _obj getOrDefault ["radius", 300];
if (_noPlace && {((leader _group) distance2D (_obj getOrDefault ["pos", [0, 0, 0]])) > ((_objR * 1.5) max (_objR + 300))}) exitWith {false};
if ((time - (_obj getOrDefault ["alarmTime", -1e6])) < AIC_ALARM_REPEAT) exitWith {false};

private _sentries = (units _group) select {alive _x && {_x getVariable ["AIC_sentry", false]}};
if (_sentries isEqualTo []) exitWith {false};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _isLocal = local _group;
// a group on a headless client: its leader's reported targets near each
// sentry stand in for the sentry's own (AI knowledge exists only there)
private _reported = if (_isLocal) then {[]} else {(([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0};
if (!_isLocal && {_reported isEqualTo []} && {(_sentries findIf {local _x}) < 0}) exitWith {false};

// (an all clear takes "alarmTime" back, AIC_fnc_huntWatch: what was reported before it is no news for that. The
// alarm tells the squads of him, a moment later than it is stamped: 3 s)
private _since = 3 + ((_obj getOrDefault ["alarmTime", -1e6]) max (_obj getOrDefault ["sentryTime", -1e6]));
private _heard = _obj getOrDefault ["alarmHeard", []];
private _fnc_news = {
    params ["_target", "_when", "_here"];
    private _fnc_new = {_this > 0 && {(time - _this) < AIC_SENTRY_FRESH} && {_this > _since || {!(_target in _heard)}}};
    if (_when call _fnc_new) exitWith {true};
    // (another man of the group saw him, or he shoots at one from where nobody sees him)
    if (_here) then {
        {
            private _k = _x targetKnowledge _target;
            _when = _when max (_k select 2) max (_k select 3);
        } forEach units _group;
    };
    if (_when > 0) exitWith {_when call _fnc_new};
    !(_target in _heard)
};
private _foundKeys = [];
private _foundData = [];
private _seenTargets = [];
{
    private _sentry = _x;
    private _localSentry = local _sentry;
    {
        _x params ["_tPos", "", "_tSide", "", "_target", ["_err", 0], ["_when", -1]];
        if (
            _tSide != _side
            && {_tSide in [west, east, independent, civilian]}
            && {(_side getFriend _tSide) < AIC_HOSTILE_FRIEND}
            && {!isNull _target && {alive _target} && {!captive _target} && {((crew _target) findIf {alive _x}) >= 0}}
            && {!(_target isKindOf "Air" && {
                private _tAsl = getPosASL _target;
                (if (surfaceIsWater _tAsl) then { _tAsl select 2 } else { (getPosATL _target) select 2 }) > 150
            })}
            && {!(_err isEqualType 0) || { _err <= 150 }}
            && {_localSentry || {(_tPos distance2D _sentry) <= AIC_SENTRY_RANGE}}
            && {!(_target in _seenTargets)}
            && {[_target, _when, _localSentry] call _fnc_news}
        ) then {
            _seenTargets pushBack _target;
            private _d = _sentry distance2D _tPos;
            private _score = _d - ([0, 60] select (_target isKindOf "LandVehicle"));
            private _idx = _foundData pushBack [_target, [_tPos select 0, _tPos select 1, 0]];
            _foundKeys pushBack [_score, _idx];
        };
    } forEach (if (_localSentry) then {[_sentry, _side, AIC_SENTRY_RANGE] call AIC_fnc_hostileTargets} else {_reported});
} forEach _sentries;
if (_foundKeys isEqualTo []) exitWith {false};

_foundKeys sort true;
(_foundData select ((_foundKeys select 0) select 1)) params ["_spotted", "_where"];
_obj set ["sentryTime", time];
private _revealTargets = (_foundKeys select [0, 3]) apply { (_foundData select (_x select 1)) select 0 };

[_cmd, _group, _obj, _where, _revealTargets, format ["a sentry of group %1 spotted %2 %3 m out", groupId _group, typeOf _spotted, round (_where distance2D (_obj getOrDefault ["pos", _where]))]] call AIC_fnc_raiseAlarm;

true
