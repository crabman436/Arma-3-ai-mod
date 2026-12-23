/*
    Function: AIC_fnc_transportCycle

    Description:
        Follows every transport ride set up by AIC_fnc_orderTransport
        (server only). Only cargo units are ever looked at as passengers;
        the transport group's own crew and own dismounts never count.

        For each "TRANSPORTED" (cargo) group, by record "transportPhase":
          PICKUP - waiting for the cargo to board.
            - All alive cargo units inside the vehicle -> phase "RIDE": the
              pickup helipad is deleted, a helicopter's landing order is
              cancelled and the transport is pushed on to its TR UNLOAD
              waypoint (in case the LOAD / GETIN synchronisation hangs). On
              a helicopter ride AIC_fnc_heliInsert usually does this first.
              An air assault stays in PICKUP until its hour (AIC_fnc_airHold).
            - Helicopter hovering within 300 m of the PZ (pickup zone) for
              more than 45 s -> land "GET IN" (repeated every 60 s). Still
              airborne after 165 s -> moved once to an alternate PZ on flatter
              ground up to 400 m away (helipad and LOAD waypoint follow; record
              "pickupLzMoved").
            - Every 60 s a status line is logged (phase, vehicle distance to
              the cargo and to the pickup / drop, landed / airborne or speed,
              waypoint index, units aboard), and the driver / pilot is made
              leader of the transport group whenever the leader is found
              outside the vehicle (waypoints follow the leader).
            - Fallback (record "getInFallback"): when the order is older
              than 240 s, or the vehicle has been within 150 m of the cargo
              leader for 90 s without everybody aboard, and the vehicle is
              within 150 m: every cargo unit outside gets a seat
              (assignAsCargoIndex on a free cargo seat, or assignAsTurret
              on a free FFV seat, each seat used once) and
              orderGetIn true. If the vehicle is farther away, the cargo
              leader and the transport leader are sent towards each other
              (doMove, every 60 s). Not everybody aboard 180 s after the
              fallback (AIC_PICKUP_LAST_MEN s when no more than a quarter
              are missing: a full truck does not stand in the open for one
              man) -> with at least half aboard the stragglers become a
              new group and the ride goes on, otherwise it is aborted. The
              stragglers' group gets its record at once
              (AIC_fnc_newGroupRecord, event handlers, "groups"), with the
              squad's "home", no ride for AIC_RIDE_ABORT_COOLDOWN
              s ("rideAbortTime"), and the squad's final order on foot. The
              two share the squad's "initialSize" and "power" and are teams
              of one squad ("teamId", "rejoin") until AIC_fnc_teamCycle puts
              them together again (setting "dynamicSquads").
            - A transport past its LOAD waypoint with troops still outside is
              sent back to it, so it never leaves without them.
            - Cargo under fire with nobody aboard and the vehicle not near, or
              a ground vehicle stuck on the way (AIC_STUCK_TIMEOUT) -> aborted.
            - Order older than 900 s -> aborted.
          RIDE - cargo aboard.
            - A helicopter's fast landing (cargo record "insert" HOT) and its
              rope insertion (ROPE) are flown by AIC_fnc_heliInsert, twice a
              second (ten times a second while guiding ROPE); the checks below
              stay as its fallback, except that a ROPE ride near its rope
              point is left to the watcher (back to LAND after
              AIC_ROPE_TIMEOUT + 60 s, should the watcher be gone) and nothing
              is final while men are on the ropes ("ropeBusy").
            - Vehicle near the drop point (250 m helicopter, 200 m ground):
              helicopter on the ground or ground vehicle stopped (> 10 s
              near) -> cargo ordered out (unassignVehicle, doGetOut,
              leaveVehicle). Helicopter still airborne 20 s after arriving
              -> land "GET OUT" (repeated every 45 s). Still airborne
              120 s after arriving -> moved to an alternate LZ on flatter
              ground up to 400 m away, AIC_LZ_MOVES times at most (transport
              "badLz"); AIC_LZ_HOME s at the last one without landing, too low
              to jump -> home with every squad aboard: to where it took off
              (the nearest base when an enemy is near there), "final" becomes
              DEFEND at that base (helipad and TR UNLOAD waypoint follow;
              record "dropLzMoved", tries "dropLzMovedTries"; likewise
              "pickupLzMovedTries" and "hotLzMovedTries", tracked across
              promoted riders via transport "lzMoveState"). Still hovering
              after AIC_HELI_UNLOAD_MAX s at least AIC_PARA_MIN_HEIGHT * 0.5 m
              up -> troops jump by parachute (AIC_fnc_paradrop; sets
              "paraStarted"/"paraTime"). A low, slow hover counts as landed
              (AIC_fnc_isLanded).
            - Helicopter more than 600 m out with a threat within
              AIC_HOT_LZ_RADIUS of the drop (AIC_ROPE_SAFE_RADIUS of a rope
              point) -> hot LZ: moved once to a cold alternate LZ
              AIC_LZ_OFFSET_HELI short of the threat (record "hotLzMoved"); a
              rope insertion becomes a fast landing there (TR UNLOAD again).
            - Transport waypoints finished and the vehicle stopped on the
              ground anywhere -> cargo ordered out.
            - No cargo unit in a vehicle any more -> the "final" order is
              issued with force (AIC_fnc_issueOrder), "transport" cleared.
              This covers the normal drop (within 500 m of the drop or
              final pos) and cargo that bailed out on the way.
            - No cargo unit in a vehicle and another team of the same squad
              ("teamId") still riding -> phase "RALLY": "transport" is cleared
              so the vehicle leaves, and the team holds at the drop.
            - Vehicle has not moved 20 m for 180 s away from the drop, or
              the ride is older than record "rideLimit" (>= 900 s) ->
              aborted.
            - Transport keys "rideId", "riders" (and cargo "rider"),
              "paraLanding" (plane waiting to land before ejecting low
              passengers); cargo keys "allAboardTime", "kickCount",
              "kickTime", "statusTime".
          Paradrop (transport plane, record "paradrop"): PICKUP as above
            without landing or LOAD waypoint (the plane stands at its
            airfield); once everybody is aboard the plane gets its flight:
            run-in point ("dzRunIn"), drop zone ("dropPos"), and a point
            beyond, CARELESS, flyInHeight AIC_PARA_HEIGHT. In RIDE, within
            AIC_PARA_DROP_RANGE of the drop zone and at least
            AIC_PARA_MIN_HEIGHT above the ground the stick jumps (checked
            twice a second by a watcher started at boarding, and by the cycle)
            (AIC_fnc_paradrop, record "paraStarted", "paraTime"); a plane
            that flew past without dropping flies the run again. The plane
            is released (cargo "transport" cleared) once the last man is
            out; the "final" order is issued when everybody is on the
            ground (or AIC_PARA_TIMEOUT + 30 s after the jump). Any get-out
            from a plane in the air (abort, lost transport, stragglers left
            inside) is a parachute jump instead; too low, they stay aboard
            until it is down.
          RALLY - a team waiting at the drop. The "final" order is issued
            when no other team is riding any more, after
            AIC_TEAM_RALLY_WAIT s, or at once if it comes under fire.
          Transport gone (group dead, vehicle dead / immobile / without
          driver, transport task no longer "TRANSPORT" or paired with
          another group) -> aborted.
          Abort = cargo dismounts (doGetOut / leaveVehicle; a flying
          helicopter with a live pilot lands first, land "GET OUT", and the
          record waits under "aborting" / "abortTime" until landed, jumped,
          or timed out instead of issuing premature ground orders mid-air;
          a rider squad still riding takes the ride over as its first squad,
          the aborting one goes to "riders" and gets out where it lands),
          the cargo record gets "rideAbortTime" = time (AIC_fnc_issueOrder
          starts no new ride for it for 600 s) and the "final" order is issued
          on foot with force. Ground riders exit when abs (speed _veh) < 8.
          LZ and hot-rope relocation are delegated to
          AIC_fnc_transportRelocateLz.

        For each "TRANSPORT" group whose cargo is out (delegated to
        AIC_fnc_transportReturn): stragglers still inside are unloaded or
        paradroped, helipads ("lz", "pickupLz") are deleted, transport planes
        land at the nearest held airfield ("RTB", "airfield"), armed ground
        vehicles stay with their squad, and unarmed/helicopter transports
        return home (helicopters route around known threats and AA envelopes
        via AIC_fnc_flightPath).

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - number of rides finished or aborted plus transports sent home

    Example:
        [_cmd] call AIC_fnc_transportCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith { 0 };
if (count _cmd == 0) exitWith { 0 };

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (!(_groupData isEqualType createHashMap) || { count _groupData == 0 }) exitWith { 0 };

private _side = _cmd getOrDefault ["side", sideUnknown];
// (an airlift is flown by AIC_fnc_airliftCycle)
private _cargoRecs = [];
private _transportRecs = [];
// the transport helicopters out on rides or flying home: nobody lands on top of one
private _heliVehs = [];
{
    private _r = _y;
    if !(_r isEqualType createHashMap) then { continue };
    private _t = _r getOrDefault ["task", ""];
    if (_t isEqualTo "TRANSPORTED" && { !("airlift" in _r) }) then {
        _cargoRecs pushBack _r;
    } else {
        if (_t isEqualTo "TRANSPORT") then {
            if !("airlift" in _r) then { _transportRecs pushBack _r; };
            if ((_r getOrDefault ["type", ""]) isEqualTo "HELI") then {
                private _v = _r getOrDefault ["transportVeh", objNull];
                if (!(_v isEqualType objNull) || { isNull _v }) then { _v = objectParent (leader (_r getOrDefault ["group", grpNull])); };
                if (!isNull _v && { alive _v }) then { _heliVehs pushBackUnique _v; };
            };
        } else {
            if (_t isEqualTo "RTB" && { (_r getOrDefault ["type", ""]) isEqualTo "HELI" }) then {
                private _v = _r getOrDefault ["transportVeh", objNull];
                if (!(_v isEqualType objNull) || { isNull _v }) then { _v = objectParent (leader (_r getOrDefault ["group", grpNull])); };
                if (!isNull _v && { alive _v }) then { _heliVehs pushBackUnique _v; };
            };
        };
    };
} forEach _groupData;
if (_cargoRecs isEqualTo [] && { _transportRecs isEqualTo [] }) exitWith { 0 };

private _PICKUP_STALL = 240;
private _FALLBACK_RANGE = 150;
private _PICKUP_TIMEOUT = AIC_RIDE_TIMEOUT;

private _changes = 0;
private _finals = []; // [group, record, reason, abort]

private _fnc_validPos = {
    params [["_p", []]];
    _p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 }
};

// remove a group from a transport vehicle's AIC_loadCargo gate if present
private _fnc_pruneLoadCargo = {
    params ["_v", "_g"];
    if (!(_v isEqualType objNull) || { isNull _v } || { !(_g isEqualType grpNull) } || { isNull _g }) exitWith {};
    private _lc = _v getVariable ["AIC_loadCargo", []];
    if (_lc isEqualType [] && { _g in _lc }) then {
        _v setVariable ["AIC_loadCargo", _lc - [_g], true];
    };
};

// out of the vehicle: from a plane in the air that is a parachute jump
// (too low: they stay aboard until it is down); else the normal dismount.
// Returns "JUMPED", "AIRBORNE", or "GROUND".
private _fnc_getOut = {
    params ["_grp", "_veh", ["_land", true]];
    private _aliveUnits = (units _grp) select { alive _x };
    if (!isNull _veh && { _veh isKindOf "Plane" } && { !isTouchingGround _veh }) exitWith {
        private _alt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 };
        private _jumped = false;
        // (a plane shot down still falling: they jump while there is half the height for it)
        if (_alt >= ([AIC_PARA_MIN_HEIGHT, AIC_PARA_MIN_HEIGHT * 0.5] select !alive _veh)) then {
            private _h = [_aliveUnits select { (objectParent _x) isEqualTo _veh }, _veh] call AIC_fnc_paradrop;
            _jumped = !isNull _h;
        };
        if (_jumped) exitWith { "JUMPED" };
        if ((_aliveUnits findIf { (objectParent _x) isEqualTo _veh }) >= 0) exitWith { "AIRBORNE" };
        "GROUND"
    };
    private _isAirVeh = !isNull _veh && { _veh isKindOf "Air" };
    private _stillAir = _isAirVeh && { !([_veh] call AIC_fnc_isLanded) };
    private _vAlt = if (!_stillAir) then { 0 } else {
        if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 }
    };
    private _didOut = [_grp, _veh, _land, true] call AIC_fnc_dismountCarrier;
    if (_stillAir && { _didOut } && { _vAlt > 5 }) exitWith { "JUMPED" };
    if (_stillAir && { (_aliveUnits findIf { (objectParent _x) isEqualTo _veh }) >= 0 }) exitWith { "AIRBORNE" };
    "GROUND"
};

// abort handler: defers final ground orders while cargo is parachuting or
// still riding an airborne aircraft with a live pilot
private _fnc_abortRide = {
    params ["_grp", "_rec", "_veh", "_reason", ["_prune", false], ["_outMode", ""]];
    private _tGrpA = _rec getOrDefault ["transport", grpNull];
    if !(_tGrpA isEqualType grpNull) then { _tGrpA = grpNull; };
    private _tRecA = if (isNull _tGrpA) then { createHashMap } else { _groupData getOrDefault [hashValue _tGrpA, createHashMap] };
    private _ownTransA = !isNull _tGrpA
        && { (_tRecA getOrDefault ["task", ""]) isEqualTo "TRANSPORT" }
        && { (_tRecA getOrDefault ["transport", grpNull]) isEqualTo _grp || { _grp in (_tRecA getOrDefault ["riders", []]) } };
    private _otherRidingA = _ownTransA && {
        ((_tRecA getOrDefault ["riders", []]) findIf {
            _x isEqualType grpNull && { _x isNotEqualTo _grp } && { !isNull _x } && {
                private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
                (_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"
                    && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGrpA }
                    && { !((_rr getOrDefault ["transportPhase", ""]) in ["RALLY", ""]) }
                    && { !((_rr getOrDefault ["aborting", false]) isEqualTo true) }
            }
        }) >= 0
    };
    private _canDirectTransA = _ownTransA && { (_tRecA getOrDefault ["transport", grpNull]) isEqualTo _grp } && { !_otherRidingA };
    if (_prune) then { [_veh, _grp] call _fnc_pruneLoadCargo; };
    if (_outMode isEqualTo "") then { _outMode = [_grp, _veh, _canDirectTransA] call _fnc_getOut; };
    if (_outMode isEqualTo "JUMPED") exitWith {
        _rec set ["paraStarted", true];
        _rec set ["paraTime", time];
        _rec set ["rideAbortTime", time];
    };
    if (_outMode isEqualTo "AIRBORNE") exitWith {
        private _vAlt = if (isNull _veh) then { 0 } else {
            if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 }
        };
        private _drvOk = !isNull _veh && { alive _veh } && { canMove _veh } && { alive (driver _veh) };
        if (!_drvOk) then {
            private _jumped = false;
            private _inVeh = if (isNull _veh) then { [] } else { (units _grp) select { alive _x && { (objectParent _x) isEqualTo _veh } } };
            if (!isNull _veh && { alive _veh } && { _vAlt >= AIC_PARA_MIN_HEIGHT * 0.5 } && { _inVeh isNotEqualTo [] }) then {
                private _h = [_inVeh, _veh] call AIC_fnc_paradrop;
                if (!isNull _h) then {
                    _jumped = true;
                    _rec set ["paraStarted", true];
                    _rec set ["paraTime", time];
                    _rec set ["rideAbortTime", time];
                };
            };
            if (!_jumped) then {
                _finals pushBack [_grp, _rec, _reason, true];
            };
        } else {
            if (_canDirectTransA) then {
                [_tGrpA] call AIC_fnc_clearWaypoints;
                if (!isNull _veh && { _veh isKindOf "Air" }) then {
                    [_veh, "flyInHeight", [[_veh] call AIC_fnc_flightLevel, false]] call AIC_fnc_do;
                };
            };
            _rec set ["aborting", true];
            _rec set ["abortTime", time];
            _rec set ["rideAbortTime", time];
        };
    };
    _finals pushBack [_grp, _rec, _reason, true];
};

// is another team of this group's squad still on its way in?
private _fnc_teamRiding = {
    params ["_rec"];
    private _id = _rec getOrDefault ["teamId", 0];
    private _self = _rec get "group";
    _id > 0 && {(_cargoRecs findIf {
        (_x getOrDefault ["teamId", 0]) isEqualTo _id
        && {(_x getOrDefault ["group", grpNull]) isNotEqualTo _self}
        && {(_x getOrDefault ["transportPhase", ""]) isNotEqualTo "RALLY"}
        && {({alive _x} count (units (_x getOrDefault ["group", grpNull]))) > 0}
    }) >= 0}
};

// land on the ride's own helipad when there is one (exact), else near here
private _fnc_landAt = {
    params ["_veh", "_pad", "_mode"];
    // another transport helicopter down (or coming down) on this LZ: this one
    // keeps hovering until it has gone (the landing is asked for again next cycle)
    private _lzPos = if (_pad isEqualType objNull && { !isNull _pad }) then { getPosATL _pad } else { getPosATL _veh };
    // (two coming down near each other's pads: the one whose group hash sorts
    // first lands first, the other holds; a landed one always has the right of
    // way. hashValue is a string: sort orders it, `<` would not)
    private _mine = hashValue (group (driver _veh));
    private _other = _heliVehs findIf {
        _x isNotEqualTo _veh && { alive _x } && { (_x distance2D _lzPos) < AIC_LZ_SEPARATION }
        && { [_x] call AIC_fnc_isLanded || { ((getPosATL _x) select 2) < AIC_LZ_HOLD_ALT && {
            private _theirs = hashValue (group (driver _x));
            private _order = [_theirs, _mine];
            _order sort true;
            _theirs isNotEqualTo _mine && { (_order select 0) isEqualTo _theirs }
        } } }
    };
    if (_other >= 0) exitWith {
        if ((time - (_veh getVariable ["AIC_landHoldLog", -1e6])) > 60) then {
            _veh setVariable ["AIC_landHoldLog", time];
            ["%1: %2 holds off its landing, %3 is on the LZ", [_side, groupId (group (driver _veh)), typeOf (_heliVehs select _other)]] call AIC_fnc_log;
        };
        false
    };
    if (!(_pad isEqualType objNull) || { isNull _pad }) then {
        [_veh, "land", _mode] call AIC_fnc_do;
    } else {
        if (local _veh) then {
            if !(_veh landAt [_pad, _mode]) then {
                [_veh, "land", _mode] call AIC_fnc_do;
            };
        } else {
            [_veh, "landAt", [_pad, _mode]] call AIC_fnc_do;
        };
    };
    true
};

// if a transport's first squad died, aborted or entered RALLY while an active
// rider remains, promote that rider so it gets full landing / fallback checks
private _fnc_promoteRider = {
    params ["_tr"];
    private _tg = _tr getOrDefault ["group", grpNull];
    if !(_tg isEqualType grpNull && { !isNull _tg }) exitWith {};
    private _cg = _tr getOrDefault ["transport", grpNull];
    private _cr = if (_cg isEqualType grpNull && { !isNull _cg }) then { _groupData getOrDefault [hashValue _cg, createHashMap] } else { createHashMap };
    private _cActive = _cg isEqualType grpNull && { !isNull _cg }
        && { ({ alive _x } count (units _cg)) > 0 }
        && { (_cr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
        && { (_cr getOrDefault ["transport", grpNull]) isEqualTo _tg };
    // (one giving up in the air may not order the landing while others ride)
    private _cAborting = _cActive && { (_cr getOrDefault ["aborting", false]) isEqualTo true };
    if (_cActive && { !_cAborting }) exitWith {};
    private _tVeh = _tr getOrDefault ["transportVeh", objNull];
    if (_cg isEqualType grpNull && { !isNull _cg }) then {
        [_tVeh, _cg] call _fnc_pruneLoadCargo;
    };
    private _riders = (_tr getOrDefault ["riders", []]) select { _x isEqualType grpNull && { !isNull _x } };
    private _pick = grpNull;
    private _pickRec = createHashMap;
    // a squad still riding first; one that is aborting too only when there is
    // no first squad left (somebody has to order the landing)
    {
        private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
        if (
            ({ alive _x } count (units _x)) > 0
            && { (_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
            && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tg }
        ) then {
            private _rAborting = (_rr getOrDefault ["aborting", false]) isEqualTo true;
            if (!_rAborting || { isNull _pick && { !_cAborting } }) then {
                _pick = _x;
                _pickRec = _rr;
            };
            if (!_rAborting) then { break };
        };
    } forEach _riders;
    if (!isNull _pick) then {
        _tr set ["transport", _pick];
        // (the aborting squad stays on the ride: it is put out where it lands)
        _tr set ["riders", (_riders - [_pick]) + ([[], [_cg]] select _cAborting)];
        _pickRec set ["rider", false];
        private _tp = _tr getOrDefault ["pickupPos", []];
        if ([_tp] call _fnc_validPos) then { _pickRec set ["pickupPos", +_tp]; };
        private _td = _tr getOrDefault ["dropPos", []];
        if ([_td] call _fnc_validPos) then { _pickRec set ["dropPos", +_td]; };
        private _rid = _tr getOrDefault ["rideId", -1];
        private _ms = _tr getOrDefault ["lzMoveState", [-2, []]];
        if (_ms isEqualType [] && { count _ms >= 2 } && { (_ms select 0) isEqualTo _rid }) then {
            { _pickRec set [_x, true]; } forEach (_ms select 1);
        };
        if (count _cr > 0) then {
            {
                if ((_cr getOrDefault [_x, false]) isEqualTo true) then { _pickRec set [_x, true]; };
                private _tk = _x + "Tries";
                private _t = (_cr getOrDefault [_tk, 0]) max (_pickRec getOrDefault [_tk, 0]);
                if (_t > 0) then { _pickRec set [_tk, _t]; };
            } forEach ["pickupLzMoved", "dropLzMoved", "hotLzMoved"];
            if ((_cr getOrDefault ["pickupHot", false]) isEqualTo true) then { _pickRec set ["pickupHot", true]; };
            private _ins = _cr getOrDefault ["insert", ""];
            if (_ins isEqualType "" && { _ins isNotEqualTo "" }) then { _pickRec set ["insert", _ins]; };
        };
    };
};

// seats for cargo units outside the vehicle: cargo seats first, then FFV
private _fnc_boardFallback = {
    params ["_units", "_veh"];
    // one fullCrew enumeration: every empty seat is listed exactly once
    private _cargoIdx = []; // empty cargo seats (cargo index)
    private _ffv = [];      // empty FFV seats (turret path)
    // seats somebody is already walking to (assigned, not yet in): the
    // squads of this ride and whoever else is assigned as cargo
    private _walkingCargo = 0;
    private _takenTurrets = [];
    private _walking = [];
    { _walking pushBackUnique _x; } forEach _units;
    { if (_x isEqualType grpNull && { !isNull _x }) then { { _walking pushBackUnique _x; } forEach (units _x); }; } forEach (_veh getVariable ["AIC_loadCargo", []]);
    { _walking pushBackUnique _x; } forEach (assignedCargo _veh);
    {
        if (alive _x && { isNull objectParent _x } && { (assignedVehicle _x) isEqualTo _veh }) then {
            private _r = assignedVehicleRole _x;
            if (_r isEqualType [] && { count _r >= 1 }) then {
                if ((toLowerANSI (_r select 0)) isEqualTo "cargo") then {
                    _walkingCargo = _walkingCargo + 1;
                } else {
                    if (count _r >= 2) then { _takenTurrets pushBack (_r select 1); };
                };
            };
        };
    } forEach _walking;
    {
        _x params ["_unit", "_role", "_cIdx", "_path", ["_isFFV", false]];
        // a turret seat somebody is already walking to is not free
        private _taken = _isFFV isEqualTo true && { (_takenTurrets findIf { _x isEqualTo _path }) >= 0 };
        if (isNull _unit && { !_taken }) then {
            if (_isFFV isEqualTo true) then {
                if (_path isEqualTo [] || { !(_veh lockedTurret _path) }) then {
                    _ffv pushBack _path;
                };
            } else {
                if (_role == "cargo" && { _cIdx >= 0 } && { !(_veh lockedCargo _cIdx) }) then {
                    _cargoIdx pushBack _cIdx;
                };
            };
        };
    } forEach (fullCrew [_veh, "", true]);
    if (_walkingCargo > 0) then {
        _cargoIdx = if (_walkingCargo >= count _cargoIdx) then { [] } else { _cargoIdx select [_walkingCargo, (count _cargoIdx) - _walkingCargo] };
    };
    private _board = [];
    {
        private _u = _x;
        if (!alive _u || { objectParent _u isEqualTo _veh }) then { continue };
        if ((assignedVehicle _u) isEqualTo _veh && { (assignedVehicleRole _u) isNotEqualTo [] }) then {
            _board pushBack _u;
            continue;
        };
        [_u, "unassignVehicle"] call AIC_fnc_do;
        if (_cargoIdx isNotEqualTo []) then {
            [_u, "assignAsCargoIndex", [_veh, _cargoIdx deleteAt 0]] call AIC_fnc_do;
            _board pushBack _u;
        } else {
            if (_ffv isNotEqualTo []) then {
                [_u, "assignAsTurret", [_veh, _ffv deleteAt 0]] call AIC_fnc_do;
                _board pushBack _u;
            };
        };
    } forEach _units;
    if (_board isNotEqualTo []) then {
        [_board, "allowGetIn", true] call AIC_fnc_do;
        [_board, "orderGetIn", true] call AIC_fnc_do;
    };
    count _board
};

{ [_x] call _fnc_promoteRider; } forEach _transportRecs;

// =====================================================================
// Cargo groups
// =====================================================================
{
    private _rec = _x;
    private _grp = _rec getOrDefault ["group", grpNull];
    if (!(_grp isEqualType grpNull) || { isNull _grp }) then { continue };
    private _units = (units _grp) select { alive _x };
    if (_units isEqualTo []) then { continue };
    private _leader = [_grp] call AIC_fnc_groupLeader;
    if (isNull _leader || { !alive _leader }) then { _leader = _units select 0; };
    private _lpos = getPosATL _leader;

    private _tGroup = _rec getOrDefault ["transport", grpNull];
    if !(_tGroup isEqualType grpNull) then { _tGroup = grpNull; };
    private _tRec = if (isNull _tGroup) then { createHashMap } else { _groupData getOrDefault [hashValue _tGroup, createHashMap] };
    private _veh = _rec getOrDefault ["transportVeh", objNull];
    if !(_veh isEqualType objNull) then { _veh = objNull; };
    if (isNull _veh) then { _veh = _tRec getOrDefault ["transportVeh", objNull]; };

    private _phase = _rec getOrDefault ["transportPhase", "PICKUP"];
    private _phaseTime = _rec getOrDefault ["phaseTime", _rec getOrDefault ["taskTime", time]];
    private _phaseAge = time - _phaseTime;
    private _orderAge = time - (_rec getOrDefault ["taskTime", time]);

    private _final = _rec getOrDefault ["final", createHashMap];
    if !(_final isEqualType createHashMap) then { _final = createHashMap; };
    private _finalPos = _final getOrDefault ["pos", _rec getOrDefault ["taskPos", []]];
    if !([_finalPos] call _fnc_validPos) then { _finalPos = _lpos; };
    private _isRider = (_rec getOrDefault ["rider", false]) isEqualTo true;
    private _dropPos = if (_isRider) then { _tRec getOrDefault ["dropPos", []] } else { _rec getOrDefault ["dropPos", []] };
    if !([_dropPos] call _fnc_validPos) then { _dropPos = _finalPos; };
    private _pickupPos = if (_isRider) then { _tRec getOrDefault ["pickupPos", []] } else { _rec getOrDefault ["pickupPos", []] };
    if !([_pickupPos] call _fnc_validPos) then { _pickupPos = _lpos; };

    // movement bookkeeping (monitorOrders skips TRANSPORTED groups)
    private _lastPos = _rec getOrDefault ["lastPos", []];
    if (!([_lastPos] call _fnc_validPos) || { (_lpos distance2D _lastPos) > AIC_MOVE_THRESHOLD }) then {
        _rec set ["lastPos", _lpos];
        _rec set ["lastMoveTime", time];
    };

    // -------------------------------------------------- waiting at the drop
    // the vehicle has left: only the other teams and the clock matter now
    if (_phase isEqualTo "RALLY") then {
        private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
        if (_phaseAge > AIC_TEAM_RALLY_WAIT
            || { _engaged isEqualType 0 && { (time - _engaged) < 30 } }
            || { !([_rec] call _fnc_teamRiding) }) then {
            _finals pushBack [_grp, _rec, "rallied at the drop", false];
        };
        continue;
    };

    // -------------------------------------------------- jumped: everybody down?
    if ((_rec getOrDefault ["paraStarted", false]) isEqualTo true) then {
        // the plane is free once the last man is out
        if (!isNull (_rec getOrDefault ["transport", grpNull]) && { ({ (objectParent _x) isEqualTo _veh } count _units) == 0 }) then {
            _rec set ["transport", grpNull];
        };
        // down = in no vehicle and on the ground or water surface (a man under
        // a parachute backpack is in no vehicle while he still falls)
        if (({ !isNull objectParent _x || { (if (surfaceIsWater (getPosASL _x)) then { (getPosASL _x) select 2 } else { (getPosATL _x) select 2 }) > 3 } } count _units) == 0
            || { (time - (_rec getOrDefault ["paraTime", time])) > (AIC_PARA_TIMEOUT + 30) }) then {
            _finals pushBack [_grp, _rec, "landed by parachute", false];
        };
        continue;
    };

    // -------------------------------------------------- aborting airborne ride: wait for touchdown or jump
    if ((_rec getOrDefault ["aborting", false]) isEqualTo true) then {
        private _inAny = { !isNull objectParent _x } count _units;
        if (_inAny == 0) then {
            _rec deleteAt "aborting";
            _rec deleteAt "abortTime";
            _finals pushBack [_grp, _rec, "aborted ride dismounted", true];
            continue;
        };
        private _ownTrans = !isNull _tGroup
            && { (_tRec getOrDefault ["task", ""]) isEqualTo "TRANSPORT" }
            && { (_tRec getOrDefault ["transport", grpNull]) isEqualTo _grp || { _grp in (_tRec getOrDefault ["riders", []]) } };
        private _otherRiding = _ownTrans && {
            ((_tRec getOrDefault ["riders", []]) findIf {
                _x isEqualType grpNull && { _x isNotEqualTo _grp } && { !isNull _x } && {
                    private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
                    (_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"
                        && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGroup }
                        && { !((_rr getOrDefault ["transportPhase", ""]) in ["RALLY", ""]) }
                        && { !((_rr getOrDefault ["aborting", false]) isEqualTo true) }
                }
            }) >= 0
        };
        private _canDirectTrans = _ownTrans && { (_tRec getOrDefault ["transport", grpNull]) isEqualTo _grp } && { !_otherRiding };
        private _abortAge = time - (_rec getOrDefault ["abortTime", time]);
        private _vAlt = if (isNull _veh) then { 0 } else {
            if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 }
        };
        private _drvOk = !isNull _veh && { alive _veh } && { canMove _veh } && { alive (driver _veh) };
        if (!_drvOk) then {
            private _inVeh = if (isNull _veh) then { [] } else { _units select { (objectParent _x) isEqualTo _veh } };
            if (!isNull _veh && { alive _veh } && { _vAlt >= AIC_PARA_MIN_HEIGHT * 0.5 } && { _inVeh isNotEqualTo [] }) then {
                private _h = [_inVeh, _veh] call AIC_fnc_paradrop;
                if (!isNull _h) then {
                    _rec deleteAt "aborting";
                    _rec deleteAt "abortTime";
                    _rec set ["paraStarted", true];
                    _rec set ["paraTime", time];
                    continue;
                };
            };
            _rec deleteAt "aborting";
            _rec deleteAt "abortTime";
            _finals pushBack [_grp, _rec, "aborted airborne ride lost aircraft", true];
            continue;
        };
        if (_veh isKindOf "Plane" && { !isTouchingGround _veh }) then {
            if (_vAlt >= AIC_PARA_MIN_HEIGHT) then {
                private _h = [_units select { (objectParent _x) isEqualTo _veh }, _veh] call AIC_fnc_paradrop;
                if (!isNull _h) then {
                    _rec deleteAt "aborting";
                    _rec deleteAt "abortTime";
                    _rec set ["paraStarted", true];
                    _rec set ["paraTime", time];
                    continue;
                };
            } else {
                if (_canDirectTrans) then {
                    [_veh, "flyInHeight", AIC_PARA_HEIGHT] call AIC_fnc_do;
                };
            };
            if (_abortAge > (AIC_HELI_UNLOAD_MAX * 2)) then {
                _rec deleteAt "aborting";
                _rec deleteAt "abortTime";
                _finals pushBack [_grp, _rec, "aborted plane ride timed out", true];
            };
            continue;
        };
        if (_veh isKindOf "Air" && { !([_veh] call AIC_fnc_isLanded) }) then {
            [_grp, _veh, _canDirectTrans, true] call AIC_fnc_dismountCarrier;
            if (_abortAge > AIC_HELI_UNLOAD_MAX && { _vAlt >= AIC_PARA_MIN_HEIGHT * 0.5 }) then {
                private _h = [_units select { (objectParent _x) isEqualTo _veh }, _veh] call AIC_fnc_paradrop;
                if (!isNull _h) then {
                    _rec deleteAt "aborting";
                    _rec deleteAt "abortTime";
                    _rec set ["paraStarted", true];
                    _rec set ["paraTime", time];
                    continue;
                };
            };
            if (_abortAge > (AIC_HELI_UNLOAD_MAX * 2)) then {
                _rec deleteAt "aborting";
                _rec deleteAt "abortTime";
                _finals pushBack [_grp, _rec, "aborted heli ride timed out", true];
            };
            continue;
        };
        // landed or on ground: dismount, force-eject after 60 s
        [_grp, _veh, _canDirectTrans, true] call AIC_fnc_dismountCarrier;
        if (_abortAge > 60) then {
            { if ((objectParent _x) isEqualTo _veh) then { [_x, "moveOut"] call AIC_fnc_do; }; } forEach _units;
            _rec deleteAt "aborting";
            _rec deleteAt "abortTime";
            _finals pushBack [_grp, _rec, "aborted ride cleared on ground", true];
        };
        continue;
    };

    // -------------------------------------------------- transport still there?
    private _tUnits = if (isNull _tGroup) then { [] } else { (units _tGroup) select { alive _x } };
    private _drv = [_veh] call AIC_fnc_driverOf; // (one on his way back to his seat counts)
    private _aboardNow = { !isNull _veh && { objectParent _x isEqualTo _veh } } count _units;
    private _lost = switch (true) do {
        case (_tUnits isEqualTo []): { "crew dead" };
        case (isNull _veh || { !alive _veh }): { "vehicle destroyed" };
        case (!canMove _veh): { "vehicle immobile" };
        case (!alive _drv): { "driver dead" };
        case ((group _drv) isNotEqualTo _tGroup): { "driver left the group" };
        case ((_tRec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT"): { "transport has another task" };
        case ((_tRec getOrDefault ["transport", grpNull]) isNotEqualTo _grp && { !(_grp in (_tRec getOrDefault ["riders", []])) }): { "transport has other cargo" };
        default { "" };
    };
    if (_lost isNotEqualTo "") then {
        private _lostReason = format ["transport lost (%1, %2 aboard) at %3", _lost, _aboardNow, _lpos apply { round _x }];
        if (_lost isEqualTo "transport has other cargo") then {
            [_grp, _veh, false, true] call AIC_fnc_dismountCarrier;
            private _outside = _units select { (objectParent _x) isNotEqualTo _veh };
            { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _outside;
            if (_outside isNotEqualTo []) then { [_outside, "orderGetIn", false] call AIC_fnc_do; };
            private _outMode = if (!isNull _veh && { _veh isKindOf "Air" } && { alive _veh } && { !([_veh] call AIC_fnc_isLanded) } && { (_units findIf { (objectParent _x) isEqualTo _veh }) >= 0 }) then { "AIRBORNE" } else { "GROUND" };
            [_grp, _rec, _veh, _lostReason, false, _outMode] call _fnc_abortRide;
        } else {
            [_grp, _rec, _veh, _lostReason, false] call _fnc_abortRide;
        };
        continue;
    };

    private _isPlane = _veh isKindOf "Plane";
    private _isHeli = (_veh isKindOf "Air") && { !_isPlane };
    private _aboard = { objectParent _x isEqualTo _veh } count _units;
    private _inAnyVeh = { !isNull objectParent _x } count _units;
    private _vPos = getPosATL _veh;

    // the driver / pilot must lead the transport group (waypoints follow the
    // leader); a leader that dismounted or was swapped in would strand the ride
    private _tLeader = leader _tGroup;
    if (_tLeader isNotEqualTo _drv && { !(([_tLeader] call AIC_fnc_vehicleOf) isEqualTo _veh) }) then {
        [_tGroup, "selectLeader", _drv] call AIC_fnc_do;
        ["%1: %2 leader was outside %3, the driver now leads the group", [_side, groupId _tGroup, typeOf _veh]] call AIC_fnc_log;
    };

    // ride status once a minute (the pickup and ride phases are otherwise silent)
    if ((time - (_rec getOrDefault ["statusTime", -1e6])) >= 60) then {
        _rec set ["statusTime", time];
        private _refPos = if (_phase isEqualTo "PICKUP") then { _pickupPos } else { _dropPos };
        private _state = if (_isHeli) then {
            if ([_veh] call AIC_fnc_isLanded) then { "landed" } else { "airborne" }
        } else {
            format ["%1 km/h", round speed _veh]
        };
        ["%1: ride %2 by %3: %4 %5 s, vehicle %6 m from cargo, %7 m from %8, %9, wp %10/%11, aboard %12/%13", [
            _side, groupId _grp, groupId _tGroup, _phase, round _phaseAge,
            round (_vPos distance2D _lpos), round (_vPos distance2D _refPos),
            if (_phase isEqualTo "PICKUP") then { "pickup" } else { "drop" },
            _state, currentWaypoint _tGroup, count waypoints _tGroup, _aboard, count _units
        ]] call AIC_fnc_log;
    };

    // transport movement bookkeeping
    private _tLast = _tRec getOrDefault ["lastPos", []];
    if (!([_tLast] call _fnc_validPos) || { (_vPos distance2D _tLast) > AIC_MOVE_THRESHOLD }) then {
        _tRec set ["lastPos", _vPos];
        _tRec set ["lastMoveTime", time];
    };
    private _tStill = time - (_tRec getOrDefault ["lastMoveTime", time]);

    // ================================================== PICKUP
    if (_phase isEqualTo "PICKUP") then {
        // own scope: the exitWith branches below must still reach "continue"
        call {
            // a rider (AIC_fnc_joinRide) aboard rides; one too late for a ride that
            // has gone is left with its order; otherwise it boards like the first squad
            // a rider rides once it and the first squad are aboard (the first
            // squad's step below holds the ride until then); one whose ride has
            // gone without it, or whose first squad gave up, is put out with its order
            private _riderRides = false;
            private _riderMissed = false;
            if (_isRider) then {
                private _firstGrp = _tRec getOrDefault ["transport", grpNull];
                private _first = if (_firstGrp isEqualType grpNull && { !isNull _firstGrp }) then { _groupData getOrDefault [hashValue _firstGrp, createHashMap] } else { createHashMap };
                private _firstActive = _firstGrp isEqualType grpNull && { !isNull _firstGrp }
                    && { ({ alive _x } count (units _firstGrp)) > 0 }
                    && { (_first getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
                    && { (_first getOrDefault ["transport", grpNull]) isEqualTo _tGroup };
                private _firstPhase = _first getOrDefault ["transportPhase", ""];
                if (_aboard == count _units && { _firstPhase isEqualTo "RIDE" || { !_firstActive } }) then { _riderRides = true; };
                if (!_riderRides && { _firstActive } && { _firstPhase isNotEqualTo "PICKUP" }) then { _riderMissed = true; };
            };
            if (_riderRides) exitWith {
                _rec set ["transportPhase", "RIDE"];
                _rec set ["phaseTime", time];
                _rec set ["nearDropTime", -1];
                _rec set ["landOrderTime", -1];
            };
            if (_riderMissed) exitWith {
                // never order the departing heli carrying the first squad to land here
                [_grp, _veh, false, true] call AIC_fnc_dismountCarrier;
                private _stillIn = if ([_veh] call AIC_fnc_isLanded || { !(_veh isKindOf "Air") }) then {
                    []
                } else {
                    _units select { (objectParent _x) isEqualTo _veh }
                };
                private _outside = _units - _stillIn;
                { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _outside;
                if (_outside isNotEqualTo []) then { [_outside, "orderGetIn", false] call AIC_fnc_do; };
                if (_stillIn isEqualTo []) then {
                    [_grp, "leaveVehicle", _veh] call AIC_fnc_do;
                } else {
                    // partial units aboard an airborne heli: unassign them too and
                    // keep the group on _tRec "riders" so they are dismounted at the drop
                    { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _stillIn;
                    [_stillIn, "orderGetIn", false] call AIC_fnc_do;
                    [_grp, "leaveVehicle", _veh] call AIC_fnc_do;
                    private _curRiders = _tRec getOrDefault ["riders", []];
                    if !(_curRiders isEqualType []) then { _curRiders = []; };
                    _curRiders pushBackUnique _grp;
                    _tRec set ["riders", _curRiders];
                };
                [_veh, _grp] call _fnc_pruneLoadCargo;
                _finals pushBack [_grp, _rec, format ["missed its ride (%1 of %2 aboard)", _aboard, count _units], true];
            };
            // a rider already all aboard waits for the first squad rather than
            // triggering the first squad's departure / pickup-LZ deletion below
            if (_isRider && { _aboard == count _units }) exitWith {};
            // the first squad aboard waits for riders not aboard yet, AIC_RIDE_JOIN_WAIT s at most
            private _waitRiders = false;
            if (!_isRider && { _aboard == count _units }) then {
                private _curRiders = _tRec getOrDefault ["riders", []];
                if !(_curRiders isEqualType []) then { _curRiders = []; };
                private _riders = _curRiders select {
                    _x isEqualType grpNull && { !isNull _x } && {
                        private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
                        private _rv = _veh;
                        (_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGroup }
                        && { ((units _x) findIf { alive _x && { !((objectParent _x) isEqualTo _rv) } }) >= 0 }
                    }
                };
                if (_riders isNotEqualTo []) then {
                    if ((_rec getOrDefault ["allAboardTime", -1]) < 0) then { _rec set ["allAboardTime", time]; };
                    if ((time - (_rec get "allAboardTime")) < AIC_RIDE_JOIN_WAIT) then {
                        _waitRiders = true;
                    } else {
                        // riders not aboard are left behind (their own loop ends their ride);
                        // keep any rider with partial units still inside on "riders" so
                        // those units are dismounted when the transport finishes
                        private _dropRiders = _riders select {
                            private _rv = _veh;
                            ((units _x) findIf { alive _x && { (objectParent _x) isEqualTo _rv } }) < 0
                        };
                        _tRec set ["riders", _curRiders - _dropRiders];
                        private _loadCargo = _veh getVariable ["AIC_loadCargo", []];
                        if !(_loadCargo isEqualType []) then { _loadCargo = []; };
                        _veh setVariable ["AIC_loadCargo", _loadCargo - _riders, true];
                        ["%1: %2 leaves without %3 rider squad(s) still boarding", [_side, groupId _tGroup, count _riders]] call AIC_fnc_log;
                    };
                };
            };
            if (_waitRiders) exitWith {};
            // an air assault waits at the pickup for its hour
            if (_isHeli && { _aboard == count _units } && { [_cmd, _tRec, _veh] call AIC_fnc_airHold }) exitWith {};
            if (_aboard == count _units) exitWith {
                _rec set ["transportPhase", "RIDE"];
                _veh setVariable ["AIC_loadCargo", nil, true];
                _rec set ["phaseTime", time];
                _rec set ["nearDropTime", -1];
                _rec set ["landOrderTime", -1];
                {
                    if (_x isEqualType grpNull && { !isNull _x }) then {
                        private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
                        private _ru = (units _x) select { alive _x };
                        if (_ru isNotEqualTo []
                            && { (_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
                            && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGroup }
                            && { (_rr getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP" }
                            && { (_ru findIf { (objectParent _x) isNotEqualTo _veh }) < 0 }) then {
                            _rr set ["transportPhase", "RIDE"];
                            _rr set ["phaseTime", time];
                            _rr set ["nearDropTime", -1];
                            _rr set ["landOrderTime", -1];
                        };
                    };
                } forEach (_tRec getOrDefault ["riders", []]);
                private _pad = _tRec getOrDefault ["pickupLz", objNull];
                if (_pad isEqualType objNull && { !isNull _pad }) then { deleteVehicle _pad; };
                _tRec set ["pickupLz", objNull];
                // (and the engine, should it have been shut down on the pad)
                if (_isHeli) then {
                    [_veh, "land", "NONE"] call AIC_fnc_do;
                    if (!isEngineOn _veh) then { [_veh, "engineOn", true] call AIC_fnc_do; };
                };
                // a plane takes off now: run-in, drop zone, beyond
                if (_isPlane) then {
                    [_tGroup] call AIC_fnc_clearWaypoints;
                    [_tGroup, "setBehaviour", "CARELESS"] call AIC_fnc_do;
                    [_tGroup, "setCombatMode", "BLUE"] call AIC_fnc_do;
                    [_veh, "flyInHeight", AIC_PARA_HEIGHT] call AIC_fnc_do;
                    private _runIn = _tRec getOrDefault ["dzRunIn", []];
                    private _legs = [];
                    if ([_runIn] call _fnc_validPos) then { _legs pushBack _runIn; };
                    _legs pushBack _dropPos;
                    _legs pushBack (_dropPos getPos [2500, _pickupPos getDir _dropPos]);
                    private _wpFirst = [];
                    {
                        private _wp = _tGroup addWaypoint [_x, 0];
                        if (_wpFirst isEqualTo []) then { _wpFirst = _wp; };
                        _wp setWaypointType "MOVE";
                        _wp setWaypointBehaviour "CARELESS";
                        _wp setWaypointSpeed "NORMAL";
                        _wp setWaypointCompletionRadius 300;
                        if (_x isEqualTo _dropPos) then { _tRec set ["wpUnload", _wp select 1]; };
                    } forEach _legs;
                    if (_wpFirst isNotEqualTo []) then { [_tGroup, "setCurrentWaypoint", _wpFirst] call AIC_fnc_do; };
                    // the jump is watched twice a second: a plane crosses the
                    // drop zone between two commander cycles
                    private _rideId = _tRec getOrDefault ["rideId", -1];
                    [_rec, _tRec, _rideId, _veh, _dropPos, _grp, _side, groupId _tGroup] spawn {
                        params ["_rec", "_tRec", "_rideId", "_veh", "_dz", "_grp", "_side", "_tName"];
                        private _t0 = time;
                        private _fnc_sameRide = {
                            (_tRec getOrDefault ["rideId", -1]) isEqualTo _rideId
                            && { (_rec getOrDefault ["transportVeh", objNull]) isEqualTo _veh }
                            && { (_rec getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" }
                        };
                        private _fnc_in = {
                            private _alt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 };
                            ((getPosATL _veh) distance2D _dz) < AIC_PARA_DROP_RANGE && { _alt >= AIC_PARA_MIN_HEIGHT }
                        };
                        waitUntil {
                            sleep 0.5;
                            !alive _veh
                            || { (_rec getOrDefault ["paraStarted", false]) isEqualTo true }
                            || { (_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" }
                            || { !(call _fnc_sameRide) }
                            || { (time - _t0) > 1800 }
                            || _fnc_in
                        };
                        if (alive _veh && { !((_rec getOrDefault ["paraStarted", false]) isEqualTo true) }
                            && { (_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
                            && { call _fnc_sameRide } && _fnc_in) then {
                            [(units _grp) select { (objectParent _x) isEqualTo _veh }, _veh] call AIC_fnc_paradrop;
                            _rec set ["paraStarted", true];
                            _rec set ["paraTime", time];
                            ["%1: group %2 jumps from %3 (%4) over the drop zone %5", [_side, groupId _grp, _tName, typeOf _veh, _dz apply { round _x }]] call AIC_fnc_log;
                        };
                    };
                };
                // push the transport on in case the LOAD / GETIN sync hangs
                private _iNext = (_tRec getOrDefault ["wpLoad", -2]) + 1;
                if (_iNext > 0 && { _iNext < count (waypoints _tGroup) } && { (currentWaypoint _tGroup) < _iNext }) then {
                    [_tGroup, "setCurrentWaypoint", [_tGroup, _iNext]] call AIC_fnc_do;
                };
                _tRec set ["lastPos", _vPos];
                _tRec set ["lastMoveTime", time];
                ["%1: group %2 boarded %3 (%4), %5 s pickup%6", [
                    _side, groupId _grp, groupId _tGroup, typeOf _veh, round _phaseAge,
                    if (_rec getOrDefault ["getInFallback", false]) then { " (fallback get-in)" } else { "" }
                ]] call AIC_fnc_log;
            };

            if (_orderAge > _PICKUP_TIMEOUT) exitWith {
                if ((_vPos distance2D _lpos) >= _FALLBACK_RANGE) then { _tRec set ["rideFailTime", time]; };
                [_grp, _rec, _veh, "pickup timed out", true] call _fnc_abortRide;
            };

            private _dVeh = _vPos distance2D _lpos;
            private _near = _dVeh < _FALLBACK_RANGE;
            if (_near) then {
                if ((_rec getOrDefault ["nearPickupTime", -1]) < 0) then { _rec set ["nearPickupTime", time]; };
            } else {
                _rec set ["nearPickupTime", -1];
            };
            private _nearPickupTime = _rec getOrDefault ["nearPickupTime", -1];

            // under fire with the ride still far off: fight instead of waiting
            private _hit = _rec getOrDefault ["lastHit", -1e6];
            if (!_near && { _aboard == 0 } && { _hit isEqualType 0 } && { (time - _hit) < 30 }) exitWith {
                [_veh, _grp] call _fnc_pruneLoadCargo;
                _finals pushBack [_grp, _rec, "pickup called off, under fire", true];
            };
            // stuck on the way: no point in waiting for the timeout
            if (!_isHeli && { !_isPlane } && { !_near } && { (_vPos distance2D _pickupPos) > 100 } && { _tStill > AIC_STUCK_TIMEOUT } && { (abs (speed _veh)) < 3 }) exitWith {
                [_veh, _grp] call _fnc_pruneLoadCargo;
                _tRec set ["rideFailTime", time];
                _finals pushBack [_grp, _rec, "pickup called off, vehicle stuck", true];
            };
            // a transport never leaves without its troops
            private _iLoad = _tRec getOrDefault ["wpLoad", -1];
            if (_iLoad isEqualType 0 && { _iLoad >= 0 } && { (currentWaypoint _tGroup) > _iLoad }) then {
                [_tGroup, "setCurrentWaypoint", [_tGroup, _iLoad]] call AIC_fnc_do;
                ["%1: %2 was leaving without group %3 (%4/%5 aboard), back to the pickup", [
                    _side, groupId _tGroup, groupId _grp, _aboard, count _units
                ]] call AIC_fnc_log;
            };

            // helicopter hovering over the PZ -> make it land (primary cargo only)
            if (!_isRider && { _isHeli } && { !([_veh] call AIC_fnc_isLanded) } && { (_vPos distance2D _pickupPos) < 300 || { _near } }) then {
                if ((_rec getOrDefault ["hoverTime", -1]) < 0) then { _rec set ["hoverTime", time]; };
                if ((time - (_rec get "hoverTime")) > 45 && { (time - (_rec getOrDefault ["landOrderTime", -1e6])) > 60 }) then {
                    if ([_veh, _tRec getOrDefault ["pickupLz", objNull], "GET IN"] call _fnc_landAt) then {
                        _rec set ["landOrderTime", time];
                        ["%1: %2 ordered to land at PZ for group %3", [_side, groupId _tGroup, groupId _grp]] call AIC_fnc_log;
                    } else {
                        // held for another helicopter on the LZ: not the PZ's fault
                        _rec set ["hoverTime", time];
                    };
                };
                // still airborne long after the landing order: the PZ is unusable, move to an alternate PZ
                if ((time - (_rec get "hoverTime")) > 165 && { [_cmd, _rec, _tRec, _tGroup, _veh, "pickup", _heliVehs, _transportRecs, _groupData] call AIC_fnc_transportRelocateLz }) then {
                    _rec set ["hoverTime", time];
                    _rec set ["landOrderTime", -1e6];
                    ["%1: %2 cannot land at PZ for group %3, alternate PZ moved to %4", [
                        _side, groupId _tGroup, groupId _grp, (_rec get "pickupPos") apply { round _x }
                    ]] call AIC_fnc_log;
                };
            } else {
                _rec set ["hoverTime", -1];
            };

            private _fallback = _rec getOrDefault ["getInFallback", false];
            if (!_fallback) then {
                // (a vehicle still on its way is not stalled, however long the way:
                // the squad stays at the pickup and nobody is ordered in yet)
                private _nearFor = if (_nearPickupTime >= 0) then { time - _nearPickupTime } else { 0 };
                private _stalled = (_orderAge > _PICKUP_STALL && { _tStill > AIC_PICKUP_STILL })
                    || { _nearFor > 90 && { _tStill > 0 || { _nearFor > 180 } } };
                if (!_stalled) exitWith {};
                if (_near && { !_isHeli || { [_veh] call AIC_fnc_isLanded } }) then {
                    // (it stands short of the pickup: the squads are added to it now,
                    // TR UNLOAD would leave them aboard otherwise)
                    [_groupData, _tRec, _veh] call AIC_fnc_rideGetIn;
                    private _n = [_units, _veh] call _fnc_boardFallback;
                    _rec set ["getInFallback", true];
                    _rec set ["getInFallbackTime", time];
                    ["%1: pickup of group %2 by %3 stalled (%4 s) - fallback get-in for %5 units", [
                        _side, groupId _grp, groupId _tGroup, round _orderAge, _n
                    ]] call AIC_fnc_log;
                } else {
                    if (!_near && { (time - (_rec getOrDefault ["approachTime", -1e6])) > 60 }) then {
                        // bring cargo and vehicle together
                        [_leader, "doMove", _vPos] call AIC_fnc_do;
                        { if (_x isNotEqualTo _leader) then { [_x, "doFollow", _leader] call AIC_fnc_do; }; } forEach _units;
                        private _tLeader = leader _tGroup;
                        // a plane does not taxi across the fields to them (and riders do not steer the transport)
                        if (!_isRider && { !_isPlane } && { !isNull _tLeader } && { alive _tLeader }) then {
                            [_tGroup, false] call AIC_fnc_setMarch;
                            [_tLeader, "doMove", _lpos] call AIC_fnc_do;
                        };
                        _rec set ["approachTime", time];
                        ["%1: pickup of group %2 by %3 stalled %4 m apart, both sent towards each other", [
                            _side, groupId _grp, groupId _tGroup, round _dVeh
                        ]] call AIC_fnc_log;
                    };
                };
            } else {
                private _fbAge = time - (_rec getOrDefault ["getInFallbackTime", time]);
                if (_fbAge > ([180, AIC_PICKUP_LAST_MEN] select ((_aboard * 4) >= (count _units * 3)))) exitWith {
                    // (the split below takes men who are local: a squad on a headless client
                    // comes home first, the ride is not called off for one man)
                    if (!local _grp && { (_aboard * 2) >= count _units } && { _fbAge < 300 } && { !([_rec, 300] call AIC_fnc_callHome) }) exitWith {};
                    private _left = _units select { objectParent _x isNotEqualTo _veh };
                    if (local _grp && { (_aboard * 2) >= count _units } && { (_left findIf { !local _x }) < 0 }) then {
                        // most are aboard (and stragglers are local so joinSilent
                        // runs synchronously): go without them, they become a group
                        // of their own and get new orders
                        { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _left;
                        [_left, "orderGetIn", false] call AIC_fnc_do;
                        private _sGrp = createGroup [_side, true];
                        if (!isNull _sGrp) then { _left joinSilent _sGrp; };
                        if (isNull _sGrp || { ((units _sGrp) findIf { alive _x }) < 0 }) exitWith {
                            if (!isNull _sGrp) then { deleteGroup _sGrp; };
                            // no group can be made (group limit / empty): no split, the ride is called off
                            [_grp, _rec, _veh, "stragglers could not be split off", true] call _fnc_abortRide;
                        };
                        { _sGrp setVariable [_x, _grp getVariable [_x, false]]; } forEach ["AIC_noDynSim", "AIC_noCache", "AIC_keep", "AIC_noHC"];
                        // a record at once, so the stragglers follow their
                        // squad's order instead of idling home-less
                        private _sRec = [_sGrp, _cmd] call AIC_fnc_newGroupRecord;
                        _sRec set ["home", _rec getOrDefault ["home", ""]];
                        _sRec set ["rideAbortTime", time];
                        { if (_x in _rec) then { _sRec set [_x, _rec get _x]; }; } forEach ["morale", "leaderLost", "leaderLostTime", "brokenUntil", "brokenPos"];
                        // two teams of one squad now, each with its share of the numbers
                        // (as AIC_fnc_splitGroup; AIC_fnc_teamCycle puts them together again):
                        // those left behind are not dead
                        private _all = count _units;
                        private _initial = (_rec getOrDefault ["initialSize", _all]) max _all;
                        private _power = _rec getOrDefault ["power", 0];
                        private _team = _rec getOrDefault ["teamId", 0];
                        if (_team < 1 && { ([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true }) then {
                            _team = (_cmd getOrDefault ["teamCounter", 0]) + 1;
                            _cmd set ["teamCounter", _team];
                        };
                        {
                            _x params ["_r", "_size"];
                            _r set ["initialSize", (round (_initial * _size / _all)) max _size];
                            _r set ["power", _power * _size / _all];
                            _r set ["strength", _rec getOrDefault ["strength", 1]];
                            _r set ["teamId", _team];
                            _r set ["teamTime", time];
                            if (_team > 0) then { _r set ["rejoin", true]; };
                        } forEach [[_sRec, count _left], [_rec, _all - count _left]];
                        _groupData set [hashValue _sGrp, _sRec];
                        [_cmd, _sGrp] call AIC_fnc_attachGroupEHs;
                        _cmd set ["groups", (_cmd getOrDefault ["groups", []]) + [_sGrp]];
                        private _sFinal = _rec getOrDefault ["final", createHashMap];
                        if !(_sFinal isEqualType createHashMap) then { _sFinal = createHashMap; };
                        private _sTask = _sFinal getOrDefault ["task", "DEFEND"];
                        if (!(_sTask isEqualType "") || { _sTask in ["", "TRANSPORT", "TRANSPORTED", "IDLE"] }) then { _sTask = "DEFEND"; };
                        private _sPos = _sFinal getOrDefault ["pos", []];
                        if !([_sPos] call _fnc_validPos) then { _sPos = []; };
                        private _sObj = _sFinal getOrDefault ["objective", ""];
                        if !(_sObj isEqualType "") then { _sObj = ""; };
                        [_cmd, _sGrp, _sTask, _sPos, _sObj, true] call AIC_fnc_issueOrder;
                        ["%1: %2 leaves without %3 of group %4 (%5 aboard)", [
                            _side, groupId _tGroup, count _left, groupId _grp, _aboard
                        ]] call AIC_fnc_log;
                    } else {
                        [_grp, _rec, _veh, format ["only %1/%2 boarded", _aboard, count _units], true] call _fnc_abortRide;
                    };
                };
                // keep pushing stragglers in
                if (_near) then { [_units, _veh] call _fnc_boardFallback; };
            };
        };
        continue;
    };

    // ================================================== RIDE
    // men on their way down the ropes are in no vehicle, but not down yet
    // (also check _tRec so a promoted rider waits if the primary died mid-rope)
    private _cRopeBusy = (_rec getOrDefault ["ropeBusy", false]) isEqualTo true
        && { (time - (_rec getOrDefault ["ropeTime", time])) < (2 * AIC_ROPE_RUN_MAX + 30) };
    private _tRopeBusy = (_tRec getOrDefault ["ropeBusy", false]) isEqualTo true
        && { (time - (_tRec getOrDefault ["ropeTime", time])) < (2 * AIC_ROPE_RUN_MAX + 30) };
    if (_cRopeBusy || { _tRopeBusy }) then { continue };
    if (_inAnyVeh == 0) then {
        private _atDrop = (_lpos distance2D _dropPos) < 500 || { (_lpos distance2D _finalPos) < 500 };
        // a team waits for the rest of its squad; releasing "transport" sends the vehicle home
        if (_atDrop && { [_rec] call _fnc_teamRiding }) then {
            _rec set ["transportPhase", "RALLY"];
            _rec set ["phaseTime", time];
            _rec set ["transport", grpNull];
            ["%1: team %2 is down, waits for the rest of its squad", [_side, groupId _grp]] call AIC_fnc_log;
        } else {
            _finals pushBack [_grp, _rec, if (_atDrop) then { "dropped off" } else { "dismounted en route" }, false];
        };
        continue;
    };

    private _rideLimit = _rec getOrDefault ["rideLimit", AIC_RIDE_TIMEOUT];
    if !(_rideLimit isEqualType 0) then { _rideLimit = AIC_RIDE_TIMEOUT; };
    if (_phaseAge > (_rideLimit max AIC_RIDE_TIMEOUT)) then {
        _tRec set ["rideFailTime", time];
        [_grp, _rec, _veh, "ride timed out", false] call _fnc_abortRide;
        continue;
    };

    // a helicopter still on the ground long after everybody boarded (its
    // engine shut down on the pad after the last ride, a pilot that lost his
    // waypoint): started and pointed at the drop again, once a minute
    if (_isHeli && { !_isRider } && { _phaseAge > AIC_HELI_KICK_AFTER } && { [_veh] call AIC_fnc_isLanded } && { (_vPos distance2D _dropPos) > 500 }
        && { (time - (_rec getOrDefault ["kickTime", -1e6])) > 60 }) then {
        private _kicks = (_rec getOrDefault ["kickCount", 0]) + 1;
        _rec set ["kickTime", time];
        _rec set ["kickCount", _kicks];
        // one that cannot be got off the ground (no fuel, no engine): the squad walks
        if (_kicks > AIC_HELI_KICK_MAX) then {
            _tRec set ["rideFailTime", time];
            [_grp, _rec, _veh, format ["transport would not take off (%1 tries, fuel %2)", _kicks - 1, (fuel _veh) toFixed 2], false] call _fnc_abortRide;
            continue;
        };
        [_veh, "land", "NONE"] call AIC_fnc_do;
        [_veh, "engineOn", true] call AIC_fnc_do;
        // on from the LOAD (through the detour, if the ride has one)
        private _iNext = (_tRec getOrDefault ["wpLoad", -2]) + 1;
        if (_iNext > 0 && { _iNext < count (waypoints _tGroup) }) then {
            [_tGroup, "setCurrentWaypoint", [_tGroup, _iNext]] call AIC_fnc_do;
        };
        ["%1: %2 sits on the ground %3 s into the ride of group %4 (engine %5): started and sent on (%6)", [
            _side, groupId _tGroup, round _phaseAge, groupId _grp, isEngineOn _veh, _kicks
        ]] call AIC_fnc_log;
    };

    // a rider gets out where the ride lands (the first squad's loop lands it,
    // moves the LZ, calls the fast landing); if the first squad is no longer
    // riding, this rider takes over the landing / fallback checks below
    private _firstActiveR = false;
    if (_isRider) then {
        private _fgR = _tRec getOrDefault ["transport", grpNull];
        private _frR = if (_fgR isEqualType grpNull && { !isNull _fgR }) then { _groupData getOrDefault [hashValue _fgR, createHashMap] } else { createHashMap };
        _firstActiveR = _fgR isEqualType grpNull && { !isNull _fgR }
            && { ({ alive _x } count (units _fgR)) > 0 }
            && { (_frR getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
            && { (_frR getOrDefault ["transport", grpNull]) isEqualTo _tGroup };
    };
    if (_isRider && { _firstActiveR }) then {
        private _dDropR = _vPos distance2D _dropPos;
        private _wpsDoneR = (currentWaypoint _tGroup) >= (count waypoints _tGroup);
        private _canExitR = if (_isHeli) then { [_veh] call AIC_fnc_isLanded } else { (abs (speed _veh)) < 8 };
        if ((_dDropR < 300 || { _wpsDoneR }) && { _canExitR }) then {
            [_grp, _veh] call _fnc_getOut;
        };
        continue;
    };

    // a transport plane: the stick jumps over the drop zone
    if (_isPlane) then {
        private _dz = _vPos distance2D _dropPos;
        private _alt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { _vPos select 2 };
        if (_dz < AIC_PARA_DROP_RANGE && { _alt >= AIC_PARA_MIN_HEIGHT }) then {
            [_units select { (objectParent _x) isEqualTo _veh }, _veh] call AIC_fnc_paradrop;
            _rec set ["paraStarted", true];
            _rec set ["paraTime", time];
            ["%1: group %2 jumps from %3 (%4) over the drop zone %5", [
                _side, groupId _grp, groupId _tGroup, typeOf _veh, _dropPos apply { round _x }
            ]] call AIC_fnc_log;
        } else {
            // flew past the drop zone (too low, too wide a turn): fly the run again
            private _iDz = _tRec getOrDefault ["wpUnload", -1];
            if (_iDz isEqualType 0 && { _iDz >= 0 } && { (currentWaypoint _tGroup) > _iDz } && { _dz >= AIC_PARA_DROP_RANGE }) then {
                [_tGroup, "setCurrentWaypoint", [_tGroup, (_iDz - 1) max 0]] call AIC_fnc_do;
                ["%1: %2 missed the drop zone of group %3, flies the run again", [_side, groupId _tGroup, groupId _grp]] call AIC_fnc_log;
            };
        };
        continue;
    };

    private _nearR = if (_isHeli) then { 250 } else { 200 };
    private _dDrop = _vPos distance2D _dropPos;
    private _stopped = (abs (speed _veh)) < 3;
    private _wpsDone = (currentWaypoint _tGroup) >= (count waypoints _tGroup);

    // hot LZ while the helicopter is on its way: divert to a cold alternate LZ
    // short of the threat (a rope point: no roping near the enemy, fast landing instead)
    private _isRope = (_rec getOrDefault ["insert", "LAND"]) isEqualTo "ROPE";
    if (_isHeli && { _dDrop > 600 } && { !(_rec getOrDefault ["hotLzMoved", false]) }) then {
        private _hot = [_cmd, _dropPos, [AIC_HOT_LZ_RADIUS, AIC_ROPE_SAFE_RADIUS] select _isRope] call AIC_fnc_nearestThreat;
        if (_hot isNotEqualTo []) then {
            private _c = _hot getPos [AIC_LZ_OFFSET_HELI, _hot getDir _vPos];
            if (_isRope) then {
                private _iU = _tRec getOrDefault ["wpUnload", -1];
                private _wpOk = _iU isEqualType 0 && { _iU >= 0 } && { _iU < count (waypoints _tGroup) };
                if ([_cmd, _rec, _tRec, _tGroup, _veh, "drop", _heliVehs, _transportRecs, _groupData, _c, "hotLzMoved"] call AIC_fnc_transportRelocateLz) then {
                    // cold ground short of the threat: a fast landing at the alternate LZ
                    _rec set ["insert", "HOT"];
                    _isRope = false;
                    [_veh, "flyInHeight", [[_veh] call AIC_fnc_flightLevel, false]] call AIC_fnc_do;
                    if (_wpOk) then {
                        [_tGroup, _iU] setWaypointType "TR UNLOAD";
                        [_tGroup, _iU] setWaypointCompletionRadius 30;
                    };
                    ["%1: rope spot of group %2 is a hot LZ, %3 lands fast at alternate LZ %4", [
                        _side, groupId _grp, groupId _tGroup, (_rec get "dropPos") apply { round _x }
                    ]] call AIC_fnc_log;
                } else {
                    if ([_cmd, _rec, _tRec, _tGroup, _veh, "hotRope", _heliVehs, _transportRecs, _groupData, _c, "hotLzMoved"] call AIC_fnc_transportRelocateLz) then {
                        ["%1: rope spot of group %2 is a hot LZ, %3 ropes in at alternate LZ %4", [
                            _side, groupId _grp, groupId _tGroup, (_rec get "dropPos") apply { round _x }
                        ]] call AIC_fnc_log;
                    };
                };
            } else { if ([_cmd, _rec, _tRec, _tGroup, _veh, "drop", _heliVehs, _transportRecs, _groupData, _c, "hotLzMoved"] call AIC_fnc_transportRelocateLz) then {
                ["%1: LZ of group %2 is a hot LZ, %3 lands at alternate LZ %4", [
                    _side, groupId _grp, groupId _tGroup, (_rec get "dropPos") apply { round _x }
                ]] call AIC_fnc_log;
            }; };
        };
    };

    if (_dDrop < _nearR) then {
        if ((_rec getOrDefault ["nearDropTime", -1]) < 0) then { _rec set ["nearDropTime", time]; };
        private _nearAge = time - (_rec get "nearDropTime");
        // a rope insertion hovers, it does not land (AIC_fnc_heliInsert); should
        // its watcher be gone, the normal landing after a while
        if (_isHeli && { _isRope }) then {
            if (_nearAge > (AIC_ROPE_TIMEOUT + 60)) then {
                _rec set ["insert", "LAND"];
                _rec set ["nearDropTime", -1];
                private _iU = _tRec getOrDefault ["wpUnload", -1];
                if (_iU isEqualType 0 && { _iU >= 0 } && { _iU < count (waypoints _tGroup) }) then { [_tGroup, _iU] setWaypointType "TR UNLOAD"; };
                [_veh, "flyInHeight", [[_veh] call AIC_fnc_flightLevel, false]] call AIC_fnc_do;
                ["%1: rope insertion of group %2 by %3 never started, it lands instead", [_side, groupId _grp, groupId _tGroup]] call AIC_fnc_log;
            };
            continue;
        };
        if (_isHeli) then {
            if ([_veh] call AIC_fnc_isLanded) then {
                [_grp, _veh] call _fnc_getOut;
            } else {
                if (_nearAge > 20 && { (time - (_rec getOrDefault ["landOrderTime", -1e6])) > 45 }) then {
                    if ([_veh, _tRec getOrDefault ["lz", objNull], "GET OUT"] call _fnc_landAt) then {
                        _rec set ["landOrderTime", time];
                        ["%1: %2 ordered to land at the LZ for group %3", [_side, groupId _tGroup, groupId _grp]] call AIC_fnc_log;
                    } else {
                        // held for another helicopter on the LZ: not the LZ's fault
                        _rec set ["nearDropTime", time];
                    };
                };
                // hovering on and on over a drop it cannot land at: they jump, high enough
                private _vAlt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { _vPos select 2 };
                if (_nearAge > AIC_HELI_UNLOAD_MAX && { _vAlt >= AIC_PARA_MIN_HEIGHT * 0.5 }) then {
                    private _dropUnits = (units _grp) select { alive _x && { (objectParent _x) isEqualTo _veh } };
                    private _droppedRecs = [_rec];
                    {
                        if (_x isEqualType grpNull && { !isNull _x } && { _x isNotEqualTo _grp }) then {
                            private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
                            if ((_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGroup }) then {
                                private _ru = (units _x) select { alive _x && { (objectParent _x) isEqualTo _veh } };
                                if (_ru isNotEqualTo []) then {
                                    _dropUnits append _ru;
                                    _droppedRecs pushBack _rr;
                                };
                            };
                        };
                    } forEach (_tRec getOrDefault ["riders", []]);
                    [_dropUnits, _veh] call AIC_fnc_paradrop;
                    {
                        _x set ["paraStarted", true];
                        _x set ["paraTime", time];
                        _x set ["nearDropTime", time];
                    } forEach _droppedRecs;
                    ["%1: %2 cannot land at the LZ, group %3 (%4 squad(s)) jumps", [_side, groupId _tGroup, groupId _grp, count _droppedRecs]] call AIC_fnc_log;
                } else {
                    // still airborne long after the landing order: the LZ is unusable, move to an alternate LZ
                    if (_nearAge > 120 && { [_cmd, _rec, _tRec, _tGroup, _veh, "drop", _heliVehs, _transportRecs, _groupData] call AIC_fnc_transportRelocateLz }) then {
                        _rec set ["nearDropTime", -1];
                        _rec set ["landOrderTime", -1e6];
                        ["%1: %2 cannot land at the LZ for group %3, alternate LZ moved to %4", [
                            _side, groupId _tGroup, groupId _grp, (_rec get "dropPos") apply { round _x }
                        ]] call AIC_fnc_log;
                    } else {
                        // no LZ here works and it is too low to jump: home with
                        // everybody aboard, for the next plan
                        if (_nearAge > AIC_LZ_HOME && { _vAlt < AIC_PARA_MIN_HEIGHT * 0.5 }) then {
                            // (home once: if that does not work either, the ride is given up, which has an end)
                            if ((_rec getOrDefault ["homeTried", false]) isEqualTo true) exitWith {
                                [_grp, _rec, _veh, "can land nowhere, not at home either", false] call _fnc_abortRide;
                            };
                            private _home = _tRec getOrDefault ["pickupPos", []];
                            if (!([_home] call _fnc_validPos) || { ([_cmd, _home, AIC_HOT_LZ_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo [] }) then { _home = _vPos; };
                            private _baseId = [_cmd, _home] call AIC_fnc_nearestBase;
                            private _basePos = ([_cmd, _baseId] call AIC_fnc_getObjective) getOrDefault ["pos", _cmd getOrDefault ["hq", _home]];
                            if (_home isEqualTo _vPos) then { _home = _basePos; };
                            if ([_cmd, _rec, _tRec, _tGroup, _veh, "home", _heliVehs, _transportRecs, _groupData, _home] call AIC_fnc_transportRelocateLz) then {
                                private _aboard = [_rec];
                                {
                                    private _rr = if (_x isEqualType grpNull && { !isNull _x } && { _x isNotEqualTo _grp }) then { _groupData getOrDefault [hashValue _x, createHashMap] } else { createHashMap };
                                    if ((_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _tGroup }) then { _aboard pushBack _rr; };
                                } forEach (_tRec getOrDefault ["riders", []]);
                                {
                                    _x set ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", +_basePos], ["objective", _baseId]]];
                                    _x set ["phaseTime", time];
                                    _x set ["homeTried", true];
                                    _x set ["rideAbortTime", time];
                                    _x set ["nearDropTime", -1];
                                    _x set ["landOrderTime", -1e6];
                                } forEach _aboard;
                                ["%1: %2 can land at no LZ for group %3, brings %4 squad(s) home to %5", [
                                    _side, groupId _tGroup, groupId _grp, count _aboard, (_rec get "dropPos") apply { round _x }
                                ]] call AIC_fnc_log;
                            };
                        };
                    };
                };
            };
        } else {
            // (one creeping on at walking pace near its drop lets them out too)
            if ((_stopped && { _nearAge > 10 }) || { _nearAge > 60 && { (abs (speed _veh)) < 8 } }) then { [_grp, _veh] call _fnc_getOut; };
        };
        continue;
    };
    _rec set ["nearDropTime", -1];

    // TR UNLOAD finished somewhere else and the vehicle sits on the ground
    if (_wpsDone && { _stopped } && { !_isHeli || { [_veh] call AIC_fnc_isLanded } }) then {
        [_grp, _veh] call _fnc_getOut;
        continue;
    };
    if (_wpsDone && { _isHeli } && { !_isRope } && { !([_veh] call AIC_fnc_isLanded) }
        && { (time - (_rec getOrDefault ["landOrderTime", -1e6])) > 45 }) then {
        if ([_veh, _tRec getOrDefault ["lz", objNull], "GET OUT"] call _fnc_landAt) then { _rec set ["landOrderTime", time]; };
        continue;
    };

    // ride stuck away from the drop -> get out and walk
    if (_tStill > AIC_STUCK_TIMEOUT && { _stopped }) then {
        _tRec set ["rideFailTime", time];
        [_grp, _rec, _veh, format ["transport stuck %1 m from drop", round _dDrop], false] call _fnc_abortRide;
    };
} forEach _cargoRecs;

// final orders (outside the iteration: issueOrder may create / change records)
{
    _x params ["_grp", "_rec", "_reason", "_abort"];
    if (isNull _grp || { ({ alive _x } count units _grp) == 0 }) then { continue };

    private _final = _rec getOrDefault ["final", createHashMap];
    if !(_final isEqualType createHashMap) then { _final = createHashMap; };
    private _fTask = _final getOrDefault ["task", "DEFEND"];
    if (!(_fTask isEqualType "") || { _fTask in ["", "TRANSPORT", "TRANSPORTED", "IDLE"] }) then { _fTask = "DEFEND"; };
    private _fPos = _final getOrDefault ["pos", _rec getOrDefault ["taskPos", []]];
    if !([_fPos] call _fnc_validPos) then { _fPos = []; };
    private _fObj = _final getOrDefault ["objective", _rec getOrDefault ["objective", ""]];
    if !(_fObj isEqualType "") then { _fObj = ""; };
    private _tGroup = _rec getOrDefault ["transport", grpNull];
    private _fVeh = _rec getOrDefault ["transportVeh", objNull];
    if (!(_fVeh isEqualType objNull) || { isNull _fVeh }) then {
        private _ftRec = if (_tGroup isEqualType grpNull && { !isNull _tGroup }) then { _groupData getOrDefault [hashValue _tGroup, createHashMap] } else { createHashMap };
        _fVeh = _ftRec getOrDefault ["transportVeh", objNull];
    };
    [_fVeh, _grp] call _fnc_pruneLoadCargo;

    // helipads: the transport cleans its own up when it heads home; if it is
    // gone (or the ride was aborted) remove them here as well
    if (_abort) then {
        [_rec] call AIC_fnc_deleteHelipads;
        // (the men still on foot keep their order to get in otherwise, and climb
        // into the vehicle whenever it stands near them again)
        private _onFoot = (units _grp) select { alive _x && { isNull objectParent _x } };
        { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach _onFoot;
        if (_onFoot isNotEqualTo []) then { [_onFoot, "orderGetIn", false] call AIC_fnc_do; };
        // AIC_fnc_issueOrder will not start another ride for this group
        // for a while (no abort / re-ride loops with a failing vehicle)
        _rec set ["rideAbortTime", time];
        _rec deleteAt "airAssault";
    };

    // issueOrder (forced) sees the TRANSPORTED record, never diverts it to a
    // new ride, and clears "transport" / "final"
    private _ok = [_cmd, _grp, _fTask, _fPos, _fObj, true] call AIC_fnc_issueOrder;
    _rec set ["transport", grpNull];
    _rec set ["final", createHashMap];
    _rec set ["transportPhase", ""];
    _changes = _changes + 1;

    ["%1: group %2 %3 (transport %4) -> %5 obj '%6'%7", [
        _side, groupId _grp, _reason, if (isNull _tGroup) then { "-" } else { groupId _tGroup },
        _fTask, _fObj, if (_ok) then { "" } else { " (order failed)" }
    ]] call AIC_fnc_log;
} forEach _finals;

{ [_x] call _fnc_promoteRider; } forEach _transportRecs;

// =====================================================================
// Transport groups (delegated to AIC_fnc_transportReturn)
// =====================================================================
_changes = _changes + ([_cmd, _groupData, _transportRecs, _side] call AIC_fnc_transportReturn);

_changes
