/*
    Function: AIC_fnc_placesNamed

    Description:
        The objective records with a name (as on the map or in the module) or
        an id, from the first of some commanders who has one; capitals do not
        matter. A name no place has is told to the mission maker with the
        names there are (AIC_fnc_note).

    Parameters:
        0: ARRAY  - commanders
        1: STRING - name or id
        2: STRING - (optional) who asks, for the note

    Returns:
        ARRAY - records, [] = none

    Example:
        [[_cmd], "Agia Marina", "AIC_fnc_holds"] call AIC_fnc_placesNamed;
*/

params [["_commanders", [], [[]]], ["_name", "", [""]], ["_from", "AI Commander", [""]]];

private _want = toLowerANSI _name;
private _places = [];
{
    _places = (_x getOrDefault ["objectives", []]) select {
        (toLowerANSI (_x getOrDefault ["name", ""])) isEqualTo _want || { (toLowerANSI (_x getOrDefault ["id", ""])) isEqualTo _want }
    };
    if (_places isNotEqualTo []) exitWith {};
} forEach _commanders;
if (_places isEqualTo []) then {
    // (before the commander is there, there is no place at all)
    private _names = [];
    { { _names pushBackUnique (_x getOrDefault ["name", ""]); } forEach (_x getOrDefault ["objectives", []]); } forEach _commanders;
    if (_names isNotEqualTo []) then {
        ["%1: no place is called ""%2"". The places are: %3.", [_from, _name, _names joinString ", "]] call AIC_fnc_note;
    };
};
_places
