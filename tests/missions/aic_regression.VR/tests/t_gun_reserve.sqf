// the last shells are kept for the assault that is forming up (setting "gunsKeepReserve", AIC_fnc_gunReserve):
// in a long battle the only gun had fired them at chance targets, and the assault went in without any
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GUNRESERVE";
(["B_Mortar_01_F", [0, -1000] call AIC_T_at] call AIC_T_veh) params ["_gun", "_battery"];
private _c = [west, [
    ["gunsKeepReserve", false], ["firePlan", true], ["gunsMove", true], ["useArtillery", true], ["useAir", false], ["useTransport", false],
    ["useSmoke", false], ["useIllumination", false], ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["artyCooldown", 120],
    ["airDefenceFirst", true]
]] call AIC_T_cmd;
private _set = _c get "settings";
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") getOrDefault [hashValue _battery, createHashMap];
[_id, (_rec getOrDefault ["type", ""]) isEqualTo "ARTY" && { !isNull gunner _gun }, "setup: a mortar is a battery"] call AIC_T_check;

// what the gun is told to fire: [target, rounds]; it does not really fire
AIC_T_resFired = [];
private _cmds = AIC_ns get "cmds";
private _fireOrig = _cmds get "doArtilleryFire";
_cmds set ["doArtilleryFire", { params ["", "_order"]; AIC_T_resFired pushBack [_order select 0, _order select 2] }];
private _he = ((magazinesAllTurrets _gun) select { ([_x select 0, "HE"] call AIC_fnc_artilleryMagScore) >= 0 }) apply { _x select 0 };
private _shell = _he param [0, ""];
private _full = getNumber (configFile >> "CfgMagazines" >> _shell >> "count");
private _guns = [_gun];
private _wrong = []; // loads that did not come out as wanted
// so many shells left (a number for each gun), and its turn has come
private _fnc_load = {
    params ["_all"];
    if (_all isEqualType 0) then { _all = [_all] };
    {
        private _g = _x;
        private _n = _all select _forEachIndex;
        { if (([_x select 0, "HE"] call AIC_fnc_artilleryMagScore) >= 0) then { _g removeMagazineTurret [_x select 0, _x select 1] } } forEach (magazinesAllTurrets _g);
        private _add = _n;
        while { _add > 0 } do { _g addMagazineTurret [_shell, [0], _add min _full]; _add = _add - _full; };
        private _has = [_g, "HE"] call AIC_fnc_gunRounds;
        if (_has != _n) then { _wrong pushBack [_n, _has] };
        _g setVariable ["AIC_gunBusy", -1];
        // (the last mission is over: nobody orders the rest of it again, AIC_fnc_finishMission)
        _g setVariable ["AIC_gunMission", (_g getVariable ["AIC_gunMission", 0]) + 1];
    } forEach _guns;
    _battery setVariable ["AIC_gunsMoving", nil];
    _rec deleteAt "lastHE";
    { _c deleteAt _x } forEach ["heLog", "lastAnswer", "prepFired"];
    _c set ["lastArtyTime", -1e6];
    AIC_T_resFired = [];
};
private _fnc_rounds = { private _n = 0; { _n = _n + (_x select 1) } forEach AIC_T_resFired; _n };
private _fnc_cluster = {
    params ["_pos", "_power"];
    createHashMapFromArray [["pos", _pos], ["power", _power], ["count", 4], ["radius", 20], ["contacts", [
        createHashMapFromArray [["pos", _pos], ["type", "INF"], ["power", _power], ["lastSeen", time], ["err", 5], ["known", []], ["group", grpNull]]
    ]]]
};
// one cycle with so many shells, enemies of power 12 (five rounds) at a point
private _fnc_shoot = {
    params ["_n", "_at"];
    [_n] call _fnc_load;
    _c set ["threats", [[_at, 12] call _fnc_cluster]];
    [_c] call AIC_fnc_supportCycle;
    call _fnc_rounds
};
private _town = [0, 1000] call AIC_T_at;
private _else = [1500, 500] call AIC_T_at;
private _obj = [_c, _town, "ResTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _a = createHashMapFromArray [["id", _obj get "id"], ["pos", _town], ["state", "STAGE"], ["time", time], ["dir", 180], ["contactTime", -1], ["roles", createHashMap]];
_c set ["assaults", createHashMapFromArray [[_obj get "id", _a]]];

[8] call _fnc_load;
private _have = [[_gun, "HE"] call AIC_fnc_gunRounds, [_gun] call AIC_fnc_gunRounds];
[_id, _full > 0 && { (_have select 0) == 8 } && { (_have select 1) > 8 } && { ([_battery, true, "HE", _town] call AIC_fnc_artyGuns) isNotEqualTo [] },
    format ["setup: 8 shells left (%1), %2 rounds with smoke and flares, and it reaches the place", _have select 0, _have select 1]] call AIC_T_check;
private _off = [8, _else] call _fnc_shoot;
_set set ["gunsKeepReserve", true];
private _on = [8, _else] call _fnc_shoot;
[_id, _off == 5 && { _on == 8 - AIC_PREP_FIRE_ROUNDS }, format ["8 shells, an assault is forming up, enemies elsewhere: %1 fired without the setting, %2 with it", _off, _on]] call AIC_T_check;
private _last = [AIC_PREP_FIRE_ROUNDS, _else] call _fnc_shoot;
private _many = [32, _else] call _fnc_shoot;
[_id, _last == 0 && { _many == 5 }, format ["with the last %1 it keeps silent (%2 fired), with 32 it fires as always (%3)", AIC_PREP_FIRE_ROUNDS, _last, _many]] call AIC_T_check;

// the assault itself gets them, and after that nothing is kept
_c set ["prepTarget", [_town, time]];
private _prep = [AIC_PREP_FIRE_ROUNDS, _else] call _fnc_shoot;
private _onTown = AIC_T_resFired findIf { ((_x select 0) distance2D _town) < 150 };
[_id, _prep == AIC_PREP_FIRE_ROUNDS && { _onTown == 0 } && { "prepShot" in _a }, format ["the fire before the assault: %1 rounds on the place", _prep]] call AIC_T_check;
_c deleteAt "prepTarget";
private _after = [AIC_PREP_FIRE_ROUNDS, _else] call _fnc_shoot;
[_id, _after == 5, format ["after it nothing is kept (%1 fired)", _after]] call AIC_T_check;
_a deleteAt "prepShot";

// enemies near a place of ours, with and without the fire plan; the same enemies when it is not ours
private _ours = [_c, [1500, -200] call AIC_T_at, "ResHeld", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_ours set ["owner", west];
private _near = (_ours get "pos") getPos [400, 0];
private _def = [];
{
    _x params ["_owner", "_plan"];
    _ours set ["owner", _owner];
    _set set ["firePlan", _plan];
    _def pushBack ([AIC_PREP_FIRE_ROUNDS, _near] call _fnc_shoot);
} forEach [[west, true], [west, false], [east, true], [east, false]];
_set set ["firePlan", true];
[_id, _def isEqualTo [5, 5, 0, 0], format ["enemies 400 m from a place of ours are fired at with the last shells, with the fire plan and without, not when it is the enemy's (%1)", _def]] call AIC_T_check;

// an assault the gun does not reach is no reason to keep any
private _far = [0, 3900] call AIC_T_at;
private _reach = [_battery, false, "HE", _far] call AIC_fnc_artyGuns;
_a set ["pos", _far];
private _beyond = [AIC_PREP_FIRE_ROUNDS, _else] call _fnc_shoot;
[_id, _reach isEqualTo [] && { _beyond == 5 }, format ["an assault %1 m away, out of its range: %2 fired", round (_far distance2D _gun), _beyond]] call AIC_T_check;
_a set ["pos", _town];

// the enemy's guns
private _fnc_answer = {
    params ["_n"];
    [_n] call _fnc_load;
    _c set ["gunReports", [[_else, time - AIC_GUN_LOCATE - 1]]];
    [_c] call AIC_fnc_counterBattery;
    call _fnc_rounds
};
private _cbKept = [AIC_PREP_FIRE_ROUNDS] call _fnc_answer;
private _cbMany = [32] call _fnc_answer;
[_id, _cbKept == 0 && { _cbMany == AIC_GUN_ANSWER_ROUNDS }, format ["the enemy's guns are answered with 32 shells left (%1 fired), not with the last %2 (%3 fired)", _cbMany, AIC_PREP_FIRE_ROUNDS, _cbKept]] call AIC_T_check;

// the enemy's air defence waits for the assault's fire; squads go for it only when no gun has a shell at all
private _gd = _c get "groupData";
private _aa = [east, _else, 1] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false } forEach units _aa;
_gd set ["resHeli", createHashMapFromArray [["type", "HELI"]]];
_gd set ["resInf", createHashMapFromArray [["type", "INF"], ["group", _battery]]];
_set set ["useAir", true];
private _fnc_sky = {
    params ["_n"];
    [_n] call _fnc_load;
    { _c deleteAt _x } forEach ["airDefences", "lastAirDefenceFire"];
    _c set ["knownEnemies", [createHashMapFromArray [["group", _aa], ["pos", _else], ["err", 5], ["known", []], ["type", "ARMOR"], ["power", 8], ["aaLevel", 2],
        ["airborne", false], ["lastSeen", time], ["vel", [0, 0, 0]]]]];
    private _site = ([_c] call AIC_fnc_airDefenceCycle) getOrDefault [hashValue _aa, createHashMap];
    [call _fnc_rounds, _site getOrDefault ["hunt", "no site"]]
};
private _skyKept = [AIC_PREP_FIRE_ROUNDS] call _fnc_sky;
private _skyMany = [32] call _fnc_sky;
private _skyNone = [0] call _fnc_sky;
_set set ["useAir", false];
{ _gd deleteAt _x } forEach ["resHeli", "resInf"];
_c set ["knownEnemies", []];
[_id, _skyKept isEqualTo [0, false] && { _skyMany isEqualTo [AIC_AA_ROUNDS, false] } && { _skyNone isEqualTo [0, true] },
    format ["an anti-air vehicle: with the last %1 it waits (%2), with 32 the gun fires (%3), with none it is a job for squads (%4)", AIC_PREP_FIRE_ROUNDS, _skyKept, _skyMany, _skyNone]] call AIC_T_check;

// two guns, one of them nearly empty: the other one has shells to spare
(["B_Mortar_01_F", [20, -1000] call AIC_T_at] call AIC_T_veh) params ["_gun2", "_group2"];
sleep 1;
(units _group2) joinSilent _battery;
sleep 1;
[_c] call AIC_fnc_updateGroups;
_guns pushBack _gun2;
private _two = [[1, 30], _else] call _fnc_shoot;
private _low = [[AIC_PREP_FIRE_ROUNDS, AIC_PREP_FIRE_ROUNDS], _else] call _fnc_shoot;
[_id, count ([_battery, false, "HE"] call AIC_fnc_artyGuns) == 2 && { _two == 10 } && { _low == 0 },
    format ["two guns with 1 and 30 shells are told to fire five each (%1), with %2 each they keep silent (%3)", _two, AIC_PREP_FIRE_ROUNDS, _low]] call AIC_T_check;
[_id, _wrong isEqualTo [], format ["the guns had the shells they were given each time (wanted and had: %1)", _wrong]] call AIC_T_check;

_cmds set ["doArtilleryFire", _fireOrig];
AIC_T_resFired = nil;
