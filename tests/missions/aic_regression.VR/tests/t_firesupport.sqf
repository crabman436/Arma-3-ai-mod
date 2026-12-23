// what the guns and aircraft spend their time on (AIC_fnc_fireMission, counterBattery,
// supportCycle, heliService, quietAirfields)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FIRES";
(["B_Mortar_01_F", [0, -1000] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
(["O_Mortar_01_F", [0, 1600] call AIC_T_at] call AIC_T_veh) params ["_theirs", "_theirsG"];
private _basePos = [-1200, -1500] call AIC_T_at;
(["B_Heli_Attack_01_dynamicLoadout_F", _basePos] call AIC_T_veh) params ["_heli", "_heliG"];
sleep 1;
private _set = [["gunsMove", true], ["useArtillery", true], ["useAir", true], ["useSmoke", true], ["useIllumination", true], ["jevEnabled", false], ["useTransport", false], ["useHeadlessClients", false], ["manageDynSim", false]];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
private _base = [_c, _basePos, "Base", 200, 2, "BASE"] call AIC_fnc_addObjective;
{ _base set _x } forEach [["owner", west], ["isBase", true]];
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach [_c, _e];
private _gd = _c get "groupData";
private _set2 = _c get "settings";
private _mRec = _gd getOrDefault [hashValue _mortarG, createHashMap];
private _hRec = _gd getOrDefault [hashValue _heliG, createHashMap];
[_id, (_mRec getOrDefault ["type", ""]) isEqualTo "ARTY" && { (_hRec getOrDefault ["type", ""]) isEqualTo "HELI" }, "setup: a mortar and a gunship"] call AIC_T_check;

// ---------------------------------------------------------------- who moves, who is heard
private _to = [200, 1000] call AIC_T_at;
private _free = { _mortar setVariable ["AIC_gunBusy", -1]; _mortarG setVariable ["AIC_gunsMoving", nil]; };
{
    private _ok = [_c, _mortarG, _to, 1, _x] call AIC_fnc_fireMission;
    [_id, _ok && { !(_mortarG getVariable ["AIC_gunsMoving", false]) } && { (_e getOrDefault ["gunReports", []]) isEqualTo [] }, format ["%1: it fires and stays where it is", _x]] call AIC_T_check;
    call _free;
} forEach ["ILLUM", "SMOKE"];

// ---------------------------------------------------------------- the answer to enemy guns
private _reports = { [[(getPosATL _theirs) vectorAdd [20, 0, 0], time - AIC_GUN_LOCATE - 1]] };
_c set ["lastArtyTime", -500];
_c set ["prepTarget", [_to, time]];
_c set ["gunReports", call _reports];
[_id, !([_c] call AIC_fnc_counterBattery), "no duel with their guns while an assault waits for its preparatory fire"] call AIC_T_check;
_c deleteAt "prepTarget";
private _shot = [_c] call AIC_fnc_counterBattery;
[_id, _shot && { (_c get "lastArtyTime") == -500 }, format ["the answer does not use up the guns' turn (%1, last fire %2)", _shot, _c get "lastArtyTime"]] call AIC_T_check;
_c set ["gunReports", call _reports];
call _free;
[_id, !([_c] call AIC_fnc_counterBattery), "and there is no second one right after it"] call AIC_T_check;
_c deleteAt "gunReports";

// (the guns stay from here on, the gunship too until it is its turn)
{ (_x get "settings") set ["gunsMove", false]; } forEach [_c, _e];
_set2 set ["useAir", false];
waitUntil { sleep 1; ([_mortar] call AIC_fnc_gunRounds) >= 0 && { !(_mortarG getVariable ["AIC_gunsMoving", false]) } };
sleep 25;

// ---------------------------------------------------------------- our own men on their way there
private _squad = [west, _to getPos [260, 180], 6] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _foe = createHashMapFromArray [["pos", +_to], ["lastSeen", time], ["type", "INF"], ["power", 6], ["err", 10], ["group", grpNull], ["vel", [0, 0, 0]]];
private _fnc_cycle = {
    _foe set ["lastSeen", time];
    _c set ["knownEnemies", [_foe]];
    [_c] call AIC_fnc_clusterThreats;
    _c set ["lastArtyTime", -1e6];
    call _free;
    _mRec set ["taskPos", []];
    [_c] call AIC_fnc_supportCycle;
    private _aim = _mRec getOrDefault ["taskPos", []];
    _aim isNotEqualTo [] && { (_aim distance2D _to) < 120 }
};
private _wp = _squad addWaypoint [_to, 0];
_wp setWaypointSpeed "FULL";
_squad setBehaviour "AWARE";
private _t = time;
waitUntil { sleep 0.5; (vectorMagnitude (velocity (leader _squad))) > 2 || { time - _t > 30 } };
private _d = (leader _squad) distance2D _to;
private _fired = call _fnc_cycle;
[_id, !_fired && { _d > 160 }, format ["no shells where our own squad, %1 m away and running, will be when they land", round _d]] call AIC_T_check;
{ deleteWaypoint _x } forEachReversed (waypoints _squad);
{ _x setPosATL (_to getPos [400, 180]); doStop _x; } forEach units _squad;
_t = time;
waitUntil { sleep 1; (vectorMagnitude (velocity (leader _squad))) < 0.3 || { time - _t > 20 } };
sleep 2;
_fired = call _fnc_cycle;
[_id, _fired, "the squad stands still, 400 m away: they fire"] call AIC_T_check;
sleep 30;

// ---------------------------------------------------------------- the fire before an assault
private _objPos = [-900, 900] call AIC_T_at;
_c set ["knownEnemies", []];
[_c] call AIC_fnc_clusterThreats;
_c set ["assaults", createHashMapFromArray [["T", createHashMapFromArray [["id", "T"], ["pos", +_objPos], ["state", "STAGE"], ["roles", createHashMap]]]]];
// (one round left in the magazine it has loaded: it has to reload in the middle of it)
private _loaded = _mortar magazineTurretAmmo ["8Rnd_82mm_Mo_shells", [0]];
diag_log text format ["AIC_TEST|FIRES|INFO|%1 of 8 rounds left in the loaded magazine", _loaded];
private _rounds = [_mortar] call AIC_fnc_gunRounds;
_c set ["prepTarget", [+_objPos, time]];
_c set ["lastArtyTime", -1e6];
call _free;
[_c] call AIC_fnc_supportCycle;
private _prep = _c getOrDefault ["prepFired", []];
_t = time;
waitUntil { sleep 2; (_rounds - ([_mortar] call AIC_fnc_gunRounds)) >= AIC_PREP_FIRE_ROUNDS || { time - _t > 100 } };
private _n = _rounds - ([_mortar] call AIC_fnc_gunRounds);
[_id, _n == AIC_PREP_FIRE_ROUNDS && { count _prep == 3 } && { ((_prep select 0) distance2D _objPos) < 1 }, format ["%1 rounds before an assault, on the ground after %2 s", _n, if (count _prep == 3) then { round (_prep select 2) } else { "?" }]] call AIC_T_check;
_c deleteAt "prepTarget";

// ---------------------------------------------------------------- smoke for two assaults at once
private _p1 = [-1400, 700] call AIC_T_at;
private _p2 = [900, 700] call AIC_T_at;
_c set ["assaults", createHashMapFromArray (["T", "U"] apply { [_x, createHashMapFromArray [["id", _x], ["pos", [0, 1400] call AIC_T_at], ["state", "GO"], ["goTime", time], ["dir", 180], ["roles", createHashMap]]] })];
_c set ["lastSmokeTime", -1e6];
private _fnc_smoke = {
    params ["_reqs"];
    _c set ["smokeRequests", _reqs];
    call _free;
    _mRec set ["taskPos", []];
    [_c] call AIC_fnc_supportCycle;
    _mRec getOrDefault ["taskPos", []]
};
private _aim = [[[[+_p1], time, "T"]]] call _fnc_smoke;
[_id, _aim isNotEqualTo [] && { (_aim distance2D _p1) < 100 }, "setup: the first assault gets its smoke"] call AIC_T_check;
_aim = [[[[+_p2], time, "U"]]] call _fnc_smoke;
[_id, _aim isNotEqualTo [] && { (_aim distance2D _p2) < 100 }, "another assault right after it gets its own at once"] call AIC_T_check;
_aim = [[[[+_p2], time, "U"]]] call _fnc_smoke;
[_id, _aim isEqualTo [], "but not a second one"] call AIC_T_check;
_c set ["lastSmokeTime", -1e6];
_aim = [[[[+_p1], time - AIC_SMOKE_LATE - 5, "T"]]] call _fnc_smoke;
[_id, _aim isEqualTo [] && { (_c getOrDefault ["smokeRequests", []]) isEqualTo [] }, "a screen that comes too late is not laid"] call AIC_T_check;
_c set ["assaults", createHashMap];

// ---------------------------------------------------------------- a damaged gunship
_mRec set ["type", "INF"];
_set2 set ["useAir", true];
[_id, isTouchingGround _heli && { (_heli distance2D _basePos) < 60 } && { (_hRec getOrDefault ["task", ""]) isNotEqualTo "SUPPORT" }, "setup: the gunship stands at its base"] call AIC_T_check;
_heli setDamage 0.4;
_heli engineOn false;
[_c] call AIC_fnc_updateGroups;
_mRec set ["type", "INF"];
_foe set ["type", "ARMOR"];
_foe set ["power", 12];
_foe set ["lastSeen", time];
_c set ["knownEnemies", [_foe]];
[_c] call AIC_fnc_clusterThreats;
_c set ["lastAirTime", -1e6];
[_c] call AIC_fnc_supportCycle;
[_id, (_hRec getOrDefault ["task", ""]) isNotEqualTo "SUPPORT", format ["a damaged gunship is not sent out (%1)", _hRec getOrDefault ["task", ""]]] call AIC_T_check;
_hRec set ["task", "IDLE"];
private _s1 = [_c] call AIC_fnc_heliService;
_hRec set ["serviceSince", time - AIC_TURNAROUND_TIME - 1];
private _s2 = [_c] call AIC_fnc_heliService;
[_id, _s1 == 0 && { _s2 == 1 } && { damage _heli < 0.01 }, format ["it is repaired at its base after %1 s (%2, %3, damage %4)", AIC_TURNAROUND_TIME, _s1, _s2, damage _heli]] call AIC_T_check;
_heli setDamage 0.4;
_heli setPosATL ([1500, -1500] call AIC_T_at);
sleep 1;
_hRec set ["serviceSince", time - 1000];
[_id, ([_c] call AIC_fnc_heliService) == 0 && { damage _heli > 0.3 }, "but only at a base"] call AIC_T_check;

// ---------------------------------------------------------------- airfields
private _fields = [[0, +_to], [1, [-3000, -3000] call AIC_T_at]];
[_id, ([_c, _fields] call AIC_fnc_quietAirfields) isEqualTo [_fields select 1], "no landing at an airfield with the enemy beside it"] call AIC_T_check;
[_id, ([_c, [_fields select 0]] call AIC_fnc_quietAirfields) isEqualTo [] && { count ([_c, [_fields select 0], 0.05] call AIC_fnc_quietAirfields) == 1 }, "unless the tanks are empty"] call AIC_T_check;
