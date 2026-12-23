// what the guns do first (AIC_fnc_supportCycle, AIC_fnc_counterBattery, AIC_fnc_fireMission): an
// assault's preparation is more than two rounds and comes before a duel with the enemy's guns, each
// assault has its own smoke screen, no rounds where our men will be when they land, no change of
// position for a flare; and a plane that has to land prefers an airfield without enemies
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SUPPORTFIRST";
(["B_Mortar_01_F", [0, -1000] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
private _c = [west, [
    ["useArtillery", true], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false], ["useIllumination", false], ["artyCooldown", 60]
]] call AIC_T_cmd;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
// what the gun is told to fire (the command table is where AIC_fnc_do ends); it does not really fire
AIC_T_fired = [];
private _cmds = AIC_ns get "cmds";
private _fireOrig = _cmds get "doArtilleryFire";
_cmds set ["doArtilleryFire", { params ["", "_order"]; AIC_T_fired pushBack _order }];
private _fnc_free = { _mortar setVariable ["AIC_gunBusy", -1]; _c set ["lastArtyTime", -1e6]; AIC_T_fired = []; };
private _fnc_rounds = { private _n = 0; { _n = _n + (_x select 2) } forEach AIC_T_fired; _n };
private _fnc_cluster = {
    params ["_pos", "_power"];
    createHashMapFromArray [["pos", _pos], ["power", _power], ["count", 4], ["radius", 20], ["contacts", [
        createHashMapFromArray [["pos", _pos], ["type", "INF"], ["power", _power], ["lastSeen", time], ["err", 5], ["known", []], ["group", grpNull]]
    ]]]
};
private _fnc_assault = { params ["_aid", "_pos"]; [_aid, createHashMapFromArray [["id", _aid], ["pos", _pos], ["state", "GO"], ["goTime", time], ["dir", 180], ["roles", createHashMap]]] };

// --- how much ----------------------------------------------------------------------------------
private _town = [0, 1000] call AIC_T_at;
_c set ["assaults", createHashMapFromArray [["T", _town] call _fnc_assault]];
_c set ["threats", [[[600, 1000] call AIC_T_at, 3] call _fnc_cluster]];
call _fnc_free;
[_c] call AIC_fnc_supportCycle;
private _chance = call _fnc_rounds;
_c set ["threats", []];
_c set ["prepTarget", [_town, time]];
call _fnc_free;
[_c] call AIC_fnc_supportCycle;
private _prep = call _fnc_rounds;
[_id, _chance == 2 && { _prep >= 5 }, format ["the fire before an assault is %1 rounds, on a few men by chance %2", _prep, _chance]] call AIC_T_check;

// --- the duel comes after it ----------------------------------------------------------------------
(_c get "settings") set ["gunsMove", true];
_c set ["gunReports", [[[-600, 1000] call AIC_T_at, time - AIC_GUN_LOCATE - 1]]];
call _fnc_free;
private _duel = [_c] call AIC_fnc_counterBattery;
[_id, !_duel && { AIC_T_fired isEqualTo [] }, "an assault has just asked for fire: no answer to the enemy's guns now"] call AIC_T_check;
_c set ["prepTarget", [_town, time - AIC_PREP_FIRE_TIME - 1]];
_c set ["smokeRequests", [[[_town], time, "T"]]];
_duel = [_c] call AIC_fnc_counterBattery;
[_id, !_duel, "nor while an assault waits for its smoke"] call AIC_T_check;
_c set ["smokeRequests", []];
_duel = [_c] call AIC_fnc_counterBattery;
[_id, _duel && { (_c getOrDefault ["lastArtyTime", -1e6]) < 0 }, format ["then it is given, and the guns may still fire at the enemy's troops at once (%1 rounds)", call _fnc_rounds]] call AIC_T_check;
(_c get "settings") set ["gunsMove", false];

// --- two assaults, two screens --------------------------------------------------------------------
private _p1 = [-300, 1000] call AIC_T_at;
private _p2 = [900, 1000] call AIC_T_at;
_c set ["assaults", createHashMapFromArray [["T", _p1] call _fnc_assault, ["U", _p2] call _fnc_assault]];
private _fnc_smoke = {
    params ["_aid", "_p"];
    _c set ["smokeRequests", [[[+_p], time, _aid]]];
    call _fnc_free;
    [_c] call AIC_fnc_supportCycle;
    count AIC_T_fired
};
_c set ["lastSmokeTime", -1e6];
private _n = [["T", _p1] call _fnc_smoke, ["U", _p2] call _fnc_smoke, ["U", _p2] call _fnc_smoke];
[_id, _n isEqualTo [1, 1, 0], format ["a second assault gets its own screen at once, the same one not twice (%1)", _n]] call AIC_T_check;
_c set ["smokeRequests", []];
_c set ["assaults", createHashMap];

// --- not where our men will be --------------------------------------------------------------------
private _foe = [2000, 0] call AIC_T_at;
private _squad = [west, _foe getPos [420, 270], 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_run = {
    params ["_to", "_when"];
    { _x setUnitPos "UP"; _x disableAI "AUTOCOMBAT" } forEach units _squad;
    _squad setBehaviourStrong "AWARE";
    _squad setSpeedMode "FULL";
    [_squad] call AIC_fnc_clearWaypoints;
    _squad move _to;
    private _t = time;
    waitUntil { sleep 0.2; call _when || { time - _t > 90 } };
    _c set ["threats", [[_foe, 8] call _fnc_cluster]];
    call _fnc_free;
    [_c] call AIC_fnc_supportCycle;
    [call _fnc_rounds, round ((leader _squad) distance2D _foe), round speed leader _squad]
};
private _in = [_foe, { ((leader _squad) distance2D _foe) < 270 && { (speed leader _squad) > 8 } }] call _fnc_run;
private _out = [_foe getPos [900, 270], { ((leader _squad) distance2D _foe) > 200 && { (speed leader _squad) > 8 } && { ((velocity leader _squad) select 0) < -1.5 } }] call _fnc_run;
[_id, (_in select 0) == 0 && { (_in select 1) > 160 } && { (_in select 2) > 6 }, format ["our squad runs at them (%2 m, %3 km/h): %1 rounds", _in select 0, _in select 1, _in select 2]] call AIC_T_check;
[_id, (_out select 0) > 0, format ["it runs away from them (%2 m, %3 km/h): %1 rounds", _out select 0, _out select 1, _out select 2]] call AIC_T_check;
_c set ["threats", []];

// --- who changes position ----------------------------------------------------------------------------
(_c get "settings") set ["gunsMove", true];
private _fnc_moves = {
    params ["_kind"];
    call _fnc_free;
    private _ok = [_c, _mortarG, _town, 1, _kind] call AIC_fnc_fireMission;
    sleep 0.5;
    [_ok, _mortarG getVariable ["AIC_gunsMoving", false]]
};
private _alone = ["HE"] call _fnc_moves;
[_id, _alone isEqualTo [true, false], format ["no enemy with guns: they stay (%1)", _alone]] call AIC_T_check;
(["O_Mortar_01_F", [0, 1800] call AIC_T_at] call AIC_T_veh) params ["_theirs", "_theirsG"];
private _e = [east, [["useArtillery", true], ["gunsMove", true], ["jevEnabled", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
sleep 1;
[_e] call AIC_fnc_registerGroups;
[_e] call AIC_fnc_updateGroups;
private _light = ["ILLUM", "SMOKE"] apply { [_x] call _fnc_moves };
[_id, _light isEqualTo [[true, false], [true, false]] && { (_e getOrDefault ["gunReports", []]) isEqualTo [] }, format ["a flare or a little smoke gives nobody away: they stay ready (%1)", _light]] call AIC_T_check;
private _heavy = ["HE"] call _fnc_moves;
[_id, _heavy isEqualTo [true, true] && { count (_e getOrDefault ["gunReports", []]) == 1 }, format ["high explosive does (%1)", _heavy]] call AIC_T_check;
_cmds set ["doArtilleryFire", _fireOrig];
AIC_T_fired = nil;

// --- a plane and two airfields -------------------------------------------------------------------------
private _afs = +(AIC_ns getOrDefault ["airfields", []]);
private _afRead = AIC_ns getOrDefault ["airfieldsRead", false];
private _a = [-2500, -2500] call AIC_T_at;
private _b = [2500, -2500] call AIC_T_at;
AIC_ns set ["airfields", [[0, _a], [1, _b]]];
AIC_ns set ["airfieldsRead", true];
{ ([_c, _x, format ["SfField%1", _forEachIndex], 300, 1, "BASE", true, 0] call AIC_fnc_addObjective) set ["owner", west] } forEach [_a, _b];
(_c get "settings") set ["useAir", true];
private _plane = createVehicle ["B_Plane_CAS_01_dynamicLoadout_F", _a vectorAdd [800, 0, 400], [], 0, "FLY"];
_plane setPosATL (_a vectorAdd [800, 0, 400]);
_plane setVelocityModelSpace [0, 120, 0];
private _pg = createVehicleCrew _plane;
_plane setFuel 0.25;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _pr = (_c get "groupData") getOrDefault [hashValue _pg, createHashMap];
private _fnc_field = {
    params ["_contacts", "_fuel"];
    _plane setFuel _fuel;
    _c set ["knownEnemies", _contacts apply { createHashMapFromArray [["group", grpNull], ["pos", _x], ["power", 6], ["lastSeen", time], ["type", "INF"], ["err", 0]] }];
    _c set ["threatGridTime", -1]; _c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
    { _pr deleteAt _x } forEach ["airfield", "turnaround", "rearmGaveUp"];
    _pr set ["task", "IDLE"];
    [_c] call AIC_fnc_rearmCycle;
    _pr getOrDefault ["airfield", -1]
};
private _near = _a getPos [500, 0];
private _picks = [[[], 0.25] call _fnc_field, [[_near], 0.25] call _fnc_field, [[_near, _b getPos [500, 0]], 0.25] call _fnc_field, [[_near], 0.08] call _fnc_field];
[_id, _picks isEqualTo [0, 1, -1, 0], format ["a plane that needs fuel: the nearest airfield, with enemies there the other one, none as long as they are at both, the nearest if it is nearly empty (%1)", _picks]] call AIC_T_check;
{ deleteVehicle _x } forEach ((crew _plane) + [_plane]);
AIC_ns set ["airfields", _afs];
AIC_ns set ["airfieldsRead", _afRead];
