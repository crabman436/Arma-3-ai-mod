/*
    Function: AIC_fnc_readSettings

    Description:
        Reads settings from the text a mission maker writes into the field
        "Further settings" of the AI Commander module: name = value, several
        divided by commas, semicolons or line breaks. Values are true, false,
        a number or text (with or without quotes). What cannot be read is
        named (AIC_fnc_note); whether the names and values are right is
        looked at by AIC_fnc_checkSettings afterwards.

    Parameters:
        0: STRING - the text
        1: STRING - (optional) whose settings, for the note

    Returns:
        ARRAY - pairs [name, value]

    Example:
        private _pairs = ["feints = false, loopInterval = 40", "WEST"] call AIC_fnc_readSettings;
*/

params [["_text", "", [""]], ["_from", "Settings", [""]]];

private _pairs = [];
{
    private _part = trim _x;
    if (_part isEqualTo "") then { continue };
    // 0,5 falls into two parts at its comma: neither of them is what he meant
    if (_part regexMatch "^[0-9]+$" && { _pairs isNotEqualTo [] } && { ((_pairs select (count _pairs - 1)) select 1) isEqualType 0 }) then {
        (_pairs deleteAt (count _pairs - 1)) params ["_last", "_whole"];
        ["%1: ""%2 = %3,%4"" in ""Further settings"" cannot be read. Decimals take a point: %2 = %3.%4", [_from, _last, _whole, _part]] call AIC_fnc_note;
        continue
    };
    private _at = _part find "=";
    private _name = trim (_part select [0, _at max 0]);
    private _value = trim (_part select [_at + 1]);
    { _name = _name trim [_x, 0]; _value = _value trim [_x, 0]; } forEach ["""", "'"];
    if (_at < 1 || { _name isEqualTo "" } || { _value isEqualTo "" }) then {
        ["%1: ""%2"" in ""Further settings"" cannot be read. Write name = value, for example: feints = false, loopInterval = 40", [_from, _part]] call AIC_fnc_note;
        continue
    };
    private _low = toLowerANSI _value;
    _pairs pushBack [_name, call {
        if (_low in ["true", "on", "yes"]) exitWith { true };
        if (_low in ["false", "off", "no"]) exitWith { false };
        if (_value regexMatch "^[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)$") exitWith { parseNumber _value };
        _value
    }];
} forEach (_text splitString (",;" + toString [10, 13]));

_pairs
