/*
 * Name: AIC_fnc_manUp
 * Description:
 *   A wounded man is on his feet again (server; AIC_fnc_woundedCycle) and
 *   goes back to his squad, or to the squad of his side nearest to him
 *   within 200 m if his own is gone, or to that of the man who got him up,
 *   wherever that is. With no squad near by he stays with
 *   the wounded and false is returned. 8 and 20 s later he is looked at
 *   again: if he still lies there he is set on his feet, and one who has not
 *   left the spot is put there anew (he may be running on it for good:
 *   AIC_fnc_cmdTable, "ownPlace").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - entry of the commander's "wounded" list
 *   2: NUMBER  - (optional) damage he keeps, default 0
 *   3: GROUP   - (optional) the squad of the man who got him up
 *   4: BOOL    - (optional) with no squad near by he gets up all the same, in
 *                a group of his own, default false
 *
 * Returns:
 *   BOOL - true when he is back in a squad
 *
 * Example:
 *   [_cmd, _entry, 0.3] call AIC_fnc_manUp;
 */

params [["_cmd", createHashMap, [createHashMap]], ["_entry", createHashMap, [createHashMap]], ["_dmg", 0, [0]], ["_by", grpNull, [grpNull]], ["_alone", false, [false]]];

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
            && {!((_y getOrDefault ["transportOnly", false]) isEqualTo true)} && {!("crewLost" in _y)} && {(_y getOrDefault ["cache", []]) isEqualTo []}) then {
            private _g = _y getOrDefault ["group", grpNull];
            private _d = if (isNull _g) then {1e9} else {_g call _near};
            // (its medic may have come from 400 m away: AIC_fnc_woundedSearch)
            if (!isNull _g && {_g isEqualTo _by}) then {_d = _d min 199};
            if (_d < _best) then {_best = _d; _group = _g};
        };
    } forEach _groupData;
};
if (isNull _group && {_alone}) then {_group = createGroup [_cmd getOrDefault ["side", side _u], true]};
if (isNull _group) exitWith {false};

_u setDamage _dmg;
// (without a move an AI man stays in the pose of an unconscious one)
private _up = [["getUp", false], ["setCaptive", false]];
// a man who was unconscious when he left a vehicle lies there as "deadstate". What gets him out of it (switchMove)
// shows only on the machine it runs on: the others get it from here
private _fnc_show = {
    params ["_u"];
    if ((toLowerANSI (animationState _u)) isEqualTo "deadstate") then {[_u, "UnconsciousOutProne"] remoteExec ["switchMove", -(owner _u)]};
};
[_u] call _fnc_show;
// he went down on the march: automatic combat mode as his squad has it now
[_u, "batch", _up + [["marchAutoCombat", _group getVariable ["AIC_marching", false]]]] call AIC_fnc_do;
// (also where a headless client runs him: AIC_fnc_manHit asks there)
_u setVariable ["AIC_down", nil, true];
_u setVariable ["AIC_fate", nil, true];
[_u] joinSilent _group;
[_u, "doFollow", leader _group] call AIC_fnc_do;
// with his squad he may change to a headless client in the middle of it: once more there
[_u, _group, _up, _fnc_show, getPosATL _u] spawn {
    params ["_u", "_group", "_up", "_fnc_show", "_at"];
    sleep 3;
    if (alive _u && {!local _u} && {(group _u) isEqualTo _group}) then {
        [_u, "batch", _up + [["marchAutoCombat", _group getVariable ["AIC_marching", false]]]] call AIC_fnc_do;
        [_u, "doFollow", leader _group] call AIC_fnc_do;
    };
    // nobody stays lying in his squad
    {
        sleep _x;
        if (!alive _u || {(_u getVariable ["AIC_down", -1]) >= 0} || {!isNull objectParent _u}) exitWith {};
        [_u] call _fnc_show;
        [_u, "getUp", true] call AIC_fnc_do;
        // (same place, same height: nobody sees it)
        if ((_u distance2D _at) < 1) then {[_u, "ownPlace", true] call AIC_fnc_do};
    } forEach [5, 12];
};
_entry set ["state", "UP"];
true
