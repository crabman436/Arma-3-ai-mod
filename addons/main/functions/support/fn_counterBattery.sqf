/*
 * Name: AIC_fnc_counterBattery
 * Description:
 *   Guns that fire are heard and located (setting "gunsMove"). A fire
 *   mission reports itself to every hostile commander who has guns
 *   (AIC_fnc_fireMission, commander key "gunReports"): after AIC_GUN_LOCATE s
 *   he knows its position to AIC_GUN_LOCATE_OFF m, and a battery of his that
 *   reaches it answers, one mission per cycle and AIC_GUN_ANSWER s, at the guns
 *   that fired last. A report older than AIC_GUN_REPORT_MAX s is dropped: they are long gone. He does
 *   not answer while an assault waits for its preparatory fire or its smoke,
 *   nor with the shells kept for an assault that is forming up (AIC_fnc_gunReserve).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   BOOL - true when guns answered
 *
 * Example:
 *   [_cmd] call AIC_fnc_counterBattery;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {false};
private _reports = _cmd getOrDefault ["gunReports", []];
if (_reports isEqualTo []) exitWith {false};
if (!(([_cmd, "gunsMove"] call AIC_fnc_getSetting) isEqualTo true) || {!(([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {
    _cmd deleteAt "gunReports";
    false
};
private _now = time;
_reports = _reports select {(_now - (_x select 1)) <= AIC_GUN_REPORT_MAX};
_cmd set ["gunReports", _reports];
if ((_now - (_cmd getOrDefault ["lastAnswer", -1e6])) < AIC_GUN_ANSWER) exitWith {false};
// (the fire before an assault and its smoke come first)
private _prep = _cmd getOrDefault ["prepTarget", []];
if (count _prep >= 2 && {(_now - (_prep select 1)) <= AIC_PREP_FIRE_TIME}) exitWith {false};
if ((_cmd getOrDefault ["smokeRequests", []]) isNotEqualTo []) exitWith {false};
private _lastArty = _cmd getOrDefault ["lastArtyTime", -1e6];

private _batteries = [];
{
    private _g = _y getOrDefault ["group", grpNull];
    if ((_y getOrDefault ["type", ""]) isEqualTo "ARTY" && {!isNull _g} && {!(_g getVariable ["AIC_exclude", false])}
        && {!(_g getVariable ["AIC_gunsMoving", false])}) then {_batteries pushBack _g};
} forEach (_cmd getOrDefault ["groupData", createHashMap]);
if (_batteries isEqualTo []) exitWith {false};

private _answered = false;
// (the newest first: the others have had the most time to leave)
private _newest = +_reports;
reverse _newest;
{
    _x params ["_pos", "_since"];
    if ((_now - _since) < AIC_GUN_LOCATE) then {continue};
    {
        private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _x, createHashMap];
        private _lastHE = _rec getOrDefault ["lastHE", -1e6];
        if (([_x, true, "HE", _pos] call AIC_fnc_artyGuns) isNotEqualTo [] && {([_cmd, _x] call AIC_fnc_gunReserve) >= AIC_GUN_ANSWER_ROUNDS}
            && {[_cmd, _x, _pos, AIC_GUN_ANSWER_ROUNDS, "HE", false, 0, AIC_GUN_LOCATE_OFF] call AIC_fnc_fireMission}) exitWith {
            _answered = true;
            _rec set ["lastHE", _lastHE];
        };
    } forEach _batteries;
    if (_answered) exitWith {
        // (counted in the copy: a new report may have come in at the end meanwhile)
        _reports deleteAt ((count _newest) - 1 - _forEachIndex);
        _cmd set ["lastAnswer", _now];
        // (it does not use up the guns' turn at the enemy's troops)
        _cmd set ["lastArtyTime", _lastArty];
        ["%1: counter-battery fire at %2, %3 s after they fired", [_cmd getOrDefault ["side", sideUnknown], mapGridPosition _pos, round (_now - _since)]] call AIC_fnc_log;
    };
} forEach _newest;

_answered
