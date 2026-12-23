// the field "Orders" of a group in the editor: what its expression sets, and that the
// commander keeps to it
private _id = "ROLE";
private _cfg = configFile >> "Cfg3DEN" >> "Group" >> "AttributeCategories" >> "AIC_Group" >> "Attributes" >> "AIC_groupRole";
private _set = compile getText (_cfg >> "expression");
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _groups = [0, 1, 2] apply { [west, [100 * _x, 100] call AIC_T_at, 3] call AIC_T_squad };
{ private _value = _forEachIndex; _x call _set; } forEach _groups;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
private _mine = _c get "groups";
[_id, isClass _cfg && { getText (_cfg >> "control") isEqualTo "Combo" } && { count ("true" configClasses (_cfg >> "Values")) == 3 }, "the field is there, with three choices"] call AIC_T_check;
[_id, (_groups select 0) in _mine && { isNil { (_groups select 0) getVariable "AIC_hold" } } && { isNil { (_groups select 0) getVariable "AIC_exclude" } }, "under command: nothing is set, he has it"] call AIC_T_check;
[_id, (_groups select 1) in _mine && { !([_c, _groups select 1] call AIC_fnc_canLeaveGarrison) }, "holds here: he has it, and it does not leave"] call AIC_T_check;
[_id, !((_groups select 2) in _mine), "left alone: he does not have it"] call AIC_T_check;
{ { deleteVehicle _x; } forEach (units _x); } forEach _groups;
[west] call AIC_fnc_removeCommander;
