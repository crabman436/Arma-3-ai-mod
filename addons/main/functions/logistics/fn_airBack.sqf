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
 *   Is the whole attack called off (AIC_fnc_assaultCycle has given its squads
 *   "final" DEFEND at a place more than AIC_AIR_BACK m from the landing zone), it
 *   leaves the way there too, whatever let it go, and sets them down at that place,
 *   or at the pickup when that is as near to it or the place will not do: the
 *   landing zone is moved there (AIC_fnc_transportRelocateLz, leg "home"), the
 *   ride stays in RIDE. It flies on for the same reasons as above. (Known limit:
 *   no open ground at that place, and it lands at the pickup, enemies there or not.)
 *   Only when there has been no hour for AIC_AIR_BACK_WAIT s: the attacks of an
 *   operation may get a new one at once.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - record of the helicopter's group
 *   2: OBJECT  - the helicopter
 *
 * Returns:
 *   BOOL - true: it has just turned round (the squads are in PICKUP again, or
 *          still in RIDE when they are brought home)
 *
 * Example:
 *   if ([_cmd, _tRec, _veh] call AIC_fnc_airBack) then {_boarded = false; continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_tRec", createHashMap, [createHashMap]], ["_veh", objNull, [objNull]]];

if (!isServer || {isNull _veh} || {!("airGone" in _tRec)} || {!("airHour" in _tRec) && {!("airAttack" in _tRec)}}) exitWith {false};

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _tGroup = _tRec getOrDefault ["group", grpNull];
private _cargo = _tRec getOrDefault ["transport", grpNull];
private _rec = if (isNull _cargo) then {createHashMap} else {_groupData getOrDefault [hashValue _cargo, createHashMap]};
private _final = _rec getOrDefault ["final", createHashMap];
private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_final getOrDefault ["objective", ""], createHashMap];
private _stage = _assault getOrDefault ["stage", []];
private _drop = _tRec getOrDefault ["dropPos", []];
private _pickup = _tRec getOrDefault ["pickupPos", []];

// the squads that ride with it, the first one first
private _recs = [];
private _riders = [];
{if (_x isEqualType grpNull && {!isNull _x}) then {_riders pushBackUnique _x}} forEach ([_cargo] + (_tRec getOrDefault ["riders", []]));
{
    private _r = _groupData getOrDefault [hashValue _x, createHashMap];
    if ((_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && {(_r getOrDefault ["transport", grpNull]) isEqualTo _tGroup}
        && {(_r getOrDefault ["transportPhase", ""]) isEqualTo "RIDE"}) then {_recs pushBack _r};
} forEach _riders;
// the attack is called off: none of them has anything to do there any more
private _home = "airAttack" in _tRec && {count _pickup >= 2} && {count _drop >= 2} && {_recs isNotEqualTo []} && {(_recs findIf {
    private _f = _x getOrDefault ["final", createHashMap];
    private _p = _f getOrDefault ["pos", []];
    (_f getOrDefault ["task", ""]) isNotEqualTo "DEFEND" || {count _p < 2} || {(_p distance2D _drop) <= AIC_AIR_BACK}
}) < 0};
if (!_home && {!("airHour" in _tRec)}) exitWith {false};

// (the same question as in AIC_fnc_airHold: what would not wait there does not turn round here)
if (!_home && {
    "hHour" in _assault || {(_assault getOrDefault ["state", ""]) isNotEqualTo "STAGE"} || {(_final getOrDefault ["task", ""]) isNotEqualTo "ATTACK"}
    || {!(([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true)}
    || {count _stage < 2} || {count _drop < 2} || {(_drop distance2D _stage) > AIC_AIR_STAGE}
}) exitWith {
    _tRec deleteAt "airOff";
    false
};
if !("airOff" in _tRec) then {_tRec set ["airOff", time]};
if (!_home && {(time - (_tRec get "airOff")) < AIC_AIR_BACK_WAIT}) exitWith {false};
_tRec deleteAt "airOff";
_tRec deleteAt "airHour";
if (_home) then {_tRec deleteAt "airAttack"};

private _iLoad = _tRec getOrDefault ["wpLoad", -1];
private _vPos = getPosATL _veh;
private _fnc_past = {([_cmd, _vPos, _this, false, ([_cmd, "safeFlights"] call AIC_fnc_getSetting) isEqualTo true] call AIC_fnc_flightPath) isNotEqualTo []};
private _fnc_enemyAt = {([_cmd, _this, AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []};
// (squads to bring home: to the place they go to, if that is not at the pickup)
private _place = if (_home) then {((_recs select 0) get "final") get "pos"} else {_pickup};
private _spots = if (_home && {(_place distance2D _pickup) > AIC_AIR_BACK} && {!(_place call _fnc_enemyAt)} && {!(_place call _fnc_past)}) then {[_place]} else {[]};
private _why = switch (true) do {
    case (count _pickup < 2 || {_iLoad < 0} || {_iLoad >= count waypoints _tGroup}): {"no way back"};
    case ((_vPos distance2D _drop) < AIC_AIR_BACK): {"nearly there"};
    case ((fuel _veh) < AIC_RIDE_MIN_FUEL_AIR): {"low on fuel"};
    case (_spots isNotEqualTo []): {""};
    case (_pickup call _fnc_enemyAt): {"the enemy is at the pickup"};
    // (the waypoint after the detour is the drop)
    case ((_tRec getOrDefault ["airVia", []]) isNotEqualTo [] && {(currentWaypoint _tGroup) >= (_tRec getOrDefault ["wpUnload", 1e6])}
        && {_pickup call _fnc_past}): {"the way back leads past the enemy"};
    default {""};
};
private _fnc_say = {
    params ["_what"];
    ["%1: %2 is off, %3 %4 (%5 m from its landing zone)", [
        _cmd getOrDefault ["side", sideUnknown], if (_home) then {"the attack"} else {format ["the hour of the assault on '%1'", _assault getOrDefault ["id", ""]]}, groupId _tGroup, _what, round (_vPos distance2D _drop)
    ]] call AIC_fnc_log;
};
if (_why isNotEqualTo "") exitWith {
    [format ["flies on: %1", _why]] call _fnc_say;
    false
};

// home with them: the landing zone is there now
if (_home) exitWith {
    private _rides = (values _groupData) select {_x isEqualType createHashMap && {(_x getOrDefault ["task", ""]) isEqualTo "TRANSPORT"}};
    private _helis = (_rides apply {_x getOrDefault ["transportVeh", objNull]}) select {!isNull _x && {_x isKindOf "Helicopter"}};
    private _moved = false;
    {
        _moved = [_cmd, _recs select 0, _tRec, _tGroup, _veh, "home", _helis, _rides, _groupData, _x] call AIC_fnc_transportRelocateLz;
        // (the very spot means that it found no open ground: good enough where it took off, not in a town)
        if (_moved && {((_tRec get "dropPos") distance2D _x) >= 20}) then {break};
    } forEach (_spots + [_pickup]);
    if (!_moved) exitWith {
        ["flies on: no landing zone at the pickup"] call _fnc_say;
        false
    };
    {
        _x set ["insert", "LAND"];
        _x set ["phaseTime", time];
        _x set ["nearDropTime", -1];
        _x set ["landOrderTime", -1];
    } forEach _recs;
    // (straight there, not round the detour first)
    private _i = _tRec getOrDefault ["wpUnload", -1];
    if (_i >= 0 && {_i < count waypoints _tGroup}) then {
        [_tGroup, _i] setWaypointType "TR UNLOAD";
        [_tGroup, _i] setWaypointCompletionRadius 30;
        [_tGroup, "setCurrentWaypoint", [_tGroup, _i]] call AIC_fnc_do;
    };
    [format ["sets its squads down %1 m from its pickup", round ((_tRec get "dropPos") distance2D _pickup)]] call _fnc_say;
    true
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
