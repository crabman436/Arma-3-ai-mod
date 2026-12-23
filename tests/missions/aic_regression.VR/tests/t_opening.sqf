// the opening: the first cycle of a live commander gives its plan at once
// (no "orderDelay"), and between two cycles an order goes out when it is due,
// not when the next cycle starts (AIC_fnc_commanderLoop)
private _id = "OPENING";
private _aPos = [-1500, 0] call AIC_T_at;
private _bPos = [500, 0] call AIC_T_at;
{
    _x params ["_name", "_pos"];
    private _m = createMarker [_name, _pos];
    _m setMarkerShape "ELLIPSE";
    _m setMarkerSize [200, 200];
} forEach [["aic_base_west", _aPos], ["aic_obj_opening_p3", _bPos]];
private _squads = [];
for "_i" from 0 to 7 do { _squads pushBack ([west, _aPos vectorAdd [(_i % 4) * 30 - 45, floor (_i / 4) * 40 - 20, 0], 8] call AIC_T_squad); };
private _e = [east, _bPos, 4] call AIC_T_squad;
{ _x disableAI "MOVE"; } forEach units _e;

private _c = [west, createHashMapFromArray [
    ["autoObjectives", false], ["loopInterval", 120], ["replanOnContact", false], ["useRecon", false],
    ["useTransport", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 1]
]] call AIC_fnc_createCommander;
private _t0 = time;
waitUntil { sleep 0.1; (_c getOrDefault ["lastPlanTime", -1]) > 0 || { time - _t0 > 20 } };
private _dt = time - _t0;
sleep 0.5;
private _gd = _c get "groupData";
private _tasks = _squads apply { (_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", "none"] };
private _waiting = { count _x >= 5 } count (_c getOrDefault ["orderQueue", []]);
[_id, "ATTACK" in _tasks && { _waiting == 0 }, format ["%1 s after its start the attack has its orders, %2 wait (%3)", _dt toFixed 1, _waiting, _tasks]] call AIC_T_check;
[_id, !("opening" in _c), "the opening ends with the first cycle"] call AIC_T_check;

// a plan entry that falls due 4 s from now, the next cycle is 100 s away
private _g = _squads select ((_tasks findIf { _x isNotEqualTo "ATTACK" }) max 0);
private _rec = _gd get hashValue _g;
private _to = _aPos vectorAdd [0, 400, 0];
_c set ["plan", [createHashMapFromArray [["group", _g], ["task", "REINFORCE"], ["pos", _to], ["objective", ""]]]];
private _due = time + 4;
_c set ["orderQueue", [[_due, _g, "REINFORCE", _to, "", false, _rec getOrDefault ["taskTime", -1], time]]];
_c deleteAt "orderQueueIndex";
private _plan = _c get "lastPlanTime";
sleep 3;
[_id, (_rec get "task") isNotEqualTo "REINFORCE", format ["before it is due the group keeps its task (%1)", _rec get "task"]] call AIC_T_check;
_t0 = time;
waitUntil { sleep 0.1; (_rec get "task") isEqualTo "REINFORCE" || { time - _t0 > 15 } };
[_id, (_rec get "task") isEqualTo "REINFORCE" && { (_c get "lastPlanTime") == _plan },
    format ["the order goes out %1 s after it is due, without a new cycle (%2)", (time - _due) toFixed 1, _rec get "task"]] call AIC_T_check;

// a new group with the hash of a deleted one, whose record is still there
private _new = [west, _aPos getPos [120, 180], 4] call AIC_T_squad;
_gd set [hashValue _new, createHashMapFromArray [["group", grpNull], ["removed", true], ["task", "DEFEND"]]];
private _reg = [_c] call AIC_fnc_registerGroups;
private _nr = _gd getOrDefault [hashValue _new, createHashMap];
[_id, _new in _reg && { (_nr getOrDefault ["group", grpNull]) isEqualTo _new } && { !(_nr getOrDefault ["removed", false]) },
    format ["a new group is under command at once, whatever stands under its hash (%1, task %2)", _new in _reg, _nr getOrDefault ["task", "none"]]] call AIC_T_check;
[west] call AIC_fnc_removeCommander;
