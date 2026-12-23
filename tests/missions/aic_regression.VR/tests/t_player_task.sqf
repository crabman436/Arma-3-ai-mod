// the main attack as a task on the players' map (AIC_fnc_playerTask). There is no player on the test
// server: the third parameter makes the task all the same, the last check is that without it none comes
private _id = "PTASK";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o
};
private _a = ["PtAlpha", [1500, 0]] call _fnc_obj;
private _b = ["PtBravo", [-1500, 0]] call _fnc_obj;
private _fnc_op = { params ["_main", "_supports"]; _c set ["operation", createHashMapFromArray [["n", 1], ["main", _main], ["supports", _supports], ["reserveTo", ""]]]; };
private _fnc_state = { [_this] call BIS_fnc_taskState };

[_id, ([_c, false, true] call AIC_fnc_playerTask) isEqualTo "", "no operation: no task"] call AIC_T_check;
[_a get "id", [_b get "id"]] call _fnc_op;
private _t1 = [_c, false, true] call AIC_fnc_playerTask;
private _dest = [_t1] call BIS_fnc_taskDestination;
private _title = ([_t1] call BIS_fnc_taskDescription) param [1, ""];
if (_title isEqualType []) then { _title = _title param [0, ""]; };
[_id, _t1 isNotEqualTo "" && { [_t1] call BIS_fnc_taskExists } && { (_dest distance2D (_a get "pos")) < 1 } && { "PtAlpha" in _title }, format ["the main attack is a task: %1 at %2, '%3'", _t1, _dest, _title]] call AIC_T_check;
[_id, ([_c, false, true] call AIC_fnc_playerTask) isEqualTo _t1 && { !((_t1 call _fnc_state) in ["SUCCEEDED", "CANCELED"]) }, "the same attack goes on: the same task"] call AIC_T_check;
[_b get "id", []] call _fnc_op;
private _t2 = [_c, false, true] call AIC_fnc_playerTask;
[_id, _t2 isNotEqualTo _t1 && { (_t1 call _fnc_state) isEqualTo "CANCELED" }, format ["the attack goes elsewhere: cancelled (%1), a new one", _t1 call _fnc_state]] call AIC_T_check;
_b set ["owner", west];
_c set ["operation", createHashMap];
private _t3 = [_c, false, true] call AIC_fnc_playerTask;
[_id, _t3 isEqualTo "" && { (_t2 call _fnc_state) isEqualTo "SUCCEEDED" }, format ["the place is taken: done (%1)", _t2 call _fnc_state]] call AIC_T_check;
[_a get "id", []] call _fnc_op;
_t3 = [_c, false, true] call AIC_fnc_playerTask;
[_c, "playerTasks", false] call AIC_fnc_setSetting;
private _none = [_c, false, true] call AIC_fnc_playerTask;
[_id, _t3 isNotEqualTo "" && { _none isEqualTo "" } && { (_t3 call _fnc_state) isEqualTo "CANCELED" }, "switched off while he runs: cancelled, no new one"] call AIC_T_check;
[_c, "playerTasks", true] call AIC_fnc_setSetting;
private _t4 = [_c, false, true] call AIC_fnc_playerTask;
[west] call AIC_fnc_removeCommander;
[_id, _t4 isNotEqualTo "" && { (_t4 call _fnc_state) isEqualTo "CANCELED" }, "the commander goes: cancelled"] call AIC_T_check;

private _c2 = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _o = [_c2, [1500, 0] call AIC_T_at, "PtAlpha", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_o set ["owner", east];
_c2 set ["operation", createHashMapFromArray [["n", 1], ["main", _o get "id"], ["supports", []]]];
private _quiet = [_c2] call AIC_fnc_playerTask;
private _t5 = [_c2, false, true] call AIC_fnc_playerTask;
[_id, !(_t5 in [_t1, _t2, _t3, _t4]) && { !((_t5 call _fnc_state) in ["SUCCEEDED", "CANCELED"]) }, format ["the side's next commander: a task of its own (%1)", _t5]] call AIC_T_check;
[_id, allPlayers isNotEqualTo [] || { _quiet isEqualTo "" }, "no player on the side: no task"] call AIC_T_check;
[west] call AIC_fnc_removeCommander;
{ [_x] call BIS_fnc_deleteTask; } forEach [_t1, _t2, _t3, _t4, _t5];
