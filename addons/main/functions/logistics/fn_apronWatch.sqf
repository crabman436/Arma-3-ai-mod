/*
 * Name: AIC_fnc_apronWatch
 * Description:
 *   A supply truck on a job at an aircraft (AIC_fnc_supplyCycle, setting
 *   "carefulTrucks"; scheduled, one per job). It slows down: AIC_APRON_FAR
 *   km/h at most from AIC_APRON_COME m before its place, AIC_APRON_KMH
 *   from AIC_APRON_SLOW m on, and as slow it goes away again until it is
 *   AIC_APRON_OUT m from the aircraft, whatever its orders are by then. When
 *   its work is done (record "supplyLeave") it first drives straight on, to the
 *   point "supplyExit". Under fire nothing holds it. Then its speed is as
 *   it was: no limit, or the one of a column, march or post it belongs to by now.
 *   Nothing is sent while a player drives it or nobody is at the wheel: the
 *   limit is the server's (or a headless client's) and goes when an AI
 *   drives it again.
 *   Vehicle variables: "AIC_apronId" (the newest of these scripts goes on),
 *   "AIC_apronKmh" (the limit set here).
 *
 * Parameters:
 *   0: HASHMAP - record of the truck's group
 *   1: OBJECT  - truck
 *   2: OBJECT  - aircraft
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   [_rec, _truck, _plane] spawn AIC_fnc_apronWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_rec", createHashMap, [createHashMap]], ["_truck", objNull, [objNull]], ["_air", objNull, [objNull]]];

if (!isServer || {count _rec == 0} || {isNull _truck}) exitWith {};
private _grp = _rec getOrDefault ["group", grpNull];
private _id = (_truck getVariable ["AIC_apronId", 0]) + 1;
_truck setVariable ["AIC_apronId", _id];
// (the aircraft it comes from, when it goes on to the next one)
private _was = _truck getVariable ["AIC_apronAt", objNull];
_truck setVariable ["AIC_apronAt", _air];

private _kmh = _truck getVariable ["AIC_apronKmh", -1];
private _sent = -1e6;
private _fnc_limit = {
    // (again every few seconds: another order on the way may have lifted it)
    params ["_new"];
    if (_new < 0) exitWith {
        if (_kmh < 0) exitWith {};
        _kmh = -1;
        _truck setVariable ["AIC_apronKmh", nil];
        // (the others send theirs only when it changes)
        private _kept = switch (true) do {
            case ((_truck getVariable ["AIC_followSpeed", 0]) > 0): {_truck getVariable "AIC_followSpeed"};
            case ((_truck getVariable ["AIC_columnSpeed", 0]) > 0): {_truck getVariable "AIC_columnSpeed"};
            case (_truck getVariable ["AIC_vehSlow", false]): {AIC_VEHPOST_SLOW_KMH};
            case (_truck getVariable ["AIC_marchSpeed", false]): {AIC_CONVOY_SPEED};
            default {(2 * getNumber (configOf _truck >> "maxSpeed")) max 200};
        };
        [_truck, "limitSpeed", _kept] call AIC_fnc_do;
    };
    if (_new == _kmh && {(time - _sent) < 3}) exitWith {};
    _kmh = _new;
    _sent = time;
    _truck setVariable ["AIC_apronKmh", _kmh];
    [_truck, "limitSpeed", _kmh] call AIC_fnc_do;
};

private _fnc_driven = {
    private _man = driver _truck;
    !isNull _man && {!isPlayer _man}
};

private _ended = -1;
private _drivesOn = false;
while {alive _truck && {(_truck getVariable ["AIC_apronId", 0]) == _id}} do {
    // (the time: a job nobody looks after any more, its commander is gone)
    private _on = !isNull _air && {(time - (_rec getOrDefault ["taskTime", time])) < AIC_SUPPLY_TIMEOUT + 60 + (_rec getOrDefault ["supplyExtra", 0])} && {(_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY"} && {(_rec getOrDefault ["supplyTarget", objNull]) isEqualTo _air};
    if (!_on && {_ended < 0}) then {_ended = time};
    private _toAir = (if (isNull _air) then {1e6} else {_truck distance2D _air}) min (if (isNull _was) then {1e6} else {_truck distance2D _was});
    if (!_on && {_toAir > AIC_APRON_OUT || {(time - _ended) > AIC_APRON_END}}) exitWith {};
    private _toStop = if (_on) then {_truck distance2D (_rec getOrDefault ["supplyStop", _air])} else {1e6};
    private _want = switch (true) do {
        case ((time - (_rec getOrDefault ["lastHit", -1e6])) < 15): {-1};
        case (_toStop < AIC_APRON_SLOW || {_toAir < AIC_APRON_OUT}): {AIC_APRON_KMH};
        case (_toStop < AIC_APRON_COME): {AIC_APRON_FAR};
        default {-1};
    };
    if (call _fnc_driven) then {[_want] call _fnc_limit};
    if (_on && {!_drivesOn} && {"supplyLeave" in _rec}) then {
        _drivesOn = true;
        private _exit = _rec getOrDefault ["supplyExit", []];
        if (_exit isNotEqualTo [] && {!isNull _grp}) then {
            // (who worked beside the aircraft gets in first)
            [_grp] call AIC_fnc_crewBack;
            private _wp = _grp addWaypoint [_exit, 0];
            _wp setWaypointType "MOVE";
            _wp setWaypointCompletionRadius 5;
            [_grp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
        };
    };
    sleep ([1, 3] select (_toStop > 250 && {_toAir > 250}));
};
while {alive _truck && {(_truck getVariable ["AIC_apronId", 0]) == _id} && {_kmh >= 0} && {!(call _fnc_driven)}} do {sleep 5};
if (alive _truck && {(_truck getVariable ["AIC_apronId", 0]) == _id}) then {
    [-1] call _fnc_limit;
    _truck setVariable ["AIC_apronAt", nil];
};
