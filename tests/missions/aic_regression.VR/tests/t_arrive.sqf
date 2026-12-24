// men sent to garrison positions stay there from the moment they arrive, also when no
// commander cycle looks for a minute (AIC_fnc_postWatch), and go back to them after a fight
#include "\z\aic\addons\main\script_component.hpp"

private _id = "ARRIVE";
private _pos = [-3500, 0] call AIC_T_at;
private _houses = [[0, 45], [90, 45], [180, 45]] apply { "Land_i_House_Big_02_V1_F" createVehicle (_pos getPos [_x select 1, _x select 0]) };
private _group = [west, _pos getPos [160, 200], 8] call AIC_T_squad;
sleep 2;
private _c = [west, [["useTransport", false], ["fortifyObjectives", false], ["manageDynSim", false], ["cacheDistance", 0]]] call AIC_T_cmd;
private _obj = [_c, _pos, "Farm", 100, 1, "TOWN", true, 0] call AIC_fnc_addObjective;
_obj set ["owner", west];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") get (hashValue _group);
[_c, _group, "DEFEND", _pos, _obj get "id", true] call AIC_fnc_issueOrder;

private _fnc_cycle = { [_group, _rec, _pos, 100, [], false] call AIC_fnc_monitorGarrison };
private _fnc_off = { params ["_u", "_p"]; (ASLToAGL getPosASL _u) distance _p };
call _fnc_cycle;
private _posts = (units _group) apply { [_x, _x getVariable ["AIC_garrisonPos", []]] };
[_id, (_posts findIf { (_x select 1) isEqualTo [] }) < 0, "everybody has a position"] call AIC_T_check;

// 100 s without a cycle: long enough to get there and to walk off again
sleep 100;
// (a leader without a building keeps his HOLD waypoint; who could not get up to his position
// has another one by now)
private _fnc_own = { (_posts apply { [_x select 0, (_x select 0) getVariable ["AIC_garrisonPos", _x select 1]] }) select { (_x select 0) isNotEqualTo leader _group || { ((_x select 0) getVariable ["AIC_buildingPos", []]) isNotEqualTo [] } } };
private _own = call _fnc_own;
private _first = _own select { ((_x select 0) getVariable ["AIC_garrisonMoves", 0]) == 0 };
private _there = { (_x call _fnc_off) < 3 } count _first;
// (at least three: were it nearly everybody who gives his up, this would say nothing)
[_id, count _first >= 3 && { _there >= (count _first) - 1 }, format ["%1 of %2 men who kept their first position stand at it without anybody looking (off: %3)", _there, count _first, _first apply { round (_x call _fnc_off) }]] call AIC_T_check;
// (who had to give one up, AIC_fnc_nextPost, stood below it for 12 to 20 s first and has a second way to
// go: up to a minute more, still without a cycle)
private _t = time;
waitUntil { _own = call _fnc_own; ({ (_x call _fnc_off) < 3 } count _own) >= (count _own) - 1 || { sleep 3; time - _t > 60 } };
private _at = _own select { (_x call _fnc_off) < 3 };
// (who finds no other one either has the place where he stands as his position: one at most)
private _lost = _own select { ((_x select 0) getVariable ["AIC_garrisonMoves", 0]) > 0 && { ((_x select 0) getVariable ["AIC_buildingPos", []]) isEqualTo [] } };
[_id, count _at >= (count _own) - 1 && { count _lost <= 1 }, format ["%1 of %2 men stand at their positions without anybody looking, %3 s later (off: %4, positions given up: %5, without one in the end: %6)",
    count _at, count _own, round (time - _t), _own apply { round (_x call _fnc_off) }, _own apply { (_x select 0) getVariable ["AIC_garrisonMoves", 0] }, count _lost]] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|INFO|%2 of them within 1.2 m of it", _id, { (_x call _fnc_off) < 1.25 } count _own];
call _fnc_cycle;
private _settled = _own select { ((_x select 0) getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] };
[_id, count _settled >= count _at, format ["the next cycle settles them (%1)", count _settled]] call AIC_T_check;
_t = time;
waitUntil { sleep 5; (call _fnc_cycle) || { time - _t > 150 } };
[_id, (_rec get "garrisonDone") isEqualTo true, format ["done after %1 s more", round (time - _t)]] call AIC_T_check;
sleep 4; // (it looks every 3 s at most)
[_id, isNil { _group getVariable "AIC_postWatch" }, "the watcher has ended"] call AIC_T_check;
_settled = _own apply { [_x select 0, (_x select 0) getVariable ["AIC_garrisonSpot", []]] } select { (_x select 1) isNotEqualTo [] };

// ---------------------------------------------------------------- after a fight
private _away = (_settled select { (_x select 0) isNotEqualTo leader _group }) select [0, 3];
[_group, true] call AIC_fnc_garrisonPath;
{ (_x select 0) setPosATL (_pos getPos [12, 100 * _forEachIndex]); } forEach _away;
_rec set ["lastEngaged", time];
sleep 1;
private _still = call _fnc_cycle;
[_id, _still && { (_away findIf { ((_x select 0) getVariable ["AIC_garrisonPos", []]) isNotEqualTo [] }) < 0 }, "just after a fight nobody is sent back yet"] call AIC_T_check;
waitUntil { sleep 1; time > AIC_PATH_CALM + 5 };
_rec set ["lastEngaged", time - AIC_PATH_CALM - 1];
[_id, !(call _fnc_cycle) && { (_away findIf { ((_x select 0) getVariable ["AIC_garrisonPos", []]) isNotEqualTo (_x select 1) }) < 0 }, format ["calm again: %1 men who left their positions go back to them", count _away]] call AIC_T_check;
// however old the order is, nobody is frozen on the way back (but not waited for without end either)
private _settings = _c get "settings";
private _times = [_rec get "taskTime", _rec get "garrisonTime"];
_settings set ["manageDynSim", true];
_rec set ["taskTime", time - 2000];
[_c] call AIC_fnc_dynSimCycle;
private _awake = !dynamicSimulationEnabled _group;
_rec set ["garrisonTime", time - 2000];
[_c] call AIC_fnc_dynSimCycle;
[_id, _awake && { dynamicSimulationEnabled _group }, format ["on their way back the squad stays awake (%1), long after that it is parked (%2)", _awake, dynamicSimulationEnabled _group]] call AIC_T_check;
[_c, _group, false] call AIC_fnc_setGroupSim;
_settings set ["manageDynSim", false];
_rec set ["taskTime", _times select 0];
_rec set ["garrisonTime", _times select 1];
sleep 60;
private _back = _away select { (_x call _fnc_off) < 3 };
[_id, count _back >= (count _away) - 1, format ["%1 of %2 are back after a minute (off: %3)", count _back, count _away, _away apply { round (_x call _fnc_off) }]] call AIC_T_check;

// ---------------------------------------------------------------- a position nobody gets to
private _house = _houses select 0;
private _climber = ((units _group) select { _x isNotEqualTo leader _group }) select 0;
private _roof = (getPosATL _house) vectorAdd [0, 0, 20];
diag_log text format ["AIC_TEST|ARRIVE|INFO|heights nobody got to so far: %1; the men stand %2 m up", AIC_ns getOrDefault ["postReach", createHashMap], (units _group) apply { ((getPosATL _x) select 2) toFixed 1 }];
AIC_ns deleteAt "postReach";
[[_climber], "doFollow", leader _group] call AIC_fnc_do;
_climber setPosATL (_pos getPos [20, 30]);
sleep 1;
[_climber, _house, _roof] call AIC_fnc_takePost;
_rec set ["garrisonDone", false];
_rec set ["garrisonTime", time];
[_group] spawn AIC_fnc_postWatch;
_t = time;
waitUntil { sleep 1; (_climber getVariable ["AIC_garrisonPos", []]) isNotEqualTo _roof || { time - _t > 120 } };
private _new = _climber getVariable ["AIC_garrisonPos", []];
[_id, _new isNotEqualTo _roof && { _new isNotEqualTo [] } && { (_new select 2) < 19 }, format ["who cannot get up to his position has another one after %1 s (%2 m up instead of 20)", round (time - _t), (_new param [2, -1]) toFixed 1]] call AIC_T_check;
private _fnc_up = { params ["_h", "_z"]; (getPosATL _h) vectorAdd [0, 0, _z] };
[_id, abs (([_house] call AIC_fnc_postReach) - 19) < 0.1 && { ([_houses select 1] call AIC_fnc_postReach) > 1000 }, "nobody else is sent up there, one house says nothing about the others"] call AIC_T_check;
[_houses select 1, [_houses select 1, 21] call _fnc_up] call AIC_fnc_postReach;
[_id, abs (([_houses select 2] call AIC_fnc_postReach) - 20) < 0.1, "two of them do"] call AIC_T_check;
[_houses select 2, [_houses select 2, 22] call _fnc_up, true] call AIC_fnc_postReach;
[_id, ([_houses select 2] call AIC_fnc_postReach) > 22 && { abs (([_house] call AIC_fnc_postReach) - 19) < 0.1 }, "until somebody gets up there in one of that kind; the house where a man failed stays closed"] call AIC_T_check;
_t = time;
private _way = [];
waitUntil {
    sleep 1;
    // (what he does meanwhile, for a run in which he does not get there)
    if ((time - _t) >= 6 * count _way) then {
        private _p = _climber getVariable ["AIC_garrisonPos", [0, 0, 0]];
        _way pushBack format ["%1 s: %2 m up, %3 m from the place %4 m up, given up %5, ready %6, %7, %8 km/h, %9 m from the house", round (time - _t), ((getPosATL _climber) select 2) toFixed 1, ([_climber, _p] call _fnc_off) toFixed 1, (_p select 2) toFixed 1, _climber getVariable ["AIC_garrisonMoves", 0], unitReady _climber, behaviour _climber, round abs speed _climber, round (_climber distance2D _house)];
    };
    [_climber, _climber getVariable ["AIC_garrisonHalt", [0, 0, 0]]] call _fnc_off < 3 || { time - _t > 90 }
};
{ diag_log text format ["AIC_TEST|ARRIVE|TRACE|%1", _x]; } forEach _way;
[_id, ([_climber, _climber getVariable ["AIC_garrisonHalt", [0, 0, 0]]] call _fnc_off) < 3, format ["he stands at it %1 s later (%2 m up)", round (time - _t), ((getPosATL _climber) select 2) toFixed 1]] call AIC_T_check;
AIC_ns deleteAt "postReach";
{ deleteVehicle _x; } forEach _houses;
