// a town of ours that is being fought over (contested: no owner, so no entry in the garrisons) keeps
// its garrison and its vehicles: another place that is short of men gets them from a quiet one
#include "\z\aic\addons\main\script_component.hpp"

private _id = "CONTESTED";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["garrisonMovesPerCycle", 1], ["useAir", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["transportSearchRadius", 4000]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_garrison"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", west];
    _o set ["garrison", _garrison];
    _o
};
private _fought = ["CoFought", [0, 0], 4] call _fnc_obj;
private _quiet = ["CoQuiet", [-2000, 0], 4] call _fnc_obj;
private _short = ["CoShort", [1000, 1500], 30] call _fnc_obj;
private _fnc_squad = { params ["_at", "_dir"]; [west, (_at call AIC_T_at) getPos [40, _dir], 8] call AIC_T_squad };
private _inFought = [[0, 0], 0] call _fnc_squad;
private _inQuiet = [[[-2000, 0], 0] call _fnc_squad, [[-2000, 0], 120] call _fnc_squad];
private _car = (["B_MRAP_01_hmg_F", ([0, 0] call AIC_T_at) getPos [40, 180]] call AIC_T_veh) select 1;
private _walkers = [west, ([0, 0] call AIC_T_at) getPos [60, 270], 2] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    _x params ["_groups", "_o"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _o get "id"], ["taskPos", _o get "pos"], ["home", _o get "id"], ["taskTime", time - 1000]];
        _r deleteAt "outpost";
        _r deleteAt "homeTime";
    } forEach _groups;
} forEach [[[_inFought, _car, _walkers], _fought], [_inQuiet, _quiet]];

// the enemy is in the town (AIC_fnc_updateObjectives)
_fought set ["prevOwner", west];
_fought set ["owner", sideUnknown];
[_c] call AIC_fnc_garrisonStatus;
[_id, !((_fought get "id") in (_c get "garrisons")) && { !([_c, _inFought] call AIC_fnc_canLeaveGarrison) }, "nobody may leave a town of ours that is being fought over"] call AIC_T_check;
private _far = [0, 3000] call AIC_T_at;
private _ride = [_c, _walkers, _far] call AIC_fnc_findTransport;
[_id, isNull _ride, format ["nor does it lend a vehicle (%1)", groupId _ride]] call AIC_T_check;

// the other place has been short of men for a while
_short set ["deficitCycles", 10];
private _n = [_c] call AIC_fnc_garrisonCycle;
private _to = _short get "id";
private _sent = _inQuiet select { ((_x call _fnc_rec) getOrDefault ["home", ""]) == _to };
private _stays = (_inFought call _fnc_rec) getOrDefault ["home", ""];
[_id, _stays == (_fought get "id") && { ((_inFought call _fnc_rec) get "objective") == _stays }, format ["its squad stays (home '%1')", _stays]] call AIC_T_check;
[_id, count _sent == 1, format ["the place that is short of men gets a squad from the quiet town (%1 of 2)", count _sent]] call AIC_T_check;

// lost for good: they are free to go
_fought set ["owner", east];
[_c] call AIC_fnc_garrisonStatus;
[_id, [_c, _inFought] call AIC_fnc_canLeaveGarrison, "once the town is lost they may go"] call AIC_T_check;
