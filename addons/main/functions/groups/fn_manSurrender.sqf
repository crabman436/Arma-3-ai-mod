/*
 * Name: AIC_fnc_manSurrender
 * Description:
 *   A man gives himself up, or is a soldier again (where he is local;
 *   command "surrender" of AIC_fnc_do). He puts his weapons down, raises his
 *   hands and is a captive to the engine, so nobody shoots at him. Freed he
 *   gets back what he carried (unit variable "AIC_loadout").
 *
 * Parameters:
 *   0: OBJECT - the man
 *   1: BOOL   - (optional) true: gives up (default), false: is freed
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_unit, true] call AIC_fnc_manSurrender;
 */

params [["_u", objNull, [objNull]], ["_gives", true, [true]]];

if (!alive _u) exitWith {};
if (_gives) then {
    _u setVariable ["AIC_loadout", getUnitLoadout _u, true];
    _u setCaptive true;
    removeAllWeapons _u;
    {_u disableAI _x} forEach ["TARGET", "AUTOTARGET", "FSM", "MOVE", "RADIOPROTOCOL"];
    _u setUnitPos "UP";
    _u playMoveNow "AmovPercMstpSsurWnonDnon";
} else {
    private _loadout = _u getVariable ["AIC_loadout", []];
    if (_loadout isNotEqualTo []) then {_u setUnitLoadout _loadout};
    _u setVariable ["AIC_loadout", nil, true];
    {_u enableAI _x} forEach ["TARGET", "AUTOTARGET", "FSM", "MOVE", "RADIOPROTOCOL"];
    _u setUnitPos "AUTO";
    // (the engine knows no way from the raised hands to a rifle in them; put
    // into the pose with the rifle lowered most of them never walk again)
    _u switchMove "";
    _u setCaptive false;
};
