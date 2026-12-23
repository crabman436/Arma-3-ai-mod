/*
 * Name: AIC_fnc_manUp
 * Description:
 *   A wounded man is on his feet again (server; AIC_fnc_woundedCycle) and
 *   goes back to his squad, or to the squad of his side nearest to him
 *   within 200 m if his own is gone. With no squad near by he stays with
 *   the wounded and false is returned.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - entry of the commander's "wounded" list
 *   2: NUMBER  - (optional) damage he keeps, default 0
 *
 * Returns:
 *   BOOL - true when he is back in a squad
 *
 * Example:
 *   [_cmd, _entry, 0.3] call AIC_fnc_manUp;
 */

params [["_cmd", createHashMap, [createHashMap]], ["_entry", createHashMap, [createHashMap]], ["_dmg", 0, [0]]];

private _u = _entry getOrDefault ["unit", objNull];
if (!isServer || {isNull _u} || {!alive _u}) exitWith {false};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _group = _entry getOrDefault ["group", grpNull];
private _near = {
    private _l = [_this, false] call AIC_fnc_groupLeader;
    if (isNull _l) then {1e9} else {_l distance2D _u}
};
if (isNull _group || {(_group call _near) > 600}) then {
    _group = grpNull;
    private _best = 200;
    {
        if (_y isEqualType createHashMap && {(_y getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH"]}
            && {!((_y getOrDefault ["transportOnly", false]) isEqualTo true)} && {(_y getOrDefault ["cache", []]) isEqualTo []}) then {
            private _g = _y getOrDefault ["group", grpNull];
            private _d = if (isNull _g) then {1e9} else {_g call _near};
            if (_d < _best) then {_best = _d; _group = _g};
        };
    } forEach _groupData;
};
if (isNull _group) exitWith {false};

_u setDamage _dmg;
// (without the move an AI man stays in the pose of an unconscious one)
private _up = [["setUnconscious", false], ["playMoveNow", "UnconsciousOutProne"], ["setCaptive", false]];
// he went down on the march: automatic combat mode as his squad has it now
[_u, "batch", _up + [["marchAutoCombat", _group getVariable ["AIC_marching", false]]]] call AIC_fnc_do;
// (also where a headless client runs him: AIC_fnc_manHit asks there)
_u setVariable ["AIC_down", nil, true];
_u setVariable ["AIC_fate", nil, true];
[_u] joinSilent _group;
[_u, "doFollow", leader _group] call AIC_fnc_do;
// with his squad he may change to a headless client in the middle of it: once more there
[_u, _group, _up] spawn {
    params ["_u", "_group", "_up"];
    sleep 3;
    if (!alive _u || {local _u} || {(group _u) isNotEqualTo _group}) exitWith {};
    [_u, "batch", _up + [["marchAutoCombat", _group getVariable ["AIC_marching", false]]]] call AIC_fnc_do;
    [_u, "doFollow", leader _group] call AIC_fnc_do;
};
_entry set ["state", "UP"];
true
