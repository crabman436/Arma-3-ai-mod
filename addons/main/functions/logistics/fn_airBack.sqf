/*
 * Name: AIC_fnc_airBack
 * Description:
 *   A helicopter that took off for the hour of its assault (AIC_fnc_airHold,
 *   setting "hHour") turns round when that hour is taken back on the way
 *   (AIC_fnc_assaultCycle: too weak, night, a scout is still out). It flies back
 *   to its pickup with everybody aboard and waits there for the next hour,
 *   instead of setting one squad down in front of the enemy by itself. The ride
 *   goes from RIDE back to PICKUP, everything after that is as before the
 *   take-off. Asked by AIC_fnc_heliInsert (twice a second) on the way to the drop.
 *   It flies on, and is not asked again on this flight, when
 *     - it is within AIC_AIR_BACK m of its landing zone,
 *     - an enemy is known within AIC_PICKUP_DANGER_RADIUS m of the pickup,
 *     - it has flown round enemies already and the straight way back leads past them,
 *     - it is low on fuel (AIC_RIDE_MIN_FUEL_AIR).
 *   Only when there has been no hour for AIC_AIR_BACK_WAIT s: the attacks of an
 *   operation may get a new one at once.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the helicopter's group
 *   2: OBJECT  - the helicopter
 *
 * Returns:
 *   BOOL - true: it has just turned round
 *
 * Example:
 *   if ([_cmd, _tRec, _veh] call AIC_fnc_airBack) then {_boarded = false; continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

if (!isServer || {isNull _veh} || {!("airHour" in _tRec)} || {!("airGone" in _tRec)}) exitWith {false};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _tGroup = _tRec getOrDefault ["group", grpNull];
private _cargo = _tRec getOrDefault ["transport", grpNull];
private _rec = if (isNull _cargo) then {createHashMap} else {_groupData getOrDefault [hashValue _cargo, createHashMap]};
private _final = _rec getOrDefault ["final", createHashMap];
private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_final getOrDefault ["objective", ""], createHashMap];
private _stage = _assault getOrDefault ["stage", []];
private _drop = _tRec getOrDefault ["dropPos", []];

// (the same question as in AIC_fnc_airHold: what would not wait there does not turn round here)
if (
    "hHour" in _assault || {(_assault getOrDefault ["state", ""]) isNotEqualTo "STAGE"} || {(_final getOrDefault ["task", ""]) isNotEqualTo "ATTACK"}
    || {!(([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true)}
    || {count _stage < 2} || {count _drop < 2} || {(_drop distance2D _stage) > AIC_AIR_STAGE}
) exitWith {
    _tRec deleteAt "airOff";
    false
};
if !("airOff" in _tRec) then {_tRec set ["airOff", time]};
if ((time - (_tRec get "airOff")) < AIC_AIR_BACK_WAIT) exitWith {false};
_tRec deleteAt "airOff";
_tRec deleteAt "airHour";

private _pickup = _tRec getOrDefault ["pickupPos", []];
private _iLoad = _tRec getOrDefault ["wpLoad", -1];
private _vPos = getPosATL _veh;
private _why = switch (true) do {
    case (count _pickup < 2 || {_iLoad < 0} || {_iLoad >= count waypoints _tGroup}): {"no way back"};
    case ((_vPos distance2D _drop) < AIC_AIR_BACK): {"nearly there"};
    case ((fuel _veh) < AIC_RIDE_MIN_FUEL_AIR): {"low on fuel"};
    case (([_cmd, _pickup, AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []): {"the enemy is at the pickup"};
    // (the waypoint after the detour is the drop)
    case ((_tRec getOrDefault ["airVia", []]) isNotEqualTo [] && {(currentWaypoint _tGroup) >= (_tRec getOrDefault ["wpUnload", 1e6])}
        && {([_cmd, _vPos, _pickup, false, ([_cmd, "safeFlights"] call AIC_fnc_getSetting) isEqualTo true] call AIC_fnc_flightPath) isNotEqualTo []}): {"the way back leads past the enemy"};
    default {""};
};
private _fnc_say = {
    params ["_what"];
    ["%1: the hour of the assault on '%2' is off, %3 %4 (%5 m from its landing zone)", [
        _cmd getOrDefault ["side", sideUnknown], _assault getOrDefault ["id", ""], groupId _tGroup, _what, round (_vPos distance2D _drop)
    ]] call AIC_fnc_log;
};
if (_why isNotEqualTo "") exitWith {
    [format ["flies on: %1", _why]] call _fnc_say;
    false
};

// the ride is at its pickup again, everybody aboard
// (in one piece: AIC_fnc_transportCycle, which runs beside this, must not see it half done)
isNil {
    private _squads = [];
    {
        if (_x isEqualType grpNull && {!isNull _x}) then {
            private _r = _groupData getOrDefault [hashValue _x, createHashMap];
            if ((_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {(_r getOrDefault ["transport", grpNull]) isEqualTo _tGroup}
                && {(_r getOrDefault ["transportPhase", ""]) isEqualTo "RIDE"}) then {
                _squads pushBackUnique _x;
                _r set ["transportPhase", "PICKUP"];
                _r set ["phaseTime", time];
                _r set ["taskTime", time];
                _r set ["nearDropTime", -1];
                _r set ["landOrderTime", -1];
            };
        };
    } forEach ([_cargo] + (_tRec getOrDefault ["riders", []]));
    _tRec deleteAt "airGone";
    _tRec set ["airSince", time];
    private _pad = _tRec getOrDefault ["pickupLz", objNull];
    if (isNull _pad) then {_tRec set ["pickupLz", createVehicle ["Land_HelipadEmpty_F", _pickup, [], 0, "CAN_COLLIDE"]]};
    _veh setVariable ["AIC_loadCargo", _squads, true];
    _veh setVariable ["AIC_airHold", true, true];
    [_veh, "land", "NONE"] call AIC_fnc_do;
    [_tGroup, "setCurrentWaypoint", [_tGroup, _iLoad]] call AIC_fnc_do;
};
["turns round and waits at its pickup"] call _fnc_say;
true
