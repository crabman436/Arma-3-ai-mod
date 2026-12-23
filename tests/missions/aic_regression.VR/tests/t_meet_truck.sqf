// a truck drives after a squad on the march (setting "walkFirst", AIC_fnc_sendAfter, AIC_fnc_meetCycle), the rules without the
// driving (that is t_walk_first): no truck comes when they would meet just before the end of the way; when another squad
// takes the truck the first one rides along; when it is lost another one may come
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
(["B_Truck_01_transport_F", [0, -1800] call AIC_T_at] call AIC_T_veh) params ["_v1", "_t1"];
private _near = [west, [0, 1000] call AIC_T_at, 6] call AIC_T_squad;
private _far = [west, [0, -600] call AIC_T_at, 6] call AIC_T_squad;
private _beside = [west, [120, -600] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_t1 call _fnc_rec) set ["task", "IDLE"];
private _fnc_order = { params ["_g"]; _c deleteAt "transportPool"; [_c, _g, "ATTACK", _aim, _oid] call AIC_fnc_issueOrder; (_g call _fnc_rec) getOrDefault ["task", ""] };
private _fnc_kind = { ((_this call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] };

// --- 2400 m to go, the truck 2800 m behind: it would be faster, but they would meet 600 m from the middle of the town
private _task = [_near] call _fnc_order;
[_id, [_v1, leader _near, (leader _near) distance2D _aim] call AIC_fnc_rideFaster && { _task isEqualTo "ATTACK" } && { !("rideMeet" in (_near call _fnc_rec)) } && { (_t1 call _fnc_kind) isEqualTo "" },
    format ["they would meet %1 m from the target: no truck comes (task %2, errand '%3')", round (([_v1, leader _near, _aim] call AIC_fnc_meetPlace) distance2D _aim), _task, _t1 call _fnc_kind]] call AIC_T_check;

// --- 4000 m to go: it comes, and not farther forward than that
_v1 setPosATL ([0, -3400] call AIC_T_at);
_task = [_far] call _fnc_order;
private _at = ((_t1 call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["pos", _aim];
[_id, _task isEqualTo "ATTACK" && { "rideMeet" in (_far call _fnc_rec) } && { (_t1 call _fnc_kind) isEqualTo "MEET" } && { (_at distance2D _aim) > 1100 } && { (_at distance2D leader _far) > 1000 },
    format ["4000 m to go: the squad walks, the truck drives to a place %1 m in front of it, %2 m from the target", round (_at distance2D leader _far), round (_at distance2D _aim)]] call AIC_T_check;

// --- it comes past another squad, which gets in: the first one gets in too
_v1 setPosATL ([240, -600] call AIC_T_at);
_task = [_beside] call _fnc_order;
private _was = "rideMeet" in (_far call _fnc_rec);
[_c] call AIC_fnc_meetCycle;
private _then = (_far call _fnc_rec) getOrDefault ["task", ""];
[_id, _task isEqualTo "TRANSPORTED" && { _was } && { _then isEqualTo "TRANSPORTED" } && { !("rideMeet" in (_far call _fnc_rec)) },
    format ["another squad halts for the truck (task %1): the squad it was sent after rides along (task %2)", _task, _then]] call AIC_T_check;

// --- the truck is lost: nothing keeps another one away
(["B_Truck_01_transport_F", [-300, -3400] call AIC_T_at] call AIC_T_veh) params ["_v2", "_t2"];
private _last = [west, [-300, -600] call AIC_T_at, 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
(_t2 call _fnc_rec) set ["task", "IDLE"];
_task = [_last] call _fnc_order;
_was = "rideMeet" in (_last call _fnc_rec);
{ deleteVehicle _x } forEach (crew _v2);
deleteVehicle _v2;
deleteGroup _t2;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_meetCycle;
[_id, _was && { _task isEqualTo "ATTACK" } && { !("rideMeet" in (_last call _fnc_rec)) } && { ((_last call _fnc_rec) getOrDefault ["aheadTried", -1e6]) < 0 },
    format ["the truck after the third squad (%1) is lost: another one may come (task %2)", _was, (_last call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
