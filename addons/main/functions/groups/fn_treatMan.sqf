/*
 * Name: AIC_fnc_treatMan
 * Description:
 *   A soldier goes to a wounded man and treats him (server, scheduled;
 *   AIC_fnc_woundedCycle). A medic gets him back on his feet
 *   (AIC_fnc_manUp). Anybody else can only stop the bleeding (entry state
 *   "STABLE") and then carries him back (AIC_fnc_carryMan): to the road if
 *   there is one within AIC_WOUND_CARRY m, where a truck can pick him up,
 *   else as far away from the enemy. With a collecting point (entry key
 *   "point", AIC_fnc_woundedPoint) he carries him there instead, if his squad
 *   has AIC_POINT_SQUAD men or more and no other bearer (unit variable
 *   "AIC_bearer") on the way: in legs of AIC_WOUND_CARRY_TIME s, a few steps
 *   to the side when something is in the way. When the point is given up
 *   meanwhile (the enemy is near it) he goes on to another one; without one,
 *   or when his squad drives off or falls back, he puts the man down.
 *   He gives up when he is hit himself, or is not there in 60 s and has not got
 *   on for AIC_WOUND_STALL s (no nearer, and no AIC_WOUND_STEP m from where he
 *   was: the way round a built-up area leads away from the man for a while),
 *   after three times as long in any case. One who
 *   comes from farther away (AIC_fnc_woundedSearch) runs (AIC_fnc_postRun), has
 *   half a second for every metre instead of the 60 s, and turns round when his squad drives off
 *   or falls back. One who is off duty (AIC_fnc_lifeWatch) need not walk any more, and one who kneels at
 *   his post gets up (crouched he runs 2.9 m/s, not 5) until he is back there; whoever was not held
 *   at one is told his old stance again when he is through with the man. A new order calls everybody back to his leader: he goes on,
 *   unless it takes his squad away from here and the man is of another one.
 *   How such a trip ended stands in the log and in the entry key "tripEnd":
 *   "reached him", "called back", "too late", "helper lost" (dead or down
 *   himself) or "he died first".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - entry of the commander's "wounded" list
 *   2: OBJECT  - the soldier
 *   3: BOOL    - he is a medic
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_cmd, _entry, _medic, true] spawn AIC_fnc_treatMan;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_entry", createHashMap, [createHashMap]], ["_h", objNull, [objNull]], ["_medic", false, [false]]];

private _u = _entry getOrDefault ["unit", objNull];
private _was = _entry getOrDefault ["state", "BLEED"];
// (over in the meantime: dead, or a prisoner, AIC_fnc_takeWounded)
if !(_was in ["BLEED", "STABLE"]) exitWith {_h setVariable ["AIC_helping", nil]};
_entry set ["state", "TREAT"];
_entry set ["treatAt", time];
_h setVariable ["AIC_helping", true];
private _from = getPosATL _h;
private _pathOff = _h getVariable ["AIC_pathOff", false];
private _token = (group _h) getVariable ["AIC_orderToken", 0];
private _same = {((group _h) getVariable ["AIC_orderToken", 0]) isEqualTo _token};
if (_pathOff) then {[_h, "enableAI", "PATH"] call AIC_fnc_do};
private _able = {alive _h && {alive _u} && {(_h getVariable ["AIC_down", -1]) < 0} && {isNull objectParent _h}};

private _task = {((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue (group _h), createHashMap]) getOrDefault ["task", ""]};
private _far = (_h distance2D _u) > AIC_WOUND_HELP;
private _limit = 60 max ((_h distance2D _u) * 0.5);
if ((_h getVariable ["AIC_lifePost", []]) isNotEqualTo []) then {[_h, "batch", [["setCombatBehaviour", "AWARE"], ["forceWalk", false]]] call AIC_fnc_do};
private _stance = unitPos _h;
[_h, "setUnitPos", "AUTO"] call AIC_fnc_do;
if (_far) then {[_h, true] call AIC_fnc_postRun};
private _way = _h distance2D _u;
private _near = _way;
private _nearAt = time;
private _mark = getPosATL _h;
private _squad = groupId (group _h);
[_h, "doMove", getPosATL _u] call AIC_fnc_do;
private _t = time;
private _order = _token;
private _off = false;
waitUntil {
    sleep 1;
    _entry set ["treatAt", time]; // (still on his way: AIC_fnc_woundedCycle gives the man up after 240 s without a sign)
    if (_far && {((group _h) getVariable ["AIC_orderToken", 0]) isNotEqualTo _order}) then {
        sleep 2; // (until AIC_fnc_clearWaypoints is through with him, also on a headless client)
        _order = (group _h) getVariable ["AIC_orderToken", 0];
        if ((call _task) in ["IDLE", "DEFEND", "PATROL"] || {(group _h) isEqualTo (_entry get "group")}) then {
            if (call _able) then {
                [_h, true] call AIC_fnc_postRun;
                [_h, "doMove", getPosATL _u] call AIC_fnc_do;
            };
        } else {_off = true};
    };
    if ((_h distance2D _u) < _near - 3) then {_near = _h distance2D _u; _nearAt = time};
    if ((_h distance2D _mark) > AIC_WOUND_STEP) then {_mark = getPosATL _h; _nearAt = time};
    _off || {!(call _able)} || {(_h distance _u) < 3} || {(time - _t) > _limit && {(time - _nearAt) > AIC_WOUND_STALL || {(time - _t) > 3 * _limit}}} || {_far && {(call _task) in ["TRANSPORTED", "RETREAT"]}}
};
if (_far) then {
    [_h, false] call AIC_fnc_postRun;
    private _end = call {
        if (!alive _h || {(_h getVariable ["AIC_down", -1]) >= 0}) exitWith {"helper lost"};
        if (!alive _u) exitWith {"he died first"};
        if (call _able && {(_h distance _u) < 3.5}) exitWith {"reached him"};
        if (_off || {!isNull objectParent _h} || {(call _task) in ["TRANSPORTED", "RETREAT"]}) exitWith {"called back"};
        "too late"
    };
    _entry set ["tripEnd", _end];
    ["%1: the way of %2 of %3 to a wounded man of %4: %5 after %6 s, %7 of %8 m left", [
        _cmd getOrDefault ["side", sideUnknown], ["a man", "the medic"] select _medic, _squad, _entry getOrDefault ["squad", ""],
        _end, round (time - _t), round (_h distance2D _u), round _way
    ]] call AIC_fnc_log;
};
_entry set ["treatAt", time];
private _state = _was;
if (call _able && {(_h distance _u) < 3.5}) then {
    [_h, "doStop"] call AIC_fnc_do;
    [_h, "setDir", _h getDir _u] call AIC_fnc_do;
    [_h, "playActionNow", "medicStart"] call AIC_fnc_do;
    // (a bandaged man is only picked up)
    sleep ([[14, 3] select (_was isEqualTo "STABLE"), 8] select _medic);
    if (alive _h) then {[_h, "playActionNow", "medicStop"] call AIC_fnc_do};
    if (call _able) then {
        _state = "STABLE";
        _entry set ["since", time];
        if (_medic && {[_cmd, _entry, 0.25, group _h] call AIC_fnc_manUp}) then {
            _state = "UP";
        } else {
            sleep 2;
            private _p = getPosATL _u;
            private _road = [_p, AIC_WOUND_CARRY] call AIC_fnc_roadPos;
            private _onRoad = (_p nearRoads 12) isNotEqualTo [];
            private _point = _entry getOrDefault ["point", []];
            private _mates = (units _h) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}};
            if (_point isNotEqualTo [] && {(_u distance2D _point) > 25} && {count _mates >= AIC_POINT_SQUAD} && {(_mates findIf {_x getVariable ["AIC_bearer", false]}) < 0}) exitWith {
                _h setVariable ["AIC_bearer", true];
                _entry set ["carried", (_entry getOrDefault ["carried", 0]) + 1];
                private _aim = _point getPos [2 + random 4, random 360];
                private _end = time + AIC_POINT_TIME;
                private _tries = 0;
                while {call _able && {(_u distance2D _aim) > 6} && {_tries < 6} && {time < _end}} do {
                    _entry set ["treatAt", time];
                    if (([_h, _u, _aim] call AIC_fnc_carryMan) < 15 && {(_u distance2D _aim) > 6}) then {
                        _tries = _tries + 1;
                        if (call _able) then {[_h, _u, _h getPos [15, (_h getDir _aim) + ([70, -70, 110] select (_tries % 3))]] call AIC_fnc_carryMan};
                    };
                    sleep 1;
                    if (((_cmd getOrDefault ["woundedPoints", []]) findIf {(_x get "pos") isEqualTo _point}) < 0) then {
                        _point = if (([_cmd, "woundedPoint"] call AIC_fnc_getSetting) isEqualTo true) then {[_cmd, getPosATL _u] call AIC_fnc_woundedPoint} else {[]};
                        _entry set ["point", _point];
                        if (_point isEqualTo []) then {break};
                        _aim = _point getPos [2 + random 4, random 360];
                    };
                    if ((call _task) in ["TRANSPORTED", "RETREAT"]) then {break};
                };
                _h setVariable ["AIC_bearer", nil];
            };
            if (!_onRoad) then {
                private _to = if ((_road distance2D _p) > 1) then {_road} else {
                    private _threat = [_cmd, _p, 600] call AIC_fnc_nearestThreat;
                    if (_threat isEqualTo []) then {[]} else {_p getPos [AIC_WOUND_CARRY * 0.5, _threat getDir _p]}
                };
                if (_to isNotEqualTo []) then {[_h, _u, _to] call AIC_fnc_carryMan};
            };
        };
    };
};
if (_state isNotEqualTo "UP") then {
    _entry set ["state", _state];
    _entry set ["tryAt", time];
};
if (!alive _h || {(_h getVariable ["AIC_down", -1]) >= 0}) exitWith {_h setVariable ["AIC_helping", nil]};
if (_pathOff && {call _same}) then {
    // back to the post he was put at, unless his squad gets another order
    [_h, "doMove", _from] call AIC_fnc_do;
    _t = time;
    private _limit = 40 max ((_h distance2D _from) / 2);
    waitUntil {sleep 1; !alive _h || {!(call _same)} || {(_h distance _from) < 2} || {(time - _t) > _limit}};
    if !(call _same) exitWith {[_h, "doFollow", leader _h] call AIC_fnc_do};
    [_h, "setUnitPos", _h getVariable ["AIC_garrisonStance", "UP"]] call AIC_fnc_do;
    if (_h getVariable ["AIC_pathOff", false]) then {[_h, "disableAI", "PATH"] call AIC_fnc_do};
} else {
    // (in an ambush, at a lookout, at a window in a fight. A new order has told him another one)
    if (call _same && {(toUpperANSI _stance) isNotEqualTo "AUTO"}) then {[_h, "setUnitPos", _stance] call AIC_fnc_do};
    [_h, "doFollow", leader _h] call AIC_fnc_do;
};
_h setVariable ["AIC_helping", nil];
