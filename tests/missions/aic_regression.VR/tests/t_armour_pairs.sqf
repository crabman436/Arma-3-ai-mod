// armour in twos (setting "armourPairs", AIC_fnc_armourPair, AIC_fnc_followWatch): two tanks of an
// assault stay together and near the place only one of them moves at a time, on the way to overwatch
// and behind a squad; and a tank carries a squad only when nothing else can come (AIC_fnc_findTransport)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "ARMOUR";
private _c = [west, [["armourPairs", true], ["tanksWithInfantry", true], ["useArtillery", false], ["useAir", false], ["nightAssaults", false], ["dynamicSquads", false], ["transportWaves", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _set = _c get "settings";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };

// ---------------------------------------------------------------- no taxis
private _p = [-3000, -3000] call AIC_T_at;
private _far = _p vectorAdd [2600, 0, 0];
private _squad = [west, _p, 6] call AIC_T_squad;
(["B_MBT_01_cannon_F", _p vectorAdd [0, 200, 0]] call AIC_T_veh) params ["_taxi", "_taxiG"];
(["B_Truck_01_transport_F", _p vectorAdd [0, 700, 0]] call AIC_T_veh) params ["_truck", "_truckG"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_ride = { _c deleteAt "transportPool"; ([_c, _squad, _far] + _this) call AIC_fnc_findTransport };
[_id, ([] call _fnc_ride) isEqualTo _truckG, "a truck 700 m away carries the squad, not the tank 200 m away"] call AIC_T_check;
_set set ["armourPairs", false];
[_id, ([] call _fnc_ride) isEqualTo _taxiG, "with the setting off the nearer tank does"] call AIC_T_check;
_set set ["armourPairs", true];
_truck setFuel 0;
[_id, isNull ([] call _fnc_ride) && { ([-1, [], true] call _fnc_ride) isEqualTo _taxiG }, "without the truck there is only the tank, and only for who asks for one"] call AIC_T_check;
_c deleteAt "transportPool";
[_c, _squad, "REINFORCE", _far, "", true] call AIC_fnc_issueOrder;
private _r = _squad call _fnc_rec;
[_id, (_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED" && { (_r getOrDefault ["transport", grpNull]) isEqualTo _taxiG }, format ["an order for them takes it after all (%1)", _r getOrDefault ["task", ""]]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x; } forEach [_taxi, _truck];
{ deleteVehicle _x; } forEach units _squad;
sleep 1;

// ---------------------------------------------------------------- who goes in: pairs are not split up
private _fnc_objective = {
    params ["_pos", "_name", "_urban"];
    private _o = [_c, _pos, _name, 150, 1, "TOWN", true, 0] call AIC_fnc_addObjective;
    _o set ["owner", east];
    _o set ["urban", _urban];
    _o
};
private _t1 = [2500, -2500] call AIC_T_at;
private _o1 = [_t1, "Five", true] call _fnc_objective;
private _inf = [0, 60] apply { [west, _t1 vectorAdd [_x, -700, 0], 6] call AIC_T_squad };
private _five = [0, 1, 2, 3, 4] apply { ["B_MBT_01_cannon_F", _t1 vectorAdd [_x * 40 - 80, -900, 0]] call AIC_T_veh };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "ATTACK", _t1, _o1 get "id", true] call AIC_fnc_issueOrder; } forEach (_inf + (_five apply { _x select 1 }));
private _a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_o1 get "id", createHashMap];
private _twos = (_a getOrDefault ["armour", []]) apply { _x get "groups" };
[_id, count (_twos select { count _x == 2 }) == 2 && { count (_twos select { count _x == 1 }) == 1 }, format ["five tanks are two pairs and one alone (%1)", _twos apply { count _x }]] call AIC_T_check;
// (the one that is alone is the first of them, equal ones are asked in the order of their hash: it
// does not take the place of a pair)
private _hashes = _five apply { hashValue (_x select 1) };
_hashes sort false;
private _sorted = _hashes apply { private _h = _x; (_five select (_five findIf { (hashValue (_x select 1)) isEqualTo _h })) select 1 };
_a set ["armour", [[0], [1, 2], [3, 4]] apply {
    private _groups = _x apply { _sorted select _x };
    createHashMapFromArray [["groups", _groups], ["recs", _groups apply { _x call _fnc_rec }]]
}];
_twos = (_a get "armour") apply { _x get "groups" };
_a set ["state", "GO"];
_a set ["goTime", time];
[_c] call AIC_fnc_assaultCycle;
private _roles = _a getOrDefault ["roles", createHashMap];
private _with = (_five apply { _x select 1 }) select { (_roles getOrDefault [hashValue _x, ""]) isEqualTo "SUPPORT" };
[_id, count _with == 2 && { (_twos findIf { (_x select 0) in _with && { (_x param [1, grpNull]) in _with } }) >= 0 }, format ["one pair goes in behind the squads (%1)", _five apply { _roles getOrDefault [hashValue (_x select 1), ""] }]] call AIC_T_check;
private _pairs = _a getOrDefault ["pairs", createHashMap];
[_id, count _with == 2 && { !isNull (_pairs getOrDefault [hashValue (_with select 0), grpNull]) } && { (_pairs get (hashValue (_with select 0))) isEqualTo (_pairs get (hashValue (_with select 1))) }, "both behind the same squad"] call AIC_T_check;
(_c get "assaults") deleteAt (_o1 get "id");
{ deleteVehicleCrew (_x select 0); deleteVehicle (_x select 0); } forEach _five;
{ { deleteVehicle _x; } forEach units _x; } forEach _inf;
sleep 1;

// ---------------------------------------------------------------- in turns to overwatch
private _t2 = [2500, 2500] call AIC_T_at;
private _o2 = [_t2, "Two", false] call _fnc_objective;
_squad = [west, _t2 vectorAdd [0, -420, 0], 8] call AIC_T_squad;
private _tanks = [-250, 250] apply { ["B_MBT_01_cannon_F", _t2 vectorAdd [_x, -1000, 0]] call AIC_T_veh };
{ (_x select 0) setDir 0; } forEach _tanks;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _groups = _tanks apply { _x select 1 };
{ [_c, _x, "ATTACK", _t2, _o2 get "id", true] call AIC_fnc_issueOrder; } forEach ([_squad] + _groups);
private _apart = { params ["_key"]; private _at = _groups apply { (_x call _fnc_rec) getOrDefault [_key, []] }; if ((_at findIf { count _x < 2 }) >= 0) then { 1e4 } else { (_at select 0) distance2D (_at select 1) } };
private _d = ["stagePos"] call _apart;
[_id, _d > 20 && { _d < 150 }, format ["their places at the assembly area are %1 m apart", round _d]] call AIC_T_check;
// (the attack goes in from there: 500 m apart, as they were placed, they do not wait for each other)
{
    private _at = ((_x select 1) call _fnc_rec) getOrDefault ["stagePos", []];
    if (count _at >= 2) then { (_x select 0) setPosATL [_at select 0, _at select 1, 0.2]; (_x select 0) setDir (_at getDir _t2); };
} forEach _tanks;
sleep 2;
_a = (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_o2 get "id", createHashMap];
_a set ["state", "GO"];
_a set ["goTime", time];
[_c] call AIC_fnc_assaultCycle;
_d = ["overwatchPos"] call _apart;
[_id, _d > 20 && { _d < 150 }, format ["on overwatch %1 m", round _d]] call AIC_T_check;
(_tanks apply { _x select 0 }) params ["_v1", "_v2"];
private _range = 150 + AIC_PAIR_RANGE;
// looks once a second until both are done: [both move, only one, m apart at most] near the place
private _fnc_watch = {
    params ["_max", "_done"];
    private _both = 0;
    private _one = [0, 0];
    private _gap = 0;
    private _t = time;
    private _next = time + 15;
    waitUntil {
        sleep 1;
        if (time > _next) then {
            _next = time + 15;
            diag_log text format ["AIC_TEST|ARMOUR|INFO|t=%1: %2, %3 m apart", round (time - _t), [_v1, _v2] apply { format ["%1 m (%4 m to go) %2 km/h%3", round (_x distance2D _t2), round (speed _x), ["", " held"] select (_x getVariable ["AIC_followHeld", false]), round (_x distance2D (((group driver _x) call _fnc_rec) getOrDefault ["overwatchPos", [0, 0]]))] }, round (_v1 distance2D _v2)];
            [_c] call AIC_fnc_updateGroups;
            [_c, _a, [_squad] + _groups apply { _x call _fnc_rec }] call AIC_fnc_closeSupport;
        };
        if (([_v1, _v2] findIf { (_x distance2D _t2) < _range }) >= 0 && { (_v1 distance2D _v2) < AIC_PAIR_APART }) then {
            private _go = [_v1, _v2] apply { (abs (speed _x)) > 5 };
            if ((_go select 0) && { _go select 1 }) then { _both = _both + 1 } else { { if (_x) then { _one set [_forEachIndex, (_one select _forEachIndex) + 1] } } forEach _go };
            _gap = _gap max (_v1 distance2D _v2);
        };
        call _done || { time - _t > _max }
    };
    [_both, _one, round _gap, round (time - _t)]
};
private _there = { (_groups findIf { ((leader _x) distance2D ((_x call _fnc_rec) getOrDefault ["overwatchPos", [0, 0]])) > 60 }) < 0 };
([240, _there] call _fnc_watch) params ["_both", "_one", "_gap", "_took"];
[_id, call _there, format ["both are on overwatch after %1 s", _took]] call AIC_T_check;
[_id, (_one select 0) > 5 && { (_one select 1) > 5 } && { _both <= 0.2 * (_both + (_one select 0) + (_one select 1)) }, format ["near the place one moves at a time (alone %1 looks, both %2)", _one, _both]] call AIC_T_check;
// (up to 70 m side by side, their places at the assembly area, and AIC_PAIR_AHEAD = 80 m ahead at the look at
// which a turn ends, then the way to stop, about 30 m. It must not grow from turn to turn: from AIC_PAIR_APART =
// 250 m on they do not wait for each other any more)
[_id, _gap < 150, format ["never more than %1 m apart", _gap]] call AIC_T_check;
// (it ends for a tank within 45 m of its place: AIC_fnc_followWatch looks every AIC_FOLLOW_PERIOD s, and is
// gone one look later)
private _fnc_off = { (_groups apply { (leader _x) distance2D ((_x call _fnc_rec) getOrDefault ["overwatchPos", [0, 0]]) }) apply { round _x } };
private _t = time;
waitUntil { sleep 1; selectMax (call _fnc_off) < 45 || { time - _t > 20 } };
_took = round (time - _t);
sleep (2 * AIC_FOLLOW_PERIOD + 2);
private _held = [_v1, _v2] apply { _x getVariable ["AIC_followHeld", false] };
private _watched = _groups apply { _x getVariable ["AIC_followWatch", false] };
[_id, !(true in _held) && { !(true in _watched) }, format ["then nobody holds them any more (held %1, watched %2, %3 m from their places, there after %4 s more)", _held, _watched, call _fnc_off, _took]] call AIC_T_check;

// ---------------------------------------------------------------- in turns behind a squad
{ (_a get "roles") set [hashValue _x, "SUPPORT"]; [_c, _x, "ATTACK", _t2, _o2 get "id", true] call AIC_fnc_issueOrder; } forEach _groups;
{ _x setPosATL ((getPosATL _v1) getPos [90, (_v1 getDir _t2) + 4 * _forEachIndex]); } forEach (units _squad);
[_squad] call AIC_fnc_clearWaypoints;
private _wp = _squad addWaypoint [_t2 getPos [150, _v1 getDir _t2], 0];
_wp setWaypointType "MOVE";
_wp setWaypointSpeed "LIMITED";
_squad setBehaviour "AWARE";
[_c, _a, [_squad] + _groups apply { _x call _fnc_rec }] call AIC_fnc_closeSupport;
([90, { false }] call _fnc_watch) params ["_both", "_one", "_gap"];
[_id, (_groups findIf { (((_x getVariable ["AIC_follow", []]) param [0, grpNull])) isNotEqualTo _squad }) < 0, "both follow the squad"] call AIC_T_check;
[_id, (_one select 0) + (_one select 1) > 10 && { _both <= 0.2 * (_both + (_one select 0) + (_one select 1)) } && { _gap < 150 }, format ["and take turns there too (alone %1 looks, both %2, %3 m apart at most)", _one, _both, _gap]] call AIC_T_check;
private _m = leader _squad;
private _dist = [_v1, _v2] apply { round (_x distance2D _m) };
[_id, selectMax _dist < 220, format ["%1 m behind it", _dist]] call AIC_T_check;

// ---------------------------------------------------------------- the other one has another partner by now
private _g1 = _groups select 0;
private _g2 = _groups select 1;
private _old = createHashMapFromArray [["groups", +_groups], ["recs", _groups apply { _x call _fnc_rec }], ["range", _range], ["mover", _g2], ["waits", grpNull]];
[_g1] call AIC_fnc_clearWaypoints;
_wp = _g1 addWaypoint [_t2, 0];
_wp setWaypointType "MOVE";
_g2 setVariable ["AIC_follow", [_squad, _t2, _g2 call _fnc_rec, false, [], createHashMapFromArray [["groups", [_g2]], ["recs", [_g2 call _fnc_rec]]]]];
_g1 setVariable ["AIC_follow", [grpNull, _t2, _g1 call _fnc_rec, false, _t2, _old]];
if !(_g1 getVariable ["AIC_followWatch", false]) then {
    _g1 setVariable ["AIC_followWatch", true];
    [_g1] spawn AIC_fnc_followWatch;
};
private _from = getPosATL _v1;
_t = time;
waitUntil { sleep 1; (_v1 distance2D _from) > 15 || { time - _t > 75 } };
[_id, (_v1 distance2D _from) > 15, format ["one whose partner goes with somebody else does not wait for him for good (%1 m after %2 s)", round (_v1 distance2D _from), round (time - _t)]] call AIC_T_check;

// ---------------------------------------------------------------- one is lost
_v2 setDamage 1;
sleep 1;
[_id, ([_a, _groups select 0, (_groups select 0) call _fnc_rec] call AIC_fnc_armourPair) isEqualTo [], "the one that is left is alone"] call AIC_T_check;
