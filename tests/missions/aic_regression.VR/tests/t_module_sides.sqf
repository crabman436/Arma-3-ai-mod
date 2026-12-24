// the Eden modules where a player sees it (runner HC=1: the headless client takes over a soldier, as in
// t_player): each value of the Side field, a module that runs twice, one side switched off, and after the
// real module function a player's own group gets no orders and HQ reports go to his side only
// needs: HC=1 (part)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MODSIDE";
private _logicG = createGroup sideLogic;
private _logics = [];
private _fnc_logic = {
    params ["_cls", "_at", "_vars"];
    private _l = _logicG createUnit [_cls, _at, [], 0, "CAN_COLLIDE"];
    _l setVariable ["BIS_fnc_initModules_disableAutoActivation", true];
    { _l setVariable _x } forEach _vars;
    _logics pushBack _l;
    _l
};
private _fnc_stop = { { private _h = _x getOrDefault ["loopHandle", scriptNull]; if (!scriptDone _h) then { terminate _h }; } forEach values (AIC_ns get "commanders"); };
private _quiet = [["AutoObjectives", false], ["UseJev", false], ["UseHeadlessClients", false], ["FortifyObjectives", false]];

// --- the Side field: as Eden stores it, as text, and left alone
private _east = ["AIC_ModuleCommander", [200, 0] call AIC_T_at, _quiet] call _fnc_logic;
private _guer = ["AIC_ModuleCommander", [220, 0] call AIC_T_at, _quiet + [["Side", 2]]] call _fnc_logic;
[_east, [], true] call AIC_fnc_moduleCommander;
[_guer, [], true] call AIC_fnc_moduleCommander;
call _fnc_stop;
private _sides = [west, east, independent] apply { count ([_x] call AIC_fnc_getCommander) > 0 };
[_id, _sides isEqualTo [false, true, true], format ["a Side left alone is OPFOR, as Eden shows it, and 2 is Independent (west, east, ind: %1)", _sides]] call AIC_T_check;

// --- twice
private _c = [east] call AIC_fnc_getCommander;
private _born = _c get "born";
private _n = count (_c get "objectives");
[_east, [], true] call AIC_fnc_moduleCommander;
[_id, (([east] call AIC_fnc_getCommander) get "born") == _born && { count (_c get "objectives") == _n }, "the module run a second time leaves the one commander and his places"] call AIC_T_check;

// --- one side off, the other goes on
[_east, [], false] call AIC_fnc_moduleCommander;
[_id, count ([east] call AIC_fnc_getCommander) == 0 && { count ([independent] call AIC_fnc_getCommander) > 0 }, "switched off takes away the commander of its own side only"] call AIC_T_check;
[independent] call AIC_fnc_removeCommander;

// --- with a player
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith {
    { deleteVehicle _x } forEach _logics;
    [_id, "no headless client in this run (HC=0)"] call AIC_T_skip;
};
private _hcs = [] call AIC_T_waitHC;
[_id, _hcs >= 1, format ["%1 headless client(s) connected", _hcs]] call AIC_T_check;
if (_hcs < 1) exitWith {};
private _owner = ([] call AIC_fnc_hcOwners) select 0;
private _hcUnit = (allPlayers select { owner _x == _owner }) param [0, objNull];
private _his = [west, [0, 0] call AIC_T_at, 1] call AIC_T_squad;
private _man = leader _his;
_man allowDamage false;
private _squad = [west, [0, 40] call AIC_T_at, 4] call AIC_T_squad;
_his setGroupOwner _owner;
private _t = time;
waitUntil { sleep 0.2; owner _man == _owner || { time - _t > 20 } };
[_man] remoteExec ["selectPlayer", _owner];
_t = time;
waitUntil { sleep 0.2; (isPlayer _man && { _man in allPlayers }) || { time - _t > 20 } };
[_id, isPlayer _man && { _man in allPlayers }, "setup: the client is a BLUFOR soldier alone in his group"] call AIC_T_check;

private _place = ["AIC_ModuleObjective", [600, 0] call AIC_T_at, [["Name", "Ford"]]] call _fnc_logic;
private _west = ["AIC_ModuleCommander", [240, 0] call AIC_T_at, _quiet + [["Side", 0]]] call _fnc_logic;
_west synchronizeObjectsAdd [_place];
[_west, [], true] call AIC_fnc_moduleCommander;
call _fnc_stop;
_c = [west] call AIC_fnc_getCommander;
[_c] call AIC_fnc_commanderCycle;
[_c] call AIC_fnc_commanderCycle;
sleep 2;
[_c] call AIC_fnc_drainOrders;
private _data = _c get "groupData";
[_id, (hashValue _squad) in _data && { !((hashValue _his) in _data) }, "the squad beside him is commanded, his own group is not"] call AIC_T_check;
[_id, count waypoints _his <= 1 && { (_his getVariable ["AIC_key", ""]) isEqualTo "" } && { isPlayer (leader _his) },
    format ["after two cycles his group has had no order (%1 waypoints)", count waypoints _his]] call AIC_T_check;
private _toWest = [west, "test"] call AIC_fnc_sideMessage;
private _toEast = [east, "test"] call AIC_fnc_sideMessage;
[_id, _toWest && { !_toEast }, format ["an HQ message goes to his side and to no side without a player (west %1, east %2)", _toWest, _toEast]] call AIC_T_check;

[_hcUnit] remoteExec ["selectPlayer", _owner];
_t = time;
waitUntil { sleep 0.2; !isPlayer _man || { time - _t > 20 } };
[_id, !isPlayer _man, "the client is a headless client again"] call AIC_T_check;
[west] call AIC_fnc_removeCommander;
{ deleteVehicle _x } forEach _logics;
deleteGroup _logicG;
