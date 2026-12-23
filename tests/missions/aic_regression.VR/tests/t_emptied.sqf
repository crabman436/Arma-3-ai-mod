// a squad whose men all join another one leaves an empty group behind (AIC_fnc_groupEvent
// "Empty"): it is deleted without taking the server with it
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
