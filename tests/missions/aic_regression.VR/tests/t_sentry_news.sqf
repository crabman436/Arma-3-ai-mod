// a sentry reports what he sees, not what he remembers (AIC_fnc_sentryWatch): an enemy in view of a town rings the
// alarm, and again a minute later while he stays. Then he is behind walls 60 m farther on, where nobody sees him; the
// game keeps him in the sentries' list for minutes, at the spot where he was seen last (2.5 km away it forgets him in
// seconds: that shows nothing). No more alarms for him, and the garrison digs in. When he is back the alarm comes at once. Squads that take the place over and
// remember him from before do not ring for him either, nor does anybody for a gun car in view whose crew is dead
#include "\z\aic\addons\main\script_component.hpp"

private _id = "NEWS";
setDate [2035, 6, 21, 12, 0];
private _c = [west, [
    ["takeOver", true], ["fortifyObjectives", false], ["earlyAlarm", false], ["huntIntruders", false], ["useArtillery", false], ["useAir", false], ["useTransport", false],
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
{ _x setVariable ["AIC_sentry", true] } forEach ((units _g) select [1, 2]);
// (with those the garrison has posted itself)
private _sentries = (units _g) select { _x getVariable ["AIC_sentry", false] };
private _fnc_look = { { _x doWatch (_pos getPos [300, 0]) } forEach units _g };
call _fnc_look;
[_id, _rec getOrDefault ["garrisonDone", false], format ["setup: the garrison is in place after %1 s", round (time - _t0)]] call AIC_T_check;

private _foe = leader ([east, _pos getPos [2500, 180], 1] call AIC_T_squad);
_foe allowDamage false;
_foe disableAI "ALL";
private _here = _pos getPos [230, 0];
private _walls = [];
// out of sight on this side of the town: four containers round him, then he is moved in
private _fnc_hide = {
    params ["_man", "_dir"];
    private _at = _pos getPos [240, _dir];
    {
        private _w = createVehicle ["Land_Cargo20_grey_F", _at getPos [4, _x], [], 0, "CAN_COLLIDE"];
        _w setDir _x;
        _w enableSimulation false;
        _walls pushBack _w;
    } forEach [0, 90, 180, 270];
    _man setPosATL _at;
};
private _fnc_open = { { deleteVehicle _x } forEach _walls; _walls resize 0 };
private _fnc_listed = { params ["_man"]; (_sentries findIf { _man in (_x targets [false, AIC_SENTRY_RANGE, [east]]) }) >= 0 };
private _fnc_seen = { params ["_man"]; selectMax (_sentries apply { (_x targetKnowledge _man) select 2 }) };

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
// -> [s until a sentry sees him, s until the alarm], -1 = not
private _fnc_ring = {
    private _from = time;
    private _had = _obj getOrDefault ["alarmTime", -1e6];
    private _eyes = -1;
    [120, {
        if (_eyes < 0 && { (_foe call _fnc_seen) > _from }) then { _eyes = time - _from };
        (_obj getOrDefault ["alarmTime", -1e6]) > _had || { _eyes >= 0 && { time - _from - _eyes > 14 } }
    }] call _fnc_run;
    private _at = _obj getOrDefault ["alarmTime", -1e6];
    [_eyes, [-1, _at - _from] select (_at > _had)]
};
private _fnc_rings = {
    params ["_what"];
    private _began = time;
    (call _fnc_ring) params ["_eyes", "_bell"];
    // (an alarm before anybody has seen him again is one for the memory)
    private _mem = selectMax ((units _g) apply { (_x targetKnowledge _foe) select 2 });
    if (_eyes < 0 && { _bell >= 0 } && { _mem > 0 } && { _mem <= _began }) exitWith {
        [_id, false, format ["%1: the alarm comes after %2 s, but nobody has seen him since %3 s before", _what, _bell toFixed 1, (_began - _mem) toFixed 1]] call AIC_T_check;
    };
    if (_eyes < 0) exitWith { [_id, format ["%1: no sentry has seen him in 120 s (alarm after %2 s, -1 = none), what the mod makes of it is not checked", _what, _bell toFixed 1]] call AIC_T_skip };
    [_id, _bell >= 0 && { _bell - _eyes <= 12 }, format ["%1: a sentry sees him after %2 s, the alarm comes after %3 s (-1 = not)", _what, _eyes toFixed 1, _bell toFixed 1]] call AIC_T_check;
};
"he is in view" call _fnc_rings;
private _r = [];
private _first = _obj getOrDefault ["alarmTime", -1];
if (_first < 0) then {
    [_id, "he stays in view: no first alarm, the second one is not checked"] call AIC_T_skip;
} else {
    _r = [AIC_ALARM_REPEAT + 12 + 5, { (_obj getOrDefault ["alarmTime", -1]) > _first }] call _fnc_run;
    private _gap = (_obj getOrDefault ["alarmTime", -1]) - _first;
    [_id, _gap >= AIC_ALARM_REPEAT && { _gap <= AIC_ALARM_REPEAT + 12 + 5 }, format ["he stays in view: again %1 s after the first alarm (0 = not), a sentry saw him %2 s ago", _gap toFixed 1,
        (time - (_foe call _fnc_seen)) toFixed 1]] call AIC_T_check;
};

// --- gone ---------------------------------------------------------------------------------------------------
// (seen until now: one more alarm for that is right. Only from here on they may dig in)
[_foe, -35] call _fnc_hide;
(_c get "settings") set ["fortifyObjectives", true];
private _last = time;
private _kept = 0;
_r = [280, { if (_foe call _fnc_listed) then { _kept = time - _last }; false }] call _fnc_run;
if (_kept < 140 && { ({ _x > 65 } count (_r select 0)) == 0 }) then {
    [_id, format ["he is gone: the game forgot him after %1 s, nobody could ring for a memory (alarms after %2 s)", round _kept, _r select 0]] call AIC_T_skip;
} else {
    [_id, ({ _x > 65 } count (_r select 0)) == 0, format ["he is gone and in their list for %1 s: nobody rings for a memory (alarms after %2 s)", round _kept, _r select 0]] call AIC_T_check;
};
[_id, (_r select 1) >= 0, format ["and the garrison digs in (after %1 s, -1 = not in %2 s; last contact %3 s ago, %4 enemies known)", _r select 1, round (time - _last),
    round (time - (_rec getOrDefault ["lastEngaged", -1e6])), count (_c getOrDefault ["knownEnemies", []])]] call AIC_T_check;

// --- back ---------------------------------------------------------------------------------------------------
call _fnc_look;
_foe setPosATL (_pos getPos [240, 5]);
call _fnc_open;
"he is back" call _fnc_rings;

// --- a memory from before this garrison ---------------------------------------------------------------------
[_foe, -35] call _fnc_hide;
sleep 100;
call _fnc_forget;
private _known = _foe call _fnc_listed;
_r = [20] call _fnc_run;
if (!_known && { (_r select 0) isEqualTo [] }) then {
    [_id, "the sentries have forgotten him after 100 s: squads that bring a memory along are not checked"] call AIC_T_skip;
} else {
    [_id, (_r select 0) isEqualTo [], format ["the place has had no alarm yet, they remember him from 100 s ago: nobody rings (%1)", _r select 0]] call AIC_T_check;
};
// (2.5 km away he is forgotten)
_foe setPosATL (_pos getPos [2500, 180]);
call _fnc_open;

// --- four at once: an alarm names three ---------------------------------------------------------------------
// (nobody is a sentry until all four are seen, and lately: what is older than AIC_SENTRY_FRESH is no news)
{ _x setVariable ["AIC_sentry", false] } forEach _sentries;
private _four = [0, 1, 2, 3] apply { leader ([east, _pos getPos [230 + 5 * _x, -6 + 4 * _x], 1] call AIC_T_squad) };
{ _x allowDamage false; _x disableAI "ALL" } forEach _four;
[120, { (_four findIf { (_x call _fnc_seen) <= time - 30 }) < 0 }] call _fnc_run;
private _met = { (_x call _fnc_seen) > time - 30 } count _four;
call _fnc_forget;
{ _x setVariable ["AIC_sentry", true] } forEach _sentries;
[15, { "alarmTime" in _obj }] call _fnc_run;
private _named = +(_obj getOrDefault ["alarmTargets", []]);
{ [_x, [-60, -40, 40, 60] select _forEachIndex] call _fnc_hide } forEach _four;
private _fourth = (_four - _named) param [0, objNull];
if (_met < 4) then {
    [_id, format ["four in view: the sentries saw %1 of 4 (the alarm named %2): not checked", _met, count _named]] call AIC_T_skip;
} else {
    [_id, count _named == 3, format ["four in view: the first alarm names three (%1)", count _named]] call AIC_T_check;
};
if (_met >= 4 && { count _named == 3 } && { !isNull _fourth }) then {
    _last = time;
    _kept = 0;
    _r = [150, { if (_fourth call _fnc_listed) then { _kept = time - _last }; false }] call _fnc_run;
    if (_kept < 75 && { count (_r select 0) <= 1 }) then {
        [_id, format ["four in view, three named, all gone: the game forgot the fourth after %1 s, he is not checked (alarms after %2 s)", round _kept, _r select 0]] call AIC_T_skip;
    } else {
        [_id, count (_r select 0) == 1 && { (_obj getOrDefault ["alarmTargets", []]) isEqualTo [_fourth] }, format ["four in view, three named, all gone, the fourth in their list for %1 s: one more alarm, for him alone (alarms after %2 s, the last named %3)",
            round _kept, _r select 0, count (_obj getOrDefault ["alarmTargets", []])]] call AIC_T_check;
    };
};
{ deleteVehicle _x } forEach _four;
call _fnc_open;

// --- a gun car, then its crew is dead -----------------------------------------------------------------------
(["O_MRAP_02_hmg_F", _pos getPos [260, 355]] call AIC_T_veh) params ["_car", "_crew"];
_car allowDamage false;
{ _x allowDamage false; _x disableAI "ALL" } forEach units _crew;
call _fnc_forget;
_r = [40, { "alarmTime" in _obj }] call _fnc_run;
[_id, (_r select 0) isNotEqualTo [], format ["a gun car in view rings (%1 s)", _r select 0]] call AIC_T_check;
{ _x allowDamage true; _x setDamage 1 } forEach units _crew;
sleep 2;
// (the next alarm may come AIC_ALARM_REPEAT after the last one: only a car that is listed longer than that shows something)
_last = time;
_kept = 0;
_r = [100, { if (_car call _fnc_listed) then { _kept = time - _last }; false }] call _fnc_run;
if (_kept < 70 && { (_r select 0) isEqualTo [] }) then {
    [_id, format ["its crew is dead: the game lists the car for %1 s only, nobody could ring for it", round _kept]] call AIC_T_skip;
} else {
    [_id, (_r select 0) isEqualTo [] && { ((crew _car) findIf { alive _x }) < 0 }, format ["its crew is dead, it still stands there and in their list for %2 s: nobody rings (%1)", _r select 0, round _kept]] call AIC_T_check;
};
deleteVehicle _car;
{ deleteVehicle _x } forEach ((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]);
deleteVehicle _foe;
