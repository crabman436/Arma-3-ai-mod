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
private _eRec = (_e get "groupData") getOrDefault [hashValue _theirsG, createHashMap];
_eRec set ["type", "INF"];
private _alone = [_c, _mortarG, _to, 1, "HE"] call AIC_fnc_fireMission;
[_id, _alone && { !(_mortarG getVariable ["AIC_gunsMoving", false]) } && { (_e getOrDefault ["gunReports", []]) isEqualTo [] }, "HE, but the enemy has no guns: it stays too"] call AIC_T_check;
_eRec set ["type", "ARTY"];
call _free;

// ---------------------------------------------------------------- the answer to enemy guns
private _reports = { [[(getPosATL _theirs) vectorAdd [20, 0, 0], time - AIC_GUN_LOCATE - 1]] };
_c set ["lastArtyTime", -500];
_c set ["prepTarget", [_to, time]];
_c set ["gunReports", call _reports];
[_id, !([_c] call AIC_fnc_counterBattery), "no duel with their guns while an assault waits for its preparatory fire"] call AIC_T_check;
_c deleteAt "prepTarget";
_c set ["smokeRequests", [[[+_to], time, "T"]]];
[_id, !([_c] call AIC_fnc_counterBattery), "nor while one waits for its smoke"] call AIC_T_check;
_c set ["smokeRequests", []];
private _shot = [_c] call AIC_fnc_counterBattery;
[_id, _shot && { (_c get "lastArtyTime") == -500 }, format ["the answer does not use up the guns' turn (%1, last fire %2)", _shot, _c get "lastArtyTime"]] call AIC_T_check;
// (the guns change position after it. Their script has to have begun before the battery is made free for the next check,
// and is still at it after that: one run went on at once and asked for fire while the mortar was being carried)
private _moves = time;
waitUntil { _mortarG getVariable ["AIC_gunsMoving", false] || { time - _moves > 5 } };
private _begun = _mortarG getVariable ["AIC_gunsMoving", false];
_c set ["gunReports", call _reports];
call _free;
[_id, !([_c] call AIC_fnc_counterBattery), "and there is no second one right after it"] call AIC_T_check;
if (_begun) then { _mortarG setVariable ["AIC_gunsMoving", true] };
_c deleteAt "gunReports";

// (the guns stay from here on, the gunship too until it is its turn)
{ (_x get "settings") set ["gunsMove", false]; } forEach [_c, _e];
_set2 set ["useAir", false];
private _free0 = time;
waitUntil { sleep 1; (([_mortar] call AIC_fnc_gunRounds) >= 0 && { !(_mortarG getVariable ["AIC_gunsMoving", false]) }) || { time - _free0 > 300 } };
[_id, ([_mortar] call AIC_fnc_gunRounds) >= 0 && { !(_mortarG getVariable ["AIC_gunsMoving", false]) }, format ["setup: the mortar stands ready after %1 s", round (time - _free0)]] call AIC_T_check;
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

// a lorry on the road to it: if it drives on, no shells, and nothing else is shelled in their place
// (the guns keep their turn); if its drop-off point is short of the place, they fire
(["B_Truck_01_transport_F", _objPos getPos [600, 180]] call AIC_T_veh) params ["_truck", "_truckG"];
_truck setDir 0;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tRec = _gd getOrDefault [hashValue _truckG, createHashMap];
_foe set ["type", "INF"];
private _fnc_prep = {
    params ["_task", "_drop"];
    { _tRec set _x } forEach [["task", _task], ["dropPos", _drop]];
    _foe set ["lastSeen", time];
    _c set ["knownEnemies", [_foe]];
    [_c] call AIC_fnc_clusterThreats;
    _c set ["prepTarget", [+_objPos, time]];
    _c deleteAt "prepFired";
    _c set ["lastArtyTime", -1e6];
    call _free;
    _mRec set ["taskPos", []];
    isNil {
        _truck setVelocity [0, 15, 0];
        [_c] call AIC_fnc_supportCycle;
    };
    [count (_c getOrDefault ["prepFired", []]) == 3, (_mRec getOrDefault ["taskPos", []]) isNotEqualTo []]
};
private _on = ["RTB", []] call _fnc_prep;
[_id, _on isEqualTo [false, false], format ["a lorry of ours drives into the place: the fire before the assault waits, no other target instead (%1)", _on]] call AIC_T_check;
_on = ["TRANSPORT", _objPos getPos [300, 180]] call _fnc_prep;
[_id, _on isEqualTo [true, true], format ["its squad gets off 300 m short of it: they fire (%1)", _on]] call AIC_T_check;
_c deleteAt "prepTarget";
_c set ["knownEnemies", []];
deleteVehicleCrew _truck;
deleteVehicle _truck;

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

// ---------------------------------------------------------------- the guns stay for the smoke
call _free;
sleep 25;
_c set ["assaults", createHashMapFromArray [["T", createHashMapFromArray [["id", "T"], ["pos", +_objPos], ["state", "STAGE"], ["roles", createHashMap]]]]];
_c set ["prepFired", [+_objPos, time, 8]];
// (setting "gunsLeaveAtOnce": they do not, and the smoke comes from their new position)
private _setG = _c get "settings";
_setG set ["gunsLeaveAtOnce", true];
_t = time;
[_c, _mortarG, [_mortar], 0] spawn AIC_fnc_moveGuns;
// (the new script has its first turn after this one: before that the battery still counts as free)
waitUntil { _mortarG getVariable ["AIC_gunsMoving", false] || { time - _t > 5 } };
private _a = (_c get "assaults") get "T";
_a set ["state", "GO"];
_a set ["goTime", time];
_c set ["lastSmokeTime", -1e6];
_mRec set ["taskPos", []];
_c set ["smokeRequests", [[[+_p1], time, "T"]]];
[_c] call AIC_fnc_supportCycle;
private _held = (_mRec getOrDefault ["taskPos", []]) isEqualTo [] && { count (_c getOrDefault ["smokeRequests", []]) == 1 };
waitUntil { sleep 1; isNull (gunner _mortar) || { time - _t > 40 } };
private _left = round (time - _t);
[_id, _held && { isNull (gunner _mortar) } && { _left <= 20 }, format ["the battery leaves at once (%1 s), the smoke is asked of it and waits (%2)", _left, _held]] call AIC_T_check;
// (as in a battle: the shells have to land first, so the assault goes in and asks for its smoke about
// 40 s after the guns were packed; the request is good for AIC_SMOKE_LATE s, a cycle comes every 30 s)
_c set ["smokeRequests", []];
waitUntil { sleep 1; time - _t >= 40 };
private _asked = time;
_a set ["goTime", _asked];
_c set ["smokeRequests", [[[+_p1], _asked, "T"]]];
waitUntil {
    [_c] call AIC_fnc_supportCycle;
    if ((_mRec getOrDefault ["taskPos", []]) isEqualTo [] && { (_c getOrDefault ["smokeRequests", []]) isNotEqualTo [] }) then { sleep 30; time - _asked > 600 } else { true }
};
_aim = _mRec getOrDefault ["taskPos", []];
[_id, _aim isNotEqualTo [] && { (_aim distance2D _p1) < 100 }, format ["the only battery lays it from its new position, %1 s after it was asked for (%2)", round (time - _asked), _aim]] call AIC_T_check;
_c set ["smokeRequests", []];
sleep 40;
call _free;
_a set ["state", "STAGE"];
_c set ["prepFired", [+_objPos, time, 8]];
_setG set ["gunsLeaveAtOnce", false];
_t = time;
[_c, _mortarG, [_mortar], 0] spawn AIC_fnc_moveGuns;
sleep 10;
private _stay = !isNull (gunner _mortar);
_c set ["assaults", createHashMap];
waitUntil { sleep 1; isNull (gunner _mortar) || { time - _t > 60 } };
[_id, _stay && { isNull (gunner _mortar) }, format ["setting off: the battery stays until the assault it fired for has gone in, then it moves (%1, %2 s)", _stay, round (time - _t)]] call AIC_T_check;
// (a rocket launcher has no smoke to lay: it stays until its last round is down, not for the assault's smoke)
(["B_MBT_01_mlrs_F", [400, -1000] call AIC_T_at] call AIC_T_veh) params ["_mlrs", "_mlrsG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c set ["assaults", createHashMapFromArray [["T", createHashMapFromArray [["id", "T"], ["pos", +_objPos], ["state", "STAGE"], ["roles", createHashMap]]]]];
_c set ["prepFired", [+_objPos, time, 15]];
_t = time;
[_c, _mlrsG, [_mlrs], 0] spawn AIC_fnc_moveGuns;
// (busy until it stands at its new place: from when it sets off)
waitUntil { sleep 0.5; (_mlrs getVariable ["AIC_gunBusy", -1]) > time || { time - _t > 70 } };
private _off = time - _t;
[_id, ([_mlrs, "HE"] call AIC_fnc_gunRounds) > 0 && { ([_mlrsG, false, "SMOKE"] call AIC_fnc_artyGuns) isEqualTo [] } && { _off >= 15 } && { _off < 30 },
    format ["a rocket launcher without smoke leaves %1 s after it fired, its last round is down after 15 s", round _off]] call AIC_T_check;
_c set ["assaults", createHashMap];
{ deleteVehicle _x } forEach ((crew _mlrs) + [_mlrs]);
_setG set ["gunsLeaveAtOnce", true];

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
_base set ["radius", 60];
_heli setPosATL (_basePos vectorAdd [130, 0, 0]);
sleep 1;
_hRec set ["serviceSince", time - 1000];
[_id, ([_c] call AIC_fnc_heliService) == 1 && { damage _heli < 0.01 }, "also on a pad beside a small base"] call AIC_T_check;
_base set ["radius", 200];

// ---------------------------------------------------------------- airfields
private _fields = [[0, +_to], [1, [-3000, -3000] call AIC_T_at]];
[_id, ([_c, _fields] call AIC_fnc_quietAirfields) isEqualTo [_fields select 1], "no landing at an airfield with the enemy beside it"] call AIC_T_check;
[_id, ([_c, [_fields select 0]] call AIC_fnc_quietAirfields) isEqualTo [] && { count ([_c, [_fields select 0], 0.05] call AIC_fnc_quietAirfields) == 1 }, "unless the tanks are empty"] call AIC_T_check;

// (two airfields we hold, and a jet that has to be seen to)
private _afs = +(AIC_ns getOrDefault ["airfields", []]);
private _afRead = AIC_ns getOrDefault ["airfieldsRead", false];
private _a = [-2500, -2500] call AIC_T_at;
private _b = [2500, -2500] call AIC_T_at;
AIC_ns set ["airfields", [[0, _a], [1, _b]]];
AIC_ns set ["airfieldsRead", true];
{ ([_c, _x, format ["Field%1", _forEachIndex], 300, 1, "MARKER"] call AIC_fnc_addObjective) set ["owner", west] } forEach [_a, _b];
private _near = _a getPos [500, 0];
private _fnc_enemies = {
    _c set ["knownEnemies", _this apply { createHashMapFromArray [["pos", _x], ["lastSeen", time], ["type", "ARMOR"], ["power", 12], ["err", 10], ["group", grpNull], ["vel", [0, 0, 0]]] }];
    _c set ["threatGridTime", -1];
    [_c] call AIC_fnc_clusterThreats;
};
(["B_Plane_CAS_01_dynamicLoadout_F", _a] call AIC_T_veh) params ["_jet", "_jetG"];
{ _x disableAI "MOVE" } forEach crew _jet;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _jRec = _gd getOrDefault [hashValue _jetG, createHashMap];
_jet setDamage 0.4;
[_near] call _fnc_enemies;
_c set ["lastAirTime", -1e6];
[_c] call AIC_fnc_supportCycle;
private _task = _jRec getOrDefault ["task", ""];
[_c] call AIC_fnc_rearmCycle;
[_id, isTouchingGround _jet && { _task isNotEqualTo "SUPPORT" } && { (_jRec getOrDefault ["airfield", -1]) == 0 } && { (_jRec getOrDefault ["turnaround", -1]) >= 0 },
    format ["a damaged jet on the ground is not sent up because the enemy is near (%1), it is repaired where it stands (airfield %2)", _task, _jRec getOrDefault ["airfield", -1]]] call AIC_T_check;
{ deleteVehicle _x } forEach ((crew _jet) + [_jet]);

private _plane = createVehicle ["B_Plane_CAS_01_dynamicLoadout_F", _a vectorAdd [800, 0, 400], [], 0, "FLY"];
_plane setPosATL (_a vectorAdd [800, 0, 400]);
_plane setVelocityModelSpace [0, 120, 0];
private _planeG = createVehicleCrew _plane;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _pRec = _gd getOrDefault [hashValue _planeG, createHashMap];
private _fnc_field = {
    params ["_at", "_fuel"];
    _plane setFuel _fuel;
    _at call _fnc_enemies;
    { _pRec deleteAt _x } forEach ["airfield", "turnaround", "rearmGaveUp"];
    _pRec set ["task", "IDLE"];
    [_c] call AIC_fnc_rearmCycle;
    _pRec getOrDefault ["airfield", -1]
};
private _picks = [[[], 0.25] call _fnc_field, [[_near], 0.25] call _fnc_field, [[_near, _b getPos [500, 0]], 0.25] call _fnc_field, [[_near, _b getPos [500, 0]], 0.08] call _fnc_field];
[_id, _picks isEqualTo [0, 1, -1, 0], format ["a jet in the air: the nearest airfield, with enemies there the other one, none while they are at both, the nearest when it is nearly empty (%1)", _picks]] call AIC_T_check;
{ deleteVehicle _x } forEach ((crew _plane) + [_plane]);
AIC_ns set ["airfields", _afs];
AIC_ns set ["airfieldsRead", _afRead];
