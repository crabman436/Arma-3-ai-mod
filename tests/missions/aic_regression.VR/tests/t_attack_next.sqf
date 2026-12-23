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

_far set ["owner", independent];
private _friend = west getFriend independent;
west setFriend [independent, 1];
[_id, ([west, "WiFar"] call AIC_fnc_attackNext) isEqualTo "a friendly side holds it" && { !("wish" in _c) }, "a friend holds it: refused"] call AIC_T_check;
west setFriend [independent, _friend];
_far set ["owner", east];

private _why = [west, "wifar"] call AIC_fnc_attackNext;
// a squad is on its way to the other one, without a staged assault
private _squad = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
private _rec = (_c get "groupData") get (hashValue _squad);
_rec set ["task", "ATTACK"];
_rec set ["objective", _nid];
[_id, (call _fnc_step) isEqualTo _nid, "a squad is on its way to the first one: that first"] call AIC_T_check;
_rec set ["task", "IDLE"];
_rec set ["objective", ""];
// somebody has set out for the other one: that is carried through first
_c set ["assaults", createHashMapFromArray [[_nid, createHashMapFromArray [["state", "STAGE"], ["contactTime", -1]]]]];
[_id, _why isEqualTo "" && { (call _fnc_step) isEqualTo _nid }, format ["asked for the other town, an attack is under way: that first (%1)", _why]] call AIC_T_check;
_c set ["assaults", createHashMap];
// that one is beaten: he draws breath as always, wish or not
_near set ["failedUntil", time + 600];
[_id, (call _fnc_step) isEqualTo "" && { (_c getOrDefault ["operationPause", 0]) > time + 30 }, format ["the main attack has failed: the pause stays (%1 s)", round ((_c getOrDefault ["operationPause", 0]) - time)]] call AIC_T_check;
_near deleteAt "failedUntil";
[west, ""] call AIC_fnc_attackNext;
[_id, (call _fnc_step) isEqualTo _nid, "setup: the important town again, without a wish"] call AIC_T_check;
[west, "WiFar"] call AIC_fnc_attackNext;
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
{ deleteVehicle _x; } forEach (units _squad);
[west] call AIC_fnc_removeCommander;
