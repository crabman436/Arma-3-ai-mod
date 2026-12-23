// a planned withdrawal (AIC_fnc_frontPostures, setting "plannedWithdrawal"): an army on the
// defensive leaves an outlying village before a much stronger enemy is there, a rear guard stays
// and follows; not while it attacks, never from a base
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WITHDRAWAL";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 0], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false],
    ["plannedWithdrawal", true]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", ["_isBase", false]];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", west];
    if (_isBase) then { _o set ["isBase", true]; };
    _o
};
private _village = ["WdVillage", [1500, 0]] call _fnc_obj;
private _rear = ["WdRear", [-900, 0]] call _fnc_obj;
private _base = ["WdBase", [1500, 3500], true] call _fnc_obj;
private _fnc_squad = { params ["_at", "_n"]; [west, _at call AIC_T_at, _n] call AIC_T_squad };
private _strong = [[1500, 40], 10] call _fnc_squad;
private _others = [[[1460, -40], 6] call _fnc_squad, [[1540, -40], 6] call _fnc_squad];
private _inVillage = [_strong] + _others;
private _inBase = [[[1500, 3500], 8] call _fnc_squad];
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
        _r set ["task", "DEFEND"]; _r set ["objective", _o get "id"]; _r set ["taskPos", _o get "pos"]; _r set ["home", _o get "id"]; _r set ["taskTime", time - 1000];
    } forEach _groups;
} forEach [[_inVillage, _village], [_inBase, _base]];
private _power = 0;
{ _power = _power + ((_x call _fnc_rec) getOrDefault ["power", 0]); } forEach _inVillage;
private _fnc_enemies = {
    params ["_list"];
    _c set ["knownEnemies", _list apply { _x params ["_at", "_p"]; createHashMapFromArray [["pos", _at call AIC_T_at], ["power", _p], ["lastSeen", time], ["type", "INF"]] }];
};
// four times as strong 2 km off, and a crowd on its way to the base
private _fnc_coming = { [[[[3500, 0], _power * 4], [[3500, 3500], 300]]] call _fnc_enemies };
private _fnc_tasks = { _this apply { private _r = _x call _fnc_rec; [_r getOrDefault ["task", ""], _r getOrDefault ["objective", ""]] } };

// --- attacking: nobody leaves ----------------------------------------------------------------
_c set ["stance", "OFFENSIVE"];
call _fnc_coming;
_village set ["leaveSince", time - 200];
[_id, ([_c] call AIC_fnc_frontPostures) == 0 && { (_village getOrDefault ["posture", ""]) isEqualTo "" }, "an army that attacks gives nothing up"] call AIC_T_check;

// --- a strong garrison in its own town is not on its way -----------------------------------------
_c set ["stance", "DEFENSIVE"];
private _theirs = ["WdTheirs", [3500, 0]] call _fnc_obj;
_theirs set ["owner", east];
_village set ["leaveSince", time - 200];
call _fnc_coming;
[_id, ([_c] call AIC_fnc_frontPostures) == 0 && { !("leaveSince" in _village) }, "4 to 1, but in a town they hold: nobody leaves"] call AIC_T_check;
// (once it is not theirs any more, the same men count)
_theirs set ["owner", sideUnknown];

// --- on the defensive ------------------------------------------------------------------------
_village deleteAt "leaveSince";
[_id, ([_c] call AIC_fnc_frontPostures) == 0, "not at the first sight of them"] call AIC_T_check;
_village set ["leaveSince", time - 200];
_base set ["leaveSince", time - 200];
[[[[3500, 0], _power * 1.5]]] call _fnc_enemies;
[_id, ([_c] call AIC_fnc_frontPostures) == 0 && { !("leaveSince" in _village) }, "1.5 to 1: they stay"] call AIC_T_check;
_village set ["leaveSince", time - 200];
_base set ["leaveSince", time - 200];
call _fnc_coming;
private _from = _inVillage apply { getPosATL leader _x };
private _n = [_c] call AIC_fnc_frontPostures;
private _to = _others call _fnc_tasks;
private _guard = _strong call _fnc_rec;
private _goal = (_guard getOrDefault ["cover", [0, "", ""]]) select 2;
[_id, _n == 2 && { (_village getOrDefault ["posture", ""]) isEqualTo "GIVE" } && { (_to findIf { _x isNotEqualTo ["DEFEND", _goal] }) < 0 } && { _goal in [_rear get "id", AIC_BASE_ID] },
    format ["4 to 1, 2 km off: %1 squads leave in time for '%2'", _n, _goal]] call AIC_T_check;
[_id, (_guard get "task") isEqualTo "COVER", format ["the strongest squad is the rear guard (%1)", _guard get "task"]] call AIC_T_check;
[_id, ((_inBase call _fnc_tasks) select 0) isEqualTo ["DEFEND", _base get "id"], "a base is never given up"] call AIC_T_check;
[_id, !([_c, _strong, "DEFEND", _base get "pos", _base get "id"] call AIC_fnc_issueOrder) && { !(_strong in (([_c] call AIC_fnc_availableGroups) apply { _x param [0, grpNull] })) }, "nobody gives the rear guard another job"] call AIC_T_check;

private _t0 = time;
waitUntil { sleep 5; time - _t0 > 180 || { ({ ((leader (_inVillage select (_x))) distance2D (_from select _x)) > 200 } count [1, 2]) == 2 } };
private _gone = [1, 2] apply { round ((leader (_inVillage select _x)) distance2D (_from select _x)) };
[_id, selectMin _gone > 200 && { ((leader _strong) distance2D (_from select 0)) < 80 }, format ["after %1 s they are %2 m away, the rear guard %3 m", round (time - _t0), _gone, round ((leader _strong) distance2D (_from select 0))]] call AIC_T_check;

// --- the enemy arrives: the rear guard follows -----------------------------------------------
call _fnc_coming;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_frontPostures;
[_id, ((_strong call _fnc_rec) get "task") isEqualTo "COVER", "nobody near yet: the rear guard stays"] call AIC_T_check;
[[[[1900, 0], _power * 4]]] call _fnc_enemies;
[_c] call AIC_fnc_frontPostures;
[_id, (([_strong] call _fnc_tasks) select 0) isEqualTo ["DEFEND", _goal] && { !("cover" in (_strong call _fnc_rec)) }, "they are there: the rear guard follows"] call AIC_T_check;
_t0 = time;
waitUntil { sleep 5; time - _t0 > 120 || { ((leader _strong) distance2D (_from select 0)) > 150 } };
[_id, ((leader _strong) distance2D (_from select 0)) > 150, format ["and is %1 m away after %2 s", round ((leader _strong) distance2D (_from select 0)), round (time - _t0)]] call AIC_T_check;

// --- off -------------------------------------------------------------------------------------
_village deleteAt "givenUntil";
(_c get "settings") set ["plannedWithdrawal", false];
{ private _r = _x call _fnc_rec; _r set ["task", "DEFEND"]; _r set ["objective", _village get "id"]; } forEach _inVillage;
_village set ["leaveSince", time - 200];
call _fnc_coming;
[_id, ([_c] call AIC_fnc_frontPostures) == 0, "setting off: they wait for him"] call AIC_T_check;
