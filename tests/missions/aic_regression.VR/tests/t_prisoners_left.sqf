// prisoners whose captor's commander is removed (AIC_fnc_removeCommander): another commander has them, with
// none left they are free. Freed by a squad that is not commanded, as a player's is, they are a squad of
// their own again (AIC_fnc_surrenderCycle)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "PRISLEFT";
private _set = [["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["manageGarrisons", false]];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
// what AIC_fnc_surrenderCycle leaves when a squad of ours gives up
private _fnc_caught = {
    params ["_pos"];
    private _g = [west, _pos, 4] call AIC_T_squad;
    _g setVariable ["AIC_exclude", true, true];
    _g setVariable ["AIC_prisoners", true];
    { _x setVariable ["AIC_prisoner", true]; [_x, "surrender", true] call AIC_fnc_do } forEach units _g;
    private _p = createHashMapFromArray [["group", _g], ["side", west], ["captor", east], ["pos", _pos], ["since", time], ["state", "WAIT"]];
    _e set ["prisoners", (_e getOrDefault ["prisoners", []]) + [_p]];
    _g
};
private _fnc_free = { (units _this) isNotEqualTo [] && { ((units _this) findIf { captive _x || { (primaryWeapon _x) isEqualTo "" } || { _x getVariable ["AIC_prisoner", false] } }) < 0 } };
private _fnc_caughtNow = { (units _this) isNotEqualTo [] && { ((units _this) findIf { !captive _x || { (weapons _x) isNotEqualTo [] } }) < 0 } };

// --- freed by men nobody commands -------------------------------------------------------------------
private _at = [800, 0] call AIC_T_at;
private _first = [_at] call _fnc_caught;
sleep 3;
[_id, _first call _fnc_caughtNow, "setup: four prisoners"] call AIC_T_check;
private _friends = [west, _at getPos [25, 0], 3] call AIC_T_squad;
_friends setVariable ["AIC_exclude", true, true];
sleep 1;
[_e] call AIC_fnc_surrenderCycle;
sleep 5;
[_id, _first call _fnc_free && { count units _first == 4 } && { count units _friends == 3 }, format ["a squad nobody commands frees them: they stay a squad of their own (%1 and %2 men)", count units _first, count units _friends]] call AIC_T_check;
[_c] call AIC_fnc_registerGroups;
[_id, _first in (_c get "groups") && { !(_friends in (_c get "groups")) }, "and their commander has them again"] call AIC_T_check;
[_id, (_e getOrDefault ["prisoners", []]) isEqualTo [], "they are off the captor's list"] call AIC_T_check;

// --- the captor goes ----------------------------------------------------------------------------------
private _second = [[1100, 0] call AIC_T_at] call _fnc_caught;
sleep 3;
[east] call AIC_fnc_removeCommander;
[_id, count (_c getOrDefault ["prisoners", []]) == 1 && { _second call _fnc_caughtNow }, "their captor's commander is removed: the other one has them on his list"] call AIC_T_check;
private _rescue = [west, [1125, 0] call AIC_T_at, 3] call AIC_T_squad;
sleep 1;
private _men = units _second;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_surrenderCycle;
sleep 5;
[_id, (_men findIf { !((group _x) isEqualTo _rescue) || { captive _x } }) < 0, format ["and a squad of theirs can still free them (%1 of 4 with it)", { (group _x) isEqualTo _rescue } count _men]] call AIC_T_check;

// --- nobody is left --------------------------------------------------------------------------------------
_e = [east, _set] call AIC_T_cmd;
private _third = [[1400, 0] call AIC_T_at] call _fnc_caught;
sleep 3;
[west] call AIC_fnc_removeCommander;
private _still = _third call _fnc_caughtNow;
[east] call AIC_fnc_removeCommander;
sleep 5;
[_id, _still && { _third call _fnc_free } && { !(_third getVariable ["AIC_exclude", false]) }, "no commander at all any more: they are free"] call AIC_T_check;
