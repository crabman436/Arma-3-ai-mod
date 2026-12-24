// somebody goes after an intruder (setting "huntIntruders", AIC_fnc_huntCycle / huntWatch): one enemy gun car
// drives into a base of ours. An armed vehicle and a team with launchers go for it from two sides, the others
// stay where they are; then all clear, and the men are back with their squad. Of his comrades far outside
// nobody learns anything. Many of them, a strong one, or no team that can deal with them alone, or a group lost
// just now: everybody stays at his post. The quick-reaction force keeps its job meanwhile (setting "qrfKeepTime").
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HUNT";
private _c = [west, [
    ["huntIntruders", true], ["useArtillery", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0], ["manageDynSim", false], ["replanOnContact", false], ["dynamicSquads", true]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _obj = [_c, [0, 0] call AIC_T_at, "HnBase", 150, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", west], ["isBase", true], ["urban", false]];
private _oid = _obj get "id";
private _pos = _obj get "pos";
private _squad = [west, [-60, 0] call AIC_T_at, 10] call AIC_T_realSquad;
private _other = [west, [0, -80] call AIC_T_at, 8] call AIC_T_squad;
(["B_APC_Wheeled_01_cannon_F", [-110, 40] call AIC_T_at] call AIC_T_veh) params ["_apc", "_apcG"];
_apc setDir 90;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_task = { (_this call _fnc_rec) getOrDefault ["task", ""] };
{ [_c, _x, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder; (_x call _fnc_rec) set ["home", _oid] } forEach [_squad, _other, _apcG];
private _t = time;
waitUntil { sleep 5; [_c] call AIC_fnc_monitorOrders; ([_squad, _other] findIf { !((_x call _fnc_rec) getOrDefault ["garrisonDone", false]) }) < 0 || { time - _t > 100 } };
diag_log text format ["AIC_TEST|%1|INFO|in position after %2 s", _id, round (time - _t)];
// one man on watch, with the launcher of the squad's light anti-tank man, and one at a machine gun
private _sentry = (units _squad) select ((units _squad) findIf { secondaryWeapon _x isNotEqualTo "" });
_sentry setVariable ["AIC_sentry", true];
private _gun = createVehicle ["B_HMG_01_high_F", [-70, -30] call AIC_T_at, [], 0, "NONE"];
private _gunner = (units _squad) select ((units _squad) findIf { _x isNotEqualTo leader _squad && { secondaryWeapon _x isEqualTo "" } });
_gunner setVariable ["AIC_gunnerOf", _gun];
_gunner assignAsGunner _gun;
_gunner moveInGunner _gun;

// --- the intruder: he shoots at nobody, and nothing happens to him before he is told to -------------------
(["O_MRAP_02_hmg_F", [450, 0] call AIC_T_at] call AIC_T_veh) params ["_car", "_foe"];
_car setDir 270;
_car allowDamage false;
{ private _u = _x; _u allowDamage false; { _u disableAI _x } forEach ["TARGET", "AUTOTARGET", "AUTOCOMBAT"] } forEach units _foe;
_foe setBehaviour "CARELESS";
_foe setCombatMode "BLUE";
_foe addWaypoint [[190, 0] call AIC_T_at, 0];
private _crew = units _foe;
// one of his comrades far behind: nobody has seen him
private _mate = _foe createUnit ["O_Soldier_F", [2200, 900] call AIC_T_at, [], 0, "NONE"];
_mate disableAI "ALL";
_t = time;
waitUntil { sleep 1; (_car distance2D _pos) < 320 || { time - _t > 60 } };
private _fnc_known = {
    params ["_power", "_type"];
    _c set ["knownEnemies", [createHashMapFromArray [["pos", getPosATL _car], ["lastSeen", time], ["type", _type], ["power", _power], ["group", _foe], ["known", [_car]]]]];
};

// no alarm, too strong, setting off: nobody leaves his post
[3, "MOTOR"] call _fnc_known;
private _n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 0, format ["no alarm: nobody goes (%1)", _n]] call AIC_T_check;
[_c, _squad, _obj, getPosATL _car, [_car], "a sentry spotted a gun car"] call AIC_fnc_raiseAlarm;
[20, "ARMOR"] call _fnc_known;
_n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 0, format ["too strong: everybody stays at his post (%1)", _n]] call AIC_T_check;
_set set ["huntIntruders", false];
[3, "MOTOR"] call _fnc_known;
_n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 0, format ["with the setting off nobody goes (%1)", _n]] call AIC_T_check;
_set set ["huntIntruders", true];
// the one who was seen is dead, of the others of his group nobody knows
private _fallen = _foe createUnit ["O_Soldier_F", [120, 60] call AIC_T_at, [], 0, "NONE"];
_fallen setDamage 1;
[3, "INF"] call _fnc_known;
((_c get "knownEnemies") select 0) set ["known", [_fallen]];
_obj set ["alarmTargets", [_fallen]];
_n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 0, format ["who was seen is dead: nobody leaves his post for him (%1)", _n]] call AIC_T_check;
_obj set ["alarmTargets", [_car]];

// --- the report is still on its way to the general: who raised the alarm knows of him all the same --------
_c set ["knownEnemies", []];
private _token = _squad getVariable ["AIC_orderToken", 0];
_n = [_c] call AIC_fnc_huntCycle;
private _hunters = +(_obj getOrDefault ["hunters", []]);
private _i = _hunters findIf { _x isNotEqualTo _apcG };
private _team = if (_i < 0) then { grpNull } else { _hunters select _i };
[_id, _n == 2 && { _apcG in _hunters } && { !isNull _team } && { ([_apcG, _team] findIf { (_x call _fnc_task) isNotEqualTo "PURSUE" }) < 0 },
    format ["the APC and a team go after him (%1 groups: %2)", _n, _hunters apply { groupId _x }]] call AIC_T_check;
[_id, count units _team == AIC_HUNT_MEN && { ((units _team) findIf { secondaryWeapon _x isNotEqualTo "" }) >= 0 } && { !(_sentry in units _team) } && { !((leader _squad) in units _team) },
    format ["%1 men with a launcher, the sentry stays (%2)", count units _team, (units _team) apply { typeOf _x }]] call AIC_T_check;
[_id, _gunner in units _squad && { (objectParent _gunner) isEqualTo _gun }, format ["the man at the machine gun stays there (%1)", typeOf objectParent _gunner]] call AIC_T_check;
private _sr = _squad call _fnc_rec;
[_id, ([_squad, _other] findIf { (_x call _fnc_task) isNotEqualTo "DEFEND" }) < 0 && { (_squad getVariable ["AIC_orderToken", 0]) == _token } && { _sr getOrDefault ["garrisonDone", false] },
    "the others keep their positions"] call AIC_T_check;

// --- from two sides -----------------------------------------------------------------------------------------
private _apcRec = _apcG call _fnc_rec;
{ _apcRec set _x } forEach [["role", "QRF"], ["qrfBase", _oid], ["qrfSince", time]];
// (the APC does not fire until he can be hurt: with him in its sights it stands and shoots, for as long as he
// lives, and nobody could tell whether it would go round him)
private _aboard = units _apcG;
{ private _u = _x; { _u disableAI _x } forEach ["TARGET", "AUTOTARGET"]; _u doWatch objNull } forEach _aboard;
AIC_T_apcShots = 0;
private _shots = _apc addEventHandler ["Fired", { AIC_T_apcShots = AIC_T_apcShots + 1 }];
private _fnc_step = {
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_gatherIntel;
    [_c] call AIC_fnc_huntCycle;
    [_c] call AIC_fnc_monitorOrders;
    [_c] call AIC_fnc_garrisonCycle;
    // (it notes that the team is out and has to come back, "rejoin")
    [_c] call AIC_fnc_teamCycle;
};
private _fnc_apart = {
    private _a = abs ((((_car getDir _apc) - (_car getDir leader _team)) + 540) % 360 - 180);
    [_a, _car distance2D _apc, _car distance2D leader _team]
};
private _fnc_goal = { private _p = (_this call _fnc_rec) getOrDefault ["taskPos", []]; if (count _p < 2) then { -1 } else { round (_p distance2D _car) } };
_t = time;
private _best = [0, 0, 0];
private _told = -100;
private _role = true;
waitUntil {
    sleep 3;
    private _now = call _fnc_apart;
    if ((_now select 1) < 350 && { (_now select 2) < 260 } && { (_now select 0) > (_best select 0) }) then { _best = _now };
    if (time - _told > 12) then {
        _told = time;
        call _fnc_step;
        if ((_apcRec getOrDefault ["role", ""]) isNotEqualTo "QRF") then { _role = false };
        diag_log text format ["AIC_TEST|%1|INFO|%2 s: %3 deg apart, the APC %4 m from him (%5, goal %6 m from him), the team %7 m (%8, goal %9 m)", _id, round (time - _t), round (_now select 0),
            round (_now select 1), _apcG call _fnc_task, _apcG call _fnc_goal, round (_now select 2), _team call _fnc_task, _team call _fnc_goal];
        diag_log text format ["AIC_TEST|%1|INFO|the men of the team are %2 m from him; the APC: %3 km/h, %4, %5 shots", _id, (units _team) apply { round (_x distance2D _car) },
            round speed _apc, behaviour leader _apcG, AIC_T_apcShots];
    };
    (_best select 0) > 60 || { time - _t > 120 }
};
[_id, (_best select 0) > 60, format ["they have him from two sides after %1 s: %2 degrees apart, the APC %3 m and the team %4 m from him", round (time - _t), round (_best select 0), round (_best select 1), round (_best select 2)]] call AIC_T_check;
[_id, _role, "the quick-reaction force keeps its job on the hunt"] call AIC_T_check;

// --- the end of him -----------------------------------------------------------------------------------------
_apc removeEventHandler ["Fired", _shots];
{ private _u = _x; { _u enableAI _x } forEach ["TARGET", "AUTOTARGET"] } forEach _aboard;
_car allowDamage true;
{ _x allowDamage true } forEach _crew;
_t = time;
_told = time;
waitUntil {
    sleep 2;
    if (time - _told > 12) then { _told = time; call _fnc_step };
    (_crew findIf { alive _x }) < 0 || { time - _t > 120 }
};
[_id, (_crew findIf { alive _x }) < 0, format ["he is dead after %1 s (%2 of %3 alive in the team)", round (time - _t), { alive _x } count units _team, AIC_HUNT_MEN]] call AIC_T_check;
{ _x setDamage 1 } forEach _crew;
_t = time;
waitUntil { sleep 1; ([_apcG, _team] findIf { (_x call _fnc_task) isEqualTo "PURSUE" }) < 0 || { time - _t > 20 } };
[_id, ([_apcG, _team] findIf { (_x call _fnc_task) isNotEqualTo "DEFEND" }) < 0 && { (_obj getOrDefault ["alarmTime", 0]) < 0 } && { !("hunters" in _obj) } && { !("hunt" in _apcRec) },
    format ["all clear, both defend the place again (%1)", [_apcG, _team] apply { _x call _fnc_task }]] call AIC_T_check;
private _knows = [_apcG, _team] apply { _x knowsAbout _mate };
[_id, alive _mate && { selectMax _knows == 0 }, format ["nobody has told them of his comrade %1 m away (%2)", round (_mate distance2D _pos), _knows]] call AIC_T_check;
deleteVehicle _mate;
// (some minutes later)
{ private _r = _x call _fnc_rec; { _r set _x } forEach [["teamTime", time - 300], ["lastEngaged", time - 100], ["lastHit", time - 100]] } forEach [_squad, _team];
private _left = { alive _x } count ((units _squad) + (units _team));
diag_log text format ["AIC_TEST|%1|INFO|the team is %2 m from its squad, to come back: %3", _id, round ((leader _team) distance2D leader _squad), (_team call _fnc_rec) getOrDefault ["rejoin", false]];
_t = time;
waitUntil { sleep 5; [_c] call AIC_fnc_teamCycle; ({ alive _x } count units _squad) == _left || { time - _t > 60 } };
[_id, ({ alive _x } count units _squad) == _left && { _left > 7 }, format ["the team is back with its squad (%1 men of 10)", { alive _x } count units _squad]] call AIC_T_check;

// --- the quick-reaction force and its ten minutes ------------------------------------------------------------
_c set ["knownEnemies", []];
[_c] call AIC_fnc_garrisonCycle;
private _kept = _apcRec getOrDefault ["role", ""];
_apcRec set ["qrfSince", time - 700];
[_c] call AIC_fnc_garrisonCycle;
[_id, _kept isEqualTo "QRF" && { (_apcRec getOrDefault ["role", ""]) isEqualTo "" }, format ["the only vehicle left keeps the job for ten minutes, not longer ('%1', then '%2')", _kept, _apcRec getOrDefault ["role", ""]]] call AIC_T_check;

// --- a small team with launchers goes as it is ----------------------------------------------------------------
private _tubes = createGroup [west, true];
{ _tubes createUnit [_x, [60, -60] call AIC_T_at, [], 4, "FORM"] } forEach ["B_Soldier_AT_F", "B_Soldier_AT_F", "B_Soldier_AAT_F"];
(["O_MRAP_02_hmg_F", [230, 60] call AIC_T_at] call AIC_T_veh) params ["_car2", "_foe2"];
{ _x allowDamage false; _x disableAI "ALL" } forEach units _foe2;
_car2 allowDamage false;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _tubes, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder;
(_tubes call _fnc_rec) set ["home", _oid];
_apc setFuel 0;
[_c, _squad, _obj, getPosATL _car2, [_car2], "a sentry spotted a gun car"] call AIC_fnc_raiseAlarm;
// two groups of four, and no vehicle to go with a team
private _in = [[60, 60], [-60, 100]] apply {
    private _g = [east, [2200, -900] call AIC_T_at, 1] call AIC_T_squad;
    createHashMapFromArray [["pos", _x call AIC_T_at], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", _g], ["known", units _g]]
};
_obj set ["alarmTargets", []];
_c set ["knownEnemies", _in];
_n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 0, format ["two groups inside and no vehicle to go along: nobody goes (%1)", _n]] call AIC_T_check;
_c set ["knownEnemies", []];
_obj set ["alarmTargets", [_car2]];
_n = [_c] call AIC_fnc_huntCycle;
[_id, _n == 1 && { (_tubes call _fnc_task) isEqualTo "PURSUE" } && { (_squad call _fnc_task) isEqualTo "DEFEND" }, format ["a team with launchers goes alone if there is no vehicle (%1 groups, %2)", _n, _tubes call _fnc_task]] call AIC_T_check;
// he gets away
_car2 setPosATL ([1500, 0] call AIC_T_at);
_c set ["knownEnemies", [createHashMapFromArray [["pos", getPosATL _car2], ["lastSeen", time + 5], ["type", "MOTOR"], ["power", 3], ["group", _foe2], ["known", [_car2]]]]];
_t = time;
waitUntil { sleep 1; (_tubes call _fnc_task) isNotEqualTo "PURSUE" || { time - _t > 20 } };
_n = [_c] call AIC_fnc_huntCycle;
[_id, (_tubes call _fnc_task) isEqualTo "DEFEND" && { _n == 0 }, format ["outside the place he is let go (%1 after %2 s, then %3)", _tubes call _fnc_task, round (time - _t), _n]] call AIC_T_check;
// he comes back, and the team loses too much
_car2 setPosATL ([230, 60] call AIC_T_at);
_c set ["knownEnemies", []];
_obj deleteAt "huntEnd";
[_c, _squad, _obj, getPosATL _car2, [_car2], "a sentry spotted a gun car"] call AIC_fnc_raiseAlarm;
_n = [_c] call AIC_fnc_huntCycle;
(_tubes call _fnc_rec) set ["strength", 0.3];
_t = time;
waitUntil { sleep 1; !("hunters" in _obj) || { time - _t > 20 } };
private _back = _tubes call _fnc_task;
(_tubes call _fnc_rec) set ["strength", 1];
_obj deleteAt "huntEnd";
private _n2 = [_c] call AIC_fnc_huntCycle;
_obj deleteAt "huntLost";
private _n3 = [_c] call AIC_fnc_huntCycle;
[_id, _n == 1 && { _back isEqualTo "DEFEND" } && { _n2 == 0 } && { _n3 == 1 }, format ["a hunt that lost too much (%1 group, then %2): nobody is sent after it (%3), later again (%4)", _n, _back, _n2, _n3]] call AIC_T_check;
