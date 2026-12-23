/*
    Function: AIC_fnc_findJob

    Description:
        What a squad led by a player could do now that helps the commander
        most (AIC_fnc_playerJob). In this order:
          "HELP"   - the nearest place of ours under attack
                     (AIC_fnc_placeAttacked) within AIC_JOB_RANGE m
          "ATTACK" - the main attack of the operation, however far: to its
                     assembly area while it gathers there, else to the place;
                     where he is while there is no assembly area yet
                     (AIC_fnc_attackMeet)
          "HOLD"   - the nearest place of ours within AIC_JOB_RANGE m whose
                     garrison is less than half of what it should be, not one
                     the commander gives up ("givenUntil") or a player's squad
                     has held within AIC_JOB_AGAIN s (objective "jobHeld")
          "LOOK"   - the nearest place of the enemy (or nobody's) within
                     AIC_JOB_RANGE m that nobody has looked at for
                     AIC_RECON_MAX_AGE s, no player's squad either (objective
                     "jobLooked")
        It only looks, nothing is changed.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - where the squad is
        2: STRING  - (optional) objective id that is not wanted again

    Returns:
        ARRAY - [kind, objective record, where to, text], [] = nothing to do

    Example:
        ([_cmd, getPosATL player] call AIC_fnc_findJob) params ["_kind", "_obj", "_to", "_text"];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_from", [], [[]]], ["_not", "", [""]]];

if (count _cmd == 0 || { count _from < 2 }) exitWith { [] };
private _side = _cmd getOrDefault ["side", sideUnknown];
private _all = _cmd getOrDefault ["objectives", []];
// the places near by but that one, the nearest first
private _order = [];
{
    private _p = _x getOrDefault ["pos", []];
    if (count _p >= 2 && { (_x getOrDefault ["id", ""]) isNotEqualTo _not } && { (_from distance2D _p) < AIC_JOB_RANGE }) then { _order pushBack [_from distance2D _p, _forEachIndex]; };
} forEach _all;
_order sort true;
private _places = _order apply { _all select (_x select 1) };
private _fnc_to = { private _p = _this get "pos"; [_p select 0, _p select 1, 0] };
private _fnc_name = { _this getOrDefault ["name", _this get "id"] };
private _job = [];

private _i = _places findIf { [_cmd, _x get "id"] call AIC_fnc_placeAttacked };
if (_i >= 0) then {
    private _obj = _places select _i;
    _job = ["HELP", _obj, _obj call _fnc_to, format ["%1 is under attack. Go there and help those who hold it.", _obj call _fnc_name]];
};

if (_job isEqualTo []) then {
    private _main = (_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""];
    private _obj = if (_main in ["", _not]) then { createHashMap } else { [_cmd, _main] call AIC_fnc_getObjective };
    if (count _obj == 0 || { (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side }) exitWith {};
    ([_cmd, _main] call AIC_fnc_attackMeet) params ["_phase", "_to"];
    private _name = _obj call _fnc_name;
    _job = switch (_phase) do {
        case "STAGE": { ["ATTACK", _obj, _to, format ["The attack on %1 gathers at grid %2. Join it there and go in with it.", _name, mapGridPosition _to]] };
        case "GO": { ["ATTACK", _obj, _to, format ["Our main attack goes to %1. Go in with it.", _name]] };
        default { ["ATTACK", _obj, [_from select 0, _from select 1, 0], format ["An attack on %1 is being prepared. Stay where you are and get ready, you will be told where it gathers.", _name]] };
    };
};

if (_job isEqualTo [] && { ([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true }) then {
    private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
    _i = _places findIf {
        private _g = _garrisons getOrDefault [_x get "id", createHashMap];
        (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && { (_x getOrDefault ["givenUntil", -1]) <= time } && { (time - (_x getOrDefault ["jobHeld", -1e6])) > AIC_JOB_AGAIN } && { (_g getOrDefault ["present", 0]) < 0.5 * (_g getOrDefault ["desired", 0]) }
    };
    if (_i < 0) exitWith {};
    private _obj = _places select _i;
    _job = ["HOLD", _obj, _obj call _fnc_to, format ["Too few men guard %1. Stay there for %2 minutes.", _obj call _fnc_name, round (AIC_JOB_HOLD / 60)]];
};

if (_job isEqualTo []) then {
    _i = _places findIf {
        private _owner = _x getOrDefault ["owner", sideUnknown];
        (_owner isEqualTo sideUnknown || { _owner isNotEqualTo _side && { (_side getFriend _owner) < AIC_HOSTILE_FRIEND } })
            && { (time - ((_x getOrDefault ["ownerTime", -1e6]) max (_x getOrDefault ["reconTime", -1e6]) max (_x getOrDefault ["jobLooked", -1e6]))) > AIC_RECON_MAX_AGE }
    };
    if (_i < 0) exitWith {};
    private _obj = _places select _i;
    _job = ["LOOK", _obj, _obj call _fnc_to, format ["Nobody has looked at %1 for a while. Find a spot %2 m or less from it, look who is there, and do not go in.", _obj call _fnc_name, AIC_JOB_LOOK_NEAR]];
};
_job
