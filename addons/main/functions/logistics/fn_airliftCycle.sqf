/*
    Function: AIC_fnc_airliftCycle

    Description:
        Flies the commander's airlifts (AIC_fnc_airliftFor), commander
        cycle step after AIC_fnc_transportCycle. Per lift:
          - LOAD: the squads walk to the plane and get in. It takes off once
            every squad is aboard, or after AIC_AIRLIFT_LOAD_MAX s with the
            squads that are (the others are let go and get their order on
            foot). Nobody aboard by then: the lift is called off.
          - FLY: CARELESS / BLUE at AIC_AIRLIFT_HEIGHT to the destination
            airfield; once in the air it is told to land there
            (assignToAirport + landAt; a VTOL on an invisible pad at the
            airfield, "pad"). The destination lost on the way: the nearest
            airfield the side holds to the squads' destination instead,
            else the squads jump over their destination (AIC_fnc_paradrop,
            phase JUMP). Down within AIC_AIRFIELD_TURNAROUND_RANGE of the
            airfield and standing: UNLOAD.
          - UNLOAD: everybody out (moveOut after AIC_AIRLIFT_UNLOAD_WAIT s);
            then each squad gets its order (AIC_fnc_issueOrder, forced) and
            the plane task "RTB" at that airfield ("airfield", "turnaround"
            -1), so AIC_fnc_rearmCycle turns it around there and it is free
            again.
          - JUMP: once every jumper is out and down, the squads get their
            orders; the plane lands at the nearest held airfield.
        A plane lost or unable to move on the ground calls the lift off: the
        squads aboard get out and every squad is released with its final
        order re-issued via AIC_fnc_issueOrder (or IDLE if none). A squad
        whose record no longer belongs to the lift (another order came)
        leaves it. Server only.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - lifts that changed phase

    Example:
        [_cmd] call AIC_fnc_airliftCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
private _lifts = _cmd getOrDefault ["airlifts", createHashMap];
if (count _lifts == 0) exitWith { 0 };
private _gd = _cmd getOrDefault ["groupData", createHashMap];
private _side = _cmd getOrDefault ["side", sideUnknown];
private _changes = 0;

private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
// a squad's men still in the plane
private _fnc_inside = { params ["_g", "_veh"]; (units _g) select { alive _x && { (objectParent _x) isEqualTo _veh } } };
// a squad off the lift: out of the plane if it stands, and IDLE or on with its order
private _fnc_release = {
    params ["_g", "_veh", "_withOrder"];
    private _r = _g call _fnc_rec;
    if (count _r == 0) exitWith {};
    { [_x, "unassignVehicle"] call AIC_fnc_do; } forEach (units _g);
    [(units _g) select { alive _x }, "orderGetIn", false] call AIC_fnc_do;
    if (!isNull _veh && { isTouchingGround _veh }) then { { [_x, "doGetOut"] call AIC_fnc_do; } forEach ([_g, _veh] call _fnc_inside); };
    private _final = _r getOrDefault ["final", createHashMap];
    _r deleteAt "airlift";
    _r set ["transport", grpNull];
    [_r] call AIC_fnc_setIdle;
    if (_withOrder && { _final isEqualType createHashMap } && { (_final getOrDefault ["task", ""]) isNotEqualTo "" }) then {
        [_cmd, _g, _final get "task", _final getOrDefault ["pos", getPosATL (leader _g)], _final getOrDefault ["objective", ""], true] call AIC_fnc_issueOrder;
    };
};
// the plane off the lift: RTB at an airfield (turnaround there), or IDLE
private _fnc_freePlane = {
    params ["_lift", ["_field", []], ["_keepPad", false]];
    private _g = _lift get "plane";
    private _r = _g call _fnc_rec;
    private _pad = _lift getOrDefault ["pad", objNull];
    // (still to land on it: the record keeps it, AIC_fnc_rearmCycle's
    // turnaround deletes it; else it goes now)
    if (!isNull _pad) then {
        if (_keepPad && { _field isNotEqualTo [] } && { count _r > 0 }) then {
            private _oldPad = _r getOrDefault ["pickupLz", objNull];
            if (_oldPad isEqualType objNull && { !isNull _oldPad } && { _oldPad isNotEqualTo _pad }) then { deleteVehicle _oldPad; };
            _r set ["pickupLz", _pad];
        } else {
            deleteVehicle _pad;
        };
        _lift set ["pad", objNull];
    };
    if (count _r == 0) exitWith {};
    _r deleteAt "airlift";
    _r set ["transport", grpNull];
    [_g, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    if (_field isNotEqualTo []) then {
        _r set ["task", "RTB"];
        _r set ["taskPos", +(_field select 1)];
        _r set ["airfield", _field select 0];
        _r set ["turnaround", -1];
        _r set ["objective", ""];
        _r set ["taskTime", time];
    } else {
        [_r] call AIC_fnc_setIdle;
        _cmd deleteAt "airliftReadyCache";
    };
};
// tell the plane to land at an airfield (a VTOL on a pad there)
private _fnc_land = {
    params ["_lift", "_field"];
    private _veh = _lift get "veh";
    _field params ["_fId", "_fPos"];
    [_veh, "flyInHeight", 100] call AIC_fnc_do;
    if (local _veh) then { _veh assignToAirport _fId; };
    if ((getNumber (configOf _veh >> "VTOL")) > 0) then {
        private _old = _lift getOrDefault ["pad", objNull];
        if (!isNull _old) then { deleteVehicle _old; };
        // straight down on the runway: flat, long and clear of trees and
        // hangars (a VTOL is some 30 m across). Along the strip from its
        // touchdown point (config ilsPosition / ilsDirection), either way,
        // where the ground is flat and nothing stands within 25 m
        private _cfg = configFile >> "CfgWorlds" >> worldName;
        if (_fId > 0) then { _cfg = (_cfg >> "SecondaryAirports") select (_fId - 1); };
        private _ils = getArray (_cfg >> "ilsPosition");
        private _dir = getArray (_cfg >> "ilsDirection");
        private _spot = [];
        if (count _ils >= 2 && { count _dir >= 3 }) then {
            private _a = [_ils select 0, _ils select 1, 0];
            private _v = vectorNormalized [_dir select 0, _dir select 2, 0];
            {
                private _d = _x;
                {
                    private _p = _a vectorAdd (_v vectorMultiply (_d * _x));
                    if (!surfaceIsWater _p && { (_p isFlatEmpty [25, -1, 0.15, 20, 0, false, objNull]) isNotEqualTo [] }) exitWith { _spot = _p; };
                } forEach [-1, 1];
                if (_spot isNotEqualTo []) exitWith {};
            } forEach [250, 400, 150, 500, 100];
        };
        if (_spot isEqualTo []) then { _spot = [_fPos, 0, 300, 40, 0, 0.15, 0, [], [_fPos, _fPos]] call BIS_fnc_findSafePos; };
        private _pad = createVehicle ["Land_HelipadEmpty_F", [_spot select 0, _spot select 1, 0], [], 0, "CAN_COLLIDE"];
        _lift set ["pad", _pad];
        if (local _veh) then {
            if !(_veh landAt [_pad, "LAND"]) then { _veh landAt _fId; };
        } else {
            [_veh, "landAt", [_pad, "LAND", _fId]] call AIC_fnc_do;
        };
    } else {
        if (local _veh) then {
            _veh landAt _fId;
        } else {
            [_veh, "landAt", _fId] call AIC_fnc_do;
        };
    };
    _lift set ["landOrdered", true];
};
// the jump is watched twice a second: a plane crosses the drop zone between
// two commander cycles
private _fnc_watchJump = {
    params ["_lift"];
    if ((_lift getOrDefault ["jumpWatch", false]) isEqualTo true) exitWith {};
    _lift set ["jumpWatch", true];
    [_cmd, _lift, _side] spawn {
        params ["_cmd", "_lift", "_side"];
        private _veh = _lift get "veh";
        private _jp = _lift get "jumpPos";
        private _id = _lift get "id";
        private _t0 = time;
        private _fnc_alt = {
            if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 }
        };
        private _fnc_in = {
            ((getPosATL _veh) distance2D _jp) < AIC_PARA_DROP_RANGE && { (call _fnc_alt) >= AIC_PARA_MIN_HEIGHT }
        };
        waitUntil {
            sleep 0.5;
            (_cmd getOrDefault ["enabled", false]) isNotEqualTo true
            || { !(_id in (_cmd getOrDefault ["airlifts", createHashMap])) }
            || { !alive _veh }
            || { !canMove _veh }
            || { !alive (driver _veh) }
            || { (_lift getOrDefault ["phase", ""]) isNotEqualTo "JUMP" }
            || { (_lift getOrDefault ["jumped", false]) isEqualTo true }
            || { (time - _t0) > 1800 }
            || _fnc_in
        };
        if (
            (_cmd getOrDefault ["enabled", false]) isEqualTo true
            && { _id in (_cmd getOrDefault ["airlifts", createHashMap]) }
            && { alive _veh } && { canMove _veh } && { alive (driver _veh) }
            && { (_lift getOrDefault ["phase", ""]) isEqualTo "JUMP" }
            && { (_lift getOrDefault ["jumped", false]) isNotEqualTo true }
            && _fnc_in
        ) then {
            private _pass = (_lift getOrDefault ["passengers", []]) select { !isNull _x };
            private _all = [];
            { _all append ((units _x) select { alive _x && { (objectParent _x) isEqualTo _veh } }); } forEach _pass;
            _lift set ["jumped", true];
            _lift set ["phaseTime", time];
            if (_all isNotEqualTo []) then {
                [_all, _veh] call AIC_fnc_paradrop;
                ["airlift %1 (%2): %3 drops %4 men over %5", [_id, _side, typeOf _veh, count _all, _jp apply { round _x }]] call AIC_fnc_log;
            };
        };
    };
};

// (over a snapshot of the ids: lifts are deleted on the way)
{
    private _id = _x;
    private _lift = _lifts get _id;
    private _pGrp = _lift get "plane";
    private _veh = _lift get "veh";
    private _phase = _lift get "phase";
    // squads still on this lift
    private _pass = (_lift get "passengers") select {
        !isNull _x && { ({ alive _x } count units _x) > 0 } && { ((_x call _fnc_rec) getOrDefault ["airlift", ""]) isEqualTo _id }
    };
    _lift set ["passengers", _pass];
    private _booked = 0;
    { _booked = _booked + ({ alive _x } count units _x); } forEach _pass;
    _lift set ["booked", _booked];
    private _pilotOk = !isNull _pGrp && { alive _veh } && { !isNull (driver _veh) } && { alive (driver _veh) };

    // ---------------------------------------------------- lost the plane
    // (dead pilot, or it cannot move: on the ground they get out, in the air
    // they bail out by parachute when it is high enough, and go on with
    // their orders from where they come down)
    if (!_pilotOk || { !canMove _veh }) then {
        private _alt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 };
        if (alive _veh && { !isTouchingGround _veh } && { _alt >= AIC_PARA_MIN_HEIGHT * 0.5 }) then {
            private _all = [];
            { _all append ([_x, _veh] call _fnc_inside); } forEach _pass;
            if (_all isNotEqualTo []) then { [_all, _veh] call AIC_fnc_paradrop; };
        };
        { [_x, _veh, true] call _fnc_release; } forEach _pass;
        if (!isNull _pGrp) then { [_lift] call _fnc_freePlane; };
        _lifts deleteAt _id;
        _changes = _changes + 1;
        ["airlift %1 (%2): called off, the plane is lost", [_id, _side]] call AIC_fnc_log;
        continue;
    };

    switch (_phase) do {
        case "LOAD": {
            private _exiting = (_lift getOrDefault ["exiting", []]) select { !isNull _x && { ([_x, _veh] call _fnc_inside) isNotEqualTo [] } };
            if (_exiting isNotEqualTo []) then {
                // 1 cycle passed since doGetOut: force-eject anyone still inside
                {
                    { [_x, "unassignVehicle"] call AIC_fnc_do; [_x, "moveOut"] call AIC_fnc_do; } forEach ([_x, _veh] call _fnc_inside);
                } forEach _exiting;
                _exiting = _exiting select { ([_x, _veh] call _fnc_inside) isNotEqualTo [] };
            };
            _lift set ["exiting", _exiting];
            private _aboard = _pass select { (count ([_x, _veh] call _fnc_inside)) == ({ alive _x } count units _x) };
            private _age = time - (_lift get "created");
            if (_pass isEqualTo [] && { _exiting isEqualTo [] } && { _age > AIC_AIRLIFT_JOIN }) exitWith {
                [_lift] call _fnc_freePlane;
                _lifts deleteAt _id;
                _changes = _changes + 1;
            };
            private _go = _exiting isEqualTo [] && { _pass isNotEqualTo [] } && { (count _aboard) == (count _pass) } && { _age > AIC_AIRLIFT_JOIN };
            if (!_go && { _age > AIC_AIRLIFT_LOAD_MAX }) then {
                // late squads go their way on foot (track any still inside until they exit)
                {
                    if (([_x, _veh] call _fnc_inside) isNotEqualTo []) then { _exiting pushBackUnique _x; };
                    [_x, _veh, true] call _fnc_release;
                } forEach (_pass - _aboard);
                _lift set ["exiting", _exiting];
                _pass = _aboard;
                _lift set ["passengers", _pass];
                private _waitOut = _exiting isNotEqualTo [];
                _go = !_waitOut && { _pass isNotEqualTo [] };
                if (!_waitOut && { _pass isEqualTo [] }) then {
                    [_lift] call _fnc_freePlane;
                    _lifts deleteAt _id;
                    _changes = _changes + 1;
                    ["airlift %1 (%2): called off, nobody boarded", [_id, _side]] call AIC_fnc_log;
                };
            };
            if (_go) then {
                [_pGrp] call AIC_fnc_clearWaypoints;
                [_pGrp, "setBehaviour", "CARELESS"] call AIC_fnc_do;
                [_pGrp, "setCombatMode", "BLUE"] call AIC_fnc_do;
                [_pGrp, "setSpeedMode", "FULL"] call AIC_fnc_do;
                [_veh, "flyInHeight", AIC_AIRLIFT_HEIGHT] call AIC_fnc_do;
                private _to = (_lift get "to") select 1;
                private _wp = _pGrp addWaypoint [_to, 0];
                _wp setWaypointType "MOVE";
                _wp setWaypointCompletionRadius 300;
                [_pGrp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                _lift set ["phase", "FLY"];
                _lift set ["phaseTime", time];
                _lift set ["flyStart", time];
                _changes = _changes + 1;
                private _men = 0;
                { _men = _men + count ([_x, _veh] call _fnc_inside); } forEach _pass;
                ["airlift %1 (%2): %3 takes off with %4 squads, %5 men, for airfield %6", [
                    _id, _side, typeOf _veh, count _pass, _men, (_lift get "to") select 0
                ]] call AIC_fnc_log;
            };
        };
        case "FLY": {
            private _to = _lift get "to";
            // the destination airfield still ours?
            private _held = [_cmd, _to select 1] call AIC_fnc_heldAirfield;
            if (_held isEqualTo [] || { (_held select 0) isNotEqualTo (_to select 0) }) then {
                // the airfield nearest the squads' destination, else a jump there
                private _dest = (((_pass param [0, grpNull]) call _fnc_rec) getOrDefault ["final", createHashMap]) getOrDefault ["pos", _to select 1];
                private _alt = [_cmd, _dest] call AIC_fnc_heldAirfield;
                if (_alt isNotEqualTo [] && { ((_alt select 1) distance2D _dest) <= AIC_AIRLIFT_DEST * 2 }) then {
                    _lift set ["to", _alt];
                    _lift set ["landOrdered", false];
                    [_veh, "land", "NONE"] call AIC_fnc_do;
                    [_pGrp] call AIC_fnc_clearWaypoints;
                    private _wp = _pGrp addWaypoint [_alt select 1, 0];
                    _wp setWaypointType "MOVE";
                    _wp setWaypointCompletionRadius 300;
                    [_pGrp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                    ["airlift %1 (%2): airfield %3 is lost, diverts to airfield %4", [_id, _side, _to select 0, _alt select 0]] call AIC_fnc_log;
                } else {
                    // never down at a lost airfield: over the destination they jump
                    // (cancel any landing order and climb to jump height on the way)
                    [_veh, "land", "NONE"] call AIC_fnc_do;
                    private _oldPad = _lift getOrDefault ["pad", objNull];
                    if (!isNull _oldPad) then { deleteVehicle _oldPad; _lift set ["pad", objNull]; };
                    _lift set ["landOrdered", false];
                    [_pGrp] call AIC_fnc_clearWaypoints;
                    [_veh, "flyInHeight", AIC_PARA_MIN_HEIGHT + 100] call AIC_fnc_do;
                    private _wp = _pGrp addWaypoint [_dest, 0];
                    _wp setWaypointType "MOVE";
                    _wp setWaypointCompletionRadius 300;
                    [_pGrp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                    _lift set ["phase", "JUMP"];
                    _lift set ["phaseTime", time];
                    _lift set ["jumpPos", _dest];
                    [_lift] call _fnc_watchJump;
                    ["airlift %1 (%2): airfield %3 is lost and none held near, the squads jump over their destination", [_id, _side, _to select 0]] call AIC_fnc_log;
                };
                _changes = _changes + 1;
            };
            if ((_lift get "phase") isNotEqualTo "FLY") exitWith {};
            _to = _lift get "to";
            if (!(_lift get "landOrdered") && { !isTouchingGround _veh } && { ((getPosATL _veh) select 2) > 40 }) then {
                [_lift, _to] call _fnc_land;
            };
            // down and standing at the airfield
            if ((_lift get "landOrdered") && { isTouchingGround _veh } && { (abs (speed _veh)) < 2 } && { (_veh distance2D (_to select 1)) < AIC_AIRFIELD_TURNAROUND_RANGE }) then {
                _lift set ["phase", "UNLOAD"];
                _lift set ["phaseTime", time];
                { { [_x, "unassignVehicle"] call AIC_fnc_do; [_x, "doGetOut"] call AIC_fnc_do; } forEach ([_x, _veh] call _fnc_inside); [(units _x) select { alive _x }, "orderGetIn", false] call AIC_fnc_do; } forEach _pass;
                _changes = _changes + 1;
                ["airlift %1 (%2): landed at airfield %3, unloading", [_id, _side, _to select 0]] call AIC_fnc_log;
            } else {
                // a landing the pilot did not make: told again
                if ((_lift get "landOrdered") && { (time - (_lift get "phaseTime")) > AIC_AIRLIFT_FLY_MAX }) then {
                    [_lift, _to] call _fnc_land;
                    _lift set ["phaseTime", time];
                };
                // still in the air long after: the squads jump over their destination
                if (!isTouchingGround _veh && { (time - (_lift getOrDefault ["flyStart", time])) > 3 * AIC_AIRLIFT_FLY_MAX }) then {
                    private _dest = (((_pass param [0, grpNull]) call _fnc_rec) getOrDefault ["final", createHashMap]) getOrDefault ["pos", _to select 1];
                    [_veh, "land", "NONE"] call AIC_fnc_do;
                    private _oldPad = _lift getOrDefault ["pad", objNull];
                    if (!isNull _oldPad) then { deleteVehicle _oldPad; _lift set ["pad", objNull]; };
                    _lift set ["landOrdered", false];
                    [_pGrp] call AIC_fnc_clearWaypoints;
                    [_veh, "flyInHeight", AIC_PARA_MIN_HEIGHT + 100] call AIC_fnc_do;
                    private _wp = _pGrp addWaypoint [_dest, 0];
                    _wp setWaypointType "MOVE";
                    _wp setWaypointCompletionRadius 300;
                    [_pGrp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                    _lift set ["phase", "JUMP"];
                    _lift set ["phaseTime", time];
                    _lift set ["jumpPos", _dest];
                    [_lift] call _fnc_watchJump;
                    ["airlift %1 (%2): never got down at airfield %3, the squads jump over their destination", [_id, _side, _to select 0]] call AIC_fnc_log;
                };
            };
        };
        case "UNLOAD": {
            private _inside = 0;
            { _inside = _inside + count ([_x, _veh] call _fnc_inside); } forEach _pass;
            private _unloadAge = time - (_lift get "phaseTime");
            if (_inside > 0 && { _unloadAge > AIC_AIRLIFT_UNLOAD_WAIT }) then {
                { { [_x, "moveOut"] call AIC_fnc_do; } forEach ([_x, _veh] call _fnc_inside); } forEach _pass;
                _inside = 0;
                { _inside = _inside + count ([_x, _veh] call _fnc_inside); } forEach _pass;
            };
            private _unloadStuck = _inside > 0 && { _unloadAge > (AIC_AIRLIFT_UNLOAD_WAIT * 2) };
            if (_inside == 0 || { _unloadStuck }) then {
                if (_unloadStuck) then {
                    ["airlift %1 (%2): UNLOAD timed out with %3 men still reported aboard, releasing", [_id, _side, _inside]] call AIC_fnc_log;
                };
                { [_x, _veh, true] call _fnc_release; } forEach _pass;
                [_lift, _lift get "to"] call _fnc_freePlane;
                _lifts deleteAt _id;
                _changes = _changes + 1;
                ["airlift %1 (%2): %3 squads delivered", [_id, _side, count _pass]] call AIC_fnc_log;
            };
        };
        case "JUMP": {
            private _jp = _lift get "jumpPos";
            if ((_lift getOrDefault ["jumped", false]) isNotEqualTo true) then {
                [_lift] call _fnc_watchJump;
                private _late = (time - (_lift get "phaseTime")) > AIC_AIRLIFT_FLY_MAX;
                private _alt = if (surfaceIsWater (getPosASL _veh)) then { (getPosASL _veh) select 2 } else { (getPosATL _veh) select 2 };
                private _high = _alt >= ([AIC_PARA_MIN_HEIGHT, AIC_PARA_MIN_HEIGHT * 0.5] select _late);
                // over the drop, or (it never gets there) wherever it is once high enough
                if (_high && { _late || { (_veh distance2D _jp) < AIC_PARA_DROP_RANGE } }) then {
                    private _all = [];
                    { _all append ([_x, _veh] call _fnc_inside); } forEach _pass;
                    _lift set ["jumped", true];
                    _lift set ["phaseTime", time];
                    if (_all isNotEqualTo []) then {
                        [_all, _veh] call AIC_fnc_paradrop;
                    };
                } else {
                    if (_late) then {
                        [_veh, "flyInHeight", AIC_PARA_MIN_HEIGHT + 100] call AIC_fnc_do;
                        _lift set ["phaseTime", time - AIC_AIRLIFT_FLY_MAX * 0.5];
                    } else {
                        if ((currentWaypoint _pGrp) >= (count waypoints _pGrp) && { (_veh distance2D _jp) >= AIC_PARA_DROP_RANGE }) then {
                            [_pGrp] call AIC_fnc_clearWaypoints;
                            private _wp = _pGrp addWaypoint [_jp, 0];
                            _wp setWaypointType "MOVE";
                            _wp setWaypointCompletionRadius 300;
                            [_pGrp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
                        };
                    };
                };
            } else {
                private _down = { (_pass findIf { (units _x) findIf { alive _x && { !isNull objectParent _x || { (if (surfaceIsWater (getPosASL _x)) then { (getPosASL _x) select 2 } else { (getPosATL _x) select 2 }) > 3 } } } >= 0 }) < 0 };
                if (call _down || { (time - (_lift get "phaseTime")) > (AIC_PARA_TIMEOUT + 30) }) then {
                    { [_x, objNull, true] call _fnc_release; } forEach _pass;
                    private _home = [_cmd, getPosATL _veh] call AIC_fnc_heldAirfield;
                    if (_home isNotEqualTo []) then { [_lift, _home] call _fnc_land; };
                    [_lift, _home, _home isNotEqualTo []] call _fnc_freePlane;
                    _lifts deleteAt _id;
                    _changes = _changes + 1;
                };
            };
        };
    };
} forEach (keys _lifts);

_changes
