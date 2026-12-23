// help for a place of ours under attack comes before everything else (AIC_fnc_helpWanted, setting "ridesForAttack"): from
// the alarm on no truck goes on an errand and one comes forward to the squad next to that place, a squad that goes
// there on foot is picked up before one that attacks, an attack and a squad that only moves to another place leave it
// the truck, and nobody waits for a truck that takes longer than the way on foot. When it is over a squad on its way from
// the rear to the next place after a loss is picked up on the march
#include "\z\aic\addons\main\script_component.hpp"
private _id = "RIDESHELP";
private _c = [west, [["ridesForAttack", true], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false], ["transportMinDistance", 1200]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _base = [0, -800] call AIC_T_at;
private _placePos = [0, 2600] call AIC_T_at;
private _nextPos = [0, 900] call AIC_T_at;
private _enemyPos = [2600, 900] call AIC_T_at;
private _place = [_c, _placePos, "HelpPlace", 150, 1, "MARKER"] call AIC_fnc_addObjective;
private _next = [_c, _nextPos, "HelpNext", 150, 1, "MARKER"] call AIC_fnc_addObjective;
private _enemy = [_c, _enemyPos, "HelpEnemy", 150, 1, "MARKER"] call AIC_fnc_addObjective;
{ _x set ["owner", west]; } forEach [_place, _next];
_enemy set ["owner", east];
private _pid = _place get "id";
private _eid = _enemy get "id";
(["B_Truck_01_transport_F", _base] call AIC_T_veh) params ["", "_t1"];
(["B_Truck_01_transport_F", _base getPos [30, 90]] call AIC_T_veh) params ["", "_t2"];
private _garrison = [west, _nextPos, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c deleteAt "plan";
_c set ["operation", createHashMap];
{ (_x call _fnc_rec) set ["task", "IDLE"]; } forEach [_t1, _t2];
(_garrison call _fnc_rec) set ["task", "DEFEND"];
(_garrison call _fnc_rec) set ["objective", _next get "id"];
private _fnc_errand = { params [["_urgent", false]]; ([_c, _base, 3000, "", 0, _urgent] call AIC_fnc_errandTruck) isNotEqualTo [] };
private _fnc_ahead = { [_t1, _t2] select { (((_x call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AHEAD" } };

// --- the alarm --------------------------------------------------------------------------------------
[_c] call AIC_fnc_ridesAhead;
[_id, [] call _fnc_errand && { (call _fnc_ahead) isEqualTo [] }, "all is calm: a truck may go on an errand, none comes forward"] call AIC_T_check;
_place set ["alarmTime", time];
_place set ["alarmPos", _placePos getPos [300, 0]];
[_id, !([] call _fnc_errand) && { [true] call _fnc_errand }, "alarm: no truck for an errand, but for a man who would die"] call AIC_T_check;
[_c] call AIC_fnc_ridesAhead;
private _ahead = call _fnc_ahead;
[_id, count _ahead == 1, format ["%1 truck comes forward to the squad next to it", count _ahead]] call AIC_T_check;
[_c] call AIC_fnc_ridesAhead;
[_id, count (call _fnc_ahead) == 1, "not a second one for the same squad"] call AIC_T_check;
private _keep = +(_c get "helpRides");
(_c get "helpRides") set [0, time - AIC_RIDES_HOLD - 1];
[_id, [] call _fnc_errand, "after ten minutes one may go on an errand again"] call AIC_T_check;
_c set ["helpRides", _keep];
if (_ahead isEqualTo []) exitWith {};
private _free = ([_t1, _t2] - _ahead) select 0;
private _fr = _free call _fnc_rec;

// --- who gets the other truck -------------------------------------------------------------------------
private _help = [west, _base getPos [60, 180], 6] call AIC_T_squad;
private _attack = [west, _base getPos [60, 0], 6] call AIC_T_squad;
private _late = [west, _base getPos [60, 270], 6] call AIC_T_squad;
private _close = [west, _placePos getPos [1400, 90], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_place set ["alarmTime", time];
(_c get "settings") set ["useTransport", false];
[_c, _help, "REINFORCE", _placePos, _pid, true] call AIC_fnc_issueOrder;
[_c, _attack, "ATTACK", _enemyPos, _eid, true] call AIC_fnc_issueOrder;
(_c get "settings") set ["useTransport", true];
([_c] call AIC_fnc_helpWanted) params ["_squads", "_places"];
[_id, (_squads apply { _x select 1 }) isEqualTo [hashValue _help] && { _places isEqualTo [_pid] }, format ["setup: one squad goes there on foot (%1, %2)", _squads, _places]] call AIC_T_check;

_c deleteAt "transportPool";
[_c, _late, "DEFEND", _nextPos, _next get "id"] call AIC_fnc_issueOrder;
[_id, ((_late call _fnc_rec) get "task") isEqualTo "DEFEND" && { (_fr get "task") isEqualTo "IDLE" }, format ["a squad that moves to a quiet place leaves it the truck (task %1)", (_late call _fnc_rec) get "task"]] call AIC_T_check;
_c deleteAt "transportPool";
[_c, _late, "ATTACK", _enemyPos, _eid] call AIC_fnc_issueOrder;
[_id, ((_late call _fnc_rec) get "task") isNotEqualTo "TRANSPORTED" && { (_fr get "task") isEqualTo "IDLE" }, format ["a squad that is to attack leaves it the truck (task %1)", (_late call _fnc_rec) get "task"]] call AIC_T_check;
_c deleteAt "transportPool";
[_c, _close, "REINFORCE", _placePos, _pid] call AIC_fnc_issueOrder;
[_id, ((_close call _fnc_rec) get "task") isEqualTo "REINFORCE", format ["one with %1 m to go does not wait for a truck that is %2 m away (task %3)",
    round ((leader _close) distance2D _placePos), round ((leader _free) distance2D leader _close), (_close call _fnc_rec) get "task"]] call AIC_T_check;
_c deleteAt "transportPool";
[_c] call AIC_fnc_ridesAhead;
private _hr = _help call _fnc_rec;
[_id, (_hr get "task") isEqualTo "TRANSPORTED" && { ((_hr getOrDefault ["final", createHashMap]) getOrDefault ["task", ""]) isEqualTo "REINFORCE" } && { ((_attack call _fnc_rec) get "task") isEqualTo "ATTACK" },
    format ["the help is picked up, the attack walks (tasks %1, %2)", _hr get "task", (_attack call _fnc_rec) get "task"]] call AIC_T_check;

// the squad that is there sooner on foot keeps nobody from the truck that is left
([_c] call AIC_fnc_helpWanted) params ["_left"];
_c deleteAt "transportPool";
[_c] call AIC_fnc_ridesAhead;
// (at once, or it drives after the squad: setting "walkFirst")
private _rides = { ((_x call _fnc_rec) get "task") isEqualTo "TRANSPORTED" || { "rideMeet" in (_x call _fnc_rec) } } count [_attack, _late];
[_id, _left isEqualTo [] && { ((_close call _fnc_rec) get "task") isEqualTo "REINFORCE" } && { _rides == 1 }, format ["only the squad near the place is left (%1): the other truck picks up one that attacks (%2)", _left, _rides]] call AIC_T_check;

// --- a place just taken -------------------------------------------------------------------------------
private _fnc_attacked = {
    params ["_taken", "_m"];
    _place set ["takenTime", _taken];
    _place set ["alarmTime", time];
    _place set ["alarmPos", _placePos getPos [_m, 0]];
    [_c, _pid] call AIC_fnc_placeAttacked
};
private _seen = [[time, 100], [time, 600], [time - AIC_SECURE_TIME - 1, 100]] apply { _x call _fnc_attacked };
[_id, _seen isEqualTo [false, true, true], format ["alarm 100 m from the middle of a place just taken, 600 m from it, 100 m in one held for long: attacked %1", _seen]] call AIC_T_check;
_place set ["alarmTime", -1e6];
_place set ["takenTime", time];
private _fnc_known = {
    params ["_m", "_air"];
    _c set ["knownEnemies", [createHashMapFromArray [["pos", _placePos getPos [_m, 0]], ["lastSeen", time], ["type", ["INF", "HELI"] select _air], ["power", 6], ["strength", 6], ["airborne", _air], ["group", grpNull]]]];
    _c set ["threats", [createHashMapFromArray [["pos", _placePos getPos [_m, 0]], ["power", 6], ["groundPower", [6, 0] select _air], ["lastSeen", time]]]];
    [_c, _pid] call AIC_fnc_placeAttacked
};
_seen = [[100, false], [600, false], [600, true]] apply { _x call _fnc_known };
[_id, _seen isEqualTo [false, true, false], format ["the same for enemies known there, 100 m and 600 m from the middle, and a helicopter 600 m away: %1", _seen]] call AIC_T_check;
{ _c set [_x, []] } forEach ["knownEnemies", "threats"];
_place deleteAt "takenTime";

// --- it is over ---------------------------------------------------------------------------------------
(["B_Truck_01_transport_F", _base getPos [60, 90]] call AIC_T_veh) params ["", "_t3"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_place set ["alarmTime", time];
[_c, _t3 call _fnc_rec, "AHEAD", _nextPos, AIC_AHEAD_REACH] call AIC_fnc_errandStart;
_place set ["alarmTime", -1e6];
{ (_x call _fnc_rec) set ["aheadTried", time]; } forEach [_attack, _late];
[_c] call AIC_fnc_ridesAhead;
[_id, !("errand" in (_t3 call _fnc_rec)) && { ((_t3 call _fnc_rec) get "task") isNotEqualTo "SUPPLY" }, "no alarm any more: a truck that came forward drives home"] call AIC_T_check;

// --- from the rear to the next place after a loss --------------------------------------------------------
private _rear = [west, _base getPos [60, 300], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_t3 call _fnc_rec) set ["task", "IDLE"];
(_c get "settings") set ["useTransport", false];
[_c, _rear, "DEFEND", _placePos, _pid, true] call AIC_fnc_issueOrder;
(_c get "settings") set ["useTransport", true];
private _rr = _rear call _fnc_rec;
_rr set ["home", _pid];
_c deleteAt "transportPool";
[_c] call AIC_fnc_ridesAhead;
private _before = _rr get "task";
_c set ["garrisons", createHashMapFromArray [[_pid, createHashMapFromArray [["secondLine", 8], ["desired", 12], ["present", 0], ["incoming", 6], ["surplus", -12], ["threat", 0], ["groups", []], ["released", createHashMap]]]]];
_c deleteAt "transportPool";
[_c] call AIC_fnc_ridesAhead;
private _final = _rr getOrDefault ["final", createHashMap];
[_id, _before isEqualTo "DEFEND" && { (_rr get "task") isEqualTo "TRANSPORTED" } && { (_final getOrDefault ["task", ""]) isEqualTo "DEFEND" } && { (_final getOrDefault ["objective", ""]) isEqualTo _pid } && { (_rr get "home") isEqualTo _pid },
    format ["a squad that walks to a place of ours is not picked up (%1), one from the rear that goes to the next place after a loss is (%2)", _before, _rr get "task"]] call AIC_T_check;
