// a sentry reports what he sees, not what he remembers (AIC_fnc_sentryWatch): an enemy in view of a town rings the
// alarm, and again a minute later while he stays. Then he is 2 km away: no more alarms for him, and the garrison digs
// in as if he had never been there. When he is back the alarm comes at once. Squads that take the place over and
// remember him from before do not ring for him either, nor does anybody for a gun car in view whose crew is dead
#include "\z\aic\addons\main\script_component.hpp"

private _id = "NEWS";
setDate [2035, 6, 21, 12, 0];
private _c = [west, [
    ["takeOver", true], ["fortifyObjectives", true], ["earlyAlarm", false], ["huntIntruders", false], ["useArtillery", false], ["useAir", false], ["useTransport", false],
    ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0], ["manageDynSim", false],
    ["replanOnContact", false], ["dynamicSquads", false], ["garrisonPerPriority", 0], ["garrisonLife", false]
]] call AIC_T_cmd;
private _pos = [1500, 2400] call AIC_T_at;
_pos = [_pos select 0, _pos select 1, 0];
private _obj = [_c, _pos, "NwTown", 120, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", east], ["urban", false], ["fortHeldSince", time - 1000]];
private _oid = _obj get "id";
private _g = [west, _pos getPos [15, 180], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _g, createHashMap];
[_c, _g, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder;
_rec set ["home", _oid];
private _t0 = time;
waitUntil { sleep 3; [_c] call AIC_fnc_monitorOrders; (_rec getOrDefault ["garrisonDone", false]) || { time - _t0 > 120 } };
private _sentries = (units _g) select [1, 2];
{ _x setVariable ["AIC_sentry", true] } forEach _sentries;
private _fnc_look = { { _x doWatch (_pos getPos [300, 0]) } forEach units _g };
call _fnc_look;
[_id, _rec getOrDefault ["garrisonDone", false], format ["setup: the garrison is in place after %1 s", round (time - _t0)]] call AIC_T_check;

private _foe = leader ([east, _pos getPos [2500, 180], 1] call AIC_T_squad);
_foe allowDamage false;
_foe disableAI "ALL";
private _here = _pos getPos [230, 0];
private _away = _pos getPos [2500, 180];

private _fnc_built = { count ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]) };
// cycles for s seconds, or until _stop -> [times of the alarms, s from the start; s until something was built, -1 = not]
private _fnc_run = {
    params ["_max", ["_stop", { false }]];
    private _t0 = time;
    private _next = 0;
    private _was = _obj getOrDefault ["alarmTime", -1e6];
    private _rang = [];
    private _dug = -1;
    waitUntil {
        sleep 1;
        if (time >= _next) then {
            _next = time + 5;
            [_c] call AIC_fnc_updateGroups;
            [_c] call AIC_fnc_gatherIntel;
            [_c] call AIC_fnc_monitorOrders;
            [_c] call AIC_fnc_fortifyCycle;
            private _at = _obj getOrDefault ["alarmTime", -1e6];
            if (_at > _was) then { _was = _at; _rang pushBack round (_at - _t0) };
            if (_dug < 0 && { call _fnc_built > 0 }) then { _dug = round (time - _t0) };
        };
        call _stop || { time - _t0 > _max }
    };
    [_rang, _dug]
};
private _fnc_forget = { { _obj deleteAt _x } forEach ((keys _obj) select { _x in ["alarmTime", "alarmPos", "alarmTargets", "alertTime", "sentryTime", "alarmHeard"] }) };

// --- in view ------------------------------------------------------------------------------------------------
_foe setPosATL _here;
_foe setDir 180;
// (how fast a man notices him is the game's: the alarm counts from the moment a sentry has seen him, two cycles of
// _fnc_run at most, 12 s; the second one from the first)
private _from = time;
private _eyes = -1;
private _fnc_seen = { selectMax (_sentries apply { (_x targetKnowledge _foe) select 2 }) };
private _r = [120, {
    if (_eyes < 0 && { call _fnc_seen > 0 }) then { _eyes = time - _from };
    "alarmTime" in _obj || { _eyes >= 0 && { time - _from - _eyes > 14 } }
}] call _fnc_run;
private _first = _obj getOrDefault ["alarmTime", -1];
if (_eyes < 0) then {
    [_id, format ["he is in view: no sentry has seen him in %1 s (alarms: %2), what the mod makes of it is not checked", round (time - _from), _r select 0]] call AIC_T_skip;
} else {
    [_id, _first >= 0 && { _first - _from - _eyes <= 12 }, format ["he is in view: a sentry sees him after %1 s, the alarm comes after %2 s", _eyes toFixed 1, if (_first < 0) then { "-" } else { (_first - _from) toFixed 1 }]] call AIC_T_check;
};
if (_first < 0) then {
    [_id, "he stays in view: no first alarm, the second one is not checked"] call AIC_T_skip;
} else {
    _r = [AIC_ALARM_REPEAT + 12 + 5, { (_obj getOrDefault ["alarmTime", -1]) > _first }] call _fnc_run;
    private _gap = (_obj getOrDefault ["alarmTime", -1]) - _first;
    [_id, _gap >= AIC_ALARM_REPEAT && { _gap <= AIC_ALARM_REPEAT + 12 + 5 }, format ["he stays in view: again %1 s after the first alarm (0 = not), a sentry saw him %2 s ago", _gap toFixed 1,
        (time - (call _fnc_seen)) toFixed 1]] call AIC_T_check;
};

// --- gone ---------------------------------------------------------------------------------------------------
// (seen until now: one more alarm for that is right)
_foe setPosATL _away;
private _last = time;
_r = [280] call _fnc_run;
[_id, ({ _x > 65 } count (_r select 0)) == 0, format ["he is gone: nobody rings for a memory (alarms after %1 s)", _r select 0]] call AIC_T_check;
[_id, (_r select 1) >= 0, format ["and the garrison digs in (after %1 s, -1 = not in %2 s; last contact %3 s ago, %4 enemies known)", _r select 1, round (time - _last),
    round (time - (_rec getOrDefault ["lastEngaged", -1e6])), count (_c getOrDefault ["knownEnemies", []])]] call AIC_T_check;

// --- back ---------------------------------------------------------------------------------------------------
call _fnc_look;
private _was = _obj getOrDefault ["alarmTime", -1e6];
_foe setPosATL (_pos getPos [240, 5]);
_r = [40, { (_obj getOrDefault ["alarmTime", -1e6]) > _was }] call _fnc_run;
[_id, (_r select 0) isNotEqualTo [] && { ((_r select 0) select 0) <= 20 }, format ["he is back: the alarm comes at once (%1 s)", _r select 0]] call AIC_T_check;

// --- a memory from before this garrison ---------------------------------------------------------------------
_foe setPosATL _away;
sleep 100;
call _fnc_forget;
private _known = _sentries findIf { _foe in (_x targets [false, AIC_SENTRY_RANGE, [east]]) };
_r = [20] call _fnc_run;
if (_known < 0) then {
    [_id, "the sentries have forgotten him after 100 s: squads that bring a memory along are not checked"] call AIC_T_skip;
} else {
    [_id, (_r select 0) isEqualTo [], format ["the place has had no alarm yet, they remember him from 100 s ago: nobody rings (%1)", _r select 0]] call AIC_T_check;
};

// --- four at once: an alarm names three ---------------------------------------------------------------------
call _fnc_forget;
private _four = [0, 1, 2, 3] apply { leader ([east, _pos getPos [2500, 170 + 5 * _x], 1] call AIC_T_squad) };
{ _x allowDamage false; _x disableAI "ALL"; _x setPosATL (_pos getPos [230 + 5 * _forEachIndex, -6 + 4 * _forEachIndex]) } forEach _four;
_r = [60, { "alarmTime" in _obj }] call _fnc_run;
private _named = count (_obj getOrDefault ["alarmHeard", []]);
private _met = { private _m = _x; (_sentries findIf { ((_x targetKnowledge _m) select 2) > 0 }) >= 0 } count _four;
{ _x setPosATL (_pos getPos [2500, 170 + 5 * _forEachIndex]) } forEach _four;
private _r2 = [150] call _fnc_run;
if (_named != 3 || { _met < 4 }) then {
    [_id, format ["four in view: the first alarm named %1, the sentries saw %2 of 4: the fourth is not checked", _named, _met]] call AIC_T_skip;
} else {
    [_id, count (_r2 select 0) == 1 && { count (_obj getOrDefault ["alarmHeard", []]) == 4 }, format ["four in view, three named, all gone: one more alarm, for the fourth (%1 s), then none", _r2 select 0]] call AIC_T_check;
};
{ deleteVehicle _x } forEach _four;

// --- a gun car, then its crew is dead -----------------------------------------------------------------------
(["O_MRAP_02_hmg_F", _pos getPos [260, 355]] call AIC_T_veh) params ["_car", "_crew"];
_car allowDamage false;
{ _x allowDamage false; _x disableAI "ALL" } forEach units _crew;
call _fnc_forget;
_r = [40, { "alarmTime" in _obj }] call _fnc_run;
[_id, (_r select 0) isNotEqualTo [], format ["a gun car in view rings (%1 s)", _r select 0]] call AIC_T_check;
{ _x allowDamage true; _x setDamage 1 } forEach units _crew;
sleep 2;
_r = [100] call _fnc_run;
[_id, (_r select 0) isEqualTo [] && { ((crew _car) findIf { alive _x }) < 0 }, format ["its crew is dead, it still stands there: nobody rings (%1; in the list of the sentries: %2)", _r select 0,
    { _car in (_x targets [false, AIC_SENTRY_RANGE, [east]]) } count _sentries]] call AIC_T_check;
deleteVehicle _car;
{ deleteVehicle _x } forEach ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]);
deleteVehicle _foe;
