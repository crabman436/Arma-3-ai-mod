/*
    Function: AIC_fnc_fireMission

    Description:
        Orders an artillery group to fire on a position (server only).
        For every artillery-capable vehicle of the group (artilleryScanner == 1,
        alive, crewed gunner; up to _maxGuns free guns when > 0) a magazine of
        the mission's kind is chosen from getArtilleryAmmo (AIC_fnc_artilleryMagScore:
        "HE" the default [FFE / immediate suppression], "SMOKE" an obscuration
        screen, "ILLUM" coordinated illumination [COORD ILLUM]) and the
        vehicle fires with doArtilleryFire if the target is inRangeOfArtillery
        for that magazine (all rounds, also when it has to reload in between:
        AIC_fnc_finishMission). The group is woken
        first (AIC_fnc_setGroupSim false), since a parked group would not
        fire.

        Danger close: the mission is refused if any alive unit of a side
        friendly to the commander (getFriend >= 0.6, includes the own side)
        is within 150 m of the target (AIC_SMOKE_DANGER m for smoke, which
        is laid close to our own men on purpose; not checked for
        illumination, which bursts in the air): men on foot and the crews of the
        vehicles there, from one nearEntities query (no scan of allUnits).
        Aircraft flying higher than 50 m are ignored for this check, and so
        are civilians (every side is friendly to civilian by default, which
        would otherwise block every mission on a populated town) unless the
        commander itself is civilian.

        On success the battery changes position once the rounds are away
        and hostile commanders with guns get a report (setting "gunsMove",
        AIC_fnc_moveGuns, AIC_fnc_counterBattery), "lastArtyTime" is set on the commander ("lastSmokeTime"
        / "lastIllumTime" for the other kinds: smoke and light do not use up
        the guns' turn at the enemy), the artillery
        group's record gets task "SUPPORT" (after HE also "lastHE", its own
        turn with "firePlan") and players of the side get a
        short report (if "reportToPlayers"). HE missions of the last ten
        minutes are kept in the commander's "heLog" [[time, target, rounds of
        all guns], ...]. Cooldowns are checked by the
        caller (AIC_fnc_supportCycle), not here, so scripted missions work.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - artillery group
        2: ARRAY   - target position (2D or 3D)
        3: NUMBER  - (optional) rounds per gun, default 3 (clamped 1..12)
        4: STRING  - (optional) kind: "HE" (default), "SMOKE", "ILLUM"
        5: BOOL    - (optional) skip danger-close check (caller checked), default false
        6: NUMBER  - (optional) max guns to fire, default 0 (all free guns)
        7: NUMBER  - (optional) battery sheaf radius in m (0..60), default 0

    Returns:
        BOOL - true if at least one gun fired

    Example:
        [_cmd, _mortarGroup, getPosATL _enemyLeader, 4] call AIC_fnc_fireMission;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_rounds", 3, [0]],
    ["_kind", "HE", [""]],
    ["_skipDangerClose", false, [false]],
    ["_maxGuns", 0, [0]],
    ["_sheaf", 0, [0]]
];
_kind = toUpperANSI _kind;
if !(_kind in ["HE", "SMOKE", "ILLUM"]) then { _kind = "HE"; };
_sheaf = (_sheaf max 0) min 60;

if (!isServer) exitWith { false };
if (count _cmd == 0 || { isNull _group } || { count _pos < 2 }) exitWith { false };

private _side = _cmd getOrDefault ["side", side _group];
private _target = [_pos select 0, _pos select 1, 0];
_rounds = ((round _rounds) max 1) min 12;

// ---------------------------------------------------------------- danger close
// the engine's spatial query instead of a scan of allUnits: men on foot and
// the crews of vehicles within the radius (aircraft above 50 m are ignored)
// Game-scale HE danger-close radius is 150 m (ATP 3-09.30 doctrine is 600 m
// for mortars/cannon artillery, which would starve fires in Arma town fights).
private _dangerRadius = switch (_kind) do { case "SMOKE": { AIC_SMOKE_DANGER }; case "ILLUM": { 0 }; default { 150 }; };
private _fnc_friendly = {
    params ["_unit"];
    private _uSide = side group _unit;
    alive _unit
    && { _uSide isEqualTo _side || { _uSide in [west, east, independent] && { (_side getFriend _uSide) >= AIC_HOSTILE_FRIEND } } }
};
private _fnc_isDangerClose = {
    params ["_pt", ["_log", false]];
    if (_dangerRadius <= 0) exitWith { false };
    private _near = _pt nearEntities [["CAManBase", "LandVehicle", "Ship", "Air"], _dangerRadius];
    private _friendlyIdx = _near findIf {
        if (_x isKindOf "CAManBase") then {
            [_x] call _fnc_friendly
        } else {
            !(_x isKindOf "Air" && {
                private _p = getPosASL _x;
                private _h = if (surfaceIsWater _p) then { _p select 2 } else { (getPosATL _x) select 2 };
                _h > 50
            })
            && { ((crew _x) findIf { [_x] call _fnc_friendly }) >= 0 }
        }
    };
    if (_friendlyIdx >= 0) exitWith {
        if (_log && { !isNil "AIC_ns" } && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
            ["fireMission (%1): DANGER CLOSE - friendly %2 within %3 m of %4, %5 mission refused", [
                _side, _near select _friendlyIdx, _dangerRadius, mapGridPosition _pt, _kind
            ]] call AIC_fnc_log;
        };
        true
    };
    false
};
if (!_skipDangerClose && { [_target, true] call _fnc_isDangerClose }) exitWith { false };

// ---------------------------------------------------------------- guns
// (skipBusy=true: a second doArtilleryFire replaces the first)
private _guns = ([_group, true, _kind] call AIC_fnc_artyGuns) apply { _x select 0 };

if (_guns isEqualTo []) exitWith {
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["fireMission (%1): group %2 has no usable artillery (none, no %3 ammo, every gun still firing or about to move)", [_side, groupId _group, _kind]] call AIC_fnc_log;
    };
    false
};

// parked guns (dynamic simulation) would not fire: wake the group first
[_cmd, _group, false] call AIC_fnc_setGroupSim;

private _fired = 0;
private _firing = [];
private _eta = -1;
private _usedMag = "";
{
    private _veh = _x;
    private _mags = getArtilleryAmmo [_veh];
    if (_mags isEqualTo []) then { continue };

    // best scoring magazine (AIC_fnc_artilleryMagScore: HE first, never
    // smoke / illumination / mines / guided) that can reach the target with a valid ETA
    private _scored = (_mags apply { [[_x, _kind] call AIC_fnc_artilleryMagScore, _x] }) select { (_x select 0) >= 0 };
    if (_scored isEqualTo []) then { continue };
    _scored sort false;

    private _fnc_pickMag = {
        params ["_pt"];
        private _res = ["", -1];
        {
            private _mag = _x select 1;
            if !(_pt inRangeOfArtillery [[_veh], _mag]) then { continue };
            private _e = _veh getArtilleryETA [_pt, _mag];
            if (_e isEqualType 0 && { _e >= 0 }) exitWith { _res = [_mag, _e]; };
        } forEach _scored;
        _res
    };

    private _aim = _target;
    private _pick = ["", -1];
    if (_sheaf > 0 && { _fired > 0 }) then {
        private _candPos = _target getPos [_sheaf, (_fired * 137.5) % 360];
        _candPos = [_candPos select 0, _candPos select 1, 0];
        if (!surfaceIsWater _candPos && { !([_candPos, false] call _fnc_isDangerClose) }) then {
            private _cPick = [_candPos] call _fnc_pickMag;
            if ((_cPick select 0) isNotEqualTo "") then {
                _aim = _candPos;
                _pick = _cPick;
            };
        };
    };
    if ((_pick select 0) isEqualTo "") then {
        _pick = [_target] call _fnc_pickMag;
    };
    _pick params ["_chosen", "_vehEta"];
    if (_chosen isEqualTo "") then { continue };

    [_veh, "doArtilleryFire", [_aim, _chosen, _rounds]] call AIC_fnc_do;
    // (he may have left the gun when they land, and is on foot then: AIC_fnc_groupEvent)
    if (_kind isEqualTo "HE") then { (gunner _veh) setVariable ["AIC_shelling", time + AIC_SHELLED_TIME]; };
    _fired = _fired + 1;
    _firing pushBack _veh;
    _usedMag = _chosen;

    if (_vehEta > 0) then { _eta = _eta max _vehEta; };
    // busy until the last round is away: turret slew / flight window plus a few seconds a round
    private _busyPad = if (_vehEta > 0) then { (_vehEta min 45) max 15 } else { 30 };
    _veh setVariable ["AIC_gunBusy", time + _busyPad + 4 * _rounds];
    // (the engine ends the order with the magazine)
    _veh setVariable ["AIC_gunMission", (_veh getVariable ["AIC_gunMission", 0]) + 1];
    [_cmd, _veh, _aim, _chosen, _rounds, _vehEta] spawn AIC_fnc_finishMission;
    if (_maxGuns > 0 && { _fired >= _maxGuns }) exitWith {};
} forEach _guns;

if (_fired == 0) exitWith {
    ["fireMission (%1): target %2 out of range of %3 or no %4 ammo", [_side, mapGridPosition _target, groupId _group, _kind]] call AIC_fnc_log;
    false
};

// ---------------------------------------------------------------- bookkeeping
_cmd set [switch (_kind) do { case "SMOKE": { "lastSmokeTime" }; case "ILLUM": { "lastIllumTime" }; default { "lastArtyTime" }; }, time];

if (_kind isEqualTo "HE") then {
    private _log = (_cmd getOrDefault ["heLog", []]) select {(time - (_x select 0)) < 600};
    _log pushBack [time, _target, _fired * _rounds];
    _cmd set ["heLog", _log];
};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _record = _groupData getOrDefault [hashValue _group, createHashMap];
if (count _record > 0) then {
    if (_kind isEqualTo "HE") then { _record set ["lastHE", time]; };
    _record set ["task", "SUPPORT"];
    _record set ["taskPos", _target];
    _record set ["taskTime", time];
    _record set ["objective", ""];
    // keep orders' stuck-detection keys in sync with every task change
    private _gLdr = [_group] call AIC_fnc_groupLeader;
    if (!isNull _gLdr) then { _record set ["lastPos", getPosATL _gLdr]; };
    _record set ["lastMoveTime", time];
};

// guns that fired are located by the enemy's (AIC_fnc_counterBattery), so they
// go somewhere else (AIC_fnc_moveGuns). Not for a flare or a little smoke, and
// not when the enemy has no guns. A battery that is told to hold (group variable
// "AIC_hold") stays where it was placed
private _heard = false;
{
    private _their = _y;
    if (
        _kind isEqualTo "HE" && {_x in [west, east, independent]} && {_x isNotEqualTo _side} && {(_side getFriend _x) < AIC_HOSTILE_FRIEND}
        && {([_their, "gunsMove"] call AIC_fnc_getSetting) isEqualTo true}
        && {((values (_their getOrDefault ["groupData", createHashMap])) findIf {_x isEqualType createHashMap && {(_x getOrDefault ["type", ""]) isEqualTo "ARTY"}}) >= 0}
    ) then {
        private _at = getPosATL (_firing select 0) getPos [random AIC_GUN_LOCATE_OFF, random 360];
        (_their getOrDefault ["gunReports", [], true]) pushBack [[_at select 0, _at select 1, 0], time];
        _heard = true;
    };
} forEach (AIC_ns getOrDefault ["commanders", createHashMap]);
if (_heard && {([_cmd, "gunsMove"] call AIC_fnc_getSetting) isEqualTo true} && {[_group] call AIC_fnc_mayTake}) then {
    [_cmd, _group, _firing, _rounds] spawn AIC_fnc_moveGuns;
};

private _missionLabel = switch (_kind) do {
    case "SMOKE": { "OBSCURATION / SMOKE" };
    case "ILLUM": { "COORD ILLUM" };
    default { "FFE / IMMEDIATE SUPPRESSION" };
};
["fireMission (%1): %2 gun(s) of %3 firing %4 (%5) - %6 x %7 at %8, ETA %9 s", [
    _side, _fired, groupId _group, _missionLabel, _kind, _rounds, _usedMag, mapGridPosition _target, round _eta
]] call AIC_fnc_log;

// ---------------------------------------------------------------- report
if (([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true) then {
    [_side, format ["%5: %1 gun(s), %2 rounds each on grid %3%4.",
        _fired, _rounds, mapGridPosition _target,
        ["", format [", splash in %1 s", round _eta]] select (_eta > 0),
        switch (_kind) do { case "SMOKE": { "Smoke screen" }; case "ILLUM": { "Illumination" }; default { "Fire mission" }; }
    ]] call AIC_fnc_sideMessage;
};

true
