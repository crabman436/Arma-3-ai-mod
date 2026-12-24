/*
 * Name: AIC_fnc_manDown
 * Description:
 *   A man goes down badly wounded (where he is local, scheduled;
 *   AIC_fnc_manHit): unconscious, a captive to the engine so that nobody
 *   shoots at him any more, damaged at least half (the hit itself was not let
 *   through, and a man without damage could not be healed by anybody), and reported to the server as "UnitDown"
 *   (AIC_fnc_groupEvent), which takes him out of his squad and hands him to
 *   AIC_fnc_woundedCycle.
 *
 * Parameters:
 *   0: OBJECT - the man
 *   1: OBJECT - (optional) who shot him, default objNull (not known)
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_unit] spawn AIC_fnc_manDown;
 */

params [["_u", objNull, [objNull]], ["_shooter", objNull, [objNull]]];

if (!alive _u) exitWith {};
if ((damage _u) < 0.5) then {_u setDamage 0.5};
_u setUnconscious true;
_u setCaptive true;
private _g = group _u;
if (isServer) then {
    // (in one frame: two men can go down at once, and the list must not lose one)
    isNil {["UnitDown", [_g, _u, "", sideUnknown, false, _shooter]] call AIC_fnc_groupEvent; true};
} else {
    ["UnitDown", [_g, _u] + (_g getVariable ["AIC_hc", ["", sideUnknown]]) + [false, _shooter]] remoteExecCall ["AIC_fnc_groupEvent", 2];
};
