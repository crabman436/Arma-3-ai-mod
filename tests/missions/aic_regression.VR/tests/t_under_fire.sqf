// A squad that is shot at from far away notices it before anybody is hit: bullets that pass close by
// (unit handler "Suppressed", AIC_fnc_attachGroupEHs) stamp "lastPassed". A mere sighting does not, nor
// do the bullets of its own side. "lastHit" stays what it was: one stray bullet starts no assault.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "UNDERFIRE";
private _c = [west, [["jevEnabled", false], ["useHeadlessClients", false], ["manageGarrisons", false], ["dynamicSimulation", false]]] call AIC_T_cmd;
private _far = 250; // m: "FiredNear" ends at 69 m
// three squads far apart: shot at by the enemy, only seen by him, shot past by its own side
private _own = [[-1500, 0], [0, 0], [1500, 0]] apply { [west, _x call AIC_T_at, 3] call AIC_T_squad };
private _shooters = [[east, [-1500, _far]], [east, [0, _far]], [west, [1500, _far]]] apply {
    _x params ["_side", "_at"];
    [_side, _at call AIC_T_at, 2] call AIC_T_squad
};
{
    // nobody is hurt and nobody of the squads fires or walks about
    { _x allowDamage false; } forEach (units _x);
    _x setBehaviourStrong "CARELESS"; _x setCombatMode "BLUE";
    { _x disableAI "ALL"; _x setUnitPos "UP"; } forEach (units _x);
} forEach _own;
{
    { _x allowDamage false; _x disableAI "PATH"; _x setUnitPos "MIDDLE"; } forEach (units _x);
    _x setCombatMode (["YELLOW", "BLUE", "YELLOW"] select _forEachIndex);
} forEach _shooters;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_hit = { params ["_i"]; ((_gd get (hashValue (_own select _i))) getOrDefault ["lastPassed", -1e6]) };
[_id, ([0, 1, 2] findIf { ([_x] call _fnc_hit) > 0 }) < 0, "nobody is shot at at first"] call AIC_T_check;

private _t0 = time;
private _hits = 0;
{ { _x setVariable ["probeHits", 0]; _x addEventHandler ["Hit", { params ["_u"]; _u setVariable ["probeHits", (_u getVariable "probeHits") + 1]; }]; } forEach (units _x); } forEach _own;
private _shots = [0, 0, 0];
{ private _i = _forEachIndex; { _x setVariable ["probeI", [_shots, _i]]; _x addEventHandler ["FiredMan", { params ["_u"]; (_u getVariable "probeI") params ["_s", "_i"]; _s set [_i, (_s select _i) + 1]; }]; } forEach (units _x); } forEach _shooters;
waitUntil {
    {
        private _i = _forEachIndex;
        { _x reveal [(units (_own select _i)) select 0, 4]; } forEach (units _x);
        // past the squad's heads: a burst every few seconds
        if (_i != 1) then { (units _x) doSuppressiveFire ((getPosASL ((units (_own select _i)) select 0)) vectorAdd [0, 0, 1.2]); };
    } forEach _shooters;
    sleep 4;
    (([0] call _fnc_hit) > _t0 && { (_shots select 2) > 10 }) || { time - _t0 > 90 }
};
_hits = 0;
{ _hits = _hits + (_x getVariable "probeHits"); } forEach (units (_own select 0));
[_id, ([0] call _fnc_hit) > _t0, format ["shot at from %1 m: noticed (%2 shots, %3 'Hit' events)", _far, _shots select 0, _hits]] call AIC_T_check;
[_id, ([1] call _fnc_hit) < _t0, "only in the enemy's sight: not shot at"] call AIC_T_check;
[_id, (_shots select 2) > 10 && { ([2] call _fnc_hit) < _t0 }, format ["its own side shoots past it: not shot at (%1 shots)", _shots select 2]] call AIC_T_check;
private _rec = _gd get (hashValue (_own select 0));
[_id, _hits > 0 || { (_rec getOrDefault ["lastHit", -1e6]) < _t0 }, format ["bullets that hit nobody are no 'lastHit' (%1 'Hit' events)", _hits]] call AIC_T_check;
// a scout who is shot at from far away falls back
private _obj = [_c, getPosATL leader (_shooters select 0), "Scouted", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _spot = getPosATL leader (_own select 0);
{ _rec set _x } forEach [
    ["task", "RECON"], ["objective", _obj get "id"], ["taskPos", _obj get "pos"], ["taskTime", time], ["reconPos", _spot], ["reconStart", _t0],
    ["reconArrive", time], ["lastPos", _spot], ["lastMoveTime", time], ["lastHit", -1e6]
];
private _passed = _rec get "lastPassed";
_rec set ["lastPassed", -1e6];
[_c] call AIC_fnc_monitorOrders;
private _stays = (_rec get "task") isEqualTo "RECON";
_rec set ["lastPassed", _passed];
[_c] call AIC_fnc_monitorOrders;
[_id, _stays && { (_rec get "task") isNotEqualTo "RECON" }, format ["a scout shot at from %1 m ends his job (%2)", _far, _rec get "task"]] call AIC_T_check;
{ { deleteVehicle _x } forEach (units _x) } forEach (_own + _shooters);
[west] call AIC_fnc_removeCommander;
sleep 1;
