/*
    Function: AIC_fnc_canLeaveGarrison

    Description:
        Tells whether a group may be taken away from its garrison (for an
        attack, a reinforcement or another garrison). Never for a broken
        group (setting "useMorale", record "brokenUntil" later than now: it
        stays where it rallied) or one the mission maker told to hold (group
        variable "AIC_hold" true) or one named as the garrison of a place just
        taken (record "settles", AIC_fnc_settleIn), nor while the enemy at its home is stronger
        than the garrison (objective "posture" "HOLD", AIC_fnc_frontPostures)
        or its home is being fought over (contested: ours before, nobody's now).
        Otherwise true if:
          - the group has no home (record "home" is ""), or
          - its home is not garrisoned any more (not owned by the side, so it
            is missing from the commander's "garrisons"), or
          - the home's "surplus" (minus what other groups already released
            this cycle) is at least the group's power.
        Uses the commander's "garrisons" (AIC_fnc_garrisonStatus); if that is
        empty it is computed first.
        A group that is let go is remembered in its home entry's "released"
        HashMap until the next AIC_fnc_garrisonStatus, so several callers in
        the same cycle can never strip a garrison below its desired power.
        Asking again for an already released group returns true.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - group to check

    Returns:
        BOOL - true if the group may leave its garrison

    Example:
        if ([_cmd, _grp] call AIC_fnc_canLeaveGarrison) then {
            [_cmd, _grp, "ATTACK", _pos, _objId] call AIC_fnc_issueOrder;
        };
*/

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]]
];

if (count _cmd == 0 || { isNull _group }) exitWith { false };

if ((_group getVariable ["AIC_hold", false]) isEqualTo true) exitWith { false };

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith { true };

private _key = hashValue _group;
private _rec = _groupData getOrDefault [_key, createHashMap];
if (count _rec == 0) exitWith { true };
if ((_rec getOrDefault ["settles", -1]) > time) exitWith { false };

// a broken group (AIC_fnc_updateGroups) is in no state to go anywhere
private _brokenUntil = _rec getOrDefault ["brokenUntil", -1];
if (_brokenUntil isEqualType 0 && {_brokenUntil > time}
    && {([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true}) exitWith { false };

if !(([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true) exitWith { true };

private _home = _rec getOrDefault ["home", ""];
if (!(_home isEqualType "") || { _home isEqualTo "" }) exitWith { true };

// the enemy there is stronger than the garrison (AIC_fnc_frontPostures)
private _homeObj = [_cmd, _home] call AIC_fnc_getObjective;
if ((_homeObj getOrDefault ["posture", ""]) isEqualTo "HOLD") exitWith { false };
// being fought over: no entry in "garrisons" (AIC_fnc_garrisonStatus), but not lost
// (given up, AIC_fnc_frontPostures: they may go)
if (
    (_homeObj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown
    && { (_homeObj getOrDefault ["prevOwner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", civilian]) }
    && { (_homeObj getOrDefault ["givenUntil", -1]) <= time }
) exitWith { false };

private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
if (!(_garrisons isEqualType createHashMap) || { count _garrisons == 0 }) then {
    _garrisons = [_cmd] call AIC_fnc_garrisonStatus;
};

private _entry = _garrisons getOrDefault [_home, createHashMap];
// home no longer owned (or removed) -> free to go
if (count _entry == 0) exitWith { true };

private _released = _entry get "released";
if (isNil "_released" || { !(_released isEqualType createHashMap) }) then {
    _released = createHashMap;
    _entry set ["released", _released];
};
if (_key in _released) exitWith { true };

private _power = _rec getOrDefault ["power", 0];
if !(_power isEqualType 0) then { _power = 0; };

private _alreadyReleased = 0;
{ _alreadyReleased = _alreadyReleased + _y; } forEach _released;

private _surplus = (_entry getOrDefault ["surplus", 0]) - _alreadyReleased;

// Groups that are not physically in the garrison (still on their way) do not
// lower "present" when they leave, but they are still counted against the
// surplus: an incoming garrison is not up for grabs.
if (_surplus >= _power) exitWith {
    _released set [_key, _power];
    true
};

false
