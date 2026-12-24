/*
 * Name: AIC_fnc_huntCycle
 * Description:
 *   Somebody goes after an intruder (setting "huntIntruders"; once per
 *   commander cycle, after AIC_fnc_pursuitCycle). A place of ours has raised
 *   its alarm (AIC_fnc_raiseAlarm) and the enemy inside it is weak: at most
 *   AIC_HUNT_PREY groups, no stronger than AIC_HUNT_WEAK with everybody
 *   around the place, and half as strong as its garrison at most. Then two
 *   groups of the garrison go for the strongest of them, from two sides
 *   (AIC_fnc_huntWatch leads them, task "PURSUE", record "hunt"):
 *     - an armed vehicle, the quick-reaction force of a base first;
 *     - a team on foot: a small squad with launchers, or AIC_HUNT_MEN men
 *       of the squad nearest to him, those with launchers first (against a
 *       vehicle there has to be one). Nobody leaves his post for it: no
 *       sentries, nobody at a static gun or with a wounded man, and the rest
 *       of the squad stays where it is (AIC_fnc_splitGroup). A team that was
 *       on the last hunt goes again.
 *   One of the two alone goes only if it can deal with him alone: stronger by
 *   AIC_PURSUE_ODDS, a team against a vehicle with two launchers at least (a
 *   car: or as strong as that). When a hunt has cost a group, nobody goes for
 *   AIC_ALARM_TIME s (objective "huntLost"). All others
 *   stay at their posts. Who raised the alarm knows of him at once, also
 *   while the report to the general is on its way (setting "lateReports").
 *   A squad on a headless client joins in one of the next cycles.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - groups sent in this cycle
 *
 * Example:
 *   [_cmd] call AIC_fnc_huntCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "huntIntruders"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _places = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
    && {(_now - (_x getOrDefault ["alarmTime", -1e6])) < AIC_HUNT_FRESH}
    && {count (_x getOrDefault ["pos", []]) >= 2} && {(_x getOrDefault ["givenUntil", -1]) <= _now}
};
if (_places isEqualTo []) exitWith {0};

// two men seen are seldom alone
private _fnc_weight = {
    params ["_type", "_power"];
    [_power, _power max AIC_PURSUE_LEAST] select (_type isEqualTo "INF")
};
// the enemies on the ground seen lately: [position, type, power, group]
private _known = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _p = _x getOrDefault ["pos", []];
    private _g = _x getOrDefault ["group", grpNull];
    private _type = _x getOrDefault ["type", ""];
    if (count _p < 2 || {isNull _g} || {_type in ["HELI", "PLANE", "NAVAL"]} || {(_now - (_x getOrDefault ["lastSeen", -1e6])) > AIC_HUNT_FRESH}) then {continue};
    // (nobody is left of those who were seen: the report outlives them, and there is nobody to go after)
    private _met = _x getOrDefault ["known", []];
    if (_met isNotEqualTo [] && {((units _g) findIf {alive _x && {!captive _x} && {_x in _met || {(vehicle _x) in _met}}}) < 0}) then {continue};
    _known pushBack [_p, _type, [_type, _x getOrDefault ["power", 0]] call _fnc_weight, _g];
} forEach (_cmd getOrDefault ["knownEnemies", []]);

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _records = (values _groupData) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _sent = 0;
{
    private _obj = _x;
    private _id = _obj getOrDefault ["id", ""];
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    private _hunters = _obj getOrDefault ["hunters", []];
    private _on = _hunters isNotEqualTo [];
    private _prey = _obj getOrDefault ["huntPrey", grpNull];
    private _at = _obj getOrDefault ["alarmPos", _pos];
    private _type = _obj getOrDefault ["huntType", "INF"];
    private _their = 0;
    private _his = 0; // (without the others around)
    if (_on) then {
        // the men for it came home from a headless client meanwhile: they follow
        // (as long as somebody is on it)
        if (isNull _prey || {(_hunters findIf {!isNull _x && {((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isEqualTo "PURSUE"} && {((units _x) findIf {alive _x}) >= 0}}) < 0}
            || {(_now - (_obj getOrDefault ["huntStart", -1e6])) > AIC_HUNT_LATE}
            || {(_hunters findIf {((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["type", ""]) isEqualTo "INF"}) >= 0}) then {_prey = grpNull};
    } else {
        _prey = grpNull;
        if ((_now - (_obj getOrDefault ["huntEnd", -1e6])) < AIC_HUNT_AGAIN) exitWith {};
        // (nobody is fed to him team by team)
        if ((_now - (_obj getOrDefault ["huntLost", -1e6])) < AIC_ALARM_TIME) exitWith {};
        private _all = +_known;
        private _have = _all apply {_x select 3};
        {
            if (isNull _x || {!alive _x} || {captive _x} || {_x isKindOf "Air"} || {((crew _x) findIf {alive _x}) < 0}) then {continue};
            private _g = group effectiveCommander _x;
            if (isNull _g || {_g in _have}) then {continue};
            _have pushBack _g;
            private _t = [_g, [_x]] call AIC_fnc_classifyGroup;
            _all pushBack [_at, _t, [_t, ([_g, [_x]] call AIC_fnc_groupPower) max 1] call _fnc_weight, _g];
        } forEach (_obj getOrDefault ["alarmTargets", []]);
        private _in = _all select {((_x select 0) distance2D _pos) < _radius + AIC_HUNT_NEAR};
        private _around = 0;
        {if (((_x select 0) distance2D _pos) < _radius + AIC_HUNT_AROUND) then {_around = _around + (_x select 2)}} forEach _all;
        // (nobody inside, or the first of many: every man at his post)
        if (_in isEqualTo [] || {count _in > AIC_HUNT_PREY} || {_around > AIC_HUNT_WEAK}) exitWith {};
        {
            if ((_x select 2) > _their && {!((_x select 1) in ["STATIC", "ARTY"])}) then {
                _at = _x select 0;
                _type = _x select 1;
                _their = _x select 2;
                _prey = _x select 3;
            };
        } forEach _in;
        _his = _their;
        _their = _their max _around;
    };
    if (isNull _prey) then {continue};
    private _vehicle = _type in ["MOTOR", "MECH", "ARMOR"];

    // --- who is there, and who can go ------------------------------------------------------
    private _ours = 0;
    private _squads = 0;
    private _cars = [];
    private _feet = [];
    (_obj getOrDefault ["huntAsked", [grpNull, -1e6]]) params ["_asked", "_askedAt"];
    if ((_now - _askedAt) > AIC_HUNT_LATE) then {_asked = grpNull};
    {
        private _rec = _x;
        private _g = _rec get "group";
        private _l = [_g, false] call AIC_fnc_groupLeader;
        if (isNull _l || {(_l distance2D _pos) > _radius + AIC_HUNT_NEAR} || {!((_rec getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])}
            || {!(_id in [_rec getOrDefault ["objective", ""], _rec getOrDefault ["home", ""]])}
            || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true} || {(_rec getOrDefault ["antiAir", false]) isEqualTo true}) then {continue};
        private _power = _rec getOrDefault ["power", 0];
        private _kind = _rec getOrDefault ["type", ""];
        _ours = _ours + _power;
        if (_kind isEqualTo "INF") then {_squads = _squads + 1};
        if ((_rec getOrDefault ["strength", 1]) < AIC_PURSUE_STRENGTH || {(_rec getOrDefault ["brokenUntil", -1]) > _now}
            || {count (_rec getOrDefault ["recover", createHashMap]) > 0} || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []}
            || {(_rec getOrDefault ["outpost", []]) isNotEqualTo []} || {_rec getOrDefault ["opReserve", false]} || {(_rec getOrDefault ["helpFor", ""]) isNotEqualTo ""}
            || {!([_g] call AIC_fnc_mayTake)} || {_g getVariable ["AIC_marching", false]}
            || {((units _g) findIf {isPlayer _x}) >= 0}) then {continue};
        private _d = _l distance2D _at;
        if (_kind in ["MOTOR", "MECH", "ARMOR"]) then {
            private _v = [_l] call AIC_fnc_vehicleOf;
            if (_on || {isNull _v} || {!canMove _v} || {(fuel _v) < 0.2} || {([_v, true] call AIC_fnc_vehicleWeapons) isEqualTo []}
                // (a machine gun on a car does nothing to a carrier)
                || {_type in ["MECH", "ARMOR"] && {(_rec getOrDefault ["antiArmor", 0]) < 1}}) then {continue};
            _cars pushBack [_d - ([0, AIC_HUNT_FIRST] select ((_rec getOrDefault ["role", ""]) isEqualTo "QRF")), _forEachIndex, _g, _power];
            continue;
        };
        if (_kind isNotEqualTo "INF" || {_vehicle && {(_rec getOrDefault ["antiArmor", 0]) < 1}}
            || {((units _g) findIf {alive _x && {!isNull objectParent _x} && {!((objectParent _x) isKindOf "StaticWeapon")}}) >= 0}) then {continue};
        // (one that is here comes before one on a headless client, and one that was asked for stays the one)
        _feet pushBack [
            _d - ([0, AIC_HUNT_FIRST] select (({alive _x} count units _g) <= AIC_HUNT_SMALL)) + ([AIC_HUNT_FIRST, 0] select (local _g))
                - ([0, 5 * AIC_HUNT_FIRST] select (_g isEqualTo _asked))
                // (the garrison named for a place just taken last, AIC_fnc_settleIn)
                + ([0, 5 * AIC_HUNT_FIRST] select ((_rec getOrDefault ["settles", -1]) > _now)),
            _forEachIndex, _g, _rec
        ];
    } forEach _records;
    if (!_on && {_ours < 2 * _their}) then {continue};
    _cars sort true;
    _feet sort true;
    private _car = _cars param [0, []];

    // --- the team on foot ------------------------------------------------------------------
    private _team = grpNull;
    private _late = false;
    private _alone = _car isEqualTo [] && {!_on};
    private _fnc_tubes = { // those of these men who have a launcher against vehicles, and a rocket
        params ["_of"];
        _of select {
            secondaryWeapon _x isNotEqualTo "" && {([group _x, [_x]] call AIC_fnc_airDefence) == 0}
            && {(secondaryWeaponMagazine _x) isNotEqualTo [] || {((magazines _x) arrayIntersect (compatibleMagazines secondaryWeapon _x)) isNotEqualTo []}}
        }
    };
    // can they deal with him if no vehicle comes along?
    private _fnc_able = {
        params ["_power", "_tubes"];
        if (_vehicle && {_tubes >= 2} && {_power >= AIC_PURSUE_ODDS * (_their - _his)}) exitWith {true};
        !(_type in ["MECH", "ARMOR"]) && {_power >= AIC_PURSUE_ODDS * _their}
    };
    private _fnc_busy = {
        _x getVariable ["AIC_sentry", false] || {_x getVariable ["AIC_helping", false]} || {!isNull objectParent _x} || {!isNull (_x getVariable ["AIC_gunnerOf", objNull])}
    };
    {
        _x params ["", "", "_g", "_rec"];
        private _men = (units _g) select {alive _x};
        private _power = _rec getOrDefault ["power", 0];
        // a small one goes as it is, as long as another squad holds the place
        // (men split off before only if that was for a hunt or the like)
        if (count _men <= AIC_HUNT_SMALL) then {
            if (count _men > 1 && {_squads > 1} && {(_rec getOrDefault ["teamId", 0]) == 0 || {_rec getOrDefault ["rejoin", false]}} && {(_men findIf _fnc_busy) < 0}
                && {!_alone || {[_power, count ([_men] call _fnc_tubes)] call _fnc_able}}) then {_team = _g; break};
            continue;
        };
        if (_g getVariable ["AIC_noSplit", false] || {(_rec getOrDefault ["teamId", 0]) > 0}
            || {!(([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true)}) then {continue};
        private _free = _men select {
            _x isNotEqualTo leader _g && {!(call _fnc_busy)} && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}
        };
        private _tubes = [_free] call _fnc_tubes;
        private _n = AIC_HUNT_MEN min (count _men - AIC_TEAM_MIN_SIZE) min (count _free);
        if (_n < 2 || {_vehicle && {_tubes isEqualTo []}}) then {continue};
        if (_alone && {!([_power * _n / count _men, (count _tubes) min _n] call _fnc_able)}) then {continue};
        // (a squad on a headless client cannot be split there: next cycle)
        if !([_rec, 300] call AIC_fnc_callHome) then {_late = true; _obj set ["huntAsked", [_g, _now]]; break};
        private _pick = _free apply {
            [parseNumber !(_x in _tubes), parseNumber (_x getUnitTrait "medic") + parseNumber (_x getUnitTrait "engineer"), _x distance2D leader _g, _free find _x]
        };
        _pick sort true;
        private _new = [_cmd, _g, 2, (_pick select [0, _n]) apply {_free select (_x select 3)}, true] call AIC_fnc_splitGroup;
        if (_new isNotEqualTo []) then {_team = _new select 0; break};
    } forEach _feet;

    // one of the two alone has to be good enough for him
    if (!_on && {isNull _team} && {!_late} && {_car isEqualTo [] || {(_car select 3) < AIC_PURSUE_ODDS * _their}}) then {continue};
    private _go = [];
    if (_car isNotEqualTo []) then {_go pushBack (_car select 2)};
    if (!isNull _team) then {_go pushBack _team};
    if (_go isEqualTo []) then {continue};

    // (in one piece: the hunt they were to join may have ended while the squad
    // was split. Then they defend the place, and go back to their squad)
    private _over = false;
    isNil {
        if (_on && {!("hunters" in _obj)}) exitWith {
            _over = true;
            if (!isNull _team) then {[_cmd, _team, "DEFEND", _pos, _id, true] call AIC_fnc_issueOrder};
            true
        };
        {
            private _g = _x;
            private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
            [_cmd, _g, false] call AIC_fnc_setGroupSim;
            // (the new team has none, and its men have left their posts already)
            [_g] call AIC_fnc_clearWaypoints;
            [_g, false] call AIC_fnc_setMarch;
            [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
            // (men on foot keep together, a vehicle goes for him)
            [_g, "setCombatMode", ["RED", "YELLOW"] select (_g isEqualTo _team)] call AIC_fnc_do;
            [_g, "setSpeedMode", "FULL"] call AIC_fnc_do;
            {_rec set _x} forEach [
                ["task", "PURSUE"], ["hunt", _id], ["taskPos", []], ["taskTime", _now], ["objective", _id], ["lastPos", getPosATL (leader _g)], ["lastMoveTime", _now],
                ["vehPosts", false], ["inPark", false], ["overwatch", false], ["assaultRole", ""], ["garrisonToken", -1], ["garrisonDone", false]
            ];
            _hunters pushBackUnique _g;
        } forEach _go;
        if (!_on) then {
            {_obj set _x} forEach [["hunters", _hunters], ["huntPrey", _prey], ["huntType", _type], ["huntStart", _now]];
        };
        true
    };
    if (_over) then {continue};
    _sent = _sent + count _go;
    if (!_on) then {[_cmd, _id, _prey, _hunters, [_at select 0, _at select 1, 0], _his] spawn AIC_fnc_huntWatch};
    ["%1: %2 %3 an intruder at '%4' (%5, strength %6), the others stay at their posts", [
        _side, _go apply {groupId _x}, ["go after", "join the hunt for"] select _on, _id, _type, round _their
    ]] call AIC_fnc_log;
} forEach _places;

_sent
