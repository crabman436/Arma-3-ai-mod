/*
    Function: AIC_fnc_transportReturn

    Description:
        Handles finished transport groups after cargo is out (server only; I02
        extraction from AIC_fnc_transportCycle): ejects or paradrops any cargo
        stragglers still aboard, sends transport planes to land at the nearest
        held airfield (task RTB, "airfield"), keeps armed ground transports
        with their delivered squad, and returns unarmed/helicopter transports
        home (helicopters route around known threats and AA envelopes via
        AIC_fnc_flightPath).

    Parameters:
        0: HASHMAP - commander
        1: HASHMAP - commander groupData
        2: ARRAY   - active transport group records
        3: SIDE    - commander side

    Returns:
        NUMBER - number of transport groups transitioned

    Example:
        _changes = _changes + ([_cmd, _groupData, _transportRecs, _side] call AIC_fnc_transportReturn);
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_groupData", createHashMap, [createHashMap]],
    ["_transportRecs", [], [[]]],
    ["_side", sideUnknown, [sideUnknown]]
];

if (!isServer || { count _cmd == 0 } || { _transportRecs isEqualTo [] }) exitWith { 0 };

private _changes = 0;

private _fnc_validPos = {
    params [["_p", []]];
    _p isEqualType [] && { count _p >= 2 } && { (_p select 0) isEqualType 0 }
};

private _fnc_objPos = {
    params ["_id"];
    if (!(_id isEqualType "") || { _id isEqualTo "" }) exitWith { [] };
    private _p = ([_cmd, _id] call AIC_fnc_getObjective) getOrDefault ["pos", []];
    if ([_p] call _fnc_validPos) then { _p } else { [] }
};

// a transport plane goes home to land at the nearest held airfield (via
// AIC_fnc_landAtAirfield: VTOL on an invisible pad along the runway saved in
// "pickupLz", any other plane on the runway); returns the airfield [id, pos]
private _fnc_planeHome = {
    params ["_veh", "_tRec"];
    private _af = [_cmd, getPosATL _veh] call AIC_fnc_heldAirfield;
    if (_af isEqualTo []) exitWith { [] };
    _af params ["_fId"];
    // the run's jump height would keep it up
    [_veh, "flyInHeight", 100] call AIC_fnc_do;
    [_veh, _fId, _tRec, "LAND"] call AIC_fnc_landAtAirfield;
    _af
};

{
    private _rec = _x;
    // may have changed in cargo loop
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT") then { continue };
    private _grp = _rec getOrDefault ["group", grpNull];
    if (!(_grp isEqualType grpNull) || { isNull _grp }) then { continue };
    if (({ alive _x } count units _grp) == 0) then {
        [_rec] call AIC_fnc_deleteHelipads;
        continue;
    };

    private _cargo = _rec getOrDefault ["transport", grpNull];
    if !(_cargo isEqualType grpNull) then { _cargo = grpNull; };
    private _cargoUnits = if (isNull _cargo) then { [] } else { (units _cargo) select { alive _x } };
    private _cRec = if (isNull _cargo) then { createHashMap } else { _groupData getOrDefault [hashValue _cargo, createHashMap] };
    private _paired = _cargoUnits isNotEqualTo []
        && { (_cRec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" }
        && { (_cRec getOrDefault ["transport", grpNull]) isEqualTo _grp };
    // riders (AIC_fnc_joinRide) still on the ride keep the vehicle busy too
    private _riders = (_rec getOrDefault ["riders", []]) select { _x isEqualType grpNull && { !isNull _x } };
    {
        private _rr = _groupData getOrDefault [hashValue _x, createHashMap];
        if ((_rr getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_rr getOrDefault ["transport", grpNull]) isEqualTo _grp }
            && { ((units _x) findIf { alive _x }) >= 0 }) then { _paired = true; };
        _cargoUnits append ((units _x) select { alive _x });
    } forEach _riders;
    if (_paired) then { continue };

    // cargo is out or dead: anybody of it still inside?
    private _veh = _rec getOrDefault ["transportVeh", objNull];
    if !(_veh isEqualType objNull) then { _veh = objNull; };
    private _inside = if (isNull _veh) then { [] } else { _cargoUnits select { objectParent _x isEqualTo _veh } };
    if (_inside isNotEqualTo [] && { alive _veh }) then {
        private _vAlt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 };
        // still in a plane in the air: they jump; too low, they ride it down
        // to the nearest held airfield and get out there
        if (_veh isKindOf "Plane" && { !isTouchingGround _veh }) then {
            if (_vAlt >= AIC_PARA_MIN_HEIGHT) then {
                [_inside, _veh] call AIC_fnc_paradrop;
            } else {
                if !((_rec getOrDefault ["paraLanding", false]) isEqualTo true) then {
                    if (([_veh, _rec] call _fnc_planeHome) isNotEqualTo []) then {
                        _rec set ["paraLanding", true];
                    } else {
                        // nowhere to land: up to jump height, they jump next time
                        [_veh, "flyInHeight", AIC_PARA_HEIGHT] call AIC_fnc_do;
                    };
                };
            };
            continue;
        };
        _rec set ["paraLanding", false];
        private _outTime = _rec getOrDefault ["cargoOutTime", -1];
        if (_outTime < 0) then {
            _rec set ["cargoOutTime", time];
            if (!isNull _cargo) then { [_cargo, _veh, true, true] call AIC_fnc_dismountCarrier; };
            { [_x, _veh, true, true] call AIC_fnc_dismountCarrier; } forEach _riders;
            continue;
        };
        // a flying helicopter is waited for: moveOut would drop them to their death
        if ((time - _outTime) <= 60 || { _veh isKindOf "Air" && { !([_veh] call AIC_fnc_isLanded) } }) then {
            // one that hovers on and never sets down: they jump, high enough
            if (_veh isKindOf "Air" && { (time - _outTime) > AIC_HELI_UNLOAD_MAX } && { _vAlt >= AIC_PARA_MIN_HEIGHT * 0.5 }) then {
                [_inside, _veh] call AIC_fnc_paradrop;
                _rec set ["cargoOutTime", time];
            } else {
                // (hovering low for long: out once it is a few metres up)
                if (_veh isKindOf "Air" && { (time - _outTime) > (2 * AIC_HELI_UNLOAD_MAX) } && { _vAlt < 4 }) then {
                    { [_x, "moveOut"] call AIC_fnc_do; } forEach _inside;
                };
                if (!isNull _cargo) then { [_cargo, _veh, true, true] call AIC_fnc_dismountCarrier; };
                { [_x, _veh, true, true] call AIC_fnc_dismountCarrier; } forEach _riders;
            };
            continue;
        };
        // (never out of a ground vehicle still rolling: it is told to stop)
        if (!(_veh isKindOf "Air") && { (abs (speed _veh)) > 5 }) then {
            [driver _veh, "doStop"] call AIC_fnc_do;
            continue;
        } else {
            { [_x, "moveOut"] call AIC_fnc_do; } forEach _inside;
        };
    };
    _rec set ["riders", []];
    if (!isNull _veh && { (_veh getVariable ["AIC_loadCargo", []]) isNotEqualTo [] }) then {
        _veh setVariable ["AIC_loadCargo", nil, true];
    };

    // a transport plane lands at the nearest airfield the side holds;
    // AIC_fnc_rearmCycle turns it around there and sets it IDLE
    if (!isNull _veh && { alive _veh } && { canMove _veh } && { _veh isKindOf "Plane" }) then {
        private _afList = [_cmd, getPosATL _veh] call AIC_fnc_heldAirfield;
        // no held airfield: (leaves this block only) the plane goes home the
        // way every other transport does, below
        if (_afList isEqualTo []) exitWith {};
        _afList params ["_fId", "_fPos"];
        private _alreadyDown = isTouchingGround _veh && { (abs (speed _veh)) < 2 }
            && { (_veh distance2D _fPos) < AIC_AIRFIELD_TURNAROUND_RANGE };
        if (_alreadyDown && { (fuel _veh) >= AIC_PLANE_RTB_FUEL } && { (damage _veh) <= 0.3 }) exitWith {
            [_rec] call AIC_fnc_clearRideFields;
            [_rec] call AIC_fnc_deleteHelipads;
            [_grp] call AIC_fnc_clearWaypoints;
            [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
            [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
            [_rec, true] call AIC_fnc_setIdle;
            _changes = _changes + 1;
            ["%1: transport plane %2 done (cargo %3), already parked at airfield %4", [
                _side, groupId _grp, if (isNull _cargo) then { "-" } else { groupId _cargo }, _fId
            ]] call AIC_fnc_log;
        };
        [_rec] call AIC_fnc_clearRideFields;
        [_rec] call AIC_fnc_deleteHelipads;
        [_grp] call AIC_fnc_clearWaypoints;
        if (!_alreadyDown) then {
            [_grp, "setBehaviour", "CARELESS"] call AIC_fnc_do;
            [_grp, "setCombatMode", "BLUE"] call AIC_fnc_do;
            [_veh, "flyInHeight", 100] call AIC_fnc_do;
            [_veh, _fId, _rec, "LAND"] call AIC_fnc_landAtAirfield;
        };
        _rec set ["task", "RTB"];
        _rec set ["taskPos", +_fPos];
        _rec set ["taskTime", time];
        _rec set ["objective", ""];
        _rec set ["airfield", _fId];
        _rec set ["turnaround", [-1, time] select _alreadyDown];
        _rec set ["transport", grpNull];
        _rec set ["cargoOutTime", -1];
        _rec set ["paraLanding", false];
        private _pLdr = [_grp] call AIC_fnc_groupLeader;
        _rec set ["lastPos", if (!isNull _pLdr && { alive _pLdr }) then { getPosATL _pLdr } else { getPosATL _veh }];
        _rec set ["lastMoveTime", time];
        _changes = _changes + 1;
        ["%1: transport plane %2 done (cargo %3), %4 airfield %5", [
            _side, groupId _grp, if (isNull _cargo) then { "-" } else { groupId _cargo },
            ["lands at", "turns around at"] select _alreadyDown, _fId
        ]] call AIC_fnc_log;
    };
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT") then { continue };

    // home: own garrison objective, else BASE_HQ, else commander hq.
    // Transport-only crews and helicopters wait at the nearest base
    private _tLeader = [_grp] call AIC_fnc_groupLeader;
    private _tPos = if (!isNull _tLeader) then { getPosATL _tLeader } else { [0, 0, 0] };
    private _homeId = _rec getOrDefault ["home", ""];
    if ((_rec getOrDefault ["transportOnly", false]) isEqualTo true || { (_rec getOrDefault ["type", ""]) isEqualTo "HELI" }) then {
        private _base = [_cmd, _tPos] call AIC_fnc_nearestBase;
        if (_base isNotEqualTo "") then { _homeId = _base; };
        // (or at its place near the front: AIC_fnc_frontTrucks)
        if ("frontHome" in _rec) then { _homeId = _rec get "frontHome"; };
    };
    // a home the side no longer holds is no home (the HQ follows the bases)
    if (((([_cmd, _homeId] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown])) isNotEqualTo _side) then { _homeId = ""; };
    private _homePos = [_homeId] call _fnc_objPos;
    if (_homePos isEqualTo []) then {
        private _hq = _cmd getOrDefault ["hq", []];
        _homePos = if ([_hq] call _fnc_validPos) then { _hq } else { _tPos };
    };

    // a helicopter goes to its place in the base's helicopter park
    if ((_rec getOrDefault ["type", ""]) isEqualTo "HELI") then {
        private _slot = [_cmd, _grp, [_cmd, _homeId] call AIC_fnc_getObjective, true] call AIC_fnc_parkSlot;
        if (_slot isNotEqualTo []) then { _homePos = _slot; };
    };

    [_rec] call AIC_fnc_deleteHelipads;
    if (!isNull _veh && { alive _veh } && { _veh isKindOf "Air" }) then { [_veh, "land", "NONE"] call AIC_fnc_do; };

    // issueOrder (forced) dispatches RTB through AIC_fnc_orderRetreat and
    // clears "transport". A wrecked / immobile vehicle never gets home, so
    // its crew is released as IDLE instead and the garrison system takes it.
    private _immobile = isNull _veh || { !alive _veh } || { !canMove _veh };
    // a fighting vehicle stays with the squad it carried into a fight or to
    // a place to hold (its guns are part of the defence); only crews without
    // weapons leave (the cargo may still be waiting for its
    // other teams, then its final order counts)
    private _cFinal = _cRec getOrDefault ["final", createHashMap];
    private _cOrder = if ((_cRec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") then {
        [_cFinal getOrDefault ["task", ""], _cFinal getOrDefault ["pos", []], _cFinal getOrDefault ["objective", ""]]
    } else {
        [_cRec getOrDefault ["task", ""], _cRec getOrDefault ["taskPos", []], _cRec getOrDefault ["objective", ""]]
    };
    private _follow = !_immobile
        && { (_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"] }
        && { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }
        && { _cargoUnits isNotEqualTo [] }
        && { (_cOrder select 0) in ["ATTACK", "REINFORCE", "DEFEND"] }
        && { [_cOrder select 1] call _fnc_validPos };
    // into a place without an assault (a walk-in, AIC_fnc_assaultFor) it goes
    // behind its squad (AIC_fnc_followWatch), not minutes ahead of it; with the
    // squad somewhere else (the ride was called off or ended on the way) it
    // does not go there on its own
    private _behind = _follow && { (_cOrder select 0) isEqualTo "ATTACK" }
        && { ([_cmd, "tanksWithInfantry"] call AIC_fnc_getSetting) isEqualTo true }
        && { !((_cOrder select 2) in (_cmd getOrDefault ["assaults", createHashMap])) };
    if (_behind && { ((leader _cargo) distance2D _veh) > AIC_FOLLOW_RIDE }) then { _follow = false; _behind = false; };
    private _ok = call {
        if (_immobile) exitWith { false };
        if (_follow) exitWith {
            [_cmd, _grp, _cOrder select 0, +(_cOrder select 1), _cOrder select 2, true] call AIC_fnc_issueOrder
        };
        [_cmd, _grp, "RTB", +_homePos, "", true] call AIC_fnc_issueOrder
    };
    if (!_ok) then {
        [_rec] call AIC_fnc_setIdle;
    } else {
        _rec set ["transport", grpNull];
        // (the trucks of an attack go back together)
        if (!_follow && { !(_veh isKindOf "Air") }) then { [_cmd, _grp, _homePos] call AIC_fnc_joinColumn; };
        if (_behind && { (_rec getOrDefault ["task", ""]) isEqualTo "ATTACK" } && { !((_rec getOrDefault ["staged", false]) isEqualTo true) }
            && { !((_rec getOrDefault ["overwatch", false]) isEqualTo true) }
            && { ({ alive _x && { isNull objectParent _x } } count (units _cargo)) >= AIC_FOLLOW_MEN }) then {
            private _at = getPosATL _veh;
            _rec set ["overwatch", true];
            _rec set ["overwatchPos", [_at select 0, _at select 1, 0]];
            _grp setVariable ["AIC_follow", [_cargo, +(_cOrder select 1), _rec, true]];
            if !(_grp getVariable ["AIC_followWatch", false]) then {
                _grp setVariable ["AIC_followWatch", true];
                [_grp] spawn AIC_fnc_followWatch;
            };
        };
        // route returning helicopters around known threats and AA envelopes
        if (!_follow && { (_rec getOrDefault ["type", ""]) isEqualTo "HELI" } && { !isNull _veh } && { alive _veh }) then {
            private _via = [_cmd, getPosATL _veh, _homePos, false, ([_cmd, "safeFlights"] call AIC_fnc_getSetting) isEqualTo true] call AIC_fnc_flightPath;
            if (_via isNotEqualTo []) then {
                [_grp] call AIC_fnc_clearWaypoints;
                [_grp, "setBehaviourStrong", "CARELESS"] call AIC_fnc_do;
                [_grp, "setCombatMode", "GREEN"] call AIC_fnc_do;
                [_grp, "setSpeedMode", "FULL"] call AIC_fnc_do;
                private _wpVia = _grp addWaypoint [_via, 0];
                _wpVia setWaypointType "MOVE";
                _wpVia setWaypointBehaviour "CARELESS";
                _wpVia setWaypointCombatMode "GREEN";
                _wpVia setWaypointSpeed "FULL";
                _wpVia setWaypointCompletionRadius 200;
                private _wpHome = _grp addWaypoint [_homePos, 0];
                _wpHome setWaypointType "MOVE";
                _wpHome setWaypointBehaviour "CARELESS";
                _wpHome setWaypointCombatMode "GREEN";
                _wpHome setWaypointSpeed "FULL";
                _wpHome setWaypointCompletionRadius 60;
                _wpHome setWaypointStatements [
                    "true",
                    "if (local this) then { (group this) setBehaviourStrong 'AWARE'; (group this) setCombatMode 'YELLOW'; (group this) setSpeedMode 'NORMAL'; };"
                ];
                private _wpHold = _grp addWaypoint [_homePos, 0];
                _wpHold setWaypointType "HOLD";
                _wpHold setWaypointBehaviour "AWARE";
                _wpHold setWaypointCombatMode "YELLOW";
                _wpHold setWaypointCompletionRadius 40;
                [_grp, "setCurrentWaypoint", _wpVia] call AIC_fnc_do;
                ["%1: %2 RTB detours around threats via %3", [_side, groupId _grp, _via apply { round _x }]] call AIC_fnc_log;
            };
        };
    };
    _changes = _changes + 1;

    ["%1: transport %2 done (cargo %3), %4 %5", [
        _side, groupId _grp, if (isNull _cargo) then { "-" } else { groupId _cargo },
        call {
            if (!_ok) exitWith { "released IDLE (vehicle immobile or order failed)" };
            if (_follow) exitWith { "stays with its squad" };
            "returning home"
        },
        _homePos apply { round _x }
    ]] call AIC_fnc_log;
} forEach _transportRecs;

_changes
