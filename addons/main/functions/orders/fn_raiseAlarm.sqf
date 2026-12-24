/*
 * Name: AIC_fnc_raiseAlarm
 * Description:
 *   Somebody on watch for a place has seen the enemy (a sentry,
 *   AIC_fnc_sentryWatch; a lookout, AIC_fnc_lookoutWatch):
 *     - the objective record gets "alarmTime" (time) and "alarmPos" (the
 *       perceived position); AIC_fnc_garrisonCycle stands the garrison to
 *       on it, AIC_fnc_alarmPos gives the defenders a side to face;
 *       "alarmTargets" (who was seen): AIC_fnc_huntCycle sends somebody
 *       after a weak intruder at the start of the next cycle;
 *       "alarmHeard": everybody alive any alarm of the place was about
 *       (AIC_fnc_sentryWatch);
 *     - every group of the place (record "home" or "objective" is it) is
 *       woken and told about the targets (reveal), so its leader's own intel
 *       picks them up next cycle;
 *     - the next commander cycle comes early (setting "replanOnContact");
 *     - one log line, "alarm at ...".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the group on watch
 *   2: HASHMAP - objective record of the place
 *   3: ARRAY   - where the enemy is
 *   4: ARRAY   - targets to tell the groups about (objects)
 *   5: STRING  - who saw what, for the log
 *
 * Returns:
 *   NUMBER - groups told
 *
 * Example:
 *   [_cmd, _group, _obj, _where, [_target], "a sentry spotted a truck"] call AIC_fnc_raiseAlarm;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_obj", createHashMap, [createHashMap]],
    ["_where", [], [[]]],
    ["_revealTargets", [], [[]]],
    ["_who", "", [""]]
];

if (!isServer || {count _obj == 0} || {count _where < 2}) exitWith {0};
private _id = _obj getOrDefault ["id", ""];

_obj set ["alarmTime", time];
_obj set ["alarmPos", _where];
_obj set ["alarmTargets", +_revealTargets];
private _heard = (_obj getOrDefault ["alarmHeard", []]) select {alive _x};
{_heard pushBackUnique _x} forEach _revealTargets;
_obj set ["alarmHeard", _heard];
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
                [_watchMen, _where] call AIC_fnc_lookOut;
            };
            _told = _told + 1;
        };
    };
} forEach _groupData;

["%1: alarm at '%2': %3 at %4, %5 groups told", [
    _cmd getOrDefault ["side", sideUnknown], _obj getOrDefault ["name", _id], _who, mapGridPosition _where, _told
]] call AIC_fnc_log;

_told
