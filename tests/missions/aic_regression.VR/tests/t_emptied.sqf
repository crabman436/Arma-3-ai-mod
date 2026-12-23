// a squad whose men all join another one leaves an empty group behind (AIC_fnc_groupEvent
// "Empty"): it is deleted without taking the server with it. A squad killed at one blow in a
// vehicle leaves one log line with its task and place, whoever notices first (AIC_fnc_groupLost)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "EMPTIED";
private _c = [west, [["manageCleanup", true], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _to = [west, [300, 0] call AIC_T_at, 4] call AIC_T_squad;
private _left = [];
for "_i" from 1 to 10 do {
    private _g = [west, [300, _i * 20] call AIC_T_at, 4] call AIC_T_squad;
    [_c] call AIC_fnc_registerGroups;
    private _known = hashValue _g in (_c get "groupData");
    [units _g, "joinSilent", _to] call AIC_fnc_do;
    sleep 0.5;
    if (!_known || { !isNull _g }) then { _left pushBack _i };
};
[_id, _left isEqualTo [], format ["10 squads joined another one, their groups are gone (left: %1)", _left]] call AIC_T_check;
[_id, count units _to == 44, format ["all their men are in it (%1)", count units _to]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_id, count (_c get "groups") == 1, format ["one squad under command (%1)", count (_c get "groups")]] call AIC_T_check;

private _lines = [];
{
    private _sweepFirst = _x;
    private _at = [600, 60 * _forEachIndex] call AIC_T_at;
    private _v = createVehicle ["B_Truck_01_transport_F", _at, [], 0, "NONE"];
    private _g = [west, _at getPos [15, 90], 4] call AIC_T_squad;
    { _x moveInCargo _v } forEach units _g;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
    { _rec set _x } forEach [["task", "TRANSPORTED"], ["objective", "TOWN"], ["transportVeh", _v], ["final", createHashMapFromArray [["task", "ATTACK"]]]];
    if (_sweepFirst) then {
        // (in one frame: the engine has not emptied the group yet)
        isNil { { _x setDamage 1 } forEach units _g; [_c] call AIC_fnc_registerGroups };
    } else {
        { _x setDamage 1 } forEach units _g;
        private _until = time + 30;
        waitUntil { sleep 0.5; "lost" in _rec || { time > _until } };
        [_c] call AIC_fnc_registerGroups;
    };
    _lines pushBack (_rec getOrDefault ["lost", ""]);
} forEach [true, false];
[_id, (_lines findIf { (_x find "TRANSPORTED to ATTACK 'TOWN', B_Truck_01_transport_F still there, at [") < 0 }) < 0,
    format ["squads killed at one blow leave a line (seen by the sweep, by the event): %1", _lines]] call AIC_T_check;
