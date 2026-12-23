/*
    Function: AIC_fnc_holds

    Description:
        For the mission maker, for example as the condition of a trigger that
        ends the mission: does a side hold a place, or all of them? Asked is
        the side's own commander, who always knows what is his; for a side
        without one the first commander who has the place. All of them means
        the places on his own list: a base of the enemy he has not been told
        of is not on it. A place that is fought over is held by nobody.
        Server only: false on every other machine, so the trigger has to be
        "Server only". A name no place has is told in the log and on the
        screen of the editor's preview (AIC_fnc_note).

    Parameters:
        0: SIDE   - side
        1: STRING - (optional) name of the place as on the map or in its
                    module, or its id; default "": every place

    Returns:
        BOOL

    Example:
        [west, "Agia Marina"] call AIC_fnc_holds;
        [west] call AIC_fnc_holds;
*/

params [["_side", sideUnknown, [sideUnknown]], ["_name", "", [""]]];

if (!isServer || { isNil "AIC_ns" } || { _side isEqualTo sideUnknown }) exitWith { false };
private _commanders = AIC_ns getOrDefault ["commanders", createHashMap];
private _asked = if (_side in _commanders) then { [_commanders get _side] } else { values _commanders };
private _want = toLowerANSI _name;
private _places = [];
{
    private _all = _x getOrDefault ["objectives", []];
    _places = if (_name isEqualTo "") then { _all } else {
        _all select { (toLowerANSI (_x getOrDefault ["name", ""])) isEqualTo _want || { (toLowerANSI (_x getOrDefault ["id", ""])) isEqualTo _want } }
    };
    if (_places isNotEqualTo []) exitWith {};
} forEach _asked;

if (_places isEqualTo []) exitWith {
    // (before the commander is there, there is no place at all)
    private _names = [];
    { { _names pushBackUnique (_x getOrDefault ["name", ""]); } forEach (_x getOrDefault ["objectives", []]); } forEach _asked;
    if (_name isNotEqualTo "" && { _names isNotEqualTo [] }) then {
        ["AIC_fnc_holds: no place is called ""%1"". The places are: %2.", [_name, _names joinString ", "]] call AIC_fnc_note;
    };
    false
};
(_places findIf { (_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side }) < 0
