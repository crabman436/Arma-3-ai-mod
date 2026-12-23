/*
 * Name: AIC_fnc_sentryWatch
 * Description:
 *   The alarm. Each cycle the sentries of a garrisoned infantry group (unit
 *   variable "AIC_sentry", posted by AIC_fnc_garrisonBuildings) are asked
 *   what they know within AIC_SENTRY_RANGE (AIC_fnc_hostileTargets; for a group on a
 *   headless client its leader's reported targets within that range of the
 *   sentry, AIC_fnc_hcKnown). The first target
 *   a sentry has recognised as a hostile side raises the alarm for the
 *   place the group defends:
 *     - the objective record gets "alarmTime" (time) and "alarmPos" (the
 *       perceived position); AIC_fnc_garrisonCycle stands the garrison to
 *       on it, AIC_fnc_alarmPos gives the defenders a side to face;
 *     - every group of the place (record "home" or "objective" is it) is
 *       woken and told about the target (reveal), so its leader's own intel
 *       picks it up next cycle;
 *     - one log line, "alarm at ...".
 *   One alarm per place per AIC_ALARM_REPEAT seconds.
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
if (!(_id isEqualType "") || {_id isEqualTo ""}) then {_id = _rec getOrDefault ["home", ""]};
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj == 0) exitWith {false};
if ((time - (_obj getOrDefault ["alarmTime", -1e6])) < AIC_ALARM_REPEAT) exitWith {false};

private _sentries = (units _group) select {alive _x && {_x getVariable ["AIC_sentry", false]}};
if (_sentries isEqualTo []) exitWith {false};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _isLocal = local _group;
// a group on a headless client: its leader's reported targets near each
// sentry stand in for the sentry's own (AI knowledge exists only there)
private _reported = if (_isLocal) then {[]} else {(([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0};
if (!_isLocal && {_reported isEqualTo []} && {(_sentries findIf {local _x}) < 0}) exitWith {false};

private _foundKeys = [];
private _foundData = [];
private _seenTargets = [];
{
    private _sentry = _x;
    private _localSentry = local _sentry;
    {
        _x params ["_tPos", "", "_tSide", "", "_target", ["_err", 0]];
        if (
            _tSide != _side
            && {_tSide in [west, east, independent, civilian]}
            && {(_side getFriend _tSide) < AIC_HOSTILE_FRIEND}
            && {!isNull _target && {alive _target} && {!captive _target}}
            && {!(_target isKindOf "Air" && {
                private _tAsl = getPosASL _target;
                (if (surfaceIsWater _tAsl) then { _tAsl select 2 } else { (getPosATL _target) select 2 }) > 150
            })}
            && {!(_err isEqualType 0) || { _err <= 150 }}
            && {_localSentry || {(_tPos distance2D _sentry) <= AIC_SENTRY_RANGE}}
            && {!(_target in _seenTargets)}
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
private _revealTargets = (_foundKeys select [0, 3]) apply { (_foundData select (_x select 1)) select 0 };

_obj set ["alarmTime", time];
_obj set ["alarmPos", _where];
private _objPos = _obj getOrDefault ["pos", []];
private _objR = _obj getOrDefault ["radius", 300];
if (!(_objR isEqualType 0) || {_objR <= 0}) then {_objR = 300};
// the general hears of it now, not at the end of his cycle (urgent if close to perimeter)
if (([_cmd, "replanOnContact"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _urgentAlarm = count _objPos >= 2 && { (_where distance2D _objPos) <= (_objR + 150) };
    [_cmd, format ["alarm at %1", _id], _urgentAlarm] call AIC_fnc_requestReplan;
};

// only groups at the place (DEFEND / PATROL / IDLE nearby) wake and learn of it
private _nearR = (_objR * 1.5) max (_objR + 300);
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _told = 0;
{
    private _r = _y;
    if (
        _r isEqualType createHashMap
        && {(_r getOrDefault ["home", ""]) isEqualTo _id || {(_r getOrDefault ["objective", ""]) isEqualTo _id}}
        && {(_r getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"]}
    ) then {
        private _g = _r getOrDefault ["group", grpNull];
        private _ldr = [_g, false] call AIC_fnc_groupLeader;
        if (!isNull _g && {!isNull _ldr} && {count _objPos < 2 || {(_ldr distance2D _objPos) <= _nearR}}) then {
            [_cmd, _g, false] call AIC_fnc_setGroupSim;
            { [_g, "reveal", [_x, 2.5]] call AIC_fnc_do; } forEach _revealTargets;
            private _watchMen = (units _g) select {
                alive _x && { isNull objectParent _x } && { !isPlayer _x }
                && { !(_x getVariable ["AIC_sentry", false]) }
                && { (behaviour _x) isNotEqualTo "COMBAT" }
            };
            if (_watchMen isNotEqualTo []) then {
                [_watchMen, "doWatch", _where] call AIC_fnc_do;
            };
            _told = _told + 1;
        };
    };
} forEach _groupData;

["%1: alarm at '%2': a sentry of group %3 spotted %4 at %5, %6 groups told", [
    _side, _obj getOrDefault ["name", _id], groupId _group, typeOf _spotted, mapGridPosition _where, _told
]] call AIC_fnc_log;

true
