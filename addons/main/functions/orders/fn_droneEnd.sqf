/*
 * Name: AIC_fnc_droneEnd
 * Description:
 *   The end of a scout drone (AIC_fnc_droneWatch), once for each. Its place
 *   and its squad rest from now on (AIC_DRONE_AGAIN s, AIC_fnc_droneCycle).
 *     "NONE" - it never started: the man still has it, another squad may
 *              try at once
 *     "HOME" - down again: the man, or else a man of his squad within
 *              AIC_DRONE_PICK m of it who has no backpack, puts it back into
 *              its bag; with nobody there it is lost
 *     "LOST" - shot down or fallen: the wreck stays until
 *              AIC_fnc_cleanupCycle takes it away, the bag is gone
 *     "GONE" - it did not get home in time: gone with its bag
 *     "OVER" - the commander is removed (AIC_fnc_removeCommander): taken out
 *              of the air at once, the man has it back wherever he is
 *   The crew and the group go in every case.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the drone (entry of the commander key "drones")
 *   2: STRING  - how it ends, see above
 *
 * Returns:
 *   BOOL - false when it had ended before
 *
 * Example:
 *   [_cmd, _drone, "HOME"] call AIC_fnc_droneEnd;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_drone", createHashMap, [createHashMap]], ["_how", "HOME", [""]]];

if (!isServer || {_drone getOrDefault ["ended", true]}) exitWith {false};
_drone set ["ended", true];
private _id = _drone get "id";
private _man = _drone get "man";
private _veh = _drone get "veh";
private _bag = _drone get "bag";
private _opened = !isNull _veh;
(_cmd getOrDefault ["drones", createHashMap]) deleteAt _id;
private _obj = [_cmd, _id] call AIC_fnc_getObjective;
if (count _obj > 0) then {_obj set ["droneAt", [time, -1e6] select (_how isEqualTo "NONE")]};
private _squad = _drone get "squad";
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _squad, createHashMap];
if (count _rec > 0) then {_rec set ["droneAt", time]};

// who puts it back into its bag
private _taker = objNull;
if (_how in ["HOME", "OVER"] && {_opened}) then {
    private _near = [AIC_DRONE_PICK, 1e9] select (_how isEqualTo "OVER");
    private _who = ([_man] + ((units _squad) - [_man])) select {
        alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x} && {isNull objectParent _x} && {(backpack _x) isEqualTo ""} && {(_x distance2D _veh) < _near}
    };
    _taker = _who param [0, objNull];
};
if (!isNull _taker) then {
    if (_how isEqualTo "HOME") then {[_taker, "playActionNow", "PutDown"] call AIC_fnc_do};
    [_taker, "addBackpack", _bag] call AIC_fnc_do;
};

{_veh deleteVehicleCrew _x} forEach (crew _veh);
private _grp = _drone get "grp";
if (!isNull _grp && {(units _grp) isEqualTo []}) then {deleteGroup _grp};
if (_how isEqualTo "LOST" && {_opened}) then {
    // (one that fell without breaking is a wreck too)
    if (alive _veh) then {_veh setDamage [1, false]};
    _veh setVariable ["AIC_killedAt", time];
    if (([_cmd, "manageCleanup"] call AIC_fnc_getSetting) isEqualTo true) then {
        (_cmd getOrDefault ["deadQueue", [], true]) pushBack _veh;
    };
} else {
    deleteVehicle _veh;
};
["%1: the drone over '%2' ends: %3, its bag %4", [
    _cmd getOrDefault ["side", sideUnknown], _id, _how,
    switch (true) do {
        case (!_opened): {"was not opened"};
        case (isNull _taker): {"is lost"};
        default {"is on a man's back again"};
    }
]] call AIC_fnc_log;
true
