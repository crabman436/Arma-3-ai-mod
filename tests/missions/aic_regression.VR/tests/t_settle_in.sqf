// a town just taken (setting "settleIn"): its garrison is named at once, three whole squads of the eight in it, the worn
// one first. They stay and take the posts and the gun the enemy left, the others are free for the next attack at once and
// take no posts, until the enemy attacks the town. With the setting off all of them hold it for three minutes
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SETTLE";
private _c = [west, [
    ["settleIn", true], ["keepPressure", true], ["takeOver", true], ["keepGunsManned", true], ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useArtillery", false], ["useAir", false],
    ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0],
    ["manageDynSim", false], ["dynamicSquads", false], ["useQRF", false], ["operations", false], ["stagedAssaults", false], ["aggression", 1], ["fortifyObjectives", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_prio", "_owner", "_radius"];
    private _o = [_c, _at call AIC_T_at, _name, _radius, _prio, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["urban", false], ["ownerTime", time]];
    _o
};
private _base = ["SiBase", [-3500, 0], 1, west, 200] call _fnc_obj;
_base set ["isBase", true];
private _town = ["SiTown", [0, 0], 2.9, west, 200] call _fnc_obj;
private _next = ["SiNext", [1800, 0], 2, east, 200] call _fnc_obj;
private _tid = _town get "id";
private _pos = _town get "pos";
_town set ["prevOwner", east];
// (beside a squad that is not one of the three nearest to the middle: it would take the gun if it might)
private _gun = createVehicle ["O_HMG_01_high_F", _pos getPos [85, 180], [], 0, "CAN_COLLIDE"];
_gun setVariable ["AIC_fortSide", east, true];

// eight squads in it, the ninth is still 500 m out
private _squads = [];
for "_i" from 0 to 7 do { _squads pushBack ([west, _pos getPos [30 + 12 * _i, 45 * _i], 6] call AIC_T_squad) };
private _out = [west, _pos getPos [500, 270], 6] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _fnc_rec = { (_c get "groupData") getOrDefault [hashValue _this, createHashMap] };
private _worn = _squads select 7;
// (the town has just fallen: all of them are on the attack)
private _fnc_fallen = {
    _town set ["takenTime", time];
    { _town deleteAt _x } forEach ["settle", "settleFree", "alarmTime", "briefWaits"];
    {
        private _r = _x call _fnc_rec;
        { _r deleteAt _x } forEach ["consolidateUntil", "settles", "settlesAt", "rests", "restsAt", "stays", "passes"];
        { _r set _x } forEach [["task", "ATTACK"], ["objective", _tid], ["taskPos", +_pos], ["taskTime", time - 1000], ["home", _base get "id"], ["garrisonDone", false]];
    } forEach (_squads + [_out]);
    (_worn call _fnc_rec) set ["strength", 0.7];
};
private _fnc_with = { params ["_key"]; _squads select { ((_x call _fnc_rec) getOrDefault [_key, -1]) > time } };
private _fnc_posts = { [_this call _fnc_rec] call AIC_fnc_postsHeld };

// --- off ----------------------------------------------------------------------------------------------------
_set set ["settleIn", false];
call _fnc_fallen;
[_c] call AIC_fnc_settleIn;
[_c] call AIC_fnc_monitorOrders;
private _pool = [_c] call AIC_fnc_availableGroups;
[_id, count (["consolidateUntil"] call _fnc_with) == 8 && { (["settles"] call _fnc_with) isEqualTo [] } && { (_squads arrayIntersect _pool) isEqualTo [] },
    format ["off: all eight squads hold the town (%1), none of them is free (%2)", count (["consolidateUntil"] call _fnc_with), count (_squads arrayIntersect _pool)]] call AIC_T_check;

// --- on: who stays ------------------------------------------------------------------------------------------
_set set ["settleIn", true];
call _fnc_fallen;
[_c] call AIC_fnc_settleIn;
private _stay = ["settles"] call _fnc_with;
private _free = _squads - _stay;
private _named = (_town getOrDefault ["settle", []]) param [5, []];
[_id, count _stay == 3 && { _worn in _stay } && { !((_squads select 4) in _stay) } && { count _named == 3 } && { (_named findIf { !((_x select 0) in _stay) }) < 0 },
    format ["on: %1 squads are named as its garrison, the worn one is one of them (%2)", count _stay, _worn in _stay]] call AIC_T_check;
[_id, (_stay findIf { ((_x call _fnc_rec) get "task") isNotEqualTo "DEFEND" }) < 0, "they have their order at once"] call AIC_T_check;
[_c] call AIC_fnc_briefHolders;
_pool = [_c] call AIC_fnc_availableGroups;
[_id, (_stay arrayIntersect _pool) isEqualTo [] && { count (_free arrayIntersect _pool) == count _free } && { _out in _pool },
    format ["the others are free in the same cycle (%1 of %2), also the one still on its way in (%3)", count (_free arrayIntersect _pool), count _free, _out in _pool]] call AIC_T_check;
[_c] call AIC_fnc_monitorOrders;
_pool = [_c] call AIC_fnc_availableGroups;
[_id, (_free findIf { ((_x call _fnc_rec) get "task") isNotEqualTo "DEFEND" }) < 0 && { count (_free arrayIntersect _pool) == count _free }, "they wait in the town and stay free when their attack is over"] call AIC_T_check;

// --- those still on their way in: a worn squad far out, the other half of a named squad --------------------------------
private _far = _out call _fnc_rec;
private _halfOf = (_stay select 0) call _fnc_rec;
private _teamWas = [_far getOrDefault ["teamId", 0], _halfOf getOrDefault ["teamId", 0]];
{ _far deleteAt _x } forEach ["rests", "restsAt", "consolidateUntil"];
{ _far set _x } forEach [["task", "ATTACK"], ["strength", 0.7]];
{ _x setPosATL ((_pos getPos [AIC_CONSOLIDATE_RANGE + 500, 270]) vectorAdd [2 * _forEachIndex, 0, 0]) } forEach units _out;
[_c] call AIC_fnc_settleIn;
[_id, "rests" in _far && { !("consolidateUntil" in _far) } && { _out in ([_c] call AIC_fnc_availableGroups) }, "a worn squad far out has nothing to rest from there: it is free"] call AIC_T_check;
{ _x set ["teamId", 4711] } forEach [_far, _halfOf];
[_c] call AIC_fnc_settleIn;
[_id, !("rests" in _far) && { "settles" in _halfOf }, "the other half of a named squad is not free, it comes in to join it"] call AIC_T_check;
_far set ["teamId", _teamWas select 0];
_halfOf set ["teamId", _teamWas select 1];
_far set ["strength", 1];
{ _x setPosATL ((_pos getPos [500, 270]) vectorAdd [2 * _forEachIndex, 0, 0]) } forEach units _out;
[_c] call AIC_fnc_settleIn;

// --- who may leave, and a plan with a target in reach ---------------------------------------------------------
[_c, true] call AIC_fnc_garrisonCycle;
[_c] call AIC_fnc_garrisonStatus;
private _may = _free select { [_c, _x] call AIC_fnc_canLeaveGarrison };
private _not = _stay select { [_c, _x] call AIC_fnc_canLeaveGarrison };
[_id, count _may == count _free && { _not isEqualTo [] }, format ["the town can spare all others (%1 of %2) and none of its garrison (%3)", count _may, count _free, count _not]] call AIC_T_check;
{ _next set _x } forEach [["ownerTime", time], ["reconTime", time], ["estPower", 4]];
_c set ["stance", "OFFENSIVE"];
[_c] call AIC_fnc_scoreObjectives;
private _plan = [_c] call AIC_fnc_allocateForces;
private _go = (_plan select { (_x get "task") isEqualTo "ATTACK" }) apply { _x get "group" };
[_id, count (_go arrayIntersect (_free + [_out])) > 0 && { (_plan findIf { (_x get "group") in _stay }) < 0 },
    format ["the next attack takes %1 of the others, nobody of the garrison has another order (%2)", count (_go arrayIntersect (_free + [_out])), count (_go arrayIntersect _stay)]] call AIC_T_check;

// --- the posts and the gun: for the garrison only ---------------------------------------------------------------
private _t0 = time;
private _nextAt = 0;
waitUntil {
    sleep 1;
    if (time >= _nextAt) then { _nextAt = time + 5; { [_c] call _x } forEach [AIC_fnc_settleIn, AIC_fnc_manGuns, AIC_fnc_monitorOrders] };
    (((_town get "settle") select 4) >= 0 && { alive gunner _gun }) || { time - _t0 > 200 }
};
[_id, ((_town get "settle") select 4) >= 0, format ["half of the garrison is at its posts %1 s after the capture", (_town get "settle") select 4]] call AIC_T_check;
[_id, alive gunner _gun && { (group gunner _gun) in _stay }, format ["one of them mans the gun the enemy left (%1 s)", round (time - _t0)]] call AIC_T_check;
private _in = _free select { (_x call _fnc_posts) > 0 };
[_id, _in isEqualTo [] && { count (["rests"] call _fnc_with) == count _free }, format ["none of the others has a post (%1)", count _in]] call AIC_T_check;

// --- the enemy attacks the town: those who are still there are called back ------------------------------------------
private _fnc_alarm = { // that much of the enemy is seen 450 m out
    _town set ["alarmTime", time];
    _c set ["knownEnemies", [createHashMapFromArray [["pos", _pos getPos [450, 90]], ["seenPos", _pos getPos [450, 90]], ["known", []], ["type", "INF"], ["power", _this], ["count", _this], ["side", east], ["lastSeen", time], ["airborne", false], ["group", grpNull]]]];
    [_c] call AIC_fnc_settleIn;
    _pool = [_c] call AIC_fnc_availableGroups;
};
1 call _fnc_alarm;
[_id, count (_free arrayIntersect _pool) == count _free, "an alarm because of one man calls nobody back"] call AIC_T_check;
8 call _fnc_alarm;
private _back = _free arrayIntersect (["consolidateUntil"] call _fnc_with);
[_id, count _back == count _free && { (_free arrayIntersect _pool) isEqualTo [] }, format ["an alarm because of a squad: all others stay as well (%1 of %2)", count _back, count _free]] call AIC_T_check;
_t0 = time;
waitUntil { sleep 3; [_c] call AIC_fnc_monitorOrders; (_free findIf { (_x call _fnc_posts) == 0 }) < 0 || { time - _t0 > 40 } };
_in = _free select { (_x call _fnc_posts) > 0 };
[_id, count _in == count _free, format ["and are sent to posts (%1 of %2 squads after %3 s)", count _in, count _free, round (time - _t0)]] call AIC_T_check;
_town set ["alarmTime", time - 1000];
_c set ["knownEnemies", []];

// --- a squad of the garrison is lost ------------------------------------------------------------------------------
private _lost = _stay select 0;
{ deleteVehicle _x } forEach units _lost;
sleep 1;
{ (_x call _fnc_rec) deleteAt "consolidateUntil" } forEach _free;
[_c] call AIC_fnc_settleIn;
_named = ((_town get "settle") select 5) apply { _x select 0 };
[_id, count _named == 3 && { !(_lost in _named) } && { count (_named arrayIntersect _free) == 1 }, format ["one of its squads is lost: another one takes its place (%1 squads, %2 of them new)", count _named, count (_named arrayIntersect _free)]] call AIC_T_check;

// --- dug in, and the time is over -----------------------------------------------------------------------------------
_town set ["fort", createHashMapFromArray [["done", true], ["objects", []]]];
[_c] call AIC_fnc_settleIn;
[_id, (["settles"] call _fnc_with) isEqualTo [] && { ((_town get "settle") select 6) >= 0 }, format ["it is dug in after %1 s: nobody has to stay any more", (_town get "settle") select 6]] call AIC_T_check;
private _logged = [_c, (_named select 0) call _fnc_rec, _gun] call AIC_fnc_vehPostLog;
_gun setVariable ["AIC_vehPost", [getPosATL _gun, 0]];
[_id, !_logged && { [_c, (_named select 0) call _fnc_rec, _gun] call AIC_fnc_vehPostLog }, "the log says when a vehicle stands at its post in a town just taken"] call AIC_T_check;
{ _town set [_x, time - AIC_SETTLE_TIME - 1] } forEach ["takenTime"];
(_town get "settle") set [0, _town get "takenTime"];
[_c] call AIC_fnc_settleIn;
[_id, !("settle" in _town) && { !("settleFree" in _town) }, "15 minutes after the capture it is a place like any other"] call AIC_T_check;
deleteVehicle _gun;
