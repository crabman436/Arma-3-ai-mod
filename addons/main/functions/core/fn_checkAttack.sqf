/*
    Function: AIC_fnc_checkAttack

    Description:
        The answer to "why does he not attack?" (AIC_fnc_note): called by
        AIC_fnc_commanderLoop when AIC_CHECK_ATTACK s have gone by and the
        commander has not attacked a single place. Says which of the two usual
        reasons it is, with the numbers and what helps:
          - he stays on the defensive: the enemy he knows and expects is too
            strong for his "aggression" (AIC_fnc_determineStance);
          - no place can be taken with what he can spare: the one that lacks
            the least ("tooWeak", AIC_fnc_allocateForces).
        Says nothing with "defendOnly", when there is no place of the enemy,
        or when neither is the reason.

    Parameters:
        0: HASHMAP - commander

    Returns:
        STRING - "STANCE", "WEAK" or "" (nothing said)

    Example:
        [_cmd] call AIC_fnc_checkAttack;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { count _cmd == 0 } || { ([_cmd, "defendOnly"] call AIC_fnc_getSetting) isEqualTo true }) exitWith { "" };
private _side = _cmd getOrDefault ["side", sideUnknown];
if (((_cmd getOrDefault ["objectives", []]) findIf { (_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side }) < 0) exitWith { "" };
private _min = round (AIC_CHECK_ATTACK / 60);

if ((_cmd getOrDefault ["stance", ""]) isEqualTo "DEFENSIVE") exitWith {
    ([_cmd] call AIC_fnc_effectiveEnemyPower) params ["_enemy", "_ratio"];
    private _own = _cmd getOrDefault ["ownPower", 0];
    private _now = [_cmd, "aggression"] call AIC_fnc_getSetting;
    // (he leaves the defensive at 0.9: AIC_fnc_determineStance)
    private _wanted = (ceil (10 * (0.9 / (_ratio max 0.01) - 0.5))) / 10;
    // (the staff officer's advice moves the limit: no number then)
    private _advice = _cmd getOrDefault ["advice", createHashMap];
    private _advised = _advice isEqualType createHashMap && { count (_advice getOrDefault ["posture", createHashMap]) > 0 };
    private _help = switch (true) do {
        case (_advised): { "The advice of Jev counts in this too. More troops help, or more Aggression." };
        case (_wanted <= _now): { "He is just below the limit: a few more men are enough." };
        case (_wanted <= 1): { format ["Aggression %1 would be enough (it is %2), or more troops.", _wanted, _now] };
        default { "He needs more troops." };
    };
    ["%1 has not attacked in %2 minutes: he stays on the defensive, with a strength of about %3 against about %4 of the enemy (a soldier counts 1). %5",
        [_side, _min, round _own, round _enemy, _help]] call AIC_fnc_note;
    "STANCE"
};

private _weak = _cmd getOrDefault ["tooWeak", []];
if (_weak isEqualTo []) exitWith { "" };
_weak params ["", "_name", "_free", "_required"];
private _garrisons = ([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true;
["%1 has not attacked in %2 minutes: no place can be taken with what he can spare. The nearest to it is ""%3"": it takes a strength of about %4, he can spare %5 (a soldier counts 1). %6",
    [_side, _min, _name, ceil _required, floor _free,
     ["Give him more troops.", "Give him more troops, or switch off ""Manage garrisons"": then fewer stay behind to guard his places."] select _garrisons]] call AIC_fnc_note;
"WEAK"
