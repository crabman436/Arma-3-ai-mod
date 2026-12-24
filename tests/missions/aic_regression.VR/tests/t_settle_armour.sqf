// a town just taken keeps armour of its own (setting "settleArmour"): of three IFVs and a tank in it two IFVs stay with
// the garrison, the others are free for the next attack. One that is lost is replaced by another one there that can fight. They
// stay for 15 minutes, longer while the enemy is near; the only one a side has does not stay
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SETTLEARMOUR";
private _c = [west, [
    ["settleIn", true], ["settleArmour", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useArtillery", false], ["useAir", false],
    ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0],
    ["manageDynSim", false], ["dynamicSquads", false], ["useQRF", false], ["operations", false], ["stagedAssaults", false], ["aggression", 1], ["fortifyObjectives", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_prio", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, _prio, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["urban", false], ["ownerTime", time]];
    _o
};
private _base = ["SaBase", [-3500, 0], 1, west] call _fnc_obj;
_base set ["isBase", true];
private _town = ["SaTown", [0, 0], 2.9, west] call _fnc_obj;
private _next = ["SaNext", [1800, 0], 2, east] call _fnc_obj;
private _tid = _town get "id";
private _pos = _town get "pos";
_town set ["prevOwner", east];

private _squads = [0, 1, 2, 3] apply { [west, _pos getPos [30 + 12 * _x, 90 * _x], 6] call AIC_T_squad };
// (the tank stands nearest to the middle)
private _tank = ["B_MBT_01_cannon_F", _pos getPos [60, 45]] call AIC_T_veh;
private _ifvs = [90, 110, 130] apply { ["B_APC_Wheeled_01_cannon_F", _pos getPos [_x, 135 + _x]] call AIC_T_veh };
private _armour = (_ifvs + [_tank]) apply { _x select 1 };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_rec = { (_c get "groupData") getOrDefault [hashValue _this, createHashMap] };
private _fnc_fallen = {
    _town set ["takenTime", time];
    { _town deleteAt _x } forEach ["settle", "settleFree", "settleArmour", "settleArmourAt", "alarmTime", "briefWaits"];
    {
        private _r = _x call _fnc_rec;
        { _r deleteAt _x } forEach ["consolidateUntil", "settles", "settlesAt", "settlesArmour", "rests", "restsAt"];
        { _r set _x } forEach [["task", "ATTACK"], ["objective", _tid], ["taskPos", +_pos], ["taskTime", time - 1000], ["home", _base get "id"], ["garrisonDone", false]];
    } forEach (_squads + _armour);
};
// (two cycles never have the same time in a game, and what the first one marked would count for the second)
private _fnc_cycle = { private _was = time; waitUntil { time > _was }; [_c] call AIC_fnc_settleIn; [_c] call AIC_fnc_settleArmour };
private _fnc_stay = { _armour select { !isNull _x && { "settlesArmour" in (_x call _fnc_rec) } && { ((_x call _fnc_rec) getOrDefault ["settles", -1]) > time } } };
[_id, (_armour findIf { !(((_x call _fnc_rec) getOrDefault ["type", ""]) in ["MECH", "ARMOR"]) }) < 0, format ["the mod knows them as armour: %1", _armour apply { (_x call _fnc_rec) getOrDefault ["type", ""] }]] call AIC_T_check;

// --- off ----------------------------------------------------------------------------------------------------
_set set ["settleArmour", false];
call _fnc_fallen;
call _fnc_cycle;
private _pool = [_c] call AIC_fnc_availableGroups;
[_id, (call _fnc_stay) isEqualTo [] && { count (_armour arrayIntersect _pool) == 4 }, format ["off: all four may go at once (%1)", count (_armour arrayIntersect _pool)]] call AIC_T_check;

// --- on -----------------------------------------------------------------------------------------------------
_set set ["settleArmour", true];
call _fnc_fallen;
call _fnc_cycle;
private _stay = call _fnc_stay;
private _others = _armour - _stay;
[_id, count _stay == 2 && { !((_tank select 1) in _stay) }, format ["on: two of the four stay (%1), the tank is not one of them", count _stay]] call AIC_T_check;
[_id, (_stay findIf { ((_x call _fnc_rec) get "task") isNotEqualTo "DEFEND" || { "rests" in (_x call _fnc_rec) } }) < 0, "they have their order at once"] call AIC_T_check;
_pool = [_c] call AIC_fnc_availableGroups;
[_id, (_stay arrayIntersect _pool) isEqualTo [] && { count (_others arrayIntersect _pool) == count _others }, format ["the other two are free (%1)", count (_others arrayIntersect _pool)]] call AIC_T_check;
private _named = ((_town getOrDefault ["settle", []]) param [5, []]) apply { _x select 0 };
call _fnc_cycle;
[_id, _named isNotEqualTo [] && { (_named arrayIntersect _armour) isEqualTo [] } && { (((_town get "settle") select 5) apply { _x select 0 }) isEqualTo _named }, format ["the squads named for the garrison are counted without them (%1)", count _named]] call AIC_T_check;

// --- a plan with a target in reach ----------------------------------------------------------------------------
[_c] call AIC_fnc_monitorOrders;
[_c, true] call AIC_fnc_garrisonCycle;
[_c] call AIC_fnc_garrisonStatus;
[_id, (_stay findIf { [_c, _x] call AIC_fnc_canLeaveGarrison }) < 0 && { (_others findIf { !([_c, _x] call AIC_fnc_canLeaveGarrison) }) < 0 }, "the town can spare the other two, not these"] call AIC_T_check;
{ _next set _x } forEach [["ownerTime", time], ["reconTime", time], ["estPower", 12]];
_c set ["stance", "OFFENSIVE"];
[_c] call AIC_fnc_scoreObjectives;
private _plan = [_c] call AIC_fnc_allocateForces;
private _go = (_plan select { (_x get "task") isEqualTo "ATTACK" }) apply { _x get "group" };
[_id, (_go arrayIntersect _others) isNotEqualTo [] && { (_plan findIf { (_x get "group") in _stay }) < 0 },
    format ["the next attack takes %1 of the others, these have no other order", count (_go arrayIntersect _others)]] call AIC_T_check;

// --- one is lost, and the third IFV has nothing left to shoot with ------------------------------------------------------------------------------------------------
private _lost = _stay select 0;
private _empty = (_others - [_tank select 1]) select 0;
private _emptyV = objectParent leader _empty;
_emptyV setVehicleAmmo 0;
{ if ((_x select 1) isEqualTo _lost) then { (_x select 0) setDamage 1; deleteVehicle (_x select 0) } } forEach _ifvs;
{ deleteVehicle _x } forEach units _lost;
sleep 1;
call _fnc_cycle;
private _after = call _fnc_stay;
[_id, count _after == 2 && { (_stay select 1) in _after } && { (_tank select 1) in _after } && { !(_empty in _after) },
    format ["one is lost: the tank takes its place (%1 stay), not the IFV without ammunition", count _after]] call AIC_T_check;
_emptyV setVehicleAmmo 1;

// --- how long -----------------------------------------------------------------------------------------------------
private _fnc_enemy = { // that much of the enemy is seen 500 m out
    _c set ["knownEnemies", [createHashMapFromArray [["pos", _pos getPos [500, 90]], ["seenPos", _pos getPos [500, 90]], ["known", []], ["type", "MECH"], ["power", _this], ["count", 1], ["side", east], ["lastSeen", time], ["airborne", false], ["group", grpNull]]]];
};
private _fnc_ago = { private _t = time - _this; _town set ["takenTime", _t]; { if (_x in _town) then { (_town get _x) set [0, _t] } } forEach ["settle", "settleArmour"] };
(AIC_SETTLE_TIME + 60) call _fnc_ago;
6 call _fnc_enemy;
call _fnc_cycle;
private _long = count (call _fnc_stay);
private _met = (_town getOrDefault ["settleArmour", []]) param [3, false];
_c set ["knownEnemies", []];
call _fnc_cycle;
[_id, _long == 2 && { _met } && { (call _fnc_stay) isEqualTo [] } && { !("settleArmour" in _town) }, format ["after 15 minutes they stay while the enemy is near (%1), not without him (%2)", _long, count (call _fnc_stay)]] call AIC_T_check;
call _fnc_fallen;
call _fnc_cycle;
_long = count (call _fnc_stay);
(AIC_SECURE_TIME + 1) call _fnc_ago;
6 call _fnc_enemy;
call _fnc_cycle;
[_id, _long == 2 && { (call _fnc_stay) isEqualTo [] }, "after 30 minutes nobody has to stay any more"] call AIC_T_check;
_c set ["knownEnemies", []];

// --- the only one of the side ----------------------------------------------------------------------------------------
{ if (_x isNotEqualTo (_tank select 1)) then { { deleteVehicle objectParent _x; deleteVehicle _x } forEach units _x } } forEach (_armour select { !isNull _x });
sleep 1;
call _fnc_fallen;
call _fnc_cycle;
[_id, (call _fnc_stay) isEqualTo [] && { (_tank select 1) in ([_c] call AIC_fnc_availableGroups) }, "the only tank of the side goes on"] call AIC_T_check;
