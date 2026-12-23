/*
    Function: AIC_fnc_checkSettings

    Description:
        Checks settings that a mission maker wrote against the defaults and
        says for each mistake what to write instead (AIC_fnc_note):
          - a name in other capitals ("Aggression") is taken for the right one
          - a name nobody knows is kept, for scripts that read it, with a note
            that names the setting that looks most like it
          - a value of the wrong type is left out: the default (or what the
            commander has now) stays
          - a number out of its range is moved to the nearest one allowed

    Parameters:
        0: HASHMAP or ARRAY - settings, or pairs [["aggression", 0.8], ...]
        1: STRING           - (optional) where they come from, for the notes

    Returns:
        HASHMAP - what is right of them, under the right names

    Example:
        private _ok = [[["agression", 0.8]], "WEST"] call AIC_fnc_checkSettings;
        // [AIC] CHECK: WEST: there is no setting "agression". Did you mean "aggression"?
*/

params [["_given", createHashMap, [createHashMap, []]], ["_from", "Settings", [""]]];

private _pairs = [];
if (_given isEqualType []) then {
    {
        if (_x isEqualType [] && { count _x == 2 } && { (_x select 0) isEqualType "" }) then {
            _pairs pushBack _x;
        } else {
            ["%1: %2 is no setting. Write each as a pair: [""aggression"", 0.8].", [_from, str _x]] call AIC_fnc_note;
        };
    } forEach _given;
} else {
    { if (!isNil "_y") then { _pairs pushBack [_x, _y]; }; } forEach _given;
};

// least, most (-1: no limit), whole numbers only
private _ranges = createHashMapFromArray [
    ["aggression", [0, 1]], ["retreatThreshold", [0, 1]], ["reserveRatio", [0, 1]],
    ["jevWeight", [0, 1]], ["jevMinConfidence", [0, 1]],
    ["loopInterval", [5]], ["replanMinInterval", [5]], ["objectiveRadius", [25]],
    ["artyCooldown", [0]], ["airCooldown", [0]], ["dynSimWakeRange", [50]], ["dynSimDistance", [0]],
    ["garrisonPerPriority", [0]], ["transportMinDistance", [0]], ["heliTransportDistance", [0]],
    ["paradropDistance", [1000]], ["transportSearchRadius", [0]], ["cleanupDelay", [0]],
    ["cleanupPlayerDistance", [0]], ["jevInterval", [0]], ["jevHoldMax", [0]], ["airliftDistance", [0]],
    ["cacheDistance", [0]], ["orderDelay", [0]],
    ["reportRoutineMax", [0, -1, true]], ["zeusOrders", [0, -1]], ["playerFire", [0, -1]], ["playerRespawn", [0, 2, true]], ["maxAutoObjectives", [0, -1, true]], ["garrisonMovesPerCycle", [0, -1, true]],
    ["fortifyMaxObjects", [0, -1, true]], ["cleanupMaxPerCycle", [0, -1, true]],
    ["jevMaxPerMinute", [1, -1, true]], ["qrfMinVehicleGroups", [1, -1, true]],
    ["replaceLossesPerHour", [0, -1, true]]
];

private _defaults = [] call AIC_fnc_defaultSettings;
private _names = keys _defaults;

// how much two names have in common: pairs of letters, 0..1
private _fnc_pairsOf = {
    params ["_s"];
    private _p = [];
    for "_i" from 0 to (count _s - 2) do { _p pushBack (_s select [_i, 2]); };
    _p
};
private _fnc_like = {
    params ["_name"];
    private _mine = [toLowerANSI _name] call _fnc_pairsOf;
    private _best = "";
    private _most = 0.5;
    {
        private _theirs = [toLowerANSI _x] call _fnc_pairsOf;
        private _all = count _mine + count _theirs;
        private _same = 0;
        {
            private _at = _theirs find _x;
            if (_at >= 0) then { _theirs deleteAt _at; _same = _same + 1; };
        } forEach _mine;
        private _share = 2 * _same / (_all max 1);
        if (_share > _most) then { _most = _share; _best = _x; };
    } forEach _names;
    _best
};
private _fnc_kind = {
    params ["_v"];
    switch (typeName _v) do {
        case "SCALAR": { "a number" };
        case "BOOL": { "true or false" };
        case "STRING": { "text in quotes" };
        default { typeName _v };
    }
};

private _ok = createHashMap;
{
    _x params ["_key", "_value"];
    if (isNil "_value") then { continue };
    private _name = _key;
    if !(_name in _defaults) then {
        private _i = _names findIf { _x == _key };   // (== does not look at capitals)
        if (_i >= 0) then {
            _name = _names select _i;
            ["%1: ""%2"" is written ""%3"". It is taken for that.", [_from, _key, _name]] call AIC_fnc_note;
        };
    };
    if !(_name in _defaults) then {
        private _like = [_key] call _fnc_like;
        if (_like isEqualTo "") then {
            ["%1: there is no setting ""%2"", it does nothing.", [_from, _key]] call AIC_fnc_note;
        } else {
            ["%1: there is no setting ""%2"", it does nothing. Did you mean ""%3""?", [_from, _key, _like]] call AIC_fnc_note;
        };
        _ok set [_key, _value];
        continue
    };
    private _default = _defaults get _name;
    if !(_value isEqualType _default) then {
        ["%1: ""%2"" is %3 and has to be %4, for example [""%2"", %5]. It is left as it was.",
            [_from, _name, str _value, [_default] call _fnc_kind, str _default]] call AIC_fnc_note;
        continue
    };
    if (_name in _ranges) then {
        (_ranges get _name) params ["_least", ["_most", -1], ["_whole", false]];
        private _was = _value;
        if (_whole) then { _value = round _value; };
        _value = _value max _least;
        if (_most >= 0) then { _value = _value min _most; };
        if (_value != _was) then {
            ["%1: ""%2"" is %3, but it has to be %4. It is taken for %5.", [_from, _name, _was,
                (if (_most >= 0) then { format ["from %1 to %2", _least, _most] } else { format ["%1 or more", _least] }) + (["", ", a whole number"] select _whole), _value]] call AIC_fnc_note;
        };
    };
    _ok set [_name, _value];
} forEach _pairs;

_ok
