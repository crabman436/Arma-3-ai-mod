/*
    Function: AIC_fnc_orderTransport

    Description:
        Orders a vehicle group to pick up an infantry group and carry it
        toward a destination (server only). Nothing is changed if the order
        cannot be set up (no usable vehicle, not enough seats, dead groups).

        Vehicle: the transport group's vehicle remembered by
        AIC_fnc_findTransport (group variable "AIC_transportVehicle") if it
        is still usable (alive, canMove, fuel >= AIC_RIDE_MIN_FUEL for all
        types here, not locked, group driver), otherwise the group vehicle
        (driven by a group member, alive, canMove) with the most free
        passenger seats (empty cargo + empty FFV seats from one fullCrew
        enumeration - the group's own members on foot). It must seat every
        alive cargo unit.

        Pickup:
          - if the transport group's leader is not inside the vehicle, the
            driver / pilot is made leader (selectLeader): waypoints are
            followed by the leader, so a leader on foot would walk the LOAD
            waypoint while the vehicle stays put;
          - both groups are woken (AIC_fnc_setGroupSim) and their waypoints
            cleared (AIC_fnc_clearWaypoints);
          - the transport gets a LOAD waypoint at the pickup point (cargo
            leader position, road-snapped for ground vehicles; for
            helicopters open flat ground by the engine's terrain scoring
            (AIC_fnc_bestPlace), else BIS_fnc_findSafePos / findEmptyPosition,
            with an invisible "Land_HelipadEmpty_F" the pilot is told to land
            on, stored as "pickupLz");
          - the cargo waits beside the pickup (record "getInWait") and gets
            in once the vehicle is there (AIC_fnc_rideGetIn makes its
            waypoint, synchronised with the LOAD, a GETIN attached to the
            vehicle); a squad that sits in it already, or in front of a
            plane, gets the GETIN at once;
          - the transport group's own members on foot are ordered back in.
          The assignAsCargo + orderGetIn fallback (stalled pickup) is run by
          AIC_fnc_transportCycle.
        Drop-off: a TR UNLOAD waypoint.
          - Helicopter: LZ 300-600 m short of destPos (450 m on the side the
            helicopter comes from). Only at the destination if no known enemy
            contact / threat cluster is within 800 m of it and there is no
            objective, or destPos is an assault's assembly area, or it is a
            place the side holds that the squad is to DEFEND / REINFORCE (no
            contact near it). A detour (AIC_fnc_flightPath) is flown between
            pickup and LZ when something known to be hostile lies on the way.
            Flat spot via AIC_fnc_bestPlace (preferring dead ground when
            threatened) / BIS_fnc_findSafePos (fallback findEmptyPosition),
            invisible helipad created there and stored in the transport record
            "lz". A threatened search that lands too close to dest retries
            farther back before falling back with quality 4 so fast-rope stays
            eligible. Invalidates "heliPickupCache" for all non-plane rides.
            How the squad comes down (cargo record "insert", flown by
            AIC_fnc_heliInsert, started here for every helicopter ride):
            ROPE (setting "useFastRope") when there is no good LZ near where
            the squad should be (only a spot farther out than 2.5 x the search
            radius or AIC_ROPE_LZ_FAR m away), the helicopter has rope points
            (AIC_fnc_ropeOrigins) and a rope spot with a clear drop
            (AIC_fnc_ropePoint) has no known threat within
            AIC_ROPE_SAFE_RADIUS m: the drop is that spot, the unload
            waypoint a MOVE, no helipad. A held place with neither: short of
            it as before. HOT (setting "heliHotLanding") when a known threat
            is within AIC_HOT_INSERT_RADIUS m of the LZ, the squad goes into an
            ATTACK, or it was under fire in the last 60 s. Else LAND. A pickup
            is "pickupHot" by the same threat / fire rule. Parameter 7 forces
            the choice.
          - Ground vehicle: 200-400 m short (400 m if threatened, else
            250 m, same rule as above; never more than 40 % of the trip),
            road-snapped. From an assembly area: behind it, as seen from the
            place that is attacked (setting "dropBehind", AIC_fnc_dropBehind).
            With setting "dropsApart" apart from other drops and from places
            that were just shelled (AIC_fnc_dropApart).
          - All: on the side they come from, or up to 90 degrees round when
            that is within AIC_PLACE_KEEP_OFF m of another place the enemy
            holds (AIC_fnc_enemyPlaces). A ground vehicle also drives round
            these, or stops before them (AIC_fnc_safeRoads: "dropPos",
            "wpUnload" and "rideLimit" change then).
          - Transport plane (paradrop): no landing. The drop zone (record
            "dropPos") is open ground AIC_PARA_DZ_OFFSET m short of destPos
            when threatened (as above), else AIC_PARA_DZ_OFFSET_SAFE m;
            the run-in point ("dzRunIn") lies up to AIC_PARA_RUN_IN m
            before it on the line from the airfield. The squad boards the
            plane where it stands (pickup = the plane; no LOAD waypoint, the
            plane gets its flight waypoints once everybody is aboard,
            AIC_fnc_transportCycle) and jumps over the drop zone
            (AIC_fnc_paradrop). Both records get "paradrop" true.
        Ground transports drive AWARE / FULL, helicopters and planes fly CARELESS / FULL.

        Garrison: before setting up the ride the transport group's power is
        checked and reserved in its home's garrison entry
        (AIC_fnc_canLeaveGarrison, "released"), unless the crew is
        transport-only. AIC_fnc_findTransport only checks the surplus; if
        canLeaveGarrison returns false here, nothing is modified.

        Records:
          transport: task "TRANSPORT", taskPos = drop point, objective "",
                     "transport" = cargo group, "riders", "final", "lz",
                     "pickupLz", "rideId", "transportVeh", "pickupPos",
                     "dropPos", "wpLoad", "wpUnload" (waypoint indices),
                     "cargoOutTime" -1, "paradrop", "paraLanding", "dzRunIn".
          cargo:     task "TRANSPORTED", taskPos = finalPos, objective =
                     objectiveId, "transport" = transport group, "final" =
                     {"task","pos","objective"}, "transportVeh", "pickupPos",
                     "dropPos", "wpGetIn", "transportPhase" "PICKUP",
                     "paradrop", "paraStarted", "paraTime", "insert"
                     (LAND / HOT / ROPE), "pickupHot", "rider", "ropeBusy",
                     "ropeDone", "ropeFailed", "ropeTime", "ropeLeft",
                     "ropeAce", "phaseTime", "rideLimit" (s), "getInFallback"
                     false, "getInFallbackTime", "nearPickupTime",
                     "nearDropTime", "hoverTime", "landOrderTime",
                     "approachTime", "pickupLzMoved", "dropLzMoved",
                     "hotLzMoved", "pickupLzMovedTries", "dropLzMovedTries",
                     "hotLzMovedTries", "allAboardTime", "kickCount",
                     "kickTime", "statusTime".
          both:      taskTime, lastPos, lastMoveTime.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - transport (vehicle) group
        2: GROUP   - cargo (infantry) group
        3: ARRAY   - destination the drop point is derived from
        4: STRING  - task to execute after dismount ("ATTACK", "DEFEND", ...)
        5: ARRAY   - position of that final task
        6: STRING  - objective id of the final task ("" = none)
        7: STRING  - (optional) how a helicopter puts the squad down: "" picks
                     (default), "LAND", "HOT" (fast landing), "ROPE" (fast rope;
                     falls back to the pick when the helicopter has no rope
                     points or no rope point is found near the drop)

    Returns:
        BOOL - true if the transport was ordered

    Example:
        [_cmd, _truckGrp, _infGrp, _objPos, "ATTACK", _objPos, _objId] call AIC_fnc_orderTransport;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_tGroup", grpNull, [grpNull]],
    ["_cGroup", grpNull, [grpNull]],
    ["_dest", [], [[]]],
    ["_finalTask", "", [""]],
    ["_finalPos", [], [[]]],
    ["_objective", "", [""]],
    ["_insertWanted", "", [""]]
];
_insertWanted = toUpperANSI _insertWanted;

if (!isServer) exitWith { false };
if (count _cmd == 0 || { isNull _tGroup } || { isNull _cGroup } || { _tGroup isEqualTo _cGroup }) exitWith { false };
if (count _dest < 2) exitWith { false };
_dest = [_dest select 0, _dest select 1, 0];
if (count _finalPos < 2) then { _finalPos = +_dest; };
_finalPos = [_finalPos select 0, _finalPos select 1, 0];
_finalTask = toUpperANSI _finalTask;
if (_finalTask in ["", "TRANSPORT", "TRANSPORTED"]) then { _finalTask = "DEFEND"; };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _cargoUnits = (units _cGroup) select { alive _x };
private _tUnits = (units _tGroup) select { alive _x };
if (_cargoUnits isEqualTo [] || { _tUnits isEqualTo [] }) exitWith { false };
private _cargoCount = count _cargoUnits;

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith { false };
private _tRec = _groupData getOrDefault [hashValue _tGroup, createHashMap];
private _cRec = _groupData getOrDefault [hashValue _cGroup, createHashMap];
if (count _tRec == 0 || { count _cRec == 0 }) exitWith {
    ["orderTransport: group %1 or %2 has no record", [groupId _tGroup, groupId _cGroup]] call AIC_fnc_log;
    false
};

// ---------------------------------------------------------------- vehicle
private _fnc_usable = {
    params ["_veh"];
    private _d = [_veh] call AIC_fnc_driverOf;
    !isNull _veh && { alive _veh } && { canMove _veh } && { fuel _veh >= AIC_RIDE_MIN_FUEL } && { (locked _veh) != 2 }
    && { !isNull _d } && { alive _d } && { (group _d) isEqualTo _tGroup }
};

private _veh = _tGroup getVariable ["AIC_transportVehicle", objNull];
_tGroup setVariable ["AIC_transportVehicle", nil];
if (!([_veh] call _fnc_usable) || { ([_veh, _tGroup, _cGroup] call AIC_fnc_freeSeats) < _cargoCount }) then {
    _veh = objNull;
    private _bestSeats = -1;
    private _seen = [];
    {
        private _v = objectParent _x;
        if (!isNull _v && { !(_v in _seen) }) then {
            _seen pushBack _v;
            if ([_v] call _fnc_usable) then {
                private _s = [_v, _tGroup, _cGroup] call AIC_fnc_freeSeats;
                if (_s >= _cargoCount && { _s > _bestSeats }) then { _bestSeats = _s; _veh = _v; };
            };
        };
    } forEach _tUnits;
};
if (isNull _veh) exitWith {
    ["orderTransport: group %1 has no vehicle with %2 free seats for group %3", [groupId _tGroup, _cargoCount, groupId _cGroup]] call AIC_fnc_log;
    false
};
if (
    !((_tRec getOrDefault ["transportOnly", false]) isEqualTo true)
    && { !([_cmd, _tGroup] call AIC_fnc_canLeaveGarrison) }
) exitWith {
    ["orderTransport: group %1 cannot leave its garrison for %2", [groupId _tGroup, groupId _cGroup]] call AIC_fnc_log;
    false
};
private _isPlane = _veh isKindOf "Plane";
private _isHeli = (_veh isKindOf "Air") && { !_isPlane };

// Waypoints are followed by the group leader. A leader outside the vehicle
// (a crew chief on foot, a helicopter grouped with a squad) would walk the
// LOAD waypoint while the vehicle stays put, so the driver / pilot leads.
private _drv = [_veh] call AIC_fnc_driverOf;
if ((leader _tGroup) isNotEqualTo _drv && { !(([leader _tGroup] call AIC_fnc_vehicleOf) isEqualTo _veh) }) then {
    [_tGroup, "selectLeader", _drv] call AIC_fnc_do;
    ["orderTransport: %1 leader was not aboard %2, the driver now leads the group", [groupId _tGroup, typeOf _veh]] call AIC_fnc_log;
};

// ---------------------------------------------------------------- helpers
// flat, open spot for a helicopter near _c: within _r m first, then a wider
// search (2.5 x _r, stricter gradient) for towns and cluttered bases, else
// findEmptyPosition, else _c itself (AIC_fnc_transportCycle moves an LZ the
// helicopter cannot land at). Returns [pos, quality]: 0 open ground by the
// terrain scoring, 1 a flat spot within _r, 2 one farther out, 3 only an
// empty spot, 4 nothing (the centre)
private _fnc_lzPos = {
    params ["_c", "_r", ["_hideFrom", []]];
    _c = [_c select 0, _c select 1, 0];
    private _fnc_try = {
        params ["_rad", "_objDist", "_grad"];
        private _p = [_c, 0, _rad, _objDist, 0, _grad, 0, [], [_c, _c]] call BIS_fnc_findSafePos;
        if (!(_p isEqualType []) || { count _p < 2 }) exitWith { [] };
        _p = [_p select 0, _p select 1, 0];
        // the default position comes back when nothing was found
        if (surfaceIsWater _p || { (_p distance2D _c) < 1 } || { (_p distance2D _c) > (_rad + 50) }) exitWith { [] };
        _p
    };
    // open ground by the engine's own terrain scoring first (defilade when threatened)
    private _q = 0;
    private _p = [];
    if (_hideFrom isNotEqualTo []) then {
        _p = [_c, _r, "meadow - forest - 2*trees - 3*houses - 10*sea - hills", 12, [], _hideFrom] call AIC_fnc_bestPlace;
    };
    if (_p isEqualTo []) then {
        _p = [_c, _r, "meadow - forest - 2*trees - 3*houses - 10*sea - hills", 12] call AIC_fnc_bestPlace;
    };
    if (_p isEqualTo []) then { _q = 1; _p = [_r, 12, 0.25] call _fnc_try; };
    if (_p isEqualTo []) then { _q = 2; _p = [_r * 2.5, 15, 0.2] call _fnc_try; };
    if (_p isEqualTo []) then {
        // BI Wiki warns findEmptyPosition maxDistance > 50 m can stall the game
        private _e = _c findEmptyPosition [0, _r min 50, typeOf _veh];
        _q = 3;
        _p = if (_e isEqualType [] && { count _e >= 2 }) then { [_e select 0, _e select 1, 0] } else { _q = 4; _c };
    };
    // flat enough to set down on (a helicopter lands beside its pad, and a
    // slope under the skids damages it): the spot itself, else the nearest
    // flat point on a ring of 40 then 80 m around it, else (if _p itself is
    // wet or too steep) a gradient-only isFlatEmpty pass paired with a short
    // findEmptyPosition so powerline bounding spheres do not reject clear
    // ground (isFlatEmpty returns ASL, so only test isNotEqualTo [])
    if (_p isNotEqualTo [] && { (_p isFlatEmpty [10, -1, 0.3, 10, 0, false]) isEqualTo [] }) then {
        private _flat = [];
        {
            private _d = _x;
            {
                private _f = _p getPos [_d, _x];
                _f = [_f select 0, _f select 1, 0];
                if (!surfaceIsWater _f && { (_f isFlatEmpty [10, -1, 0.3, 10, 0, false]) isNotEqualTo [] }) exitWith { _flat = _f; };
            } forEach [0, 45, 90, 135, 180, 225, 270, 315];
            if (_flat isNotEqualTo []) exitWith {};
        } forEach [40, 80];
        if (_flat isEqualTo [] && { surfaceIsWater _p || { (_p isFlatEmpty [-1, -1, 0.3, 10, 0, false, objNull]) isEqualTo [] } }) then {
            {
                private _d = _x;
                {
                    private _f = _p getPos [_d, _x];
                    _f = [_f select 0, _f select 1, 0];
                    if (!surfaceIsWater _f && { (_f isFlatEmpty [-1, -1, 0.3, 10, 0, false, objNull]) isNotEqualTo [] }) then {
                        private _e = _f findEmptyPosition [0, 10, typeOf _veh];
                        if (_e isEqualType [] && { count _e >= 2 }) then {
                            private _cand = [_e select 0, _e select 1, 0];
                            if (!surfaceIsWater _cand && { (_cand isFlatEmpty [-1, -1, 0.3, 10, 0, false, objNull]) isNotEqualTo [] }) then {
                                _flat = _cand;
                            };
                        };
                    };
                    if (_flat isNotEqualTo []) exitWith {};
                } forEach [0, 45, 90, 135, 180, 225, 270, 315];
                if (_flat isNotEqualTo []) exitWith {};
            } forEach [40, 80];
        };
        if (_flat isNotEqualTo []) then { _p = _flat; };
    };
    // room for its rotors: the terrain scoring only says that trees are few
    private _clear = [_p, _veh, 120] call AIC_fnc_clearLz;
    if (_clear isEqualTo []) then { _q = _q max 3; } else { _p = _clear; };
    [_p, _q]
};

// the landing zones the other helicopter rides use right now (their pickup
// while they still load, their drop while they ride or fly home): this ride's
// LZs keep AIC_LZ_SEPARATION from them, so two helicopters never land on top
// of each other
private _busyLz = [];
if (_isHeli) then {
    {
        private _r = _y;
        if (!(_r isEqualType createHashMap) || { (_r getOrDefault ["group", grpNull]) isEqualTo _tGroup }) then { continue };
        if ((_r getOrDefault ["type", ""]) isNotEqualTo "HELI") then { continue };
        // one standing on the ground anywhere (parked, landed) takes its spot
        private _rv = objectParent ([_r getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader);
        if (!isNull _rv && { alive _rv } && { [_rv] call AIC_fnc_isLanded }) then { _busyLz pushBack (getPosATL _rv); };
        if ((_r getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT") then { continue };
        private _d = _r getOrDefault ["dropPos", []];
        if (_d isEqualType [] && { count _d >= 2 }) then { _busyLz pushBack _d; };
        private _c = _r getOrDefault ["transport", grpNull];
        private _cr = if (_c isEqualType grpNull && { !isNull _c }) then { _groupData getOrDefault [hashValue _c, createHashMap] } else { createHashMap };
        if ((_cr getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP") then {
            private _p = _r getOrDefault ["pickupPos", []];
            if (_p isEqualType [] && { count _p >= 2 }) then { _busyLz pushBack _p; };
        };
    } forEach _groupData;
};
// (near: a position the spot must stay within maxFrom m of, the squad that
// walks to it; keepFrom: a position the spot may not come nearer to, the
// target a stand-off was kept from)
private _fnc_apart = {
    params ["_p", ["_near", []], ["_maxFrom", 0], ["_keepFrom", []], ["_isRope", false]];
    if (_busyLz isEqualTo [] || { (_busyLz findIf { (_x distance2D _p) < AIC_LZ_SEPARATION }) < 0 }) exitWith { _p };
    // a flat, dry spot (or clear rope spot) a little farther out, the first free bearing
    private _found = [];
    private _dKeep = if (_keepFrom isEqualTo []) then { 0 } else { _p distance2D _keepFrom };
    // with room for the rotors (0), else flat and empty (1), else just dry and
    // not steep (2): anything rather than the spot of another helicopter
    private _tries = [];
    {
        private _tier = _x;
        {
            private _d = _x;
            { _tries pushBack [_d, _x, _tier]; } forEach [0, 90, 180, 270, 45, 135, 225, 315];
        } forEach [AIC_LZ_SEPARATION + 40, AIC_LZ_SEPARATION + 100, AIC_LZ_SEPARATION + 160];
    } forEach ([[0, 1, 2], [0]] select _isRope);
    {
        _x params ["_far", "_dir", "_tier"];
        private _q = _p getPos [_far, _dir];
        _q = [_q select 0, _q select 1, 0];
        if (!_isRope && { _tier == 0 }) then {
            private _clear = [_q, _veh, 36] call AIC_fnc_clearLz;
            if (_clear isEqualTo []) then { continue };
            _q = _clear;
        };
        if (_isRope) then {
            private _rq = [_q, 40] call AIC_fnc_ropePoint;
            if (_rq isNotEqualTo [] && { !surfaceIsWater _rq } && { (_busyLz findIf { (_x distance2D _rq) < AIC_LZ_SEPARATION }) < 0 }
                && { _near isEqualTo [] || { (_rq distance2D _near) <= _maxFrom } }
                && { _keepFrom isEqualTo [] || { (_rq distance2D _keepFrom) >= _dKeep } }
                && { ([_cmd, _rq, AIC_ROPE_SAFE_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }) then { _found = _rq; };
        } else {
            if (!surfaceIsWater _q && { (_busyLz findIf { (_x distance2D _q) < AIC_LZ_SEPARATION }) < 0 }
                && { _near isEqualTo [] || { (_q distance2D _near) <= _maxFrom } }
                && { _keepFrom isEqualTo [] || { (_q distance2D _keepFrom) >= _dKeep } }
                && { _tier != 1 || { (_q isFlatEmpty [12, -1, 0.3, 12, 0, false]) isNotEqualTo [] } }
                && { _tier != 2 || { ((surfaceNormal _q) select 2) > 0.96 } }) then { _found = _q; };
        };
        if (_found isNotEqualTo []) exitWith {};
    } forEach _tries;
    if (_found isEqualTo []) then {
        ["orderTransport: no landing spot %1 m from the others near %2 for %3", [AIC_LZ_SEPARATION, _p apply { round _x }, groupId _tGroup]] call AIC_fnc_log;
        _found = _p;
    };
    _found
};

// old helipads of a previous transport order
[_tRec] call AIC_fnc_deleteHelipads;
[_cRec] call AIC_fnc_deleteHelipads;

// ---------------------------------------------------------------- pickup point
private _cLeader = [_cGroup] call AIC_fnc_groupLeader;
if (isNull _cLeader || { !alive _cLeader }) then { _cLeader = _cargoUnits select 0; };
private _cPos = getPosATL _cLeader;
_cPos = [_cPos select 0, _cPos select 1, 0];

private _pickupPos = _cPos;
private _pickupLz = objNull;
if (_isPlane) then {
    // the squad walks to the plane where it stands
    private _vp = getPosATL _veh;
    _pickupPos = [_vp select 0, _vp select 1, 0];
} else { if (_isHeli) then {
    _pickupPos = [([_cPos, 150] call _fnc_lzPos) select 0, _cPos, AIC_LZ_PICKUP_MAX] call _fnc_apart;
    _pickupLz = createVehicle ["Land_HelipadEmpty_F", _pickupPos, [], 0, "CAN_COLLIDE"];
} else {
    _pickupPos = [_cPos, 80] call AIC_fnc_roadPos;
    // (that road may be in view of a place the enemy holds when the squad is not: setting "hiddenPickup")
    if (surfaceIsWater _pickupPos || { [_cmd, _pickupPos] call AIC_fnc_placeSees }) then { _pickupPos = _cPos; };
    // an attack that has not begun: at the loading place, with the others
    private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap];
    if (_finalTask isEqualTo "ATTACK" && { ([_cmd, "orderOfMarch"] call AIC_fnc_getSetting) isEqualTo true }
        && { (_assault getOrDefault ["state", ""]) isNotEqualTo "GO" } && { !("hHour" in _assault) }) then {
        private _spot = [_cmd, _cPos, _dest, _veh] call AIC_fnc_loadingPlace;
        if (_spot isNotEqualTo []) then { _pickupPos = _spot; };
    };
}; };

// ---------------------------------------------------------------- drop point
private _threatened = (((_cmd getOrDefault ["knownEnemies", []]) + (_cmd getOrDefault ["threats", []])) findIf {
    _x isEqualType createHashMap
    && { (_x getOrDefault ["pos", []]) isEqualType [] }
    && { count (_x getOrDefault ["pos", []]) >= 2 }
    && { ((_x get "pos") distance2D _dest) < AIC_LZ_THREAT_RADIUS }
}) >= 0;
// nobody lands on an objective that is not ours, contacts known or not, and
// helicopters land outside every objective: the troops walk the last stretch
// (an assembly area is already well short of it). A place of our own with no
// contact near it, to hold or reinforce, is the exception: a helicopter puts
// the squad down at it (open ground there, else down the ropes, else short
// of it as before)
private _ownSafe = false;
if (!_threatened && { (_dest distance2D _finalPos) < 300 }) then {
    private _objRec = if (_objective isEqualTo "") then { createHashMap } else { [_cmd, _objective] call AIC_fnc_getObjective };
    _ownSafe = _isHeli && { count _objRec > 0 }
        && { (_objRec getOrDefault ["owner", sideUnknown]) isEqualTo _side }
        && { _finalTask in ["DEFEND", "REINFORCE"] };
    _threatened = _finalTask isEqualTo "ATTACK"
        || { count _objRec > 0 && { (_isHeli && { !_ownSafe }) || { (_objRec getOrDefault ["owner", sideUnknown]) isNotEqualTo _side } } };
};

private _trip = _pickupPos distance2D _dest;
// how a helicopter puts the squad down: LAND, HOT (fast, under fire), ROPE
private _insert = "LAND";
private _dirBack = _dest getDir _pickupPos;
// not in front of another place the enemy holds
private _places = [_cmd, AIC_PLACE_KEEP_OFF, _objective] call AIC_fnc_enemyPlaces;
if (_places isNotEqualTo []) then {
    private _off = (call {
        if (_isPlane) exitWith { [AIC_PARA_DZ_OFFSET_SAFE, AIC_PARA_DZ_OFFSET] select _threatened };
        if (_isHeli) exitWith { [0, AIC_LZ_OFFSET_HELI] select _threatened };
        [AIC_DROP_OFFSET_GROUND, AIC_DROP_OFFSET_GROUND_THREAT] select _threatened
    }) min (_trip * 0.4);
    {
        private _p = _dest getPos [_off, _dirBack + _x];
        if (!surfaceIsWater _p && { (_places findIf { (_p distance2D (_x select 0)) < (_x select 1) }) < 0 }) exitWith { _dirBack = _dirBack + _x; };
    } forEach [0, 30, -30, 60, -60, 90, -90];
};
private _dropPos = +_dest;
private _lz = objNull;
private _runIn = [];
if (_isPlane) then {
    // open ground short of the target, never on water
    private _off = [AIC_PARA_DZ_OFFSET_SAFE, AIC_PARA_DZ_OFFSET] select _threatened;
    private _baseDist = _off min (_trip * 0.5);
    private _center = _dest getPos [_baseDist, _dirBack];
    _center = [_center select 0, _center select 1, 0];
    private _minOff = _off * 0.5;
    private _maxOff = if (_off <= 600) then { 850 } else { 1e9 };
    private _fnc_dzOk = {
        params ["_q"];
        _q isNotEqualTo [] && { !surfaceIsWater _q }
        && { private _dd = _q distance2D _dest; _dd >= _minOff && { _dd < _maxOff } }
    };
    // open ground near that point, never closer to the target than half the stand-off
    private _p = [_center, (_off * 0.6) max 100, "meadow - 2*forest - 2*trees - 3*houses - 10*sea", 30] call AIC_fnc_bestPlace;
    if !([_p] call _fnc_dzOk) then {
        _p = [_center, (_off * 0.75) max 150, "meadow - forest - 2*houses - 10*sea", 15] call AIC_fnc_bestPlace;
    };
    if !([_p] call _fnc_dzOk) then {
        _p = [];
        // ring search: prefer flat dry land first, then any dry land
        {
            private _needFlat = _x;
            {
                private _d = _baseDist * _x;
                {
                    private _cand = _dest getPos [_d, _dirBack + _x];
                    _cand = [_cand select 0, _cand select 1, 0];
                    if ([_cand] call _fnc_dzOk && { !_needFlat || { (_cand isFlatEmpty [10, -1, 0.35, 10, 0, false]) isNotEqualTo [] } }) exitWith {
                        _p = _cand;
                    };
                } forEach [0, 30, -30, 60, -60, 90, -90];
                if (_p isNotEqualTo []) exitWith {};
            } forEach [1.0, 1.35, 0.7];
            if (_p isNotEqualTo []) exitWith {};
        } forEach [true, false];
    };
    _dropPos = [_p, _center] select (_p isEqualTo []);
    if (surfaceIsWater _dropPos) then { _dropPos = +_dest; };
    _runIn = _dropPos getPos [AIC_PARA_RUN_IN min (_trip * 0.5), _dropPos getDir _pickupPos];
    _runIn = [_runIn select 0, _runIn select 1, 0];
} else { if (_isHeli) then {
    private _center = if (_threatened) then {
        _dest getPos [(AIC_LZ_OFFSET_HELI min (_trip * 0.5)), _dirBack]
    } else {
        +_dest
    };
    if (_threatened) then {
        private _aaSpots = ([_cmd] call AIC_fnc_airDefences) apply { _x select 0 };
        if (_aaSpots isNotEqualTo [] && { (_aaSpots findIf { (_x distance2D _center) <= 1100 }) >= 0 }) then {
            private _backDist = (AIC_LZ_OFFSET_HELI * 1.6) min (_trip * 0.7);
            {
                private _cand = _dest getPos [_backDist, _dirBack + _x];
                _cand = [_cand select 0, _cand select 1, 0];
                if (!surfaceIsWater _cand && { (_aaSpots findIf { (_x distance2D _cand) <= 1100 }) < 0 }) exitWith {
                    _center = _cand;
                };
            } forEach [0, 45, -45];
        };
    };
    private _hide = if (_threatened) then { _dest } else { [] };
    ([_center, 150, _hide] call _fnc_lzPos) params ["_p", "_q"];
    _dropPos = _p;
    // the wide fallback search may come back close to the target: retry farther back
    // before falling back to _center with quality 4 (preserving fast-rope eligibility)
    if (_threatened && { (_dropPos distance2D _dest) < (AIC_LZ_OFFSET_HELI * 0.6) }) then {
        private _farC = _dest getPos [(AIC_LZ_OFFSET_HELI * 1.25) min (_trip * 0.6), _dirBack];
        ([_farC, 150, _hide] call _fnc_lzPos) params ["_bp", "_bq"];
        if (!surfaceIsWater _bp && { (_bp distance2D _dest) >= (AIC_LZ_OFFSET_HELI * 0.6) }) then {
            _dropPos = _bp;
            _q = _bq;
        } else {
            _dropPos = [_center select 0, _center select 1, 0];
            _q = 4;
        };
    };
    // no landing spot near where the squad should be (a town, forest): down
    // the ropes there, at a spot with a clear drop and no threat near it
    private _poor = _q >= 2 || { (_dropPos distance2D _center) > AIC_ROPE_LZ_FAR };
    if ((_insertWanted isEqualTo "ROPE" || { _insertWanted isEqualTo "" && { _poor } && { ([_cmd, "useFastRope"] call AIC_fnc_getSetting) isEqualTo true } })
        && { ([_veh] call AIC_fnc_ropeOrigins) isNotEqualTo [] }) then {
        private _rp = [_center, 120] call AIC_fnc_ropePoint;
        if (_rp isNotEqualTo [] && { ([_cmd, _rp, AIC_ROPE_SAFE_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }) then {
            _dropPos = _rp;
            _insert = "ROPE";
        };
    };
    // a held place with no landing spot and no rope: short of it as before
    if (_insert isEqualTo "LAND" && { _ownSafe } && { _poor }) then {
        _dropPos = ([_dest getPos [(AIC_LZ_OFFSET_HELI min (_trip * 0.5)), _dirBack], 150] call _fnc_lzPos) select 0;
    };
    // a landing near the enemy, into an attack or with the squad under fire: a fast one
    if (_insertWanted isEqualTo "HOT") then { _insert = "HOT"; };
    if (_insert isEqualTo "LAND" && { _insertWanted isEqualTo "" } && { ([_cmd, "heliHotLanding"] call AIC_fnc_getSetting) isEqualTo true }
        && { ([_cmd, _dropPos, AIC_HOT_INSERT_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []
            || { _finalTask isEqualTo "ATTACK" }
            || { (time - (_cRec getOrDefault ["lastHit", -1e6])) < 60 } }) then {
        _insert = "HOT";
    };
    if (_insert isEqualTo "ROPE") then {
        _dropPos = [[_dropPos select 0, _dropPos select 1, 0], [], 0, _dest, true] call _fnc_apart;
    } else {
        // apart from the other rides' LZs (and no nearer the target than the stand-off)
        _dropPos = [[_dropPos select 0, _dropPos select 1, 0], [], 0, _dest] call _fnc_apart;
        _lz = createVehicle ["Land_HelipadEmpty_F", _dropPos, [], 0, "CAN_COLLIDE"];
    };
} else {
    private _short = ((if (_threatened) then { AIC_DROP_OFFSET_GROUND_THREAT } else { AIC_DROP_OFFSET_GROUND }) min (_trip * 0.4)) max 0;
    // to an assembly area: behind it as seen from the place, not towards a pickup beside or beyond that
    if (_finalTask isEqualTo "ATTACK" && { (_dest distance2D _finalPos) >= 300 }
        && { ([_cmd, "dropBehind"] call AIC_fnc_getSetting) isEqualTo true }) exitWith {
        _dropPos = [_cmd, _dest, _finalPos, _pickupPos, _short, _objective] call AIC_fnc_dropBehind;
    };
    private _p = _dest getPos [_short, _dirBack];
    _p = [_p select 0, _p select 1, 0];
    private _r = [_p, 120] call AIC_fnc_roadPos;
    // keep the road snap from undoing the stand-off
    if (!surfaceIsWater _r && { (_r distance2D _dest) >= (_short * 0.5) }) then { _p = _r; };
    if (surfaceIsWater _p) then {
        // the stand-off point is in water: farther back along the way in, dry land
        private _dry = [];
        { private _q = _dest getPos [_short * _x, _dirBack]; if (!surfaceIsWater _q) exitWith { _dry = [_q select 0, _q select 1, 0]; }; } forEach [1.25, 1.5, 2, 0.75, 0.5];
        _p = [_dry, +_dest] select (_dry isEqualTo []);
    };
    _dropPos = _p;
}; };
_dropPos = [_dropPos select 0, _dropPos select 1, 0];
if (!_isPlane && { !_isHeli }) then {
    // apart from the other rides' drops (and no nearer to the place than its assembly area, or than it was)
    private _staged = _finalTask isEqualTo "ATTACK" && { (_dest distance2D _finalPos) >= 300 };
    _dropPos = [_cmd, _tGroup, _dropPos, [_dest, _finalPos] select _staged, [-1, _dest distance2D _finalPos] select _staged, _objective] call AIC_fnc_dropApart;
};

// ---------------------------------------------------------------- orders
[_cmd, _tGroup, false] call AIC_fnc_setGroupSim;
[_cmd, _cGroup, false] call AIC_fnc_setGroupSim;
// (for the log: where the squad was going until now)
private _cWp = currentWaypoint _cGroup;
private _was = if (_cWp < count waypoints _cGroup) then {
    format ["on its way to %1 (%2 %3/%4)", (waypointPosition [_cGroup, _cWp]) apply { round _x }, waypointType [_cGroup, _cWp], _cWp, count waypoints _cGroup]
} else { "without a waypoint" };
[_tGroup] call AIC_fnc_clearWaypoints;
[_cGroup] call AIC_fnc_clearWaypoints;
[_cGroup, false] call AIC_fnc_setMarch;

private _tBeh = if (_isHeli || _isPlane) then { "CARELESS" } else { "AWARE" };
[_tGroup, "setBehaviour", _tBeh] call AIC_fnc_do;
[_tGroup, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_tGroup, "setSpeedMode", "FULL"] call AIC_fnc_do;
[_tGroup, !_isHeli && { !_isPlane }] call AIC_fnc_setMarch;
// (a helicopter that landed at the end of its last ride sits with its engine
// off: the AI pilot does not start it for the new waypoints by himself)
if (_isHeli) then {
    [_veh, "land", "NONE"] call AIC_fnc_do;
    if (!isEngineOn _veh) then { [_veh, "engineOn", true] call AIC_fnc_do; };
};

// own members on foot climb back in
{
    if (alive _x && { isNull objectParent _x }) then {
        private _av = assignedVehicle _x;
        if (isNull _av || { !alive _av }) then { [_x, "assignAsCargo", _veh] call AIC_fnc_do; };
        [[_x], "orderGetIn", true] call AIC_fnc_do;
    };
} forEach (units _tGroup);

// a plane waits where it stands until everybody is aboard
private _wpLoad = [_tGroup, -1];
private _wpUnload = [_tGroup, -1];
private _airVia = []; // the detour of a helicopter
if (!_isPlane) then {
    _wpLoad = _tGroup addWaypoint [_pickupPos, 0];
    _wpLoad setWaypointType "LOAD";
    _wpLoad setWaypointBehaviour _tBeh;
    _wpLoad setWaypointCombatMode "YELLOW";
    _wpLoad setWaypointSpeed "FULL";
    _wpLoad setWaypointFormation "COLUMN";
    _wpLoad setWaypointCompletionRadius (if (_isHeli) then { 60 } else { 40 });
    // the LOAD is done only once the whole squad is aboard (the engine's own
    // test is met by the first men in: a helicopter would lift off with half
    // of them still outside). Vehicle variable "AIC_loadCargo" (public: the
    // condition runs where the transport group is local)
    // (an array: the riders AIC_fnc_joinRide adds must be aboard too)
    _veh setVariable ["AIC_loadCargo", [_cGroup], true];
    // (an air assault waits aboard for its hour: AIC_fnc_airHold)
    private _hold = _isHeli && { _finalTask isEqualTo "ATTACK" } && { ([_cmd, "hHour"] call AIC_fnc_getSetting) isEqualTo true }
        && { (((_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap]) getOrDefault ["state", ""]) isEqualTo "STAGE" };
    _veh setVariable ["AIC_airHold", _hold, true];
    _wpLoad setWaypointStatements ["private _v = vehicle this; !(_v getVariable ['AIC_airHold', false]) && {((_v getVariable ['AIC_loadCargo', []]) findIf {!isNull _x && {((units _x) findIf {alive _x && {(vehicle _x) != _v}}) >= 0}}) < 0}", ""];

    // around what is known to be hostile on the way
    if (_isHeli) then {
        _airVia = [_cmd, _pickupPos, _dropPos, _isPlane, ([_cmd, "safeFlights"] call AIC_fnc_getSetting) isEqualTo true] call AIC_fnc_flightPath;
        private _via = _airVia;
        if (_via isNotEqualTo []) then {
            private _wpVia = _tGroup addWaypoint [_via, 0];
            _wpVia setWaypointType "MOVE";
            _wpVia setWaypointBehaviour _tBeh;
            _wpVia setWaypointCombatMode "YELLOW";
            _wpVia setWaypointSpeed "FULL";
            _wpVia setWaypointCompletionRadius 200;
            ["%1: %2 flies around known enemies via %3", [_side, groupId _tGroup, _via apply { round _x }]] call AIC_fnc_log;
        };
    };

    _wpUnload = _tGroup addWaypoint [_dropPos, 0];
    _wpUnload setWaypointType (["TR UNLOAD", "MOVE"] select (_insert isEqualTo "ROPE"));
    _wpUnload setWaypointBehaviour _tBeh;
    _wpUnload setWaypointCombatMode "YELLOW";
    _wpUnload setWaypointSpeed "FULL";
    _wpUnload setWaypointCompletionRadius (call { if (_insert isEqualTo "ROPE") exitWith { 15 }; if (_isHeli) exitWith { 30 }; 40 });
};

[_cGroup, "setBehaviour", "AWARE"] call AIC_fnc_do;
[_cGroup, "setSpeedMode", "FULL"] call AIC_fnc_do;
[(units _cGroup), "allowGetIn", true] call AIC_fnc_do;
// the vehicle stops where it is as soon as men are ordered into it: they wait
// beside the pickup until it is there (AIC_fnc_rideGetIn gives the order then).
// A squad placed aboard is added at once: TR UNLOAD only unloads such groups
private _wait = !_isPlane && { (_cargoUnits findIf { (objectParent _x) isNotEqualTo _veh }) >= 0 };
if (!_wait) then { [_cGroup, "addVehicle", _veh] call AIC_fnc_do; };

private _waitPos = if (_wait) then { _pickupPos getPos [[AIC_PICKUP_WAIT_ROAD, AIC_PICKUP_WAIT] select _isHeli, _pickupPos getDir _cPos] } else { _pickupPos };
private _wpGetIn = _cGroup addWaypoint [_waitPos, 0];
_wpGetIn setWaypointType (["GETIN", "MOVE"] select _wait);
_wpGetIn setWaypointBehaviour "AWARE";
_wpGetIn setWaypointSpeed "FULL";
_wpGetIn setWaypointCompletionRadius 10;
if (_wait) then { _wpGetIn setWaypointStatements ["false", ""]; } else { _wpGetIn waypointAttachVehicle _veh; };

if (!_isPlane) then {
    _wpGetIn synchronizeWaypoint [_wpLoad];
    _wpLoad synchronizeWaypoint [_wpGetIn];
    [_tGroup, "setCurrentWaypoint", _wpLoad] call AIC_fnc_do;
};
[_cGroup, "setCurrentWaypoint", _wpGetIn] call AIC_fnc_do;

// ---------------------------------------------------------------- records
private _tLeader = [_tGroup] call AIC_fnc_groupLeader;
if (isNull _tLeader) then { _tLeader = _drv; };
private _rideLength = _pickupPos distance2D _dropPos;
private _rideLimit = AIC_RIDE_TIMEOUT max (round (2 * _rideLength / (if (_isHeli || _isPlane) then { 35 } else { 8 }) + 240));

_tRec deleteAt "errand"; // (it waited with the squads: AIC_fnc_ridesAhead)
_tRec set ["task", "TRANSPORT"];
_tRec set ["taskPos", +_dropPos];
_tRec set ["taskTime", time];
_tRec set ["objective", ""];
_tRec set ["transport", _cGroup];
_tRec set ["riders", []];
_tRec set ["final", createHashMap];
_tRec set ["lz", _lz];
_tRec set ["pickupLz", _pickupLz];
_tRec set ["transportVeh", _veh];
_tRec set ["pickupPos", +_pickupPos];
_tRec set ["dropPos", +_dropPos];
_tRec set ["wpLoad", _wpLoad select 1];
_tRec set ["wpUnload", _wpUnload select 1];
_tRec set ["cargoOutTime", -1];
_tRec set ["paradrop", _isPlane];
_tRec set ["paraLanding", false];
_tRec deleteAt "ropeBusy";
_tRec deleteAt "ropeTime";
{ _tRec deleteAt _x; } forEach ["airSince", "airFlight", "airGone", "airCheck", "airStart", "airHour", "airOff", "airAttack"];
_tRec set ["airVia", _airVia];
_tRec set ["dzRunIn", +_runIn];
_tRec set ["lastPos", getPosATL _tLeader];
_tRec set ["lastMoveTime", time];

_cRec set ["task", "TRANSPORTED"];
_cRec set ["taskPos", +_finalPos];
_cRec set ["taskTime", time];
_cRec set ["objective", _objective];
_cRec set ["transport", _tGroup];
_cRec set ["final", createHashMapFromArray [
    ["task", _finalTask],
    ["pos", +_finalPos],
    ["objective", _objective]
]];
_cRec set ["transportVeh", _veh];
_cRec set ["pickupPos", +_pickupPos];
_cRec set ["dropPos", +_dropPos];
// (the pads belong to the transport record: a cargo abort must not delete them)
_cRec set ["lz", objNull];
_cRec set ["pickupLz", objNull];
_cRec set ["wpGetIn", _wpGetIn select 1];
_cRec set ["getInWait", _wait];
_cRec set ["transportPhase", "PICKUP"];
_cRec set ["paradrop", _isPlane];
_cRec set ["paraStarted", false];
_cRec set ["paraTime", -1];
_cRec set ["phaseTime", time];
_cRec set ["rideLimit", _rideLimit];
_cRec set ["getInFallback", false];
_cRec set ["getInFallbackTime", -1];
_cRec set ["nearPickupTime", -1];
_cRec set ["nearDropTime", -1];
_cRec set ["hoverTime", -1];
_cRec set ["landOrderTime", -1];
_cRec set ["approachTime", -1];
_cRec set ["pickupLzMoved", false];
_cRec set ["dropLzMoved", false];
_cRec set ["hotLzMoved", false];
_cRec deleteAt "airAssault";
_cRec deleteAt "aborting";
_cRec deleteAt "abortTime";
// (per ride: a rider of an earlier ride is none now, the take-off kicks and
// the LZ moves start afresh)
_cRec set ["rider", false];
_cRec set ["allAboardTime", -1];
_cRec set ["kickCount", 0];
_cRec set ["kickTime", -1e6];
_cRec set ["statusTime", -1e6];
_cRec set ["pickupLzMovedTries", 0];
_cRec set ["dropLzMovedTries", 0];
_cRec set ["hotLzMovedTries", 0];
_cRec set ["insert", _insert];
_cRec set ["pickupHot", _isHeli && { ([_cmd, "heliHotLanding"] call AIC_fnc_getSetting) isEqualTo true }
    && { ([_cmd, _pickupPos, AIC_HOT_INSERT_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []
        || { (time - (_cRec getOrDefault ["lastHit", -1e6])) < 60 } }];
_cRec set ["ropeBusy", false];
_cRec set ["ropeDone", false];
_cRec set ["ropeFailed", false];
_cRec set ["ropeTime", -1];
_cRec set ["ropeLeft", []];
_cRec set ["ropeAce", false];
_cRec set ["lastPos", _cPos];
_cRec set ["lastMoveTime", time];

// a new ride id: the watcher of an earlier ride of this transport ends
private _rideId = (AIC_ns getOrDefault ["rideCounter", 0]) + 1;
AIC_ns set ["rideCounter", _rideId];
_tRec set ["rideId", _rideId];
// (each transport helicopter at a height of its own: their ways cross)
if (_isHeli) then { [_veh, "flyInHeight", [[_veh, _groupData] call AIC_fnc_flightLevel, false]] call AIC_fnc_do; };
// invalidate joinRide's per-frame pickup cache for all non-plane rides;
// a helicopter's landing (fast, under fire) or rope insertion is flown by
// its own watcher, twice a second
if (!_isPlane) then {
    _cmd deleteAt "heliPickupCache";
};
if (_isHeli) then {
    [_cmd, _cRec, _tRec, _veh, _rideId] call AIC_fnc_heliInsert;
};
// a ground vehicle: its squads (riders that join later too) get in once it is there
if (!_isHeli && { !_isPlane }) then {
    [_groupData, _tRec, _veh, _rideId] spawn {
        params ["_groupData", "_tRec", "_veh", "_rideId"];
        private _until = time + AIC_RIDE_TIMEOUT;
        waitUntil {
            sleep 2;
            private _on = alive _veh && { time < _until } && { (_tRec getOrDefault ["rideId", -1]) isEqualTo _rideId } && { (_tRec getOrDefault ["task", ""]) isEqualTo "TRANSPORT" };
            if (_on && { (_veh distance2D (_tRec getOrDefault ["pickupPos", [0, 0, 0]])) < AIC_PICKUP_AT_ROAD } && { (abs (speed _veh)) < 10 }) then {
                [_groupData, _tRec, _veh] call AIC_fnc_rideGetIn;
            };
            !_on
        };
    };
};

// (it leaves with the others of the attack)
if (_finalTask isEqualTo "ATTACK" && { _objective isNotEqualTo "" }) then { [_cmd, _tGroup, _dropPos, _objective] call AIC_fnc_joinColumn; };
// (round the places the enemy holds)
if (!_isHeli && { !_isPlane }) then { [_cmd, _tGroup, _dropPos, _pickupPos, "wpUnload"] call AIC_fnc_safeRoads; };

["%1: %2 (%3) picks up group %4 (%5 units) at %6, drop %7 (%8 m from %13, %11), then %9 obj '%10'; it was %12", [
    _side, groupId _tGroup, typeOf _veh, groupId _cGroup, _cargoCount,
    _pickupPos apply { round _x }, _dropPos apply { round _x },
    round (_dropPos distance2D _dest), _finalTask, _objective,
    if (_isHeli) then { toLowerANSI _insert + ([" landing", ""] select (_insert isEqualTo "ROPE")) } else { "ground" }, _was,
    ["target", "the assembly area"] select ((_dest distance2D _finalPos) > 50)
]] call AIC_fnc_log;

true
