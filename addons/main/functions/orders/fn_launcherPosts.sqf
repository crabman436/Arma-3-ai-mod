/*
 * Name: AIC_fnc_launcherPosts
 * Description:
 *   Anti-tank men of a garrison go to where they can see the enemy's
 *   vehicle (server; setting "launcherPosts"; once per commander cycle,
 *   after AIC_fnc_monitorOrders). Each man of a squad has one window, and a
 *   tank on the next street is on nobody's side. For every squad on foot
 *   that holds its positions and knows of an armed enemy vehicle seen in
 *   the last AIC_TUBE_FRESH s, within AIC_TUBE_FAR m of one of its men with a
 *   launcher and a rocket:
 *     - he sees the place it was seen at from where he is, and has not
 *       fired from there: he takes it as his target;
 *     - else he goes to the nearest free position in a building within
 *       AIC_TUBE_WALK m that has a clear line to it (AIC_fnc_takePost), not
 *       nearer than AIC_TUBE_NEAR m to it, nor the one he last fired from,
 *       nor farther than AIC_TUBE_LEAD m from his leader.
 *   AIC_fnc_launcherWatch does the rest until the rocket is out. After a shot
 *   the next cycle finds him another place: he does not fire twice from one.
 *   While a man holds fire after a shot, keep looking each cycle. Otherwise
 *   wait AIC_TUBE_TIME s after a failed search unless the vehicle moves.
 *   At most about AIC_TUBE_LINES lines are asked for in one cycle,
 *   the next one goes on with the squad after that (commander key
 *   "tubeTurn").
 *   One man of a squad at a time (unit variable "AIC_tankPost", the vehicle);
 *   never the leader, a sentry, a gunner or a man busy with a wounded one,
 *   and nobody with an enemy known within AIC_POST_RUN_NEAR m of him.
 *   Not for squads on a headless client (their rockets and what they know
 *   are only seen there).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - men who got a vehicle to deal with
 *
 * Example:
 *   [_cmd] call AIC_fnc_launcherPosts;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "launcherPosts"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _now = time;

// the armed vehicles seen lately: [vehicle, where]
private _targets = [];
{
    if (!(_x isEqualType createHashMap) || {!((_x getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"])}
        || {(_now - (_x getOrDefault ["lastSeen", -1e6])) > AIC_TUBE_FRESH}) then {continue};
    private _at = _x getOrDefault ["seenPos", _x getOrDefault ["pos", []]];
    if (count _at < 2) then {continue};
    private _first = vehicle (_x getOrDefault ["posObj", objNull]);
    // (the man seen best may walk beside his squad's vehicle)
    {
        private _v = vehicle _x;
        if (!alive _v || {!(_v isKindOf "LandVehicle")} || {_v isKindOf "StaticWeapon"} || {((crew _v) findIf {alive _x}) < 0} || {(_v distance2D _at) > 100 && {_v isNotEqualTo _first}}
            || {(_targets findIf {(_x select 0) isEqualTo _v}) >= 0} || {([_v] call AIC_fnc_vehicleArmament) == 0}) then {continue};
        _targets pushBack [_v, [_at select 0, _at select 1, 0]];
    } forEach ([_first] + (_x getOrDefault ["known", []]));
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_targets isEqualTo []) exitWith {0};

// nothing between a man's eyes there and the vehicle
private _fnc_line = {
    params ["_eye", "_v", "_at", "_man"];
    (lineIntersectsSurfaces [_eye, (AGLToASL _at) vectorAdd [0, 0, 1.5], _man, _v, true, 1, "VIEW", "FIRE"]) isEqualTo []
};
// (a tank behind houses and ten squads round it: so many lines a cycle, the next cycle goes on with the squad that is next)
private _lines = AIC_TUBE_LINES;
private _records = values (_cmd getOrDefault ["groupData", createHashMap]);
private _turn = _cmd getOrDefault ["tubeTurn", 0];
if (_turn >= count _records) then {_turn = 0};
_records = (_records select [_turn, count _records]) + (_records select [0, _turn]);
private _sent = 0;
{
    if (_lines <= 0) exitWith {_turn = (_turn + _forEachIndex) mod (count _records)};
    private _rec = _x;
    private _g = if (_rec isEqualType createHashMap) then {_rec getOrDefault ["group", grpNull]} else {grpNull};
    if (isNull _g || {!local _g} || {_g getVariable ["AIC_resettle", false]} || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"} || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"}
        || {(_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo (_g getVariable ["AIC_orderToken", 0])}
        || {(_rec getOrDefault ["parked", false]) isEqualTo true} || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}
        || {!([_g] call AIC_fnc_mayTake)}) then {continue};
    private _leader = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _leader || {(_targets findIf {((_x select 1) distance2D _leader) < AIC_TUBE_FAR + 200}) < 0}) then {continue};
    private _men = (units _g) select {alive _x};
    if ((_men findIf {isPlayer _x || {!isNull (_x getVariable ["AIC_tankPost", objNull])}}) >= 0) then {continue};
    private _tubes = _men select {
        local _x && {_x isNotEqualTo _leader} && {secondaryWeapon _x isNotEqualTo ""} && {isNull objectParent _x} && {([_x] call AIC_fnc_rocketsLeft) > 0}
        && {([_g, [_x]] call AIC_fnc_airDefence) == 0} && {!(_x getVariable ["AIC_sentry", false])} && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
        // (on his way to his post: first there)
        && {private _to = _x getVariable ["AIC_garrisonPos", []]; _to isEqualTo [] || {_to isEqualTo (_x getVariable ["AIC_garrisonHalt", []])}}
        && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x} && {!(_x getVariable ["AIC_helping", false])}
        && {private _e = [_x, _x] call AIC_fnc_nearestEnemy; isNull _e || {!(_e isKindOf "CAManBase")} || {(_e distance2D _x) > AIC_POST_RUN_NEAR}}
    };
    // the man and the vehicle nearest to each other
    private _pairs = [];
    {
        private _man = _x;
        private _m = _forEachIndex;
        {
            private _d = (_x select 1) distance2D _man;
            if (_d < AIC_TUBE_FAR) then {_pairs pushBack [_d, _m, _forEachIndex]};
        } forEach _targets;
    } forEach _tubes;
    _pairs sort true;
    {
        _x params ["_d", "_m", "_i"];
        if (_forEachIndex >= 3) exitWith {};
        private _man = _tubes select _m;
        (_targets select _i) params ["_v", "_at"];
        // (looked lately, and it still stands there: nothing new to find)
        (_man getVariable ["AIC_tubeNone", [-1e6, _at]]) params ["_when", "_where"];
        if ((_now - _when) < AIC_TUBE_TIME && {(_where distance2D _at) < 25}) then {continue};
        private _last = _man getVariable ["AIC_tubeSpot", [0, 0, 0]];
        // A window he could not reach or fire from can be tried again later. Keep clear of his last shot.
        (_man getVariable ["AIC_tubeMiss", [[], -1e6]]) params ["_miss", "_atTime"];
        private _avoid = (_now - _atTime) < AIC_TUBE_FRESH;
        private _go = [];
        _lines = _lines - 1;
        if ((_man distance _last) > 4 && {!_avoid || {(_man distance _miss) > 4}} && {_d > AIC_TUBE_NEAR} && {[eyePos _man, _v, _at, _man] call _fnc_line}) then {
            _go = [objNull, []];
        } else {
            private _spots = [];
            {
                private _b = _x;
                {
                    private _far = _x distance2D _man;
                    if (_far < AIC_TUBE_WALK && {(_x distance _last) > 4} && {!_avoid || {(_x distance _miss) > 4}}
                        && {(_x distance2D _at) > AIC_TUBE_NEAR} && {(_x distance2D _leader) < AIC_TUBE_LEAD}) then {_spots pushBack [_far, _b, _x]};
                } forEach ([_b] call AIC_fnc_freePositions);
            } forEach ((nearestObjects [_man, ["House", "Building"], AIC_TUBE_WALK, true]) select {alive _x});
            // (sorted by index: an object in the list cannot be compared)
            private _order = [];
            {_order pushBack [_x select 0, _forEachIndex]} forEach _spots;
            _order sort true;
            {
                (_spots select (_x select 1)) params ["", "_b", "_p"];
                _lines = _lines - 1;
                if ([(AGLToASL _p) vectorAdd [0, 0, AIC_VIEW_EYE], _v, _at, _man] call _fnc_line) exitWith {_go = [_b, _p]};
            } forEach (_order select [0, AIC_TUBE_TRY]);
        };
        // His own claim is absent from freePositions. Once the failed aim has cooled
        // down, he can stand up for another try if no other window is open.
        if (_go isEqualTo [] && {!_avoid} && {_miss isNotEqualTo []} && {_d > AIC_TUBE_NEAR}) then {
            private _own = _man getVariable ["AIC_buildingPos", []];
            private _house = _man getVariable ["AIC_building", objNull];
            if (alive _house && {_own isNotEqualTo []} && {(_own distance _miss) < 4}
                && {(_own distance _last) > 4} && {((ASLToAGL getPosASL _man) distance _own) < 3}
                && {(_own distance2D _at) > AIC_TUBE_NEAR} && {(_own distance2D _leader) < AIC_TUBE_LEAD}) then {
                _lines = _lines - 1;
                if ([(AGLToASL _own) vectorAdd [0, 0, AIC_VIEW_EYE], _v, _at, _man] call _fnc_line) then {_go = [_house, _own]};
            };
        };
        if (_go isEqualTo []) then {
            // A failed search does not make his last firing position safe.
            // While he holds fire the next cycle can try newly freed posts.
            private _hold = _man getVariable ["AIC_tubeHold", []];
            if (_hold isEqualTo []) then {
                _man setVariable ["AIC_tubeNone", [_now, _at]];
            } else {
                _hold set [2, _now];
            };
            continue;
        };
        _go params ["_b", "_p"];
        _man setVariable ["AIC_tubeNone", nil];
        _man setVariable ["AIC_tankPost", _v];
        if (_p isNotEqualTo []) then {
            if (_man getVariable ["AIC_pathOff", false]) then {
                _man setVariable ["AIC_pathOff", nil];
                [_man, "enableAI", "PATH"] call AIC_fnc_do;
            };
            [_man, _b, _p, "UP", _p getDir _at] call AIC_fnc_takePost;
            {_rec set _x} forEach [["garrisonDone", false], ["garrisonTime", _now], ["garrisonWalk", 90 + (_man distance2D _p)]];
            [_g] spawn AIC_fnc_postWatch;
        };
        [_cmd, _man, _v, _p] spawn AIC_fnc_launcherWatch;
        _sent = _sent + 1;
        ["%1: the anti-tank man of %2 %3 %4 at %5, %6 m away", [
            _cmd getOrDefault ["side", sideUnknown], groupId _g,
            if (_p isEqualTo []) then {"sees"} else {format ["goes %1 m to a place where he can see", round (_man distance2D _p)]},
            typeOf _v, mapGridPosition _at, round _d
        ]] call AIC_fnc_log;
        break;
    } forEach _pairs;
} forEach _records;
_cmd set ["tubeTurn", _turn];
_sent
