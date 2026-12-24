/*
 * Name: AIC_fnc_ambushWatch
 * Description:
 *   A group in ambush, from its way there to its way home (scheduled, one
 *   per group). At the spot the men lie down in a line facing the road and
 *   hold their fire; the engineer lays mines on the road if wanted
 *   (AIC_fnc_layMines). They open fire when an enemy they know of is within
 *   AIC_AMBUSH_ZONE m of the point on the road or close to one of them (on
 *   foot AIC_AMBUSH_FOOT m: attackers walk in across the fields), or
 *   when they are shot at. Enemies they see farther off they report to the
 *   place (AIC_fnc_watchReport, setting "earlyAlarm"). A force AIC_AMBUSH_ODDS times as strong, or
 *   armour when nobody has an anti-tank weapon, is let through. After
 *   AIC_AMBUSH_FIGHT s, a third of the men lost, or nobody left to shoot at,
 *   they go home (with a third lost on the way there as well, setting
 *   "teamsGoHome"); unused they are relieved after AIC_AMBUSH_TIME s. Any
 *   other order ends it.
 *   Commander key "ambushes": objective id -> HashMap "group", "road",
 *   "spot", "state" ("GO", "WAIT", "FIRE"), "since".
 *
 * Parameters:
 *   as AIC_fnc_orderAmbush: commander, group, objective id, spot, road, direction, mines,
 *   and whether they are there from the start (the mines lie at once then)
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   [_cmd, _group, _objId, _spot, _road, _dir, false] spawn AIC_fnc_ambushWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params ["_cmd", "_group", "_objId", "_spot", "_road", "_dir", "_mines", ["_ready", false]];

private _side = _cmd getOrDefault ["side", side _group];
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _entry = createHashMapFromArray [["group", _group], ["road", _road], ["spot", _spot], ["state", "GO"], ["since", time]];
(_cmd getOrDefault ["ambushes", createHashMap, true]) set [_objId, _entry];
private _fnc_alive = {(units _group) select {alive _x}};
// what they see of the enemy they report to the place, without a shot (setting "earlyAlarm")
private _place = [_cmd, _objId] call AIC_fnc_getObjective;
private _reports = ([_cmd, "earlyAlarm"] call AIC_fnc_getSetting) isEqualTo true && {count _place > 0};
private _out = if (_reports) then {(_place get "pos") getPos [5000, (_place get "pos") getDir _road]} else {[]};
private _lastLook = time;
private _fnc_ours = {!isNull _group && {(_rec getOrDefault ["task", ""]) isEqualTo "AMBUSH"} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}};

// ---------------------------------------------------------------- the way there
private _limit = time + AIC_AMBUSH_WALK;
private _set = count (call _fnc_alive);
private _fnc_few = {count (call _fnc_alive) <= _set * 2 / 3 && {([_cmd, "teamsGoHome"] call AIC_fnc_getSetting) isEqualTo true}};
private _free = false;
waitUntil {
    sleep 3;
    // shot at on the way: they fight back (GREEN again at the spot)
    if (!_free && {(time - (_rec getOrDefault ["lastHit", -1e6])) < 6} && {call _fnc_ours}) then {
        _free = true;
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    };
    if (_reports && {call _fnc_ours}) then {[_cmd, _group, _place, _out, 0, "the ambush team %1 (on its way)"] call AIC_fnc_watchReport};
    private _l = [_group] call AIC_fnc_groupLeader;
    !(call _fnc_ours) || {isNull _l} || {time > _limit} || {(_l distance2D _spot) < 20} || {call _fnc_few}
};
private _there = call _fnc_ours && {time <= _limit} && {!(call _fnc_few)};

// ---------------------------------------------------------------- in place
private _fire = false;
private _start = count (call _fnc_alive);
// (asked and done in one piece: an order may have come just now)
if (_there) then {
    isNil {
        _there = call _fnc_ours;
        if (_there) then {[_group] call AIC_fnc_clearWaypoints};
    };
};
if (_there) then {
    _entry set ["state", "WAIT"];
    _entry set ["since", time];
    [_group, "setBehaviourStrong", "STEALTH"] call AIC_fnc_do;
    [_group, "setCombatMode", "GREEN"] call AIC_fnc_do;
    private _men = call _fnc_alive;
    private _engineer = if (_mines) then {_men param [_men findIf {_x getUnitTrait "engineer" || {_x getUnitTrait "explosiveSpecialist"}}, objNull]} else {objNull};
    if (_ready && {!isNull _engineer} && {[_cmd, _objId, _road, _dir, _engineer, true] call AIC_fnc_layMines}) then {_engineer = objNull};
    private _look = _spot getDir _road;
    {
        // a line along the road, a few metres between them
        private _n = _forEachIndex;
        private _p = _spot getPos [AIC_AMBUSH_GAP * ceil (_n / 2), _look + ([90, -90] select (_n % 2))];
        _x setVariable ["AIC_ambushPos", _p];
        if (_x isNotEqualTo _engineer) then {[_x, "batch", [["doMove", _p], ["doWatch", _road]]] call AIC_fnc_do};
    } forEach _men;
    if (!isNull _engineer) then {[_cmd, _objId, _road, _dir, _engineer] spawn AIC_fnc_layMines};

    private _hasAt = {
        alive _x && {secondaryWeapon _x isNotEqualTo ""} && {([_group, [_x]] call AIC_fnc_airDefence) == 0}
            && {(secondaryWeaponMagazine _x) isNotEqualTo [] || {((magazines _x) arrayIntersect (compatibleMagazines secondaryWeapon _x)) isNotEqualTo []}}
    } count _men > 0;
    private _down = time + 40;
    private _end = time + AIC_AMBUSH_TIME;
    while {call _fnc_ours && {!_fire} && {time < _end}} do {
        sleep 2;
        if !(call _fnc_ours) exitWith {};
        _men = call _fnc_alive;
        if (_men isEqualTo []) exitWith {};
        if (_reports && {(time - _lastLook) >= 4}) then {
            [_cmd, _group, _place, _out, time - _lastLook, "the ambush team %1"] call AIC_fnc_watchReport;
            _lastLook = time;
        };
        // down once they are at their places
        {
            if (_x isEqualTo _engineer && {_x getVariable ["AIC_laying", false]}) then {continue};
            private _p = _x getVariable ["AIC_ambushPos", []];
            if (_p isNotEqualTo [] && {(_x distance2D _p) < 4 || {time > _down}}) then {
                _x setVariable ["AIC_ambushPos", nil];
                [_x, "batch", [["setUnitPos", "DOWN"], ["doWatch", _road]]] call AIC_fnc_do;
            };
        } forEach _men;
        private _leader = [_group] call AIC_fnc_groupLeader;
        if (isNull _leader) exitWith {};
        private _shot = (time - (_rec getOrDefault ["lastHit", -1e6])) < 6; // (a sighting is no shot)
        // (what a group on a headless client knows comes with its report)
        private _told = if (local _group) then {[]} else {((([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0) apply {_x param [4, objNull]}};
        private _known = {params ["_e"]; if (local _group) then {(_leader knowsAbout _e) > 0.4} else {_e in _told || {(vehicle _e) in _told}}};
        private _enemies = ((_road nearEntities [["CAManBase", "LandVehicle"], AIC_AMBUSH_ZONE]) + (_leader nearEntities [["CAManBase", "LandVehicle"], 40]) + (_leader nearEntities [["CAManBase"], AIC_AMBUSH_FOOT])) select {
            private _s = side group effectiveCommander _x;
            alive _x && {!captive _x} && {_s in [west, east, independent]} && {(_side getFriend _s) < AIC_HOSTILE_FRIEND} && {[_x] call _known}
        };
        _enemies = _enemies arrayIntersect _enemies;
        if (_enemies isEqualTo []) then {
            if (_shot) then {_fire = true};
            continue;
        };
        private _count = 0;
        {_count = _count + (if (_x isKindOf "CAManBase") then {1} else {{alive _x} count crew _x})} forEach _enemies;
        private _armour = (_enemies findIf {!(_x isKindOf "CAManBase") && {([_x] call AIC_fnc_vehicleType) in ["ARMOR", "MECH"]}}) >= 0;
        _fire = _shot || {_count <= AIC_AMBUSH_ODDS * count _men && {!_armour || {_hasAt}}};
        if (_fire) then {
            _entry set ["target", typeOf (_enemies select 0)];
            {[_group, "reveal", [_x, 4]] call AIC_fnc_do} forEach _enemies;
        };
    };
};

// ---------------------------------------------------------------- the fight
if (_fire && {call _fnc_ours}) then {
    _entry set ["state", "FIRE"];
    _entry set ["since", time];
    [_group, "setCombatMode", "RED"] call AIC_fnc_do;
    [_group, "setBehaviourStrong", "COMBAT"] call AIC_fnc_do;
    // (nobody goes on laying mines in front of him: AIC_fnc_layMines)
    {_x setVariable ["AIC_laying", nil]; [_x, "setUnitPos", "MIDDLE"] call AIC_fnc_do} forEach (call _fnc_alive);
    ["%1: ambush of %2 at %3 opens fire (%4)", [_side, groupId _group, mapGridPosition _road, _entry getOrDefault ["target", "shot at"]]] call AIC_fnc_log;
    private _t0 = time;
    private _seen = time;
    waitUntil {
        sleep 3;
        private _men = call _fnc_alive;
        if (((_road nearEntities [["CAManBase", "LandVehicle"], 200]) findIf {
            private _s = side group effectiveCommander _x;
            alive _x && {_s in [west, east, independent]} && {(_side getFriend _s) < AIC_HOSTILE_FRIEND}
        }) >= 0) then {_seen = time};
        !(call _fnc_ours) || {(time - _t0) > AIC_AMBUSH_FIGHT} || {(time - _seen) > 15} || {count _men <= _start * 2 / 3}
    };
};

// ---------------------------------------------------------------- home
private _ambushes = _cmd getOrDefault ["ambushes", createHashMap];
if ((_ambushes getOrDefault [_objId, createHashMap]) isEqualTo _entry) then {_ambushes deleteAt _objId};
{_x setVariable ["AIC_ambushPos", nil]; _x setVariable ["AIC_laying", nil]} forEach (units _group);
private _obj = [_cmd, _objId] call AIC_fnc_getObjective;
if (count _obj > 0) then {_obj set ["ambushAt", time]};
isNil {
    if (call _fnc_ours) then {
        [_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        [_cmd, _group, "DEFEND", _obj getOrDefault ["pos", _spot], _objId, true] call AIC_fnc_issueOrder;
    };
};
