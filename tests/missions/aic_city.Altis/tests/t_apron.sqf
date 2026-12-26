// supply trucks at an aircraft (setting "carefulTrucks": AIC_fnc_apronStop, AIC_fnc_apronWatch, AIC_fnc_supplyCycle):
// two trucks sent to one plane at the same moment, a second plane 23 m beside it, then a helicopter whose rotor
// turns. Each has a place of its own, comes slowly, keeps clear of wings, nose and rotor and goes away again
#include "\z\aic\addons\main\script_component.hpp"
private _id = "APRON";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _base = [_c, _af, "Air base", 500, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

// (where the way to the runway starts, as in t_supply)
private _l = getArray (configFile >> "CfgWorlds" >> worldName >> "ilsTaxiOff");
private _n = count _l;
if (_n < 4) exitWith { [_id, "no taxiway on this map"] call AIC_T_skip };
private _at = [_l select (_n - 2), _l select (_n - 1), 0];
private _dir = (_at getDir [_l select (_n - 4), _l select (_n - 3), 0]) + 180;
private _fnc_air = {
    params ["_cls", "_p"];
    ([_cls, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setDir _dir;
    if (_v isKindOf "Plane") then {
        // The test measures movement from the taxiway marker. NONE can put a plane 17 m away.
        _v setPosATL [_p select 0, _p select 1, 0];
        _v setVelocity [0, 0, 0];
        _v land "NONE";
        _v engineOn false;
    } else {
        _v setVehiclePosition [_p, [], 0, "NONE"];
    };
    // MOVE alone does not keep a pilot parked after refuelling.
    _g setBehaviour "CARELESS";
    _g setCombatMode "GREEN";
    if (_v isKindOf "Plane") then { { _x disableAI "MOVE" } forEach crew _v };
    [_v, _g]
};
private _plane = ["B_Plane_CAS_01_dynamicLoadout_F", _at] call _fnc_air;
private _other = ["B_Plane_CAS_01_dynamicLoadout_F", _at getPos [23, _dir + 90]] call _fnc_air;
private _air = _plane select 0;
sleep 2;

// two trucks 250 m away, behind the plane and to its right
private _trucks = [];
private _spots = [];
{
    private _p = (_at getPos [250, _dir + 150]) getPos [20 * _forEachIndex, _dir + 90];
    private _free = _p findEmptyPosition [0, 40, _x];
    if (_free isNotEqualTo []) then { _p = _free };
    _spots pushBack _p;
    ([_x, _p] call AIC_T_veh) params ["_v", "_g"];
    _v setDir (_p getDir _at);
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _trucks pushBack [_v, _g];
    // (a driver died beside a plane once, nobody knows of what)
    (driver _v) addEventHandler ["Killed", {
        params ["_man", "_killer", "_by"];
        diag_log text format ["AIC_TEST|APRON|TRACE|driver dead: in %1, by %2 (%3), %4 km/h, near him %5", typeOf vehicle _man, typeOf _killer, name _by, round speed vehicle _man, ((_man nearEntities 25) - [_man]) apply { [typeOf _x, round (_x distance _man), round speed _x] }];
    }];
} forEach ["B_Truck_01_ammo_F", "B_Truck_01_fuel_F"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
{ ((_x select 1) call _fnc_rec) set ["home", _baseId] } forEach (_trucks + [_plane, _other]);

// --- the places, without driving ----------------------------------------------------------------------
private _truck = (_trucks select 0) select 0;
private _fnc_places = { ([[], [1], [-1], [1, -1], [1, -1, 2]] apply { [_truck, _air, _x] call AIC_fnc_apronStop }) };
private _with = call _fnc_places;
[_id, (_with apply { _x select 0 }) isEqualTo [-1, -1, 2, 2, 0], format ["the other plane stands on the right: the left side, the tail when that is taken, then he waits (%1)", _with apply { _x select 0 }]] call AIC_T_check;
[_id, (round ((_with select 4 select 1) distance2D _air)) == AIC_APRON_WAIT, format ["he waits %1 m away", round ((_with select 4 select 1) distance2D _air)]] call AIC_T_check;
// (trucks that come from ahead of it: neither waiting nor on the way out in front of the nose)
private _back = getPosATL _truck;
_truck setPosATL (_at getPos [200, _dir + 5]);
sleep 0.5;
private _ahead = [_truck, _air, [1, -1, 2]] call AIC_fnc_apronStop;
(_air worldToModel (_ahead select 1)) params ["_wx", "_wy"];
[_id, (_ahead select 0) == 0 && { !(_wy > 0 && { abs _wx < 25 }) }, format ["a truck that comes from ahead does not wait in front of the nose (%1 m to the side, %2 m ahead)", round _wx, round _wy]] call AIC_T_check;
private _over = [_truck, _air, []] call AIC_fnc_apronStop;
private _points = (_over select 2) apply { (_air worldToModel _x) apply { round _x } };
[_id, (_over select 0) == -1 && { count _points == 1 } && { (_points select 0 select 1) > 20 }, format ["with the other plane on his side he comes from ahead on the left (place %1, over %2)", _over select 0, _points]] call AIC_T_check;
_truck setPosATL _back;
_truck setVelocity [0, 0, 0];
sleep 1;
private _away = getPosATL (_other select 0);
(_other select 0) setPosATL (_at getPos [300, _dir + 90]);
sleep 0.5;
private _alone = call _fnc_places;
[_id, (_alone apply { _x select 0 }) isEqualTo [1, -1, 1, 2, 0], format ["nobody beside it: the nearer side, then the other one, then the tail, then he waits (%1)", _alone apply { _x select 0 }]] call AIC_T_check;
// (round the tail to the far side: no point of that way lies ahead of the plane's middle)
private _far = ((_alone select 1) select 2) apply { ((_air worldToModel _x) select 1) toFixed 0 };
[_id, _far isNotEqualTo [] && { (_far findIf { (parseNumber _x) > 1 }) < 0 }, format ["to the far side he goes behind it (m ahead of its middle: %1)", _far]] call AIC_T_check;
(_other select 0) setPosATL _away;
sleep 1;

// --- who comes how close and how fast ---------------------------------------------------------------------
private _cmds = AIC_ns get "cmds";
private _realLimit = _cmds get "limitSpeed";
AIC_T_limits = createHashMap;
_cmds set ["limitSpeed", {
    params ["_v", "_kmh"];
    _v limitSpeed _kmh;
    AIC_T_limits set [hashValue _v, _kmh];
}];
// half the width and length of an aircraft; a rotor counts whole
private _fnc_half = {
    params ["_v"];
    private _turns = _v isKindOf "Helicopter";
    (if (_turns) then { boundingBoxReal _v } else { boundingBoxReal [_v, "Geometry"] }) params ["_lo", "_hi"];
    [(abs (_lo select 0)) max (_hi select 0), (abs (_lo select 1)) max (_hi select 1), _turns]
};
// outline of a lorry, 3 x 10 m
private _outline = [];
{ private _x0 = _x; { _outline pushBack [_x0, _x, 0] } forEach [-5, -2.5, 0, 2.5, 5] } forEach [-1.5, 1.5];
private _fnc_new = { createHashMapFromArray [["fast", 0], ["gap", 1e6], ["each", 1e6], ["nose", 0], ["sides", []], ["full", -1], ["ended", -1], ["last", 1e6]] };
private _seen = call _fnc_new;
// watches the trucks at some aircraft until its job is done and both have gone, or for so long
private _fnc_watch = {
    params ["_airs", "_most", ["_limits", true]];
    private _halves = _airs apply { [_x] call _fnc_half };
    private _main = _airs select 0;
    private _t = time;
    private _cycle = -100;
    private _said = 0;
    waitUntil {
        sleep 0.2;
        if (time - _cycle > 10) then {
            _cycle = time;
            [_c] call AIC_fnc_updateGroups;
            [_c] call AIC_fnc_supplyCycle;
        };
        private _busy = 0;
        {
            _x params ["_v", "_g"];
            private _r = _g call _fnc_rec;
            private _on = (_r getOrDefault ["supplyTarget", objNull]) isEqualTo _main;
            if (_on) then {
                _busy = _busy + 1;
                private _i = _forEachIndex;
                if (_r getOrDefault ["supplySide", 0] != 0) then { (_seen get "sides") pushBackUnique [_i, _r get "supplySide"] };
                if (!("supplyLeave" in _r) && { (_v distance2D (_r getOrDefault ["supplyStop", _r getOrDefault ["taskPos", [0, 0, 0]]])) < 50 }) then { _seen set ["fast", (_seen get "fast") max (abs speed _v)] };
            };
            private _points = _outline apply { _v modelToWorld _x };
            {
                private _a = _x;
                (_halves select _forEachIndex) params ["_hx", "_hy", "_turns"];
                if ((_v distance2D _a) > 45) then { continue };
                {
                    (_a worldToModel _x) params ["_mx", "_my"];
                    private _gap = if (_turns) then { ((sqrt (_mx ^ 2 + _my ^ 2)) - _hx) min ((((abs _mx) - 2) max ((abs _my) - _hy)) max 0) } else {
                        private _dx = ((abs _mx) - _hx) max 0;
                        private _dy = ((abs _my) - _hy) max 0;
                        sqrt (_dx ^ 2 + _dy ^ 2)
                    };
                    _seen set ["gap", (_seen get "gap") min _gap];
                    if ((abs _mx) < 3 && { _my > _hy } && { _my < _hy + 12 }) then { _seen set ["nose", (_seen get "nose") + 1] };
                } forEach _points;
            } forEach _airs;
        } forEach _trucks;
        _seen set ["each", (_seen get "each") min ((_trucks select 0 select 0) distance2D (_trucks select 1 select 0))];
        if ((_seen get "full") < 0 && { ([_main, false] call AIC_fnc_vehicleNeeds) isEqualTo [] } && { fuel _main > 0.8 }) then { _seen set ["full", round (time - _t)] };
        if (time - _t > 15 * (_said + 1)) then {
            _said = _said + 1;
            diag_log text format ["AIC_TEST|%1|TRACE|t%2: %3", _id, round (time - _t), _trucks apply {
                _x params ["_v", "_g"];
                private _r = _g call _fnc_rec;
                format ["%1 m from it, %2 km/h, limit %3, %4, place %5, %6 m to go, waypoint %7 of %8%9", round (_v distance2D _main), round speed _v, AIC_T_limits getOrDefault [hashValue _v, "-"], _r getOrDefault ["task", "-"], _r getOrDefault ["supplySide", "-"],
                    round (_v distance2D (_r getOrDefault ["supplyStop", _v])), currentWaypoint _g, count waypoints _g, ["", ", drives clear"] select ("supplyLeave" in _r)]
            }];
        };
        (_busy == 0 && { (_seen get "full") >= 0 }) || { time - _t > _most }
    };
    _seen set ["ended", round (time - _t)];
    if (!_limits) exitWith {};
    // (the last metres away: the limit goes when they are clear of it)
    private _t2 = time;
    private _fnc_freed = { { (AIC_T_limits getOrDefault [hashValue (_x select 0), 0]) >= 100 && { isNil { (_x select 0) getVariable "AIC_apronKmh" } } } count _trucks };
    waitUntil { sleep 1; call _fnc_freed == 2 || { time - _t2 > AIC_APRON_END + 10 } };
    _seen set ["free", call _fnc_freed];
};
private _fnc_judge = {
    params ["_what", "_sides"];
    [_id, (_seen get "full") >= 0 && { (_seen get "full") <= 200 }, format ["%1: has everything after %2 s, the trucks are clear of it after %3 s", _what, _seen get "full", _seen get "ended"]] call AIC_T_check;
    private _have = (_seen get "sides") apply { _x select 1 };
    _have sort true;
    [_id, _have isEqualTo _sides, format ["%1: each truck has a place of its own ([truck, place]: %2)", _what, _seen get "sides"]] call AIC_T_check;
    [_id, (_seen get "fast") <= 20, format ["%1: %2 km/h at most on the last 50 m", _what, round (_seen get "fast")]] call AIC_T_check;
    [_id, (_seen get "each") >= 8, format ["%1: the two never came nearer than %2 m to each other", _what, (_seen get "each") toFixed 1]] call AIC_T_check;
    [_id, (_seen get "gap") >= 1, format ["%1: no truck nearer than %2 m to wings, tail and rotor", _what, (_seen get "gap") toFixed 1]] call AIC_T_check;
    [_id, (_seen get "nose") == 0, format ["%1: none went past in front of the nose (%2 looks)", _what, _seen get "nose"]] call AIC_T_check;
    [_id, (_trucks findIf { !alive (_x select 0) || { !alive driver (_x select 0) } || { damage (_x select 0) > 0.05 } }) < 0, format ["%1: both drivers live, both trucks are whole (%2)", _what, _trucks apply { (damage (_x select 0)) toFixed 2 }]] call AIC_T_check;
    [_id, (_seen getOrDefault ["free", 0]) == 2, format ["%1: afterwards %2 of 2 trucks are as fast as before", _what, _seen getOrDefault ["free", 0]]] call AIC_T_check;
};

// --- a plane, another one beside it ------------------------------------------------------------------------
private _parkedAt = getPosATL _air;
[_id, (_air distance2D _at) < 5 && {isTouchingGround _air}, format ["setup: plane on the ground %1 m from the taxiway marker", (_air distance2D _at) toFixed 1]] call AIC_T_check;
_air setFuel 0.3;
_air setVehicleAmmo 0.1;
[[_air, _other select 0], 240] call _fnc_watch;
["a plane with another one beside it", [-1, 2]] call _fnc_judge;
[_id, alive _air && { alive (_other select 0) } && { damage _air < 0.05 } && { damage (_other select 0) < 0.05 } && { (_air distance2D _at) < 5 } && { (_air distance2D _parkedAt) < 5 },
    format ["nobody ran into a plane (damage %1 and %2, moved %3 m)", damage _air, damage (_other select 0), (_air distance2D _parkedAt) toFixed 1]] call AIC_T_check;

// --- the plane rolls while a truck is on its way ---------------------------------------------------------------------
// The first 30% refill is a top-up at base. Within AIC_TOPUP_PAUSE a repeat call needs fuel below 25%.
// Use a fresh shortage for each independent dispatch, including the later helicopter runs.
private _fuel = _trucks select 1;
[((_fuel select 1) call _fnc_rec), true] call AIC_fnc_setIdle;
(((_trucks select 0) select 1) call _fnc_rec) set ["task", "HOLD"];
(_fuel select 0) setVehiclePosition [_spots select 1, [], 0, "NONE"];
_air setFuel 0.2;
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_supplyCycle;
private _sent = (((_fuel select 1) call _fnc_rec) getOrDefault ["supplyTarget", objNull]) isEqualTo _air;
private _t0 = time;
private _rolled = 0;
while { time - _t0 < 1.5 } do {
    _air setVelocityModelSpace [0, 3, 0];
    _rolled = abs speed _air;
    sleep 0.02;
};
_air setVelocityModelSpace [0, 3, 0];
[_c] call AIC_fnc_supplyCycle;
private _after = ((_fuel select 1) call _fnc_rec) getOrDefault ["task", "-"];
_air setVelocity [0, 0, 0];
[_id, _sent && { _rolled > 5 } && { _after isNotEqualTo "SUPPLY" }, format ["a plane that rolls (%1 km/h) is not followed: the truck was sent (%2) and is free again (%3)", round _rolled, _sent, _after]] call AIC_T_check;
_air setDir _dir;
_air setPosATL _at;
sleep 2;

// --- a new order 40 m before it ------------------------------------------------------------------------------
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_other select 0];
(_trucks select 1) params ["_fv", "_fg"];
private _start = _at getPos [170, _dir + 150];
_fv setVehiclePosition [_start, [], 0, "NONE"];
_fv setDir (_start getDir _at);
[(_fg call _fnc_rec), true] call AIC_fnc_setIdle;
(((_trucks select 0) select 1) call _fnc_rec) set ["task", "HOLD"];
_air setFuel 0.2;
AIC_T_limits = createHashMap;
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_supplyCycle;
private _t = time;
waitUntil { sleep 0.2; (_fv distance2D _air) < 45 || { time - _t > 120 } };
private _slow = AIC_T_limits getOrDefault [hashValue _fv, -1];
private _d = _fv distance2D _air;
[_c, _fg, "DEFEND", _at getPos [400, _dir + 150], "", true] call AIC_fnc_issueOrder;
_t = time;
waitUntil { sleep 0.5; (AIC_T_limits getOrDefault [hashValue _fv, 0]) >= 100 || { time - _t > 30 } };
[_id, _d < 45 && { _slow == AIC_APRON_KMH } && { (AIC_T_limits getOrDefault [hashValue _fv, 0]) >= 100 }, format ["a new order %1 m before the plane: his limit (%2 km/h) is lifted %3 s later (%4)", round _d, _slow, (time - _t) toFixed 1, AIC_T_limits getOrDefault [hashValue _fv, "-"]]] call AIC_T_check;

// --- a helicopter with its rotor turning ----------------------------------------------------------------------
deleteVehicleCrew _air;
deleteVehicle _air;
sleep 1;
private _heli = ["B_Heli_Attack_01_dynamicLoadout_F", _at] call _fnc_air;
private _h = _heli select 0;
_h engineOn true;
// F50: flyInHeight 0 can leave the helicopter hovering after refuelling.
// Keep the rotor turning at this spot through both service runs and the cancellation.
private _parked = _h landAt [getPosWorld _h, "GET IN", 900, true];
[_id, _parked, "setup: the helicopter accepts the ground stop at its parking spot"] call AIC_T_check;
{
    _x params ["_v", "_g"];
    private _p = _spots select _forEachIndex;
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _v setDir (_p getDir _at);
    [(_g call _fnc_rec), true] call AIC_fnc_setIdle;
} forEach _trucks;
sleep 12;
[_c] call AIC_fnc_registerGroups;
((_heli select 1) call _fnc_rec) set ["home", _baseId];
private _turning = isEngineOn _h;
_h setFuel 0.3;
_h setVehicleAmmo 0.1;
_seen = call _fnc_new;
AIC_T_limits = createHashMap;
[[_h], 240] call _fnc_watch;
[_id, _turning && { isEngineOn _h } && { isTouchingGround _h }, format ["setup: its rotor turned all the time (%1, %2) and it stayed on the ground (%3 m high)", _turning, isEngineOn _h, ((getPosATL _h) select 2) toFixed 2]] call AIC_T_check;
["a helicopter with its rotor turning", [-1, 1]] call _fnc_judge;
[_id, alive _h && { damage _h < 0.05 }, "nobody ran into the helicopter"] call AIC_T_check;

// --- off: the same helicopter as before this setting (for comparison: how long, how fast, how near) ------------------
private _careful = _seen get "full";
(_c get "settings") set ["carefulTrucks", false];
{
    _x params ["_v", "_g"];
    private _p = _spots select _forEachIndex;
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _v setDir (_p getDir _at);
    [(_g call _fnc_rec), true] call AIC_fnc_setIdle;
} forEach _trucks;
_h setFuel 0.2;
_h setVehicleAmmo 0.1;
_seen = call _fnc_new;
AIC_T_limits = createHashMap;
sleep 1;
[[_h], 180, false] call _fnc_watch;
private _old = _seen get "full";
[_id, (_seen get "sides") isEqualTo [] && { ((values AIC_T_limits) findIf { _x < 100 }) < 0 }, format ["setting off: no places, no limit (%1, %2)", _seen get "sides", values AIC_T_limits]] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|TRACE|setting off: everything after %2 s; %6 km/h on the last 50 m, nearest %3 m to the rotor, %4 m to each other; drivers alive: %5", _id, _old, (_seen get "gap") toFixed 1, (_seen get "each") toFixed 1, { alive driver (_x select 0) } count _trucks, round (_seen get "fast")];
if (_old < 0) then { [_id, "setting off: the helicopter did not get everything, no time to compare with"] call AIC_T_skip } else {
    [_id, _careful >= 0 && { _careful <= _old + 90 }, format ["the careful way takes %1 s, the old one %2 s", _careful, _old]] call AIC_T_check;
};

// --- the commander is removed while one of them is beside the helicopter ----------------------------------------------
(_c get "settings") set ["carefulTrucks", true];
{
    _x params ["_v", "_g"];
    [(_g call _fnc_rec), true] call AIC_fnc_setIdle;
    private _p = _spots select _forEachIndex;
    _v setVehiclePosition [_p, [], 0, "NONE"];
    _v setDir (_p getDir _at);
} forEach _trucks;
_h setFuel 0.2;
_h setVehicleAmmo 0.1;
AIC_T_limits = createHashMap;
sleep 1;
private _slowOnes = [];
_t = time;
waitUntil {
    sleep 0.5;
    if ((round (time - _t)) % 10 == 0) then { [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_supplyCycle };
    _slowOnes = (_trucks apply { _x select 0 }) select { (AIC_T_limits getOrDefault [hashValue _x, -1]) == AIC_APRON_KMH };
    _slowOnes isNotEqualTo [] || { time - _t > 150 }
};
if (_slowOnes isEqualTo []) then { [_id, "no truck at the helicopter when the commander is to go"] call AIC_T_skip } else {
    [west] call AIC_fnc_removeCommander;
    _t = time;
    waitUntil { sleep 1; (_slowOnes findIf { (AIC_T_limits getOrDefault [hashValue _x, 0]) < 100 }) < 0 || { time - _t > AIC_APRON_END + 20 } };
    [_id, time - _t <= AIC_APRON_END + 20, format ["the commander is removed: the limit beside the helicopter is lifted %1 s later", round (time - _t)]] call AIC_T_check;
};

_cmds set ["limitSpeed", _realLimit];
AIC_T_limits = nil;
