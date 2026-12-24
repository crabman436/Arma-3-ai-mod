// the alarm comes early (setting "earlyAlarm"). A team lies in wait 400 m outside a town (AIC_fnc_ambushWatch):
// two scouts who stand 900 m from the town are no reason to wake anybody; a truck with a squad that stops
// there is (AIC_fnc_watchReport). The team reports it without a shot, only that town is alarmed, the general knows
// at once and the patrol goes to its posts. One alarm for minutes, none for an enemy in a place of his own.
// A patrol in the town reports the same, the men at their posts only with setting "postsLookFar". (900 m: more than 700 m from every post of the town, where a sentry
// raises the alarm in any case.)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "EARLY";
setDate [2035, 6, 21, 12, 0];
private _c = [west, [
    ["earlyAlarm", true], ["ambushes", true], ["layMines", false], ["lateReports", true], ["useArtillery", false], ["useAir", false], ["useTransport", false],
    ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0],
    ["manageDynSim", false], ["dynamicSquads", false], ["fortifyObjectives", false], ["garrisonPerPriority", 0]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["prevOwner", _owner], ["urban", false]];
    _o
};
private _town = ["EaTown", [-2000, 2600] call AIC_T_at, west] call _fnc_obj;
private _other = ["EaOther", [200, 2600] call AIC_T_at, west] call _fnc_obj;
private _tid = _town get "id";
private _pos = _town get "pos";
private _patrol = [west, _pos getPos [40, 180], 8] call AIC_T_squad;
private _post = [west, _pos getPos [40, 90], 8] call AIC_T_squad;
private _far = [west, _other get "pos", 8] call AIC_T_squad;
private _team = [west, _pos getPos [350, 0], 4] call AIC_T_squad;
{ (units _x select 1) addWeapon "Binocular" } forEach [_patrol, _team];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{ (_x call _fnc_rec) set ["home", _tid] } forEach [_patrol, _post, _team];
(_far call _fnc_rec) set ["home", _other get "id"];
[_c, _patrol, "PATROL", _pos, _tid, true] call AIC_fnc_issueOrder;
[_c, _post, "DEFEND", _pos, _tid, true] call AIC_fnc_issueOrder;
[_c, _far, "DEFEND", _other get "pos", _other get "id", true] call AIC_fnc_issueOrder;
[_c, _team, _tid, _pos getPos [400, 0], 0, false, true] call AIC_fnc_orderAmbush;
// (the watch has its own script: its entry is there a moment later)
private _t = time;
waitUntil { sleep 1; _tid in (_c getOrDefault ["ambushes", createHashMap]) || { time - _t > 10 } };
private _entry = (_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_tid, createHashMap];
waitUntil { sleep 1; (_entry getOrDefault ["state", ""]) == "WAIT" || { time - _t > 120 } };
[_id, (_entry getOrDefault ["state", ""]) == "WAIT", format ["the team is in place (%1 m from the town)", round ((leader _team) distance2D _pos)]] call AIC_T_check;
AIC_T_eaFired = 0;
{ _x addEventHandler ["Fired", { AIC_T_eaFired = AIC_T_eaFired + 1 }] } forEach (units _team);

private _fnc_alarm = { _this getOrDefault ["alarmTime", -1e6] };
// waits until the town's alarm is newer than now, s at most -> BOOL
private _fnc_rings = {
    params ["_max", ["_step", {}]];
    private _t0 = time;
    waitUntil { sleep 1; call _step; (_town call _fnc_alarm) >= _t0 || { time - _t0 > _max } };
    (_town call _fnc_alarm) >= _t0
};

// --- two scouts -------------------------------------------------------------------------------------------
private _where = _pos getPos [900, 0];
private _scouts = [east, _where, 2] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false } forEach units _scouts;
_t = time;
waitUntil { sleep 1; ((units _scouts) findIf { (_team knowsAbout _x) > 1.4 }) >= 0 || { time - _t > 180 } };
private _rang = [15] call _fnc_rings;
[_id, !_rang && { (_town call _fnc_alarm) < 0 } && { ((units _scouts) findIf { (_team knowsAbout _x) > 1.4 }) >= 0 }, format ["two scouts 900 m out are seen (%1) and wake nobody", (units _scouts) apply { _team knowsAbout _x }]] call AIC_T_check;
{ deleteVehicle _x } forEach units _scouts;

// --- a truck stops there ----------------------------------------------------------------------------------
private _fnc_truck = {
    params ["_at"];
    (["O_Truck_03_transport_F", _at] call AIC_T_veh) params ["_v", "_g"];
    private _sq = [east, _at getPos [15, 90], 8] call AIC_T_squad;
    { _x moveInCargo _v } forEach units _sq;
    { { _x disableAI "ALL"; _x allowDamage false } forEach units _x } forEach [_g, _sq];
    [_v, _g, _sq]
};
([_where] call _fnc_truck) params ["_truck", "_crew"];
_t = time;
_rang = [120] call _fnc_rings;
[_id, _rang && { ((_town getOrDefault ["alarmPos", [0, 0, 0]]) distance2D _truck) < 100 }, format ["a truck with a squad stops there: alarm after %1 s", round (time - _t)]] call AIC_T_check;
[_id, AIC_T_eaFired == 0 && { (_entry get "state") == "WAIT" }, format ["without a shot, the team stays where it is (%1 shots)", AIC_T_eaFired]] call AIC_T_check;
[_id, (_other call _fnc_alarm) < 0, "the other town is not woken"] call AIC_T_check;
sleep 1;
[_c] call AIC_fnc_gatherIntel;
[_id, ((_c get "knownEnemies") findIf { (_x get "group") isEqualTo _crew }) >= 0, "the general knows it at once, though reports take their time"] call AIC_T_check;
[_c] call AIC_fnc_garrisonCycle;
[_id, ((_patrol call _fnc_rec) get "task") == "DEFEND", format ["the patrol goes to its posts (%1)", (_patrol call _fnc_rec) get "task"]] call AIC_T_check;

// --- one alarm for a while --------------------------------------------------------------------------------
([_where getPos [120, 90]] call _fnc_truck) params ["_truck2"];
[_id, !([25] call _fnc_rings), "a second truck beside it: no new alarm so soon"] call AIC_T_check;
_town set ["alarmTime", time - AIC_WATCH_AGAIN - 5];
_rang = [120] call _fnc_rings;
[_id, _rang && { ((_town getOrDefault ["alarmPos", [0, 0, 0]]) distance2D _truck2) < 200 }, "but some minutes later it is told too"] call AIC_T_check;
_town set ["alarmTime", time - AIC_WATCH_AGAIN - 5];
[_id, !([25] call _fnc_rings), "the same two again: no"] call AIC_T_check;
// a sentry has rung: about the same enemy the team keeps quiet, about one on the other side of the town it does not
private _fnc_sentry = { { _town set _x } forEach [["watchTold", createHashMap], ["watchAlarm", -1e6], ["alarmTime", time - 2], ["alarmPos", _this]] };
private _south = _pos getPos [300, 180];
_where call _fnc_sentry;
[_id, !([25] call _fnc_rings), "a sentry has just reported them: no second alarm"] call AIC_T_check;
_south call _fnc_sentry;
_t = time;
_rang = [60] call _fnc_rings;
[_id, _rang && { ((_town getOrDefault ["alarmPos", [0, 0, 0]]) distance2D _where) < 250 }, format ["he has reported a man on the other side of the town: the team reports the trucks all the same, after %1 s", round (time - _t)]] call AIC_T_check;
_south call _fnc_sentry;
{ _town set [_x, time - AIC_ALARM_REPEAT - 1] } forEach ["alarmTime", "watchAlarm"];
_rang = [60] call _fnc_rings;
[_id, _rang && { ((_town getOrDefault ["alarmPos", [0, 0, 0]]) distance2D _where) < 250 }, "also when the alarm about the other side was their own, a minute ago"] call AIC_T_check;
// he is at home there
private _theirs = ["EaTheirs", _where, east] call _fnc_obj;
_town set ["watchTold", createHashMap];
_town set ["alarmTime", -1e6];
[_id, !([25] call _fnc_rings), "who stands in a place of his own is not coming"] call AIC_T_check;
_theirs set ["owner", sideUnknown];

// --- a patrol ---------------------------------------------------------------------------------------------
{ deleteVehicle _x } forEach units _team;
sleep 1;
[_c] call AIC_fnc_updateGroups;
{ private _g = _x; { _g forgetTarget _x } forEach [_truck, _truck2] } forEach [_patrol, _post];
{ _town deleteAt _x } forEach ["alarmTime", "alertTime", "watchTold"];
[_c, _patrol, "PATROL", _pos, _tid, true] call AIC_fnc_issueOrder;
private _next = 0;
private _fnc_step = { if (time >= _next) then { _next = time + 5; [_c] call AIC_fnc_monitorOrders } };
_t = time;
_rang = [150, _fnc_step] call _fnc_rings;
[_id, _rang, format ["a patrol in the town makes them out too, after %1 s", round (time - _t)]] call AIC_T_check;
_south call _fnc_sentry;
(_patrol call _fnc_rec) deleteAt "watchAt";
_t = time;
_rang = [60, _fnc_step] call _fnc_rings;
[_id, _rang && { ((_town getOrDefault ["alarmPos", [0, 0, 0]]) distance2D _where) < 250 }, format ["and reports them under a sentry's alarm from the other side, after %1 s", round (time - _t)]] call AIC_T_check;
{ _town deleteAt _x } forEach ["alarmTime", "alertTime", "watchTold"];
{ (_x call _fnc_rec) deleteAt "watchAt" } forEach [_patrol, _post];
_set set ["earlyAlarm", false];
[_id, !([40, _fnc_step] call _fnc_rings), "with the setting off nobody looks that far"] call AIC_T_check;

// --- the men at their posts, nobody else is there (setting "postsLookFar") ----------------------------------
_set set ["earlyAlarm", true];
{ deleteVehicle _x } forEach units _patrol;
(units _post select 1) addWeapon "Binocular";
sleep 1;
[_c] call AIC_fnc_updateGroups;
private _postRec = _post call _fnc_rec;
_t = time;
waitUntil { sleep 1; call _fnc_step; (_postRec getOrDefault ["garrisonDone", false]) isEqualTo true || { time - _t > 200 } };
[_id, (_postRec getOrDefault ["garrisonDone", false]) isEqualTo true && { (_postRec get "task") == "DEFEND" }, format ["setup: the other squad is at its posts after %1 s", round (time - _t)]] call AIC_T_check;
{
    _x params ["_on", "_max", "_text"];
    _set set ["postsLookFar", _on];
    { _post forgetTarget _x } forEach [_truck, _truck2];
    { _town deleteAt _x } forEach ["alarmTime", "alertTime", "watchTold"];
    _postRec deleteAt "watchAt";
    _t = time;
    _rang = [_max, _fnc_step] call _fnc_rings;
    [_id, _rang isEqualTo _on, format [_text, round (time - _t)]] call AIC_T_check;
} forEach [
    [false, 60, "the men at their posts do not search that far by default (%1 s)"],
    [true, 200, "with ""postsLookFar"" they make the trucks out too, after %1 s"]
];
