// a base that lives (setting "baseLife", AIC_fnc_baseLife / crewWatch / crewBack / repairStart) at
// the main air base: the crews of parked vehicles rest beside them, man them at an alarm and
// with an order; a damaged truck is repaired by men who kneel beside it
#include "\z\aic\addons\main\script_component.hpp"
private _id = "BASELIFE";
private _c = [west, [
    ["baseLife", true], ["garrisonLifeRange", 0], ["manageDynSim", false], ["useTransport", true],
    ["useHeadlessClients", false], ["orderOfMarch", false]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _start = (selectBestPlaces [_af, 450, "meadow - houses - 10*sea", 40, 14]) apply { _x select 0 };
private _n = 0;
private _fnc_veh = {
    params ["_cls"];
    private _p = (_start select (_n % count _start)) findEmptyPosition [0, 45, _cls];
    if (_p isEqualTo []) then { _p = (_start select 0) getPos [20 * _n, 40 * _n] };
    _n = _n + 1;
    ([_cls, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setVehiclePosition [_p, [], 0, "NONE"];
    [_v, _g]
};
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_defend = {
    { ((_x select 1) call _fnc_rec) set ["home", _baseId]; [_c, _x select 1, "DEFEND", _af, _baseId, true] call AIC_fnc_issueOrder; } forEach _this;
    private _t = time;
    waitUntil {
        sleep 5;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_monitorOrders;
        (_this findIf { !((((_x select 1) call _fnc_rec) getOrDefault ["garrisonDone", false]) isEqualTo true) || { !((_x select 0) getVariable ["AIC_vehHeld", false]) } }) < 0 || { time - _t > 400 }
    };
    round (time - _t)
};
// who sits where: [man, role, turret path] of the crew
private _fnc_seats = { ((fullCrew [_this, "", false]) select { (_x select 1) != "cargo" }) apply { [_x select 0, toLowerANSI (_x select 1), _x select 3] } };
private _fnc_out = { ({ alive _x && { isNull objectParent _x } } count (units _this)) };

private _tanks = ["B_MRAP_01_hmg_F", "B_APC_Wheeled_01_cannon_F", "B_MBT_01_cannon_F", "B_APC_Tracked_01_rcws_F"] apply { [_x] call _fnc_veh };
sleep 3;
[_c] call AIC_fnc_registerGroups;
private _s = _tanks call _fnc_defend;
private _held = { (_x select 0) getVariable ["AIC_vehHeld", false] } count _tanks;
[_id, _held == 4, format ["%1 of 4 vehicles are parked after %2 s", _held, _s]] call AIC_T_check;
if (_held < 4) exitWith {};
[_c] call AIC_fnc_updateGroups;
private _seats = _tanks apply { (_x select 0) call _fnc_seats };
private _was = _tanks apply { private _r = (_x select 1) call _fnc_rec; [_r get "type", (_r get "power") toFixed 1, _r getOrDefault ["transportOnly", false]] };
private _places = _tanks apply { getPosATL (_x select 0) };
private _free = _tanks apply { _x call AIC_fnc_freeSeats };

// somebody watches each of them: the men have to walk and to get in by themselves
private _eyes = _tanks apply {
    private _e = createAgent ["C_man_1", (_x select 0) getPos [18, 45], [], 0, "NONE"];
    _e enableSimulationGlobal false;
    _e
};
missionNamespace setVariable ["AIC_watchers", _eyes];

// --- at rest -----------------------------------------------------------------------------
private _fnc_rest = {
    { private _r = (_x select 1) call _fnc_rec; _r set ["lifeTime", -1e6]; _r set ["lastEngaged", -1e6]; } forEach _tanks;
    _base set ["alarmTime", -1e6];
    _base set ["alertTime", -1e6];
    private _k = [_c] call AIC_fnc_baseLife;
    sleep 50;
    _k
};
private _k = call _fnc_rest;
[_id, _k == 4, format ["the crews of %1 of 4 groups go off duty", _k]] call AIC_T_check;
private _off = [];
{
    private _v = (_tanks select _forEachIndex) select 0;
    { if ((_x select 0) isNotEqualTo (gunner _v)) then { _off pushBack [_x select 0, _v] } } forEach _x;
} forEach _seats;
private _far = _off apply { round ((_x select 0) distance2D (_x select 1)) };
[_id, (_off findIf { !isNull objectParent (_x select 0) || { ((_x select 0) distance2D (_x select 1)) > 10 } }) < 0, format ["all %1 men who are off duty stand beside their vehicles (%2 m from the middle of them)", count _off, _far]] call AIC_T_check;
private _sit = { "sit" in (toLowerANSI (animationState (_x select 0))) } count _off;
[_id, _sit >= (count _off) - 1, format ["%1 of them sit (%2)", _sit, _off apply { animationState (_x select 0) }]] call AIC_T_check;
[_id, (_tanks findIf { !alive (gunner (_x select 0)) }) < 0, "every gunner keeps watch"] call AIC_T_check;
[_c] call AIC_fnc_updateGroups;
private _now = _tanks apply { private _r = (_x select 1) call _fnc_rec; [_r get "type", (_r get "power") toFixed 1, _r getOrDefault ["transportOnly", false]] };
[_id, _now isEqualTo _was, format ["the side counts them as before (%1, was %2)", _now, _was]] call AIC_T_check;
private _freeNow = _tanks apply { _x call AIC_fnc_freeSeats };
[_id, _freeNow isEqualTo _free, format ["their seats are not offered to a squad (free %1, were %2)", _freeNow, _free]] call AIC_T_check;
sleep 10;
[_id, (_off findIf { !isNull objectParent (_x select 0) }) < 0, "and nobody is sent back in for no reason"] call AIC_T_check;
// (the rows are lined up now and then: not a vehicle its crew sits beside)
private _heavy = (_tanks select 2) select 0;
private _old = [_base getOrDefault ["parkSlots", []], _base getOrDefault ["parkDir", 0], (_c get "settings") getOrDefault ["fortifyObjectives", false]];
private _dirWas = getDir _heavy;
_base set ["parkSlots", [getPosATL _heavy]];
_base set ["parkDir", (_dirWas + 90) % 360];
{ (_c get "settings") set _x } forEach [["fortifyObjectives", true], ["fortifyMaxObjects", 0]];
_c set ["fortifyTime", -1e6];
[_c] call AIC_fnc_fortifyCycle;
sleep 1;
private _turned = abs (((getDir _heavy) - _dirWas + 540) % 360 - 180);
[_id, _turned < 5 && { (_off findIf { !alive (_x select 0) }) < 0 }, format ["a parked tank is not turned over the men who sit beside it (%1 degrees)", round _turned]] call AIC_T_check;
_base set ["parkSlots", _old select 0];
_base set ["parkDir", _old select 1];
(_c get "settings") set ["fortifyObjectives", _old select 2];

// --- alarm ----------------------------------------------------------------------------------
_base set ["alarmTime", time];
private _t = time;
private _early = -1;
waitUntil {
    sleep 0.5;
    if (_early < 0 && { time - _t > 2 }) then { _early = { isNull objectParent (_x select 0) } count _off };
    (_tanks findIf { !isNull ((_x select 1) getVariable ["AIC_life", scriptNull]) }) < 0 || { time - _t > 60 }
};
private _took = round (time - _t);
[_id, _early > 0, format ["they get in by themselves (%1 still outside after 2 s)", _early]] call AIC_T_check;
[_id, _took <= 45 && { (_tanks findIf { ((_x select 1) call _fnc_out) > 0 }) < 0 }, format ["at an alarm all are aboard after %1 s", _took]] call AIC_T_check;
private _same = true;
{ private _b = _x; private _a = ((_tanks select _forEachIndex) select 0) call _fnc_seats; { if !(_x in _a) then { _same = false } } forEach _b } forEach _seats;
[_id, _same, "everybody sits in his own place again"] call AIC_T_check;
private _moved = selectMax (_places apply { private _i = _places find _x; ((_tanks select _i) select 0) distance2D _x });
[_id, _moved < 3 && { ({ (_x select 0) getVariable ["AIC_vehHeld", false] } count _tanks) == 4 }, format ["the vehicles stay in their places (%1 m at most)", _moved toFixed 1]] call AIC_T_check;
[_id, ([_c] call AIC_fnc_baseLife) == 0, "right after an alarm nobody goes off duty"] call AIC_T_check;

// --- a ride: a resting crew can be asked ------------------------------------------------------
_k = call _fnc_rest;
private _squad = [west, (_places select 1) getPos [40, 200], 4] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _ride = [_c, _squad, _af getPos [1500, 180]] call AIC_fnc_findTransport;
[_id, _k == 4 && { !isNull _ride }, format ["a vehicle whose crew rests is found for a ride (%1 groups at rest, %2)", _k, if (isNull _ride) then { "none" } else { typeOf (_ride getVariable ["AIC_transportVehicle", objNull]) }]] call AIC_T_check;
// (watched, so its crew has to run back, and the cycle that gave the ride looks at it at once)
(_tanks select ((_tanks findIf { (_x select 1) isEqualTo _ride }) max 0)) params ["_apc", "_ag"];
private _to = _af getPos [1500, 180];
private _given = false;
private _outside = 0;
private _state = {
    private _tr = _ag call _fnc_rec;
    (_tr getOrDefault ["task", ""]) isEqualTo "TRANSPORT" && { ((_squad call _fnc_rec) getOrDefault ["transport", grpNull]) isEqualTo _ag }
};
private _after = false;
isNil {
    _given = [_c, _ag, _squad, _to, "REINFORCE", _to, ""] call AIC_fnc_orderTransport;
    _outside = _ag call _fnc_out;
    [_c] call AIC_fnc_transportCycle;
    _after = call _state;
};
private _rideAt = time;
[_id, _given && { _outside > 0 } && { _after }, format ["a ride given while %1 of the crew are still outside is not called off at once (given %2, on %3)", _outside, _given, _after]] call AIC_T_check;
// (the squad may be in before the last of the crew: the vehicle waits for both)
private _stood = getPosATL _apc;
private _drove = 0;
private _squadIn = -1;
waitUntil {
    sleep 1;
    if (round (time - _rideAt) % 10 == 0) then { [_c] call AIC_fnc_transportCycle };
    if ((_ag call _fnc_out) > 0) then { _drove = _drove max (_apc distance2D _stood) };
    if (_squadIn < 0 && { ({ (objectParent _x) isEqualTo _apc } count (units _squad)) == 4 }) then { _squadIn = round (time - _rideAt) };
    (_squadIn >= 0 && { (_ag call _fnc_out) == 0 }) || { time - _rideAt > 150 }
};
[_id, _squadIn >= 0 && { (_ag call _fnc_out) == 0 } && { call _state },
    format ["the squad is aboard after %1 s, the crew after %2 s (%3 outside)", _squadIn, round (time - _rideAt), _ag call _fnc_out]] call AIC_T_check;
[_id, _drove < 3, format ["it does not drive off while men of its crew are outside (%1 m)", _drove toFixed 1]] call AIC_T_check;
{ _apc deleteVehicleCrew _x } forEach ((crew _apc) select { (group _x) isEqualTo _squad });
{ deleteVehicle _x } forEach units _squad;

// --- an order, watched ------------------------------------------------------------------------
(_tanks select 2) params ["_tank", "_tg"];
private _from = getPosATL _tank;
private _goal = _af getPos [1200, 200];
private _without = 0;
[_c, _tg, "ATTACK", _goal, "", true] call AIC_fnc_issueOrder;
_t = time;
waitUntil { sleep 0.5; if ((_tank distance2D _from) > 3) then { _without = _without max (_tg call _fnc_out) }; (_tank distance2D _from) > 20 || { time - _t > 90 } };
[_id, (_tank distance2D _from) > 20 && { time - _t <= 60 }, format ["with an order the tank is %1 m away after %2 s", round (_tank distance2D _from), round (time - _t)]] call AIC_T_check;
[_id, _without == 0 && { (_tg call _fnc_out) == 0 }, format ["it left nobody behind (%1)", _without]] call AIC_T_check;

// --- an order, nobody looks -------------------------------------------------------------------
missionNamespace setVariable ["AIC_watchers", nil];
{ deleteVehicle _x } forEach _eyes;
(_tanks select 0) params ["_car", "_cg"];
private _wasOut = _cg call _fnc_out;
private _left = -1;
isNil { [_c, _cg, "ATTACK", _goal, "", true] call AIC_fnc_issueOrder; _left = _cg call _fnc_out; };
if (hasInterface) then {
    [_id, "a player is here: whether nobody looks is not known"] call AIC_T_skip;
} else {
    [_id, _wasOut > 0 && { _left == 0 }, format ["out of sight they are aboard at once (%1 outside before, %2 after)", _wasOut, _left]] call AIC_T_check;
};
{ deleteVehicleCrew (_x select 0); { deleteVehicle _x } forEach units (_x select 1); deleteVehicle (_x select 0) } forEach _tanks;
sleep 1;
[_c] call AIC_fnc_registerGroups;

// --- repairs ---------------------------------------------------------------------------------
(["B_Truck_01_Repair_F"] call _fnc_veh) params ["_rt", "_rg"];
(["B_Truck_01_transport_F"] call _fnc_veh) params ["_bt", "_bg"];
(["B_MRAP_01_F"] call _fnc_veh) params ["_dv", "_dg"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
_s = [[_rt, _rg], [_bt, _bg], [_dv, _dg]] call _fnc_defend;
diag_log text format ["AIC_TEST|%1|INFO|the trucks are parked after %2 s, supply points %3", _id, _s, ([_c] call AIC_fnc_supplyPoints) apply { [_x select 1, _x select 3] }];
private _fnc_cycle = {
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_resupplyCycle;
    [_c] call AIC_fnc_supplyCycle;
    [_c] call AIC_fnc_monitorOrders;
};
{
    _x params ["_v", "_g", "_what", "_task", "_fuel"];
    _v setDamage 0.5;
    _v setFuel _fuel;
    { (_x call _fnc_rec) set ["resupplyTry", -1e6] } forEach [_g];
    private _t = time;
    private _first = -1;
    private _last = -1;
    private _both = 0;
    private _seen = [];
    private _tick = 0;
    while { damage _v > 0.05 && { time - _t < 500 } } do {
        sleep 1;
        _tick = _tick + 1;
        if (_tick % 5 == 0) then { call _fnc_cycle; _seen pushBackUnique ((_g call _fnc_rec) getOrDefault ["task", ""]); };
        private _at = ((units _g) + (units _rg)) select { isNull objectParent _x && { (_x distance2D _v) < 5 } && { "medic" in (toLowerANSI (animationState _x)) } };
        if (_at isNotEqualTo []) then {
            if (_first < 0) then { _first = time };
            _last = time;
            _both = _both max count _at;
        };
    };
    private _done = time;
    [_id, damage _v < 0.05, format ["%1: repaired after %2 s (its group did %3, the truck stands %4 m away)", _what, round (_done - _t), _seen, round (_rt distance2D _v)]] call AIC_T_check;
    [_id, _first > 0 && { _last - _first > 30 } && { _done - _last < 5 }, format ["%1: men kneel beside it for %2 s, until %3 s before it is whole, %4 at a time", _what, round (_last - _first), round (_done - _last), _both]] call AIC_T_check;
    [_id, _task isEqualTo "" || { _task in _seen }, format ["%1: it went the way that is tested here (%2)", _what, _task]] call AIC_T_check;
    _t = time;
    waitUntil { sleep 1; ((_g call _fnc_out) + (_rg call _fnc_out)) == 0 || { time - _t > 60 } };
    [_id, ((_g call _fnc_out) + (_rg call _fnc_out)) == 0, format ["%1: the men are aboard again after %2 s", _what, round (time - _t)]] call AIC_T_check;
    _t = time;
    while { time - _t < 150 && { !(((_g call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND") || { !(((_rg call _fnc_rec) getOrDefault ["task", ""]) in ["DEFEND", "IDLE"]) } } } do { sleep 5; call _fnc_cycle };
    [_id, ((_g call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" && { !isNull driver _v } && { !isNull driver _rt }, format ["%1: both are back at their work (%2, %3)", _what, (_g call _fnc_rec) getOrDefault ["task", ""], (_rg call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
} forEach [
    [_bt, _bg, "a truck that drives to the supply point", "RESUPPLY", 1],
    [_dv, _dg, "a car without fuel, the repair truck comes", "", 0.03]
];
