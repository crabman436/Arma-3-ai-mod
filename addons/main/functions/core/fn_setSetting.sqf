/*
    Function: AIC_fnc_setSetting

    Description:
        Changes settings of a running commander (server only), with the check
        of AIC_fnc_checkSettings: a wrong name or value is named in the log
        instead of doing nothing without a word. They count from his next cycle
        on; what he does once when he starts ("readyFromStart") is over.

    Parameters:
        0: SIDE or HASHMAP            - the commander's side, or the commander
        1: STRING, ARRAY or HASHMAP   - name of a setting, or several: pairs or a HashMap
        2: ANY                        - (with a name) the value

    Returns:
        BOOL - true if every name and type was right (a number out of its range is moved into it)

    Example:
        [east, "feints", false] call AIC_fnc_setSetting;
        [east, [["aggression", 0.9], ["useAir", false]]] call AIC_fnc_setSetting;
*/

params [["_who", sideUnknown, [sideUnknown, createHashMap]], ["_what", "", ["", [], createHashMap]], "_value"];

if (!isServer) exitWith { false };

private _cmd = if (_who isEqualType createHashMap) then { _who } else { [_who] call AIC_fnc_getCommander };
if (count _cmd == 0) exitWith {
    ["AIC_fnc_setSetting: %1 has no commander.", [_who]] call AIC_fnc_note;
    false
};
if (_what isEqualType "") then {
    _what = if (isNil "_value") then { [] } else { [[_what, _value]] };
};
private _ok = [_what, str (_cmd getOrDefault ["side", sideUnknown])] call AIC_fnc_checkSettings;
private _known = [] call AIC_fnc_defaultSettings;
(_cmd get "settings") merge [_ok, true];

count _what > 0 && { ((keys _ok) findIf { !(_x in _known) }) < 0 } && { count _ok == count _what }
