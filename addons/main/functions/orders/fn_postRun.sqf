/*
 * Name: AIC_fnc_postRun
 * Description:
 *   A man on his way to his position in a fight runs there (setting
 *   "runToPosts"). In COMBAT the engine takes him from cover to cover and he
 *   needs twice as long, while the others wait for his gun. On: he alone is
 *   AWARE and stays so (no automatic combat mode); he still shoots at what he
 *   sees. Off: he is as the leader of his squad again. Unit variable
 *   "AIC_postRun". Called by AIC_fnc_postWatch and AIC_fnc_clearWaypoints,
 *   before a squad changes its owner (AIC_fnc_hcBalance, AIC_fnc_callHome) and
 *   for men who leave it for a team of their own (AIC_fnc_splitGroup).
 *
 * Parameters:
 *   0: OBJECT - the man
 *   1: BOOL   - true: run, false: as the others
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_man, true] call AIC_fnc_postRun;
 */

params [["_man", objNull, [objNull]], ["_on", false, [false]]];

if (isNull _man || {(_man getVariable ["AIC_postRun", false]) isEqualTo _on}) exitWith {};
if (_on) then {
    _man setVariable ["AIC_postRun", true];
    [_man, "batch", [["marchAutoCombat", true], ["setCombatBehaviour", "AWARE"]]] call AIC_fnc_do;
} else {
    _man setVariable ["AIC_postRun", nil];
    private _group = group _man;
    private _leader = leader _group;
    // (a leader who runs himself says nothing: they were in COMBAT when it began)
    private _as = if (_leader isEqualTo _man || {isNull _leader} || {_leader getVariable ["AIC_postRun", false]}) then {"COMBAT"} else {behaviour _leader};
    [_man, "batch", [["marchAutoCombat", _group getVariable ["AIC_marching", false]], ["setCombatBehaviour", _as]]] call AIC_fnc_do;
};
