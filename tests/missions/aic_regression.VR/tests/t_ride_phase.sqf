// the phases of a helicopter ride, checked cycle by cycle (PR #18 follow-up):
//  - a first squad giving up in the air hands the ride to the rider squad
//    aboard, whose own checks then order the landing (AIC_fnc_transportCycle)
//  - nobody joins a ride whose first squad is giving up (AIC_fnc_joinRide)
//  - the watcher that sees everybody aboard first (AIC_fnc_heliInsert) also
//    does the departure: a long wait on the pad is not taken for "stuck"
// The helicopters in the air are frozen there (no simulation), so nothing
// depends on how the AI flies; the orders given to them are what is checked
private _id = "RIDEPHASE";
private _cls = "B_Heli_Transport_01_F";
private _c = [west, [
    ["useTransport", true], ["heliHotLanding", false], ["useFastRope", false],
    ["useParadrop", false], ["useAirlift", false], ["manageGarrisons", false]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _dest = [0, 2000] call AIC_T_at;

// three places 1 km apart, each a helicopter and its squads 60 m from it
private _posB = [-1000, -1500] call AIC_T_at;
private _posC = [0, -1500] call AIC_T_at;
private _posA = [1000, -1500] call AIC_T_at;
([_cls, _posB] call AIC_T_veh) params ["_vB", "_hB"];
([_cls, _posC] call AIC_T_veh) params ["_vC", "_hC"];
([_cls, _posA] call AIC_T_veh) params ["_vA", "_hA"];
private _b1 = [west, _posB getPos [60, 0], 3] call AIC_T_squad;
private _b2 = [west, _posB getPos [60, 40], 3] call AIC_T_squad;
private _c1 = [west, _posC getPos [60, 0], 3] call AIC_T_squad;
private _c2 = [west, _posC getPos [60, 40], 3] call AIC_T_squad;
private _a1 = [west, _posA getPos [60, 0], 3] call AIC_T_squad;
{ _x allowDamage false; } forEach [_vA, _vB, _vC];
{ { _x allowDamage false; } forEach (units _x); } forEach [_hA, _hB, _hC, _a1, _b1, _b2, _c1, _c2];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tB = _gd getOrDefault [hashValue _hB, createHashMap];
private _tC = _gd getOrDefault [hashValue _hC, createHashMap];
private _tA = _gd getOrDefault [hashValue _hA, createHashMap];
private _rB1 = _gd getOrDefault [hashValue _b1, createHashMap];
private _rB2 = _gd getOrDefault [hashValue _b2, createHashMap];
private _rC1 = _gd getOrDefault [hashValue _c1, createHashMap];
private _rC2 = _gd getOrDefault [hashValue _c2, createHashMap];
private _rA1 = _gd getOrDefault [hashValue _a1, createHashMap];
private _types = [_tA, _tB, _tC] apply { _x getOrDefault ["type", ""] };
private _allRecs = ([_rA1, _rB1, _rB2, _rC1, _rC2] findIf { count _x == 0 }) < 0;
[_id, _types isEqualTo ["HELI", "HELI", "HELI"] && _allRecs, format ["setup: three helicopters and five squads are registered (%1)", _types]] call AIC_T_check;
if (_types isNotEqualTo ["HELI", "HELI", "HELI"] || { !_allRecs }) exitWith {};

private _fnc_aboard = { params ["_men", "_veh"]; { (objectParent _x) isEqualTo _veh } count _men };
private _fnc_moveIn = { params ["_men", "_veh"]; { _x assignAsCargo _veh; _x moveInCargo _veh; } forEach _men; };
// 100 m up, standing still, until the end of the test
private _fnc_hang = {
    params ["_veh"];
    private _p = getPosATL _veh;
    _p set [2, 100];
    _veh setPosATL _p;
    // (isTouchingGround follows a frame later, and would stay as it is once frozen)
    private _t = time;
    waitUntil { sleep 0.05; !isTouchingGround _veh || { time - _t > 5 } };
    isNil {
        _veh setPosATL _p;
        _veh setVelocity [0, 0, 0];
        _veh enableSimulationGlobal false;
    };
    sleep 0.5;
};
private _fnc_hangs = {
    params ["_veh"];
    !([_veh] call AIC_fnc_isLanded) && { ((getPosATL _veh) select 2) > 50 } && { (abs (speed _veh)) < 3 } && { canMove _veh }
};

// --- the first squad gives up in the air, a rider squad aboard ---------------
private _ok = [_c, _hB, _b1, _dest, "DEFEND", _dest, "", "LAND"] call AIC_fnc_orderTransport;
private _joined = [_c, _b2, "DEFEND", _dest, ""] call AIC_fnc_joinRide;
[(units _b1) + (units _b2), _vB] call _fnc_moveIn;
private _t0 = time;
waitUntil {
    sleep 0.1;
    ((_rB1 getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" && { (_rB2 getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" }) || { time - _t0 > 10 }
};
private _n = [(units _b1) + (units _b2), _vB] call _fnc_aboard;
private _phases = [_rB1, _rB2] apply { _x getOrDefault ["transportPhase", ""] };
[_id, _ok && _joined && { _n == 6 } && { _phases isEqualTo ["RIDE", "RIDE"] },
    format ["setup: a squad and its rider squad ride (ordered %1, joined %2, %3 of 6 aboard, phases %4)", _ok, _joined, _n, _phases]] call AIC_T_check;
[_vB] call _fnc_hang;
private _dDrop = _vB distance2D (_tB getOrDefault ["dropPos", _vB]);
[_id, ([_vB] call _fnc_hangs) && { _dDrop > 600 } && { (_vB getVariable ["AIC_landOrderTime", -1]) < 0 },
    format ["setup: it hangs %1 m up at %2 km/h, %3 m from the drop, no landing ordered", round ((getPosATL _vB) select 2), round (speed _vB), round _dDrop]] call AIC_T_check;
// not moved for longer than AIC_STUCK_TIMEOUT
_tB set ["lastPos", getPosATL _vB];
_tB set ["lastMoveTime", time - 200];
[_c] call AIC_fnc_transportCycle;
[_id, (_rB1 getOrDefault ["aborting", false]) isEqualTo true && { (_rB1 getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" } && { !((_rB2 getOrDefault ["aborting", false]) isEqualTo true) },
    format ["setup: stuck in the air, the first squad gives up and waits aboard (aborting %1, task %2)", _rB1 getOrDefault ["aborting", false], _rB1 getOrDefault ["task", ""]]] call AIC_T_check;
[_id, (_tB getOrDefault ["transport", grpNull]) isEqualTo _b2 && { (_tB getOrDefault ["riders", []]) isEqualTo [_b1] } && { !((_rB2 getOrDefault ["rider", true]) isEqualTo true) },
    format ["the rider squad takes the ride over, the first one stays listed to be put out (transport %1, riders %2)", groupId (_tB getOrDefault ["transport", grpNull]), (_tB getOrDefault ["riders", []]) apply { groupId _x }]] call AIC_T_check;
[_c] call AIC_fnc_transportCycle;
private _landT = _vB getVariable ["AIC_landOrderTime", -1];
[_id, _landT >= 0, format ["the next cycle orders the helicopter down for both (landing order at %1)", _landT]] call AIC_T_check;
// (guard: with both squads giving up, the one left must still get its landing)
{ _vB deleteVehicleCrew _x; } forEach (units _b2);
_vB setVariable ["AIC_landOrderTime", nil];
sleep 0.5;
[_c] call AIC_fnc_transportCycle;
_landT = _vB getVariable ["AIC_landOrderTime", -1];
[_id, (_tB getOrDefault ["transport", grpNull]) isEqualTo _b1 && { _landT >= 0 },
    format ["with the rider squad gone the ride is the first squad's again and still ordered down (transport %1, landing order at %2)", groupId (_tB getOrDefault ["transport", grpNull]), _landT]] call AIC_T_check;

// --- a pickup given up in the air is no ride to join -------------------------
_ok = [_c, _hC, _c1, _dest, "DEFEND", _dest, "", "LAND"] call AIC_fnc_orderTransport;
[[(units _c1) select 0], _vC] call _fnc_moveIn;
[_vC] call _fnc_hang;
_n = [units _c1, _vC] call _fnc_aboard;
// older than AIC_RIDE_TIMEOUT
_rC1 set ["taskTime", time - 901];
[_c] call AIC_fnc_transportCycle;
private _iLoad = _tC getOrDefault ["wpLoad", -1];
[_id, _ok && { _n == 1 } && { [_vC] call _fnc_hangs } && { (_rC1 getOrDefault ["aborting", false]) isEqualTo true }
    && { (_rC1 getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" } && { (_rC1 getOrDefault ["transportPhase", ""]) isEqualTo "PICKUP" } && { (currentWaypoint _hC) <= _iLoad },
    format ["setup: the pickup timed out in the air with %1 of 3 aboard (aborting %2, phase %3, waypoint %4, LOAD %5)", _n, _rC1 getOrDefault ["aborting", false], _rC1 getOrDefault ["transportPhase", ""], currentWaypoint _hC, _iLoad]] call AIC_T_check;
sleep 0.1;
_joined = [_c, _c2, "DEFEND", _dest, ""] call AIC_fnc_joinRide;
[_id, !_joined && { (_rC2 getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" } && { !(_c2 in (_tC getOrDefault ["riders", []])) },
    format ["a squad near by does not join it (joined %1, task %2)", _joined, _rC2 getOrDefault ["task", ""]]] call AIC_T_check;
// (the same call without the flag: nothing else kept the squad off that ride;
// a frame later, joinRide remembers "no ride" for the rest of the frame)
sleep 0.1;
_rC1 deleteAt "aborting";
// (its drop was moved before an enemy place: who joins now walks from there, too)
private _stop = +(_rC1 getOrDefault ["dropPos", _dest]);
_rC1 set ["roadWalk", [_stop, _dest, "", time]];
_joined = [_c, _c2, "DEFEND", _dest, ""] call AIC_fnc_joinRide;
[_id, _joined, "control: only the giving up kept it off"] call AIC_T_check;
private _walk = _rC2 getOrDefault ["roadWalk", [[0, 0, 0], [0, 0, 0]]];
[_id, ((_walk select 0) distance2D _stop) < 1 && { ((_walk select 1) distance2D _dest) < 1 }, format ["the squad that joined knows that it walks from the drop on (%1)", _walk]] call AIC_T_check;
_rC1 deleteAt "roadWalk";
_rC2 deleteAt "roadWalk";

// --- everybody aboard after a long wait on the pad ---------------------------
_ok = [_c, _hA, _a1, _dest, "DEFEND", _dest, "", "LAND"] call AIC_fnc_orderTransport;
sleep 0.1;
_iLoad = _tA getOrDefault ["wpLoad", -1];
// a LOAD that hangs, the engine shut down, down for longer than AIC_STUCK_TIMEOUT
[_hA, _iLoad] setWaypointStatements ["false", ""];
_vA engineOn false;
private _pad = getPosATL _vA;
_tA set ["lastPos", _pad];
_tA set ["lastMoveTime", time - 200];
[_id, _ok && { _iLoad >= 0 } && { (currentWaypoint _hA) == _iLoad } && { (count (waypoints _hA)) > (_iLoad + 1) } && { [_vA] call AIC_fnc_isLanded },
    format ["setup: the helicopter waits on the pad at its LOAD (waypoint %1 of %2, LOAD %3)", currentWaypoint _hA, count (waypoints _hA), _iLoad]] call AIC_T_check;
[units _a1, _vA] call _fnc_moveIn;
_t0 = time;
waitUntil { sleep 0.05; (_rA1 getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" || { time - _t0 > 10 } };
_n = [units _a1, _vA] call _fnc_aboard;
_dDrop = _vA distance2D (_tA getOrDefault ["dropPos", _vA]);
// (it has had no time to move: the case the stuck check took for a stuck ride)
[_id, (_rA1 getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" && { _n == 3 } && { (_vA distance2D _pad) < 15 } && { (abs (speed _vA)) < 3 } && { _dDrop > 600 },
    format ["setup: the watcher sets the ride going (phase %1, %2 of 3 aboard, %3 m from the pad, %4 m from the drop)", _rA1 getOrDefault ["transportPhase", ""], _n, round (_vA distance2D _pad), round _dDrop]] call AIC_T_check;
[_id, (currentWaypoint _hA) > _iLoad, format ["it is sent on past the hanging LOAD (waypoint %1, LOAD %2)", currentWaypoint _hA, _iLoad]] call AIC_T_check;
private _still = time - (_tA getOrDefault ["lastMoveTime", -1e6]);
[_id, _still < 30, format ["its standing time starts afresh (%1 s)", round _still]] call AIC_T_check;
[_c] call AIC_fnc_transportCycle;
_n = [units _a1, _vA] call _fnc_aboard;
[_id, (_rA1 getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_rA1 getOrDefault ["transportPhase", ""]) isEqualTo "RIDE" } && { !((_rA1 getOrDefault ["aborting", false]) isEqualTo true) } && { !("rideAbortTime" in _rA1) || { (_rA1 get "rideAbortTime") < _t0 } },
    format ["the next cycle does not call the ride stuck (task %1, phase %2, %3 of 3 aboard)", _rA1 getOrDefault ["task", ""], _rA1 getOrDefault ["transportPhase", ""], _n]] call AIC_T_check;
_t0 = time;
waitUntil { sleep 0.2; isEngineOn _vA || { time - _t0 > 5 } };
[_id, isEngineOn _vA, "its engine is started"] call AIC_T_check;

// --- a squad that still waits on the ground gets another order (AIC_fnc_dismountCarrier) ---
private _posD = [2000, -1500] call AIC_T_at;
([_cls, _posD] call AIC_T_veh) params ["_vD", "_hD"];
private _d1 = [west, _posD getPos [60, 0], 3] call AIC_T_squad;
_vD allowDamage false;
{ _x allowDamage false; } forEach ((units _hD) + (units _d1));
sleep 2;
[_vD] call _fnc_hang;
_d1 addVehicle _vD;
{ _x assignAsCargo _vD; } forEach (units _d1);
sleep 0.5;
private _bound = { (assignedVehicle _x) isEqualTo _vD } count (units _d1);
[_d1, _vD, true, true] call AIC_fnc_dismountCarrier;
sleep 0.5;
[_id, _bound == 3 && { (_vD getVariable ["AIC_landOrderTime", -1]) < 0 }, format ["nobody of it aboard: the helicopter is not told to land where it is (%1 men had a seat)", _bound]] call AIC_T_check;
_n = { (assignedVehicle _x) isEqualTo _vD } count (units _d1);
[_id, _n == 0, format ["%1 of 3 men still belong to it", _n]] call AIC_T_check;
[units _d1, _vD] call _fnc_moveIn;
[_d1, _vD, true, true] call AIC_fnc_dismountCarrier;
[_id, ([units _d1, _vD] call _fnc_aboard) == 3 && { (_vD getVariable ["AIC_landOrderTime", -1]) >= 0 }, "with the squad aboard it is told to land"] call AIC_T_check;

// --- a truck leaves without some of the squad ------------------------------------------------
// (the clock below is set back by 200 s: a time before the start of the mission counts as not set)
waitUntil { sleep 1; time > 210 };
private _posE = [3000, -1500] call AIC_T_at;
(["B_Truck_01_transport_F", _posE] call AIC_T_veh) params ["_vE", "_tgE"];
private _e1 = [west, _posE getPos [15, 90], 9] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rE = _gd getOrDefault [hashValue _e1, createHashMap];
_ok = [_c, _tgE, _e1, _dest, "DEFEND", _dest, ""] call AIC_fnc_orderTransport;
// (marked by the mission maker: not to a headless client, not stored as data)
{ _e1 setVariable [_x, true]; } forEach ["AIC_noHC", "AIC_noCache"];
private _in = (units _e1) select [0, 5];
private _rest = (units _e1) - _in;
{ _x disableAI "MOVE"; } forEach _rest;
[_in, _vE] call _fnc_moveIn;
sleep 0.2;
_rE set ["getInFallback", true];
_rE set ["getInFallbackTime", time - 90];
[_c] call AIC_fnc_transportCycle;
[_id, count units _e1 == 9, "with 5 of 9 aboard it waits longer than a minute and a half"] call AIC_T_check;
_rE set ["getInFallbackTime", time - 200];
[_c] call AIC_fnc_transportCycle;
private _sg = group (_rest select 0);
private _rS = _gd getOrDefault [hashValue _sg, createHashMap];
[_id, _ok && { _sg isNotEqualTo _e1 } && { count _rS > 0 }, format ["setup: the truck goes with %1 of 9, the others are a group of their own", count (units _e1)]] call AIC_T_check;
[_id, (["AIC_noHC", "AIC_noCache"] findIf { !(_sg getVariable [_x, false]) }) < 0 && { (["AIC_noDynSim", "AIC_keep"] findIf { _sg getVariable [_x, false] }) < 0 }, "with the same marks as their squad"] call AIC_T_check;
[_c] call AIC_fnc_updateGroups;
[_id, (_rE get "initialSize") == 5 && { (_rS get "initialSize") == 4 } && { (_rE get "strength") > 0.95 }, format ["those left behind do not count as dead (full size %1 and %2, strength %3)", _rE get "initialSize", _rS getOrDefault ["initialSize", "-"], (_rE get "strength") toFixed 2]] call AIC_T_check;
[_id, (_rE getOrDefault ["teamId", 0]) > 0 && { (_rE get "teamId") isEqualTo (_rS getOrDefault ["teamId", -1]) }, "both are teams of one squad, so they join up again"] call AIC_T_check;

// one man of eight missing: not three minutes for him
private _posF = [3000, -1900] call AIC_T_at;
(["B_Truck_01_transport_F", _posF] call AIC_T_veh) params ["_vF", "_tgF"];
private _f1 = [west, _posF getPos [15, 90], 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rF = _gd getOrDefault [hashValue _f1, createHashMap];
_ok = [_c, _tgF, _f1, _dest, "DEFEND", _dest, ""] call AIC_fnc_orderTransport;
{ _f1 setVariable [_x, true]; } forEach ["AIC_noHC", "AIC_noCache"];
private _late = (units _f1) select 7;
_late disableAI "MOVE";
[(units _f1) - [_late], _vF] call _fnc_moveIn;
sleep 0.2;
_rF set ["getInFallback", true];
_rF set ["getInFallbackTime", time - 90];
[_c] call AIC_fnc_transportCycle;
[_id, _ok && { count units _f1 == 7 } && { group _late isNotEqualTo _f1 }, format ["with 7 of 8 aboard it goes after a minute (%1 in the squad)", count units _f1]] call AIC_T_check;
