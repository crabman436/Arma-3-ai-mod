// trucks think ahead (AIC_fnc_ridesAhead): once the next aim is known a free truck drives from the base to a squad
// that will be sent there, waits with it and takes it when the order comes; a squad that marches to its attack on
// foot is picked up on the road when that is faster than walking, one that is almost there is not
#include "\z\aic\addons\main\script_component.hpp"
private _id = "RIDESAHEAD";
// (the squad halts as soon as the truck is ordered; with setting "walkFirst" only when it is near: t_walk_first)
private _c = [west, [["walkFirst", false], ["ridesForAttack", true], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false], ["manageDynSim", false],
    ["cacheDistance", 0], ["transportMinDistance", 800], ["fortifyObjectives", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _af = [14560, 16640, 0];
private _base = [_c, _af, "Rides base", 400, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _held = [_c, [14039, 18600, 0], "Rides held", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_held set ["owner", west];
private _aim = [_c, [12950, 15041, 0], "Rides aim", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_aim set ["owner", east];
private _aid = _aim get "id";
private _trucks = [];
{
    ([_x, [_af getPos [40 + 60 * _forEachIndex, 200], 150] call AIC_fnc_roadPos] call AIC_T_veh) params ["_v", "_g"];
    _trucks pushBack [_v, _g];
} forEach ["B_Truck_01_transport_F", "B_Truck_01_transport_F"];
private _squad = [west, [_held get "pos", 200] call AIC_fnc_roadPos, 7] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _sr = _squad call _fnc_rec;
{ ((_x select 1) call _fnc_rec) set ["task", "IDLE"]; } forEach _trucks;
_sr set ["task", "DEFEND"];
_sr set ["objective", _held get "id"];
private _fnc_ahead = { _trucks select { ((((_x select 1) call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AHEAD" } };

// --- to the squads ------------------------------------------------------------------------------
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _held get "id"], ["next", _aid]]];
[_c] call AIC_fnc_ridesAhead;
[_id, (call _fnc_ahead) isEqualTo [], "a squad that is not in the plan gets no truck"] call AIC_T_check;
_sr set ["opReserve", true];
{ (_x select 1) setVariable ["AIC_hold", true]; } forEach _trucks;
[_c] call AIC_fnc_ridesAhead;
[_id, (call _fnc_ahead) isEqualTo [], "both trucks are told to stay where they are: none drives to it"] call AIC_T_check;
{ (_x select 1) setVariable ["AIC_hold", nil]; } forEach _trucks;
[_c] call AIC_fnc_ridesAhead;
private _ahead = call _fnc_ahead;
[_id, count _ahead == 1, format ["the next aim is known: one truck (%1) drives to the reserve squad, %2 m", count _ahead, if (_ahead isEqualTo []) then { -1 } else { round (((_ahead select 0) select 0) distance2D leader _squad) }]] call AIC_T_check;
[_c] call AIC_fnc_ridesAhead;
[_id, count (call _fnc_ahead) == 1, "not a second one"] call AIC_T_check;
private _t = time;
if (_ahead isNotEqualTo []) then {
    private _v = (_ahead select 0) select 0;
    // (2 km as the crow flies, farther by road)
    waitUntil { sleep 5; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_ridesAhead; _v distance2D (leader _squad) < AIC_AHEAD_REACH + 30 || { time - _t > 420 } };
    [_id, _v distance2D (leader _squad) < AIC_AHEAD_REACH + 30 && { count (call _fnc_ahead) == 1 }, format ["it is with the squad after %1 s and waits (%2 m)", round (time - _t), round (_v distance2D (leader _squad))]] call AIC_T_check;
    private _pos = getPosATL leader _squad;
    [_id, ([_c, _pos, 3000, "", 0, true] call AIC_fnc_errandTruck) param [1, objNull] isEqualTo _v && { ([_c, _pos, 3000] call AIC_fnc_errandTruck) isEqualTo [] },
        "a man who would die could have it, others not"] call AIC_T_check;
    // enemies near by: it does not wait for them
    private _tr = ((_ahead select 0) select 1) call _fnc_rec;
    _c set ["knownEnemies", [createHashMapFromArray [["pos", _v getPos [200, 0]], ["lastSeen", time], ["type", "INF"], ["power", 8], ["strength", 8], ["airborne", false], ["group", grpNull]]]];
    [_c] call AIC_fnc_ridesAhead;
    [_id, !("errand" in _tr) && { (_tr get "task") isNotEqualTo "SUPPLY" }, format ["enemies come near: it drives home (task %1)", _tr get "task"]] call AIC_T_check;
    _c set ["knownEnemies", []];
    [_c, _tr, "AHEAD", _pos, AIC_AHEAD_REACH] call AIC_fnc_errandStart;
    // the order comes
    _c deleteAt "plan";
    _c set ["operation", createHashMapFromArray [["n", 2], ["main", _aid], ["gather", time]]];
    _t = time;
    [_c, _squad, "ATTACK", _aim get "pos", _aid] call AIC_fnc_issueOrder;
    private _tg = (_ahead select 0) select 1;
    [_id, (_sr get "task") isEqualTo "TRANSPORTED" && { (_sr getOrDefault ["transport", grpNull]) isEqualTo _tg } && { !("errand" in (_tg call _fnc_rec)) }, format ["it takes the squad (task %1)", _sr get "task"]] call AIC_T_check;
    waitUntil { sleep 4; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_transportCycle; ({ objectParent _x isEqualTo _v } count units _squad) == count units _squad || { time - _t > 90 } };
    [_id, ({ objectParent _x isEqualTo _v } count units _squad) == count units _squad, format ["everybody is aboard %1 s after the order", round (time - _t)]] call AIC_T_check;
} else { [_id, false, "no truck went"] call AIC_T_check; };

// --- on the road ----------------------------------------------------------------------------------
_c set ["operation", createHashMap];
// (it marches to its assembly area, 500 to 900 m short of the place: that way is what counts)
private _way = [_af getPos [900, 45], 200] call AIC_fnc_roadPos;
private _marching = [west, _way, 6] call AIC_T_squad;
private _close = [west, (_aim get "pos") getPos [1300, 90], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_c get "settings") set ["useTransport", false];
{ [_c, _x, "ATTACK", _aim get "pos", _aid, true] call AIC_fnc_issueOrder; } forEach [_marching, _close];
sleep 10;
(_c get "settings") set ["useTransport", true];
private _mr = _marching call _fnc_rec;
private _cr = _close call _fnc_rec;
private _left = (leader _marching) distance2D (_mr get (["taskPos", "stagePos"] select ((_mr getOrDefault ["staged", false]) isEqualTo true)));
[_id, _marching getVariable ["AIC_marching", false] && { (_mr get "task") isEqualTo "ATTACK" } && { _left > AIC_AHEAD_LEFT }, format ["setup: a squad is on the march, %1 m to go", round _left]] call AIC_T_check;
// a truck far away would come too late
private _free = _trucks select { ((_x select 1) call _fnc_rec) getOrDefault ["task", ""] isNotEqualTo "TRANSPORT" };
private _tv = if (_free isEqualTo []) then { objNull } else { (_free select 0) select 0 };
if (!isNull _tv) then {
    ((_free select 0) select 1) call _fnc_rec set ["task", "IDLE"];
    private _far = ([20, 60, 90, 140] apply { (leader _marching) getPos [5000, _x] }) select { !surfaceIsWater _x };
    _tv setPosATL ([_far param [0, (leader _marching) getPos [5000, 90]], 300] call AIC_fnc_roadPos);
    sleep 1;
    [_c] call AIC_fnc_ridesAhead;
    [_id, (_mr get "task") isEqualTo "ATTACK", format ["a truck %1 m away is not worth it", round (_tv distance2D leader _marching)]] call AIC_T_check;
    private _near = [(leader _marching) getPos [250, 225], 150] call AIC_fnc_roadPos;
    private _open = _near findEmptyPosition [0, 50, typeOf _tv];
    _tv setPosATL ([_open, _near] select (_open isEqualTo []));
    sleep 6; // (the vehicles found for an order are kept for 5 s: AIC_fnc_findTransport)
};
_t = time;
[_c] call AIC_fnc_ridesAhead;
[_id, (_mr get "task") isEqualTo "TRANSPORTED" && { (_cr get "task") isEqualTo "ATTACK" }, format ["one near by picks it up; the squad with %1 m to go walks on (tasks %2, %3)", round ((leader _close) distance2D (_aim get "pos")), _mr get "task", _cr get "task"]] call AIC_T_check;
waitUntil { sleep 4; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_transportCycle; !isNull _tv && { ({ objectParent _x isEqualTo _tv } count units _marching) == count units _marching } || { time - _t > 110 } };
[_id, !isNull _tv && { ({ objectParent _x isEqualTo _tv } count units _marching) == count units _marching }, format ["it is aboard after %1 s", round (time - _t)]] call AIC_T_check;
