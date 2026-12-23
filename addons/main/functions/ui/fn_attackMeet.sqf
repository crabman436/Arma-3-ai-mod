/*
    Function: AIC_fnc_attackMeet

    Description:
        Where a player's squad joins an attack of the commander
        (AIC_fnc_findJob, AIC_fnc_playerJobCycle):
          "WAIT"  - it is planned, but there is no assembly area yet
          "STAGE" - it gathers at its assembly area
          "GO"    - it is on, or it is one without an assembly area (setting
                    "stagedAssaults" off, or nobody is there: objective
                    "walkIn"): straight to the place

    Parameters:
        0: HASHMAP - commander
        1: STRING  - objective id

    Returns:
        ARRAY - [phase, position], the position [] for "WAIT"

    Example:
        ([_cmd, _id] call AIC_fnc_attackMeet) params ["_phase", "_to"];
*/

params [["_cmd", createHashMap, [createHashMap]], ["_id", "", [""]]];

private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj == 0) exitWith { ["WAIT", []] };
private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_id, createHashMap];
private _p = _obj get "pos";
private _there = ["GO", [_p select 0, _p select 1, 0]];
if (count _assault == 0) exitWith {
    if (([_cmd, "stagedAssaults"] call AIC_fnc_getSetting) isNotEqualTo true || { (_obj getOrDefault ["walkIn", false]) isEqualTo true }) then { _there } else { ["WAIT", []] }
};
if ((_assault getOrDefault ["state", ""]) isNotEqualTo "STAGE") exitWith { _there };
private _stage = _assault getOrDefault ["stage", []];
if (count _stage < 2) exitWith { ["WAIT", []] };
["STAGE", [_stage select 0, _stage select 1, 0]]
