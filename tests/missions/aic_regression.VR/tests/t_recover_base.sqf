// a base that falls while broken squads are on their way to it
// (AIC_fnc_recoverCycle): a ride on the ground ends at once and the squad
// goes to the other base, one in the air is flown on but not into the lost
// base. With it two garrison checks: a patrol moved to another side during a
// stand-to goes back on patrol (AIC_fnc_garrisonStandTo), and with a long
// "loopInterval" a helicopter wakes a parked group no later than a car would
// (AIC_fnc_dynSimCycle)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "RECOVERBASE";
// base A is the HQ base (marker), base B is added below
private _aPos = [-2500, 0] call AIC_T_at;
private _bPos = [2500, 0] call AIC_T_at;
private _m = createMarker ["aic_base_west", _aPos];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [200, 200];
// (no rides on the commander's own account: each ride is ordered by the test)
private _c = [west, [["loopInterval", 120], ["dynSimWakeRange", 1000], ["useTransport", false], ["orderDelay", 0], ["jevEnabled", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";

// ---------------------------------------------------------------- wake radius for aircraft
// ground units wake a parked group within 1000 + 120 * AIC_WAKE_SPEED = 4000 m
private _gPos = [-1800, -2500] call AIC_T_at;
private _g = [west, _gPos, 4] call AIC_T_squad;
private _heliE = createVehicle ["O_Heli_Light_02_unarmed_F", [2800, -2500] call AIC_T_at, [], 0, "FLY"];
private _crewE = createVehicleCrew _heliE;
_heliE allowDamage false;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _rec = _gd getOrDefault [hashValue _g, createHashMap];
_rec set ["task", "IDLE"];
_rec set ["taskPos", getPosATL leader _g];
private _fnc_heliAt = {
    params ["_d"];
    _heliE setPosATL ((getPosATL leader _g) vectorAdd [_d, 0, 120]);
    _heliE setVelocity [0, 0, 0];
    // (isTouchingGround follows a frame later)
    private _t = time;
    waitUntil { sleep 0.05; !isTouchingGround _heliE || { time - _t > 2 } };
};
[4600] call _fnc_heliAt;
[_c] call AIC_fnc_dynSimCycle;
private _d = _heliE distance2D (leader _g);
[_id, dynamicSimulationEnabled _g && { _d > 4300 } && { !isTouchingGround _heliE } && { (_c getOrDefault ["knownEnemies", []]) isEqualTo [] },
    format ["setup: the idle squad is parked, a hostile helicopter flies %1 m away, unknown to the commander", round _d]] call AIC_T_check;
[3500] call _fnc_heliAt;
private _r = [_c] call AIC_fnc_dynSimCycle;
_d = _heliE distance2D (leader _g);
[_id, _d > 3100 && { _d < 3900 } && { !isTouchingGround _heliE }, format ["setup: the helicopter is %1 m away, in the air", round _d]] call AIC_T_check;
[_id, !dynamicSimulationEnabled _g, format ["with a 120 s cycle a helicopter at 3500 m wakes the parked squad, as a car would (%1)", _r]] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _crewE);
deleteVehicle _heliE;
{ deleteVehicle _x; } forEach (units _g);
sleep 1;

// ---------------------------------------------------------------- stand-to of a patrol
private _tPos = [0, 3000] call AIC_T_at;
// (a car that stays in its post through all this: t_vehicle_posts)
(_c get "settings") set ["vehiclePostsFixed", false];
private _town = [_c, _tPos, "Standby", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
private _tid = _town get "id";
private _pInf = [west, _tPos, 4] call AIC_T_squad;
(["B_MRAP_01_hmg_F", _tPos getPos [40, 90]] call AIC_T_veh) params ["", "_pCar"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _entries = [_pInf, _pCar] apply { [_x, _gd getOrDefault [hashValue _x, createHashMap]] };
private _rInf = (_entries select 0) select 1;
private _rCar = (_entries select 1) select 1;
{
    _x params ["_grp", "_r"];
    _r set ["home", _tid];
    [_c, _grp, "PATROL", _tPos, _tid, true] call AIC_fnc_issueOrder;
} forEach _entries;
[_id, (_rInf getOrDefault ["type", ""]) == "INF" && { (_rCar getOrDefault ["type", ""]) == "MOTOR" }
    && { (_rInf getOrDefault ["task", ""]) == "PATROL" } && { (_rCar getOrDefault ["task", ""]) == "PATROL" },
    format ["setup: a squad and a car patrol the town (%1)", _entries apply { [(_x select 1) getOrDefault ["type", ""], (_x select 1) getOrDefault ["task", ""]] }]] call AIC_T_check;
private _fnc_standTo = {
    params ["_threats"];
    _c set ["threats", _threats];
    private _status = [_c] call AIC_fnc_garrisonStatus;
    [_c, _entries, _status, createHashMapFromArray [[_tid, _town]], createHashMap, west, ["INF", "MOTOR", "MECH", "ARMOR"], false] call AIC_fnc_garrisonStandTo
};
private _fnc_threat = {
    params ["_dir"];
    [createHashMapFromArray [["pos", _tPos getPos [600, _dir]], ["power", 8], ["count", 6], ["radius", 20], ["contacts", []]]]
};
[[0] call _fnc_threat] call _fnc_standTo;
[_id, ({ ((_x select 1) getOrDefault ["task", ""]) == "DEFEND" && { ((_x select 1) getOrDefault ["standToFrom", ""]) == "PATROL" } } count _entries) == 2,
    "setup: a threat from the north calls both patrols in"] call AIC_T_check;
private _sec0 = _rInf getOrDefault ["defendSector", -1];
[[180] call _fnc_threat] call _fnc_standTo;
private _sec1 = _rInf getOrDefault ["defendSector", -1];
private _hold1 = _pCar getVariable ["AIC_holdDir", -1];
[_id, _sec0 >= 0 && { abs (((_sec0 + 540) % 360) - 180) < 20 } && { abs (_sec1 - 180) < 20 } && { abs (_hold1 - 180) < 20 },
    format ["setup: the threat goes round to the south, both turn to it (squad %1 -> %2, car %3)", round _sec0, round _sec1, round _hold1]] call AIC_T_check;
// calm: the alert has run out
_town set ["alertTime", time - AIC_STANDTO_HOLD - 60];
[[]] call _fnc_standTo;
[_id, (_rInf getOrDefault ["task", ""]) == "PATROL" && { !((_rInf getOrDefault ["standTo", false]) isEqualTo true) },
    format ["once calm the squad is back on patrol (task %1)", _rInf getOrDefault ["task", ""]]] call AIC_T_check;
[_id, (_rCar getOrDefault ["task", ""]) == "PATROL" && { !((_rCar getOrDefault ["standTo", false]) isEqualTo true) },
    format ["and so is the car (task %1)", _rCar getOrDefault ["task", ""]]] call AIC_T_check;

// ---------------------------------------------------------------- the base falls
private _bases = (_c get "objectives") select { (_x getOrDefault ["isBase", false]) isEqualTo true && { ((_x get "pos") distance2D _aPos) < 50 } };
private _baseA = _bases param [0, createHashMap];
private _baseB = [_c, _bPos, "Second", 200, 1, "BASE", true, 0] call AIC_fnc_addObjective;
private _aId = _baseA getOrDefault ["id", ""];
private _bId = _baseB getOrDefault ["id", ""];
[_id, _aId != "" && { _bId != "" } && { _aId != _bId } && { (_baseA getOrDefault ["owner", sideUnknown]) == west } && { (_baseB getOrDefault ["owner", sideUnknown]) == west },
    format ["setup: two bases held ('%1', '%2')", _aId, _bId]] call AIC_T_check;
if (_aId == "" || { _bId == "" }) exitWith {};

// one squad waits for its truck, one sits in it, one walks, one is in the air
private _sWait = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
(["B_Truck_01_transport_F", [0, -1500] call AIC_T_at] call AIC_T_veh) params ["_truck1", "_tg1"];
(["B_Truck_01_transport_F", [300, 800] call AIC_T_at] call AIC_T_veh) params ["_truck2", "_tg2"];
private _sRide = [west, [300, 815] call AIC_T_at, 4] call AIC_T_squad;
private _sWalk = [west, [0, 1600] call AIC_T_at, 4] call AIC_T_squad;
// (nothing left over from an earlier test may hurt them)
{ _x allowDamage false; } forEach ((units _sWait) + (units _sRide) + (units _sWalk));
private _heli = createVehicle ["B_Heli_Transport_01_F", [-300, -800] call AIC_T_at, [], 0, "FLY"];
private _hg = createVehicleCrew _heli;
private _sAir = [west, [-300, -780] call AIC_T_at, 4] call AIC_T_squad;
_heli allowDamage false;
{ _x allowDamage false; } forEach ((units _hg) + (units _sAir));
_heli setPosATL ([-300, -800, 150] vectorAdd [AIC_T_ctr select 0, AIC_T_ctr select 1, 0]);
// (the trucks stay where they are, so that the men can get out)
{ { _x disableAI "PATH"; } forEach (units _x); } forEach [_tg1, _tg2];
{ _x moveInCargo _truck2; } forEach (units _sRide);
{ _x moveInCargo _heli; } forEach (units _sAir);
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _rWait = _sWait call _fnc_rec;
private _rRide = _sRide call _fnc_rec;
private _rWalk = _sWalk call _fnc_rec;
private _rAir = _sAir call _fnc_rec;
private _ok1 = [_c, _tg1, _sWait, _aPos, "DEFEND", _aPos, _aId] call AIC_fnc_orderTransport;
private _ok2 = [_c, _tg2, _sRide, _aPos, "DEFEND", _aPos, _aId] call AIC_fnc_orderTransport;
private _ok3 = [_c, _hg, _sAir, _aPos, "DEFEND", _aPos, _aId, "LAND"] call AIC_fnc_orderTransport;
[_c, _sWalk, "DEFEND", _aPos, _aId, true] call AIC_fnc_issueOrder;
// (the LZ picked at a held base varies: here it is the middle of base A)
private _tAir = _hg call _fnc_rec;
{ _x set ["dropPos", +_aPos]; } forEach [_rAir, _tAir];
[_hg, _tAir getOrDefault ["wpUnload", 0]] setWaypointPosition [_aPos, 0];
// (the leader of a squad that already sits in the truck may step out at the
// order to board it: he is put back)
private _tSeat = time;
waitUntil {
    { if (isNull objectParent _x) then { _x moveInCargo _truck2; }; } forEach (units _sRide);
    sleep 0.5;
    ({ (objectParent _x) isEqualTo _truck2 } count (units _sRide)) == 4 || { time - _tSeat > 10 }
};
// everybody aboard: the truck's and the helicopter's squad are on the way
[_c] call AIC_fnc_transportCycle;
{
    _x params ["_rec", "_grp", "_phase", "_tryAge"];
    _rec set ["recover", createHashMapFromArray [
        ["phase", _phase], ["spot", getPosATL leader _grp], ["base", _aId], ["place", ""], ["time", time - _tryAge], ["tryTime", time - _tryAge]
    ]];
} forEach [[_rWait, _sWait, "RIDE", 120], [_rRide, _sRide, "RIDE", 120], [_rWalk, _sWalk, "WALK", 10], [_rAir, _sAir, "RIDE", 120]];
private _fnc_aboard = { params ["_grp", "_veh"]; { alive _x && { (objectParent _x) isEqualTo _veh } } count (units _grp) };
[_id, _ok1 && { (_rWait getOrDefault ["task", ""]) == "TRANSPORTED" } && { (_rWait getOrDefault ["transportPhase", ""]) == "PICKUP" }
    && { ((_rWait getOrDefault ["dropPos", [0, 0, 0]]) distance2D _aPos) < 500 } && { ([_sWait, _truck1] call _fnc_aboard) == 0 } && { ({ alive _x } count (units _sWait)) == 4 },
    format ["setup: a squad waits on foot for the truck to base A (%1, %2)", _rWait getOrDefault ["task", ""], _rWait getOrDefault ["transportPhase", ""]]] call AIC_T_check;
[_id, _ok2 && { (_rRide getOrDefault ["task", ""]) == "TRANSPORTED" } && { (_rRide getOrDefault ["transportPhase", ""]) == "RIDE" } && { ([_sRide, _truck2] call _fnc_aboard) == 4 },
    format ["setup: a squad rides in a truck to base A (%1, %2 aboard)", _rRide getOrDefault ["transportPhase", ""], [_sRide, _truck2] call _fnc_aboard]] call AIC_T_check;
[_id, (_rWalk getOrDefault ["task", ""]) == "DEFEND" && { (_rWalk getOrDefault ["objective", ""]) == _aId }, "setup: a squad walks to base A"] call AIC_T_check;
private _dropWas = +(_rAir getOrDefault ["dropPos", [0, 0, 0]]);
[_id, _ok3 && { (_rAir getOrDefault ["transportPhase", ""]) == "RIDE" } && { ([_sAir, _heli] call _fnc_aboard) == 4 } && { !([_heli] call AIC_fnc_isLanded) }
    && { (_dropWas distance2D _aPos) < AIC_HOT_LZ_RADIUS } && { (_heli distance2D _dropWas) > 1000 },
    format ["setup: a squad flies to base A (%1, %2 aboard, %3 m up, LZ %4 m from the base, %5 m to go)", _rAir getOrDefault ["transportPhase", ""], [_sAir, _heli] call _fnc_aboard,
        round ((getPosATL _heli) select 2), round (_dropWas distance2D _aPos), round (_heli distance2D _dropWas)]] call AIC_T_check;

_baseA set ["owner", east];
[_c] call AIC_fnc_recoverCycle;

private _fnc_toB = {
    params ["_rec"];
    (_rec getOrDefault ["task", ""]) == "DEFEND" && { (_rec getOrDefault ["objective", ""]) == _bId }
    && { ((_rec getOrDefault ["taskPos", [0, 0, 0]]) distance2D _bPos) < 50 }
    && { ((_rec getOrDefault ["recover", createHashMap]) getOrDefault ["phase", ""]) == "WALK" }
};
private _fnc_say = { params ["_rec"]; format ["task %1, objective '%2', phase %3", _rec getOrDefault ["task", ""], _rec getOrDefault ["objective", ""], (_rec getOrDefault ["recover", createHashMap]) getOrDefault ["phase", ""]] };
[_id, [_rWait] call _fnc_toB && { isNull (_rWait getOrDefault ["transport", grpNull]) },
    format ["base A falls: the waiting squad does not board for it, it goes to base B (%1)", [_rWait] call _fnc_say]] call AIC_T_check;
[_id, [_rRide] call _fnc_toB && { isNull (_rRide getOrDefault ["transport", grpNull]) },
    format ["the squad in the truck is not driven into it, it goes to base B (%1)", [_rRide] call _fnc_say]] call AIC_T_check;
[_id, [_rWalk] call _fnc_toB, format ["the walking squad turns round at once, though ordered 10 s ago (%1)", [_rWalk] call _fnc_say]] call AIC_T_check;
[_id, (_rAir getOrDefault ["task", ""]) == "TRANSPORTED" && { ([_sAir, _heli] call _fnc_aboard) == 4 }
    && { ((_rAir getOrDefault ["final", createHashMap]) getOrDefault ["objective", ""]) == _bId } && { (_rAir getOrDefault ["home", ""]) == _bId },
    format ["the squad in the air flies on, its order after the landing is base B (%1)", [_rAir] call _fnc_say]] call AIC_T_check;
private _dropNow = _rAir getOrDefault ["dropPos", [0, 0, 0]];
private _iU = _tAir getOrDefault ["wpUnload", -1];
private _wpPos = if (_iU >= 0 && { _iU < count (waypoints _hg) }) then { waypointPosition [_hg, _iU] } else { [0, 0, 0] };
[_id, (_dropNow distance2D _aPos) >= AIC_HOT_LZ_RADIUS && { (_dropNow distance2D _aPos) < 700 } && { (_dropNow distance2D (_tAir getOrDefault ["dropPos", [0, 0, 0]])) < 1 } && { (_wpPos distance2D _dropNow) < 20 },
    format ["but it lands short of the lost base (LZ %1 m from it, was %2 m; its waypoint %3 m from the LZ)", round (_dropNow distance2D _aPos), round (_dropWas distance2D _aPos), round (_wpPos distance2D _dropNow)]] call AIC_T_check;
// the men do get out of the truck
private _t0 = time;
waitUntil { sleep 1; ([_sRide, _truck2] call _fnc_aboard) == 0 || { (_rRide getOrDefault ["task", ""]) == "TRANSPORTED" } || { time - _t0 > 30 } };
[_id, ([_sRide, _truck2] call _fnc_aboard) == 0, format ["the squad has left the truck (%1 aboard after %2 s)", [_sRide, _truck2] call _fnc_aboard, round (time - _t0)]] call AIC_T_check;
