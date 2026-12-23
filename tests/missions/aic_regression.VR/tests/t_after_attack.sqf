// what an attack leaves behind: nobody attacks a town that is ours by now, and beaten attackers
// regroup at the next place we hold, not at a home far behind
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AFTERATTACK";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _town = ["AaTown", [0, -3000], east] call _fnc_obj;
private _village = ["AaVillage", [900, -2400], west] call _fnc_obj;
private _hamlet = ["AaHamlet", [-1300, -2400], west] call _fnc_obj;
private _far = ["AaFar", [0, 3000], west] call _fnc_obj;
private _tid = _town get "id";
private _fnc_squad = { params ["_at", "_n"]; [west, _at call AIC_T_at, _n] call AIC_T_squad };
private _fromFar = [[0, -2400], 6] call _fnc_squad;
private _fromHamlet = [[-100, -2400], 6] call _fnc_squad;
private _late = [[0, -2550], 8] call _fnc_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{ (_x select 0) call _fnc_rec set ["home", (_x select 1) get "id"]; } forEach [[_fromFar, _far], [_fromHamlet, _hamlet], [_late, _far]];
private _pos = _town get "pos";

// --- the assault is called off ------------------------------------------------------------
{ [_c, _x, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder } forEach [_fromFar, _fromHamlet];
private _assaults = _c getOrDefault ["assaults", createHashMap];
[_id, _tid in _assaults && { ((_fromFar call _fnc_rec) get "task") == "ATTACK" }, "setup: two squads attack the town"] call AIC_T_check;
if (_tid in _assaults) then { (_assaults get _tid) set ["callOff", true]; };
[_c] call AIC_fnc_assaultCycle;
private _to = [_fromFar, _fromHamlet] apply { private _r = _x call _fnc_rec; [_r get "task", _r get "objective"] };
[_id, (_to select 0) isEqualTo ["DEFEND", _village get "id"], format ["the squad whose home is 5.4 km away regroups in the village 900 m away (%1)", _to select 0]] call AIC_T_check;
[_id, (_to select 1) isEqualTo ["DEFEND", _hamlet get "id"], format ["the one whose home is 1.2 km away goes home (%1)", _to select 1]] call AIC_T_check;

// --- the town is ours ---------------------------------------------------------------------
// a squad 450 m out, still on its way to attack it, stays whole
[_c, _late, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder;
private _r = _late call _fnc_rec;
{ _r deleteAt _x } forEach ["staged", "stagePos", "overwatch", "overwatchPos", "lastSplit"];
private _task = _r get "task";
_c set ["assaults", createHashMap];
_town set ["owner", west];
[_c] call AIC_fnc_monitorOrders;
[_id, _task == "ATTACK" && { count (units _late) == 8 }, format ["a squad near a town that is ours by now is not split for the attack (%1, %2 of 8 men together)", _task, count (units _late)]] call AIC_T_check;
// a ride that arrives after the capture: AIC_fnc_transportCycle gives the order the squad set out with
private _ok = [_c, _fromFar, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder;
_r = _fromFar call _fnc_rec;
[_id, _ok && { (_r get "task") == "DEFEND" } && { (_r get "objective") == _tid }, format ["an attack on it becomes its defence (%1)", _r get "task"]] call AIC_T_check;
[_id, !(_tid in (_c getOrDefault ["assaults", createHashMap])), "and no assault is planned"] call AIC_T_check;
// being fought over again: nobody's
_town set ["prevOwner", west];
_town set ["owner", sideUnknown];
[_c, _fromHamlet, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder;
[_id, ((_fromHamlet call _fnc_rec) get "task") == "ATTACK", "one that is being fought over can be attacked"] call AIC_T_check;
