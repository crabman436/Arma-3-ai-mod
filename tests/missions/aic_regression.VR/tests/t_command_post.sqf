// the headquarters as a place (setting "commandPost", AIC_fnc_commandPost): it stands from
// the start with two men of the garrison, without it orders and reports are slow, and a new
// one is set up after a while, elsewhere when its base is lost
#include "\z\aic\addons\main\script_component.hpp"

private _id = "CPOST";
private _homePos = [-2000, 0] call AIC_T_at;
private _otherPos = [-2000, 2500] call AIC_T_at;
private _guard = [west, _homePos, 10] call AIC_T_squad;
private _second = [west, _otherPos, 8] call AIC_T_squad;
private _far = [west, [1000, 0] call AIC_T_at, 8] call AIC_T_squad;
sleep 1;
private _c = [west, [["commandPost", true], ["orderDelay", 1], ["useTransport", false], ["fortifyObjectives", false], ["manageDynSim", false], ["cacheDistance", 0]]] call AIC_T_cmd;
_c set ["hq", +_homePos];
_c set ["objectives", []];
private _home = [_c, _homePos, "HQ", 200, 1, "BASE", true, 0] call AIC_fnc_addObjective;
private _other = [_c, _otherPos, "Second", 200, 1, "BASE", true, 0] call AIC_fnc_addObjective;
{ private _o = _x; { _o set _x } forEach [["owner", west], ["isBase", true]]; } forEach [_home, _other];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
[_c, _guard, "DEFEND", _homePos, _home get "id", true] call AIC_fnc_issueOrder;
[_c, _second, "DEFEND", _otherPos, _other get "id", true] call AIC_fnc_issueOrder;
// one of them mans a gun (noted as AIC_fnc_garrisonBuildings does it)
private _gun = createVehicle ["B_HMG_01_high_F", (getPosATL leader _guard) getPos [15, 90], [], 0, "NONE"];
private _gunner = (units _guard) select 1;
_gunner moveInGunner _gun;
_gunner setVariable ["AIC_gunnerOf", _gun];
_gun setVariable ["AIC_gunner", _gunner];
sleep 1;
private _token = _guard getVariable ["AIC_orderToken", 0];

// how long an attack order would take to the squad 3 km away
private _target = [1500, 0] call AIC_T_at;
private _fnc_delay = {
    _c set ["orderQueue", []];
    _c deleteAt "orderQueueIndex";
    [_c, _far, "ATTACK", _target] call AIC_fnc_queueOrder;
    private _q = (_c get "orderQueue") param [0, []];
    if (_q isEqualTo []) then { 0 } else { round ((_q select 0) - time) }
};
private _fnc_post = { _c getOrDefault ["commandPost", createHashMap] };
// it has been quiet long enough
private _fnc_later = {
    [_c] call AIC_fnc_commandPost;
    private _early = !(_c get "postDown");
    (call _fnc_post) set ["calmSince", time - AIC_POST_SETUP - 1];
    [_c] call AIC_fnc_commandPost;
    [_early, !(_c get "postDown")]
};

// ---------------------------------------------------------------- from the start
[_c] call AIC_fnc_commandPost;
private _p = call _fnc_post;
private _objs = _p getOrDefault ["objects", []];
[_id, !(_c get "postDown") && { count _objs >= 5 } && { (_p getOrDefault ["vital", []]) isNotEqualTo [] } && { ((_p get "pos") distance2D _homePos) < 130 }, format ["it stands at the base (%1 objects, %2 m from its middle)", count _objs, round ((_p get "pos") distance2D _homePos)]] call AIC_T_check;
private _staff = _p getOrDefault ["staff", grpNull];
[_id, count units _staff == AIC_POST_STAFF && { count units _guard == 10 - AIC_POST_STAFF } && { ((_guard call { _gd get hashValue _this }) get "task") isEqualTo "DEFEND" }, format ["%1 men of the garrison are its staff, the other %2 stay where they are", count units _staff, count units _guard]] call AIC_T_check;
[_id, (gunner _gun) isEqualTo _gunner && { (group _gunner) isEqualTo _guard } && { (_guard getVariable ["AIC_orderToken", 0]) == _token }, "the man at the gun stays there, his squad got no new order"] call AIC_T_check;
moveOut _gunner;
_gunner setVariable ["AIC_gunnerOf", nil];
deleteVehicle _gun;
[_id, !([_c, _staff, "ATTACK", _target] call AIC_fnc_issueOrder), "they get no other orders"] call AIC_T_check;
private _t = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_commandPost;
    ((units _staff) findIf { (_x distance2D (_p get "pos")) > 7 || { (abs (speed _x)) > 0.5 } }) < 0 || { time - _t > 150 }
};
[_id, ((units _staff) findIf { (_x distance2D (_p get "pos")) > 7 }) < 0, format ["they stand at the table after %1 s (%2 m from it)", round (time - _t), (units _staff) apply { (_x distance2D (_p get "pos")) toFixed 1 }]] call AIC_T_check;
sleep 20;
[_c] call AIC_fnc_commandPost;
sleep 20;
[_id, ((units _staff) findIf { (_x distance2D (_p get "pos")) > 7 }) < 0, format ["and stay there (%1)", (units _staff) apply { (_x distance2D (_p get "pos")) toFixed 1 }]] call AIC_T_check;
private _quick = call _fnc_delay;

// ---------------------------------------------------------------- the radio is blown up
// (with a demolition charge at its foot, as a player would do it)
private _mast = (_p get "vital") select 0;
private _mastAt = getPosATL _mast;
("DemoCharge_Remote_Ammo_Scripted" createVehicle (_mast getPos [0.5, 180])) setDamage 1;
sleep 2;
[_c] call AIC_fnc_commandPost;
private _slow = call _fnc_delay;
[_id, (_c get "postDown") && { _quick > 0 } && { (abs (_slow - _quick * AIC_POST_SLOW_ORDERS)) <= 3 }, format ["the mast is blown up: an order takes %1 s instead of %2 s", _slow, _quick]] call AIC_T_check;
[_id, isNull (_p getOrDefault ["staff", grpNull]) && { ((_gd getOrDefault [hashValue _staff, createHashMap]) getOrDefault ["task", ""]) isNotEqualTo "STAFF" }, "its staff goes back to its squad"] call AIC_T_check;
(call _fnc_later) params ["_early", "_late"];
[_id, !_early && { _late } && { alive (((call _fnc_post) get "vital") select 0) } && { (call _fnc_delay) == _quick }, format ["a new one stands after %1 s of quiet, not before", AIC_POST_SETUP]] call AIC_T_check;
sleep 1;
[_id, (_objs findIf { !isNull _x }) < 0 && { (nearestObjects [_mastAt, ["Ruins", "Ruins_F"], 8]) isEqualTo [] }, "the old one is cleared away"] call AIC_T_check;

// ---------------------------------------------------------------- the enemy in it
_p = call _fnc_post;
_staff = _p getOrDefault ["staff", grpNull];
{ _x setPosATL (_homePos getPos [150, 90]); } forEach (units _guard + units _staff);
private _raid = [east, _p get "pos", 4] call AIC_T_squad;
{ _x disableAI "ALL"; _x setPosATL ((_p get "pos") getPos [6, 90 * _forEachIndex]); } forEach units _raid;
{ _x disableAI "ALL"; } forEach (units _guard + units _staff);
sleep 1;
[_c] call AIC_fnc_commandPost;
[_id, (_c get "postDown") && { ((call _fnc_post) get "why") isEqualTo "the enemy is in it" }, format ["the enemy stands in it: out of action (%1)", (call _fnc_post) getOrDefault ["why", "-"]]] call AIC_T_check;
_c set ["knownEnemies", [createHashMapFromArray [["pos", getPosATL leader _raid], ["lastSeen", time], ["type", "INF"], ["power", 4], ["err", 5], ["group", _raid]]]];
[_id, !((call _fnc_later) select 1), "no new one with the enemy there"] call AIC_T_check;
{ deleteVehicle _x; } forEach units _raid;
_c set ["knownEnemies", []];

// ---------------------------------------------------------------- the base is lost
_home set ["owner", east];
_c set ["hq", +_otherPos];
[_id, (call _fnc_later) select 1, "with the base lost it is set up at the other one"] call AIC_T_check;
_p = call _fnc_post;
[_id, (_p get "base") isEqualTo (_other get "id") && { ((_p get "pos") distance2D _otherPos) < 130 }, format ["%1 m from the middle of '%2'", round ((_p get "pos") distance2D _otherPos), _p get "base"]] call AIC_T_check;

// ---------------------------------------------------------------- the staff is killed
_staff = _p getOrDefault ["staff", grpNull];
[_id, count units _staff == AIC_POST_STAFF && { count units _second == 8 - AIC_POST_STAFF }, "two men of the squad there are its staff"] call AIC_T_check;
{ _x setDamage 1; } forEach units _staff;
sleep 2;
[_c] call AIC_fnc_commandPost;
[_id, (_c get "postDown") && { ((call _fnc_post) get "why") isEqualTo "its staff is dead" }, format ["the staff is killed: out of action (%1)", (call _fnc_post) getOrDefault ["why", "-"]]] call AIC_T_check;
[_id, (call _fnc_later) select 1, "others take over later"] call AIC_T_check;

// ---------------------------------------------------------------- the end of it
_objs = +((call _fnc_post) get "objects");
_staff = (call _fnc_post) getOrDefault ["staff", grpNull];
[west] call AIC_fnc_removeCommander;
sleep 1;
[_id, _objs isNotEqualTo [] && { (_objs findIf { !isNull _x }) < 0 }, "the commander is removed: the post is taken down"] call AIC_T_check;
