// a quiet village whose squads are all stored (AIC_fnc_cacheGroup: only their leaders stand there)
// still lays ambushes and sends out lookouts, with the engineer of a stored squad, and the men who come
// back find their squad again although it has been parked and stored meanwhile (AIC_fnc_teamCycle)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "STOREDTOWN";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
private _pos = [];
private _from = [];
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    if ((_p distance2D _af) < 1200) then { continue };
    private _f = _p getPos [3000, _af getDir _p];
    if (!surfaceIsWater _f && { ([_p, 200, _f] call AIC_fnc_wayIn) isNotEqualTo [] }) exitWith { _pos = _p; _from = _f };
} forEach (nearestLocations [_af, ["NameVillage", "NameCity"], 6000]);
if (_pos isEqualTo []) exitWith { [_id, "no village with a road into it near the airfield"] call AIC_T_skip };

private _c = [west, [["ambushes", true], ["layMines", true], ["lookouts", true], ["cacheDistance", 600], ["jevEnabled", false], ["useTransport", false], ["useHeadlessClients", false], ["replanOnContact", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _obj = [_c, _pos, "Village", 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
private _theirs = [_c, _from, "Their place", 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_theirs set ["owner", east];
private _squads = [];
for "_i" from 0 to 2 do { _squads pushBack ([west, _pos getPos [20 + 20 * _i, 120 * _i], [10, 9, 8] select _i] call AIC_T_squad) };
{ { _x setUnitTrait ["engineer", false]; _x setUnitTrait ["explosiveSpecialist", false] } forEach units _x } forEach _squads;
((units (_squads select 0)) select 4) setUnitTrait ["engineer", true];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ (_x call _fnc_rec) set ["home", _objId]; [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder } forEach _squads;
sleep 1;
// parked and stored, as the cycles do it after a few quiet minutes
private _fnc_store = {
    {
        [_c, _x, true] call AIC_fnc_setGroupSim;
        private _r = _x call _fnc_rec;
        _r set ["garrisonDone", true];
        _r set ["cacheSeen", time - 1000];
    } forEach _this;
    [_c] call AIC_fnc_cacheCycle;
    sleep 0.5;
    (_this findIf { count units _x != 1 || { ((_x call _fnc_rec) getOrDefault ["cache", []]) isEqualTo [] } }) < 0
};

// --- an ambush -------------------------------------------------------------------------------------------
private _ok = _squads call _fnc_store;
[_id, _ok, "setup: the three squads of the village are stored"] call AIC_T_check;
[_c] call AIC_fnc_ambushCycle;
sleep 1;
private _team = ((_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_objId, createHashMap]) getOrDefault ["group", grpNull];
private _engineers = { _x getUnitTrait "engineer" } count units _team;
[_id, count units _team == 5 && { _engineers == 1 } && { ((_team call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "AMBUSH" },
    format ["half of the smallest squad goes to lie in wait, with the engineer of another one (%1 men, engineers %2)", count units _team, _engineers]] call AIC_T_check;

// --- lookouts --------------------------------------------------------------------------------------------
_ok = (_squads select [0, 2]) call _fnc_store;
[_c] call AIC_fnc_lookoutCycle;
sleep 1;
private _look = (_c getOrDefault ["lookouts", createHashMap]) getOrDefault [_objId, grpNull];
if (isNull _look && { "lookoutAt" in _obj }) then {
    [_id, "no ground for lookouts outside this village"] call AIC_T_skip;
} else {
    [_id, _ok && { count units _look == 3 } && { ((_look call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "LOOKOUT" },
        format ["three men of a stored squad go out as lookouts (stored %1, %2 men)", _ok, count units _look]] call AIC_T_check;
};

// --- home again --------------------------------------------------------------------------------------------
private _fnc_cycle = {
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_monitorOrders;
    [_c] call AIC_fnc_teamCycle;
    [_c] call AIC_fnc_dynSimCycle;
    [_c] call AIC_fnc_cacheCycle;
};
call _fnc_cycle;
private _out = [_team, _look] select { !isNull _x };
{ [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder } forEach _out;
// (the bigger half takes the other one in)
private _fnc_men = {
    (_squads + _out) apply { ({ alive _x } count units _x) + count ((_x call _fnc_rec) getOrDefault ["cache", []]) }
};
private _t = time;
private _parked = false;
private _stored = false;
private _men = [];
waitUntil {
    sleep 5;
    call _fnc_cycle;
    if ((_squads findIf { dynamicSimulationEnabled _x }) >= 0) then { _parked = true };
    if ((_squads findIf { ((_x call _fnc_rec) getOrDefault ["cache", []]) isNotEqualTo [] }) >= 0) then { _stored = true };
    sleep 0.5;
    _men = (call _fnc_men) select { _x > 0 };
    count _men <= 3 || { time - _t > 700 }
};
private _sum = 0;
{ _sum = _sum + _x } forEach _men;
[_id, _out isNotEqualTo [] && { count _men == 3 } && { _sum == 27 },
    format ["the %1 teams that were out are back in their squads after %2 s (men %3 of 27; meanwhile squads were parked %4, stored %5)", count _out, round (time - _t), _men, _parked, _stored]] call AIC_T_check;
