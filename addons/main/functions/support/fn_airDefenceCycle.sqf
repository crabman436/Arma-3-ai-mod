/*
 * Name: AIC_fnc_airDefenceCycle
 * Description:
 *   Air defences first (setting "airDefenceFirst"): known anti-air weapons
 *   are remembered, and those in the way are dealt with before aircraft go in.
 *     1. Every contact with an anti-air vehicle or gun (level 2) or a
 *        shoulder launcher (level 1) becomes a site: commander key
 *        "airDefences", group hash -> record. It is kept for AIC_AA_MEMORY s
 *        (launchers AIC_AA_MEMORY_MEN s) after it was last seen, or until
 *        its weapons are destroyed.
 *     2. A site is wanted when it kept an aircraft of ours away within the
 *        last AIC_AA_WANTED s (record "wanted"), or lies within AIC_AA_FRONT m
 *        of what we attack (the operation's targets, assaults).
 *     3. The guns fire on one wanted site a cycle that stands still or was
 *        seen just now, vehicles first. Men with launchers keep their heads
 *        down meanwhile: aircraft may pass for AIC_AA_QUIET s after the last
 *        shell ("quietUntil"). A vehicle has to be destroyed. A battery
 *        that is down to the shells for the assault that is forming up
 *        waits until that fire has come (AIC_fnc_gunReserve). It still counts
 *        as one that reaches the site: nobody is sent there on foot whom its
 *        shells would meet a few minutes later.
 *     4. A vehicle no gun reaches, or still there after AIC_AA_STRIKES
 *        missions, is a job for the ground forces when some are within
 *        AIC_AA_HUNT m (record "hunt", AIC_fnc_buildTargets).
 *   Aircraft ask AIC_fnc_airDefences where they may not go.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   HASHMAP - the sites
 *
 * Example:
 *   [_cmd] call AIC_fnc_airDefenceCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {createHashMap};
if !(([_cmd, "airDefenceFirst"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    _cmd deleteAt "airDefences";
    createHashMap
};

private _sites = _cmd getOrDefault ["airDefences", createHashMap, true];
private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];

// ---------------------------------------------------------------- what is known
{
    if ((_x getOrDefault ["aaLevel", 0]) < 1) then {continue};
    private _g = _x getOrDefault ["group", grpNull];
    if (isNull _g || {_x getOrDefault ["airborne", false]}) then {continue};
    private _key = hashValue _g;
    private _site = _sites getOrDefault [_key, createHashMap];
    if (count _site == 0) then {
        _site = createHashMapFromArray [["group", _g], ["level", 0], ["weapons", []], ["quietUntil", -1], ["wanted", -1e6], ["strikes", 0], ["struck", -1e6], ["hunt", false]];
        _sites set [_key, _site];
    };
    // (seen from elsewhere again: it moved, the guns get another try)
    private _old = _site getOrDefault ["pos", _x get "pos"];
    if ((_old distance2D (_x get "pos")) > 200) then {_site set ["strikes", 0]; _site set ["hunt", false]};
    private _weapons = _site get "weapons";
    {
        // (a gunner is not the weapon, his vehicle is)
        private _w = if (_x isKindOf "CAManBase" && {!isNull objectParent _x}) then {objectParent _x} else {_x};
        if (!(_w in _weapons) && {([_g, [_w]] call AIC_fnc_airDefence) > 0}) then {_weapons pushBack _w};
    } forEach (_x getOrDefault ["known", []]);
    _site set ["level", (_site get "level") max (_x get "aaLevel")];
    _site set ["pos", +(_x get "pos")];
    _site set ["err", _x getOrDefault ["err", 0]];
    _site set ["speed", vectorMagnitude (_x getOrDefault ["vel", [0, 0, 0]])];
    _site set ["seen", _x getOrDefault ["lastSeen", _now]];
    _site set ["power", _x getOrDefault ["power", 1]];
} forEach (_cmd getOrDefault ["knownEnemies", []]);

{
    private _site = _sites get _x;
    private _weapons = _site get "weapons";
    private _left = _weapons select {alive _x && {_x isKindOf "CAManBase" || {(crew _x) findIf {alive _x} >= 0}}};
    _site set ["weapons", _left];
    if (_weapons isNotEqualTo [] && {_left isEqualTo []}) then {
        _sites deleteAt _x;
        ["%1: enemy air defence at %2 is out (%3 fire missions)", [_side, mapGridPosition (_site get "pos"), _site get "strikes"]] call AIC_fnc_log;
        if ((_site get "level") >= 2 && {([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true}) then {
            [_side, format ["Enemy air defence at grid %1 is out.", mapGridPosition (_site get "pos")]] call AIC_fnc_sideMessage;
        };
        continue;
    };
    if (_left isNotEqualTo []) then {_site set ["level", [1, 2] select ((_left findIf {!(_x isKindOf "CAManBase")}) >= 0)]};
    if (isNull (_site get "group") || {(_now - (_site get "seen")) > ([AIC_AA_MEMORY_MEN, AIC_AA_MEMORY] select ((_site get "level") >= 2))}) then {_sites deleteAt _x};
} forEach (keys _sites);
if (count _sites == 0) exitWith {_sites};

// ---------------------------------------------------------------- which are in the way
private _front = [];
private _op = _cmd getOrDefault ["operation", createHashMap];
if (count _op > 0) then {
    {
        private _p = ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["pos", []];
        if (count _p >= 2) then {_front pushBack _p};
    } forEach ([_op getOrDefault ["main", ""]] + (_op getOrDefault ["supports", []]));
};
{
    private _p = _x getOrDefault ["pos", []];
    if (count _p >= 2) then {_front pushBack _p};
} forEach (values (_cmd getOrDefault ["assaults", createHashMap]));

// (without aircraft of our own nothing has to be cleared for them)
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _air = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true
    && {((values _groupData) findIf {_x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) in ["HELI", "PLANE"]}}) >= 0};
private _wanted = [];
{
    private _site = _y;
    private _pos = _site get "pos";
    private _need = _air && {
        (_now - (_site get "wanted")) <= AIC_AA_WANTED || {(_front findIf {(_x distance2D _pos) < AIC_AA_FRONT}) >= 0}
    };
    if (_need) then {
        _wanted pushBack [_site get "level", -(_site get "strikes"), _site get "seen", _x];
    } else {
        _site set ["hunt", false];
    };
} forEach _sites;
if (_wanted isEqualTo []) exitWith {_sites};
_wanted sort false;

// ---------------------------------------------------------------- the guns
private _batteries = [];
if (([_cmd, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true) then {
    {
        private _g = _y getOrDefault ["group", grpNull];
        if ((_y getOrDefault ["type", ""]) isEqualTo "ARTY" && {!isNull _g} && {!(_g getVariable ["AIC_exclude", false])}) then {_batteries pushBack _g};
    } forEach _groupData;
};
// one mission a minute, and it does not use up the guns' turn at the enemy's troops
private _lastArty = _cmd getOrDefault ["lastArtyTime", -1e6];
private _fired = (_now - (_cmd getOrDefault ["lastAirDefenceFire", -1e6])) < 60;
{
    private _site = _sites get (_x select 3);
    private _pos = _site get "pos";
    private _level = _site get "level";
    private _strikes = _site get "strikes";
    // its position has to be good enough to hit it
    private _aim = (_site get "err") <= AIC_AA_AIM && {(_site get "speed") < 2 || {(_now - (_site get "seen")) <= 45}};
    private _rounds = [AIC_AA_ROUNDS_MEN, AIC_AA_ROUNDS] select (_level >= 2);
    private _reach = [];
    if (_strikes < AIC_AA_STRIKES) then {
        // (all guns, also those still busy: worth waiting for)
        {if (_x getVariable ["AIC_gunsMoving", false] || {([_x, false, "HE", _pos] call AIC_fnc_artyGuns) isNotEqualTo []}) then {_reach pushBack _x}} forEach _batteries;
    };
    _site set ["hunt", _level >= 2 && {_reach isEqualTo []} && {
        ((values _groupData) findIf {
            _x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]} && {
                private _l = [_x getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader;
                !isNull _l && {(_l distance2D _pos) < AIC_AA_HUNT}
            }
        }) >= 0
    }];
    if (_fired || {!_aim} || {(_now - (_site get "struck")) < AIC_AA_AGAIN} || {(_site get "quietUntil") > _now}) then {continue};
    {
        private _guns = [_x, true, "HE", _pos] call AIC_fnc_artyGuns;
        if (_guns isEqualTo [] || {([_cmd, _x] call AIC_fnc_gunReserve) < _rounds}) then {continue};
        (_guns select 0) params ["_gun", "_mags"];
        private _eta = _gun getArtilleryETA [_pos, _mags select 0];
        private _rec = _groupData getOrDefault [hashValue _x, createHashMap];
        private _lastHE = _rec getOrDefault ["lastHE", -1e6];
        if ([_cmd, _x, _pos, _rounds, "HE", false, 0, ((_site get "err") max 15) min 60] call AIC_fnc_fireMission) exitWith {
            _fired = true;
            _cmd set ["lastAirDefenceFire", _now];
            _cmd set ["lastArtyTime", _lastArty];
            _rec set ["lastHE", _lastHE];
            _site set ["strikes", _strikes + 1];
            _site set ["struck", _now];
            // shells on their heads: they shoot at nothing for a while
            if (_level < 2) then {_site set ["quietUntil", _now + (_eta max 0) + 4 * _rounds + AIC_AA_QUIET]};
            ["%1: fire on the air defence at %2 (level %3, mission %4)", [_side, mapGridPosition _pos, _level, _strikes + 1]] call AIC_fnc_log;
        };
    } forEach _reach;
} forEach _wanted;

_sites
