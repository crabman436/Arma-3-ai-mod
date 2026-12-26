// a truck drives after a squad on the march (setting "walkFirst", AIC_fnc_sendAfter, AIC_fnc_meetCycle), the rules without the
// driving (that is t_walk_first): no truck comes when they would meet just before the end of the way; when another squad
// takes the truck the first one rides along; each squad halts for its own truck, also beside another squad with one; when
// the truck is lost another one may come; it is not sent into a place the enemy holds on the straight line
#include "\z\aic\addons\main\script_component.hpp"
private _id = "MEETTRUCK";
private _c = [west, [["walkFirst", true], ["arriveTogether", false], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false], ["transportMinDistance", 1200],
    ["orderDelay", 0], ["operations", false], ["cacheDistance", 0]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _aim = [0, 3400] call AIC_T_at;
private _obj = [_c, _aim, "MeetAim", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _oid = _obj get "id";
(["B_Truck_01_transport_F", [0, -1475] call AIC_T_at] call AIC_T_veh) params ["_v1", "_t1"];
private _near = [west, [0, 725] call AIC_T_at, 6] call AIC_T_squad;
private _far = [west, [0, -600] call AIC_T_at, 6] call AIC_T_squad;
private _beside = [west, [120, -600] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_t1 call _fnc_rec) set ["task", "IDLE"];
private _fnc_order = { params ["_g"]; _c deleteAt "transportPool"; [_c, _g, "ATTACK", _aim, _oid] call AIC_fnc_issueOrder; (_g call _fnc_rec) getOrDefault ["task", ""] };
private _fnc_kind = { ((_this call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] };

private _fnc_to = { private _r = _this call _fnc_rec; _r getOrDefault [["taskPos", "stagePos"] select ((_r getOrDefault ["staged", false]) isEqualTo true), _aim] };

// --- About 2000 m to the assembly area. With the truck 2200 m behind, riding is still faster at the nearest staging point.
private _task = [_near] call _fnc_order;
private _to = _near call _fnc_to;
private _remaining = ([_v1, leader _near, _to] call AIC_fnc_meetPlace) distance2D _to;
[_id, [_v1, leader _near, (leader _near) distance2D _to] call AIC_fnc_rideFaster && { _remaining < ([_c, "transportMinDistance"] call AIC_fnc_getSetting) }
    && { _task isEqualTo "ATTACK" } && { !("rideMeet" in (_near call _fnc_rec)) } && { (_t1 call _fnc_kind) isEqualTo "" },
    format ["%1 m to go, they would meet %2 m before the end: no truck comes (task %3, errand '%4')", round ((leader _near) distance2D _to), round _remaining, _task, _t1 call _fnc_kind]] call AIC_T_check;

// --- 4000 m to go: it comes, and not farther forward than that
_v1 setPosATL ([0, -3400] call AIC_T_at);
_task = [_far] call _fnc_order;
private _at = ((_t1 call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["pos", _aim];
[_id, _task isEqualTo "ATTACK" && { "rideMeet" in (_far call _fnc_rec) } && { (_t1 call _fnc_kind) isEqualTo "MEET" } && { (_at distance2D _aim) > 1100 } && { (_at distance2D leader _far) > 1000 },
    format ["4000 m to go: the squad walks, the truck drives to a place %1 m in front of it, %2 m from the target", round (_at distance2D leader _far), round (_at distance2D _aim)]] call AIC_T_check;

// --- where they would meet the enemy holds a place: not there, and with a point beside it the way to that counts
private _tRec = _t1 call _fnc_rec;
private _farTo = _far call _fnc_to;
private _fnc_drive = { [_c, _tRec, [_far], _farTo] call AIC_fnc_meetDrive; (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["pos", _aim] };
private _mid = [_c, [_at select 0, _at select 1, 0], "MeetMid", 150, 1, "MARKER"] call AIC_fnc_addObjective;
_mid set ["owner", east];
private _now = call _fnc_drive;
[_id, (_now distance2D _at) > 450 && { (_now distance2D leader _far) < 350 }, format ["the enemy holds a place there: the truck drives to where the squad is (%1 m from the place, %2 m from the squad)", round (_now distance2D _at), round (_now distance2D leader _far)]] call AIC_T_check;
private _wp = _far addWaypoint [(getPosATL leader _far) getPos [900, 60], 0, currentWaypoint _far];
_far setCurrentWaypoint _wp;
private _via = waypointPosition _wp;
(_far call _fnc_rec) set ["walkRound", [_far getVariable ["AIC_orderToken", 0], [], _via, [], []]];
_now = call _fnc_drive;
[_id, (_now distance2D _via) < 350, format ["the squad goes round it: they meet on its way to the point beside it (%1 m from that)", round (_now distance2D _via)]] call AIC_T_check;
(_far call _fnc_rec) deleteAt "walkRound";
deleteWaypoint _wp;
_mid set ["owner", sideUnknown];

// --- it comes past another squad, which gets in: the first one gets in too
_v1 setPosATL ([240, -600] call AIC_T_at);
_task = [_beside] call _fnc_order;
private _was = "rideMeet" in (_far call _fnc_rec);
[_c] call AIC_fnc_meetCycle;
private _then = (_far call _fnc_rec) getOrDefault ["task", ""];
[_id, _task isEqualTo "TRANSPORTED" && { _was } && { _then isEqualTo "TRANSPORTED" } && { !("rideMeet" in (_far call _fnc_rec)) },
    format ["another squad halts for the truck (task %1): the squad it was sent after rides along (task %2)", _task, _then]] call AIC_T_check;

// --- two squads, each with its truck, come together: each keeps its own
(["B_Truck_01_transport_F", [-300, -3400] call AIC_T_at] call AIC_T_veh) params ["_v2", "_t2"];
(["B_Truck_01_transport_F", [900, -3400] call AIC_T_at] call AIC_T_veh) params ["_v3", "_t3"];
private _one = [west, [900, -600] call AIC_T_at, 6] call AIC_T_squad;
private _last = [west, [-300, -600] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ (_x call _fnc_rec) set ["task", "IDLE"] } forEach [_t2, _t3];
{ [_x] call _fnc_order } forEach [_one, _last];
private _fnc_by = { ((_this call _fnc_rec) getOrDefault ["rideMeet", []]) param [0, grpNull] };
private _by = [_one, _last] apply { _x call _fnc_by };
private _vs = _by apply { vehicle leader _x };
if (_by isNotEqualTo [_t3, _t2] && { _by isNotEqualTo [_t2, _t3] }) exitWith { [_id, false, format ["setup: a truck after each of the two squads (%1)", _by]] call AIC_T_check };
// F51: a hit while moving the squad here makes its truck wait for danger to pass.
{ _x allowDamage false } forEach units _one;
[_one, (getPosATL leader _last) getPos [100, 90]] call AIC_T_put;
{ _x allowDamage true } forEach units _one;
[_id, ({ alive _x } count units _one) == 6, "setup: all six men survived the move to the pickup"] call AIC_T_check;
(_vs select 0) setPosATL ((getPosATL leader _one) getPos [250, 90]);
(_vs select 1) setPosATL ((getPosATL leader _last) getPos [900, 180]);
[_c] call AIC_fnc_meetCycle;
private _with = (_one call _fnc_rec) getOrDefault ["transport", grpNull];
[_id, _with isEqualTo (_by select 0) && { (_last call _fnc_by) isEqualTo (_by select 1) } && { ((_by select 1) call _fnc_kind) isEqualTo "MEET" },
    format ["the one whose truck is there gets into that (%1 of %2), the other one goes on for its own (errand '%3')", _with, _by, (_by select 1) call _fnc_kind]] call AIC_T_check;

// --- the truck is lost: nothing keeps another one away
_was = "rideMeet" in (_last call _fnc_rec);
{ deleteVehicle _x } forEach (crew (_vs select 1));
deleteVehicle (_vs select 1);
deleteGroup (_by select 1);
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_meetCycle;
[_id, _was && { !("rideMeet" in (_last call _fnc_rec)) } && { ((_last call _fnc_rec) getOrDefault ["aheadTried", -1e6]) < 0 },
    format ["the truck after the last squad (%1) is lost: another one may come (task %2)", _was, (_last call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
