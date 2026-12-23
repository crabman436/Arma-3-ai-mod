/*
 * Name: AIC_fnc_assaultsToSupport
 * Description:
 *   The assaults attack helicopters and planes work for first (setting
 *   "gunshipsWithAssault"), the one with the most groups first: those whose
 *   preparatory fire has just been called for and those that went in at most
 *   AIC_CAS_ASSAULT_TIME s ago. While one is about to go in, and until
 *   AIC_CAS_ASSAULT_WAIT s after that, helicopters are kept for it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - [[position, m round it that belong to the assault, BOOL helicopters are kept for it], ...]
 *
 * Example:
 *   private _assaults = [_cmd] call AIC_fnc_assaultsToSupport;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0 || {!(([_cmd, "gunshipsWithAssault"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {[]};
private _groups = createHashMap;
{
    if (_y isEqualType createHashMap && {(_y getOrDefault ["task", ""]) in ["ATTACK", "TRANSPORTED"]}) then {
        private _o = _y getOrDefault ["objective", ""];
        _groups set [_o, (_groups getOrDefault [_o, 0]) + 1];
    };
} forEach (_cmd getOrDefault ["groupData", createHashMap]);

private _found = [];
{
    if !(_y isEqualType createHashMap) then {continue};
    private _pos = _y getOrDefault ["pos", []];
    if (count _pos < 2) then {continue};
    private _in = (_y getOrDefault ["state", ""]) isEqualTo "GO";
    private _age = time - (_y getOrDefault [["prepTime", "goTime"] select _in, -1e6]);
    if (_age > ([AIC_PREP_FIRE_TIME + AIC_PREP_FIRE_DELAY, AIC_CAS_ASSAULT_TIME] select _in)) then {continue};
    private _r = ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["radius", 300];
    _found pushBack [-(_groups getOrDefault [_x, 0]), count _found, [[_pos select 0, _pos select 1, 0], _r + AIC_CAS_ASSAULT_AREA, !_in || {_age <= AIC_CAS_ASSAULT_WAIT}]];
} forEach (_cmd getOrDefault ["assaults", createHashMap]);
_found sort true;
_found apply {_x select 2}
