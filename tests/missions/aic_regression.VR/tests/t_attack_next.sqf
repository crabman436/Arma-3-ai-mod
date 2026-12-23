// a commander is told which place to attack next (AIC_fnc_attackNext, AIC_fnc_moduleAttackNext)
private _id = "WISH";
private _keptNotes = +(AIC_ns getOrDefault ["notes", []]);
AIC_ns set ["notes", []];
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["useRecon", false], ["aggression", 1]]] call AIC_T_cmd;
private _towns = [["WiNear", [1500, 0], 5], ["WiFar", [-3000, 3000], 1]] apply {
    _x params ["_name", "_at", "_prio"];
    private _o = [_c, _at call AIC_T_at, _name, 200, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o
};
_towns params ["_near", "_far"];
private _fnc_step = {
    { _x set ["owner", east]; _x set ["score", [50, 1] select _forEachIndex]; } forEach _towns;
    _c set ["stance", "OFFENSIVE"];
    _c deleteAt "operationPause";
    ([_c] call AIC_fnc_operationCycle) getOrDefault ["main", ""]
};
private _nid = _near get "id";
private _fid = _far get "id";
[_id, (call _fnc_step) isEqualTo _nid, "left to himself: the important town near by"] call AIC_T_check;
[_id, ([west, "WiFra"] call AIC_fnc_attackNext) isNotEqualTo "" && { ((AIC_ns get "notes") findIf { (_x find "WiFra") >= 0 && { (_x find "WiFar") >= 0 } }) >= 0 }, "a name no place has: refused and told"] call AIC_T_check;

private _why = [west, "wifar"] call AIC_fnc_attackNext;
// somebody has set out for the other one: that is carried through first
_c set ["assaults", createHashMapFromArray [[_nid, createHashMapFromArray [["state", "STAGE"], ["contactTime", -1]]]]];
[_id, _why isEqualTo "" && { (call _fnc_step) isEqualTo _nid }, format ["asked for the other town, an attack is under way: that first (%1)", _why]] call AIC_T_check;
_c set ["assaults", createHashMap];
[_id, (call _fnc_step) isEqualTo _fid && { (call _fnc_step) isEqualTo _fid }, "nobody under way: the town he was asked for, and it stays"] call AIC_T_check;
_far set ["owner", west];
_c set ["stance", "OFFENSIVE"];
[_c] call AIC_fnc_operationCycle;
[_id, !("wish" in _c) && { ([_c, "WiFar"] call AIC_fnc_attackNext) isEqualTo "it is his already" }, "it is his: the wish is done"] call AIC_T_check;

// Zeus: the module on the place
_far set ["owner", east];
private _logic = (createGroup [sideLogic, true]) createUnit ["Logic", _far get "pos", [], 0, "CAN_COLLIDE"];
[_logic, [], true] call AIC_fnc_moduleAttackNext;
sleep 0.5;
[_id, (_c getOrDefault ["wish", ""]) isEqualTo _fid && { isNull _logic }, "the module of Zeus asks for it and is gone"] call AIC_T_check;
[west, ""] call AIC_fnc_attackNext;
[_id, !("wish" in _c), "taken back"] call AIC_T_check;
AIC_ns set ["notes", _keptNotes];
[west] call AIC_fnc_removeCommander;
