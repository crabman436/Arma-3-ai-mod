/*
 * Name: AIC_fnc_airHold
 * Description:
 *   An air assault waits at its pickup zone (setting "hHour"): the squads sit
 *   in the helicopter, and it takes off so that they are on the ground
 *   AIC_AIR_EARLY s before their assault starts (assault "hHour",
 *   AIC_fnc_hHour), instead of standing at the assembly area alone for
 *   minutes. All helicopters of an assault come in as one wave that way.
 *   Asked by AIC_fnc_heliInsert (twice a second) and AIC_fnc_transportCycle
 *   once everybody is aboard; the LOAD waypoint waits for the vehicle variable
 *   "AIC_airHold" (AIC_fnc_orderTransport). It leaves at once, as without the
 *   setting, when
 *     - the ride is not to the assembly area of an assault that still
 *       gathers there (it has gone in, or is no more),
 *     - it has waited AIC_AIR_HOLD_MAX s and there is no hour yet,
 *     - an enemy is known within AIC_PICKUP_DANGER_RADIUS m, or the squad is
 *       shot at,
 *     - another squad waits for a vehicle to come back (AIC_fnc_waitForRide):
 *       there are too few for one wave,
 *     - it runs low on fuel (AIC_RIDE_MIN_FUEL_AIR).
 *   The squads' records get "airAssault" (the assault's "key"): they count as
 *   in place for it (AIC_fnc_assaultCycle). The transport record has
 *   "airSince", "airFlight" (s the flight and the landing take) and "airGone"
 *   (time it was let go; not held again on this ride), "airHour" when it was let
 *   go for the hour: should that be taken back on the way, it turns round
 *   (AIC_fnc_airBack) and waits here again. "airAttack": it left with squads for
 *   an attack (the same function brings them home when that is called off). Enemies, fuel and other squads count
 *   only once it is back at the pickup.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the helicopter's group
 *   2: OBJECT  - the helicopter
 *
 * Returns:
 *   BOOL - true: it stays on the ground
 *
 * Example:
 *   if ([_cmd, _tRec, _veh] call AIC_fnc_airHold) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

if (!isServer || {count _tRec == 0} || {isNull _veh} || {"airGone" in _tRec}) exitWith {false};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _cargo = _tRec getOrDefault ["transport", grpNull];
private _rec = if (isNull _cargo) then {createHashMap} else {_groupData getOrDefault [hashValue _cargo, createHashMap]};
private _final = _rec getOrDefault ["final", createHashMap];
private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_final getOrDefault ["objective", ""], createHashMap];
private _stage = _assault getOrDefault ["stage", []];
private _drop = _tRec getOrDefault ["dropPos", []];

private _fnc_go = {
    params ["_why"];
    _tRec set ["airGone", time];
    // (on its way to an attack: AIC_fnc_airBack)
    if ("airSince" in _tRec || {(_final getOrDefault ["task", ""]) isEqualTo "ATTACK"}) then {_tRec set ["airAttack", true]};
    _veh setVariable ["AIC_airHold", false, true];
    if ("airSince" in _tRec) then {
        ["%1: %2 takes off for '%3' after %4 s at the pickup, %5", [
            _cmd getOrDefault ["side", sideUnknown], groupId (_tRec getOrDefault ["group", grpNull]), _assault getOrDefault ["id", ""], round (time - (_tRec get "airSince")), _why
        ]] call AIC_fnc_log;
    };
    false
};

if (
    !(([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true) || {!(_veh isKindOf "Helicopter")}
    || {(_final getOrDefault ["task", ""]) isNotEqualTo "ATTACK"} || {(_assault getOrDefault ["state", ""]) isNotEqualTo "STAGE"}
    || {count _stage < 2} || {count _drop < 2} || {(_drop distance2D _stage) > AIC_AIR_STAGE}
) exitWith {["the assault does not wait for it"] call _fnc_go};

// (the detour of AIC_fnc_flightPath takes its time too)
private _via = _tRec getOrDefault ["airVia", []];
private _way = if (_via isEqualTo []) then { _veh distance2D _drop } else { (_veh distance2D _via) + (_via distance2D _drop) };
private _flight = _way / AIC_AIR_SPEED + AIC_AIR_LAND;
_tRec set ["airFlight", _flight];
if !("airSince" in _tRec) then {
    _tRec set ["airSince", time];
    ["%1: %2 waits at the pickup with group %3 for the hour of the assault on '%4'", [
        _cmd getOrDefault ["side", sideUnknown], groupId (_tRec getOrDefault ["group", grpNull]), groupId _cargo, _assault get "id"
    ]] call AIC_fnc_log;
};
{
    if (_x isEqualType grpNull && {!isNull _x}) then {
        private _r = _groupData getOrDefault [hashValue _x, createHashMap];
        if (((_r getOrDefault ["final", createHashMap]) getOrDefault ["objective", ""]) isEqualTo (_assault get "id")) then {_r set ["airAssault", _assault getOrDefault ["key", ""]]};
    };
} forEach ([_cargo] + (_tRec getOrDefault ["riders", []]));

if ("hHour" in _assault) exitWith {
    if (time < (_assault get "hHour") - AIC_AIR_EARLY - _flight) exitWith {true};
    _tRec set ["airHour", true];
    [format ["%1 s before the assault, %2 s to fly", round ((_assault get "hHour") - time), round _flight]] call _fnc_go
};
if ((time - (_tRec get "airSince")) > AIC_AIR_HOLD_MAX) exitWith {["no hour was set"] call _fnc_go};
// (on its way back to the pickup: it looks round once it is there)
private _pickup = _tRec getOrDefault ["pickupPos", []];
if (count _pickup >= 2 && {(_veh distance2D _pickup) > AIC_PICKUP_LAND}) exitWith {true};
// (the rest every few seconds)
if ((time - (_tRec getOrDefault ["airCheck", -1e6])) < 5) exitWith {true};
_tRec set ["airCheck", time];
if ((time - (_rec getOrDefault ["lastHit", -1e6])) < 30 || {([_cmd, getPosATL _veh, AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []}) exitWith {["the enemy is near"] call _fnc_go};
if ((fuel _veh) < AIC_RIDE_MIN_FUEL_AIR) exitWith {["low on fuel"] call _fnc_go};
// (not for a squad that only sets out later, on foot: AIC_fnc_waitForRide)
if (((values _groupData) findIf {_x isEqualType createHashMap && {(time - ((_x getOrDefault ["rideWait", []]) param [1, -1e6])) < (3 * AIC_WAVE_RETRY + 30)}
    && {!((_x get "rideWait") param [4, false])}}) >= 0) exitWith {
    ["others wait for a ride"] call _fnc_go
};
true
