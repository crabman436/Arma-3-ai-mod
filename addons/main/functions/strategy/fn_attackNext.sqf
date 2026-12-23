/*
    Function: AIC_fnc_attackNext

    Description:
        Tells a commander which place to attack next: from a script of the
        mission maker, or by Zeus (AIC_fnc_moduleAttackNext). He keeps his own
        head: he decides with what and how, an attack that has set out is
        carried through first, and on the defensive he attacks nothing. An
        operation nobody has set out for yet gives way at once
        (AIC_fnc_operationCycle). The wish (commander key "wish") lasts until
        the place is his, or until another one is named; "" takes it back.
        Server only.

    Parameters:
        0: SIDE or HASHMAP - side of the commander, or the commander
        1: STRING          - name or id of the place, "" = none any more

    Returns:
        STRING - "" when he takes it on, else the reason why not

    Example:
        [west, "Agia Marina"] call AIC_fnc_attackNext;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_who", sideUnknown, [sideUnknown, createHashMap]], ["_name", "", [""]]];

if (!isServer || { isNil "AIC_ns" }) exitWith { "only on the server" };
private _cmd = if (_who isEqualType sideUnknown) then { [_who] call AIC_fnc_getCommander } else { _who };
if (count _cmd == 0) exitWith { "that side has no commander" };
private _side = _cmd getOrDefault ["side", sideUnknown];
if (_name isEqualTo "") exitWith { _cmd deleteAt "wish"; "" };
if !(([_cmd, "operations"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    ["%1: AIC_fnc_attackNext needs the setting ""operations"" to be true.", [_side]] call AIC_fnc_note;
    "the setting operations is off"
};
private _places = [[_cmd], _name, "AIC_fnc_attackNext"] call AIC_fnc_placesNamed;
if (_places isEqualTo []) exitWith { "no such place" };
// (two places can have the same name)
_places = _places select { (_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side };
if (_places isEqualTo []) exitWith { "it is his already" };
private _i = _places findIf { private _o = _x getOrDefault ["owner", sideUnknown]; _o isEqualTo sideUnknown || { (_side getFriend _o) < AIC_HOSTILE_FRIEND } };
if (_i < 0) exitWith { "a friendly side holds it" };
private _obj = _places select _i;

_cmd set ["wish", _obj get "id"];
_obj deleteAt "opSkipUntil";
// what he had chosen himself for later
private _op = _cmd getOrDefault ["operation", createHashMap];
if ((_op getOrDefault ["next", ""]) isNotEqualTo (_obj get "id")) then { _op deleteAt "next"; };
["%1: he is asked to attack '%2' next", [_side, _obj getOrDefault ["name", ""]]] call AIC_fnc_log;
[_cmd, "another aim"] call AIC_fnc_requestReplan;
""
