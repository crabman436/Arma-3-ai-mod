// squads on foot go round the places the enemy is known to hold (AIC_fnc_footWay, AIC_fnc_walkRound, setting
// "walkRound"). First the geometry alone, then orders, then three squads with the same way of 1300 m past a place
// (radius 100 m, 60 m beside the way, nobody in it):
//   A  it is known when the order is given;
//   B  it becomes known when the squad has come 100 m;
//   C  as A, setting off: goes straight past it.
// Nobody shoots. 7 minutes at most, nearly all of it the walk
#include "\z\aic\addons\main\script_component.hpp"

private _id = "WALKROUND";
private _set = [["cacheDistance", 0], ["fortifyObjectives", false], ["useQRF", false], ["manageDynSim", false], ["useTransport", false], ["stagedAssaults", false]];
private _on = [west, _set + [["walkRound", true]]] call AIC_T_cmd;
private _off = [independent, _set] call AIC_T_cmd;
{ (_x select 0) setFriend [_x select 1, 0]; (_x select 1) setFriend [_x select 0, 0] } forEach [[west, east], [independent, east]];
// m between a way (list of points) and a place
private _fnc_least = {
    params ["_points", "_c"];
    private _least = 1e9;
    for "_i" from 1 to (count _points - 1) do {
        private _a = _points select (_i - 1);
        private _b = _points select _i;
        for "_k" from 0 to 100 do { _least = _least min (_c distance2D (vectorLinearConversion [0, 100, _k, [_a select 0, _a select 1, 0], [_b select 0, _b select 1, 0]])) };
    };
    _least
};
private _fnc_place = {
    params ["_c", "_at", "_name", "_r", "_owner"];
    private _o = [_c, _at, _name, _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};

// --- 1. two towns held at once: the places of a battle in which two squads were lost between them
// (Neochori the target, Stavros and Lakka held; m from Neochori)
// (not further north: every way has to stay on the map, outside of it nobody knows what surfaceIsWater says)
private _z = [0, 1000] call AIC_T_at;
private _target = [_on, _z, "Target", 400, sideUnknown] call _fnc_place;
private _st = _z vectorAdd [448, 704, 0];
private _la = _z vectorAdd [-220, 1395, 0];
private _s1 = _z vectorAdd [1798, 1963, 0];
private _s2 = _z vectorAdd [448, 1613, 0];
private _tid = _target get "id";
private _stavros = [_on, _st, "Stavros", 200, sideUnknown] call _fnc_place;
private _lakka = [_on, _la, "Lakka", 200, sideUnknown] call _fnc_place;
private _unknown = [_on, _s1, _z, _tid] call AIC_fnc_footWay;
[_id, (_unknown select 0) isEqualTo "DIRECT", format ["nobody knows yet that they are held: %1", _unknown]] call AIC_T_check;
{ _x set ["owner", east] } forEach [_stavros, _lakka];
{
    _x params ["_name", "_from"];
    private _w = [_on, _from, _z, _tid] call AIC_fnc_footWay;
    private _by = [_from, _w select 1, _z];
    private _far = if ((_w select 1) isEqualTo []) then { [-1, -1] } else { [[_by, _st] call _fnc_least, [_by, _la] call _fnc_least] };
    private _straight = [[[_from, _z], _st] call _fnc_least, [[_from, _z], _la] call _fnc_least];
    [_id, (_w select 0) isEqualTo "ROUND" && { selectMin _far >= 495 } && { (_w select 2) <= 2 * (_from distance2D _z) },
        format ["%1: one point keeps clear of both towns (%2 m, straight on %3 m; %4 m instead of %5)", _name, _far apply { round _x }, _straight apply { round _x }, round (_w select 2), round (_from distance2D _z)]] call AIC_T_check;
} forEach [["from the base", _s1], ["from between them", _s2]];
// a wall of towns: no way
private _wall = [-3, -2, -1, 0, 1, 2, 3] apply { [_z vectorAdd [600 * _x, 1000, 0], 500] };
private _none = [_on, _z vectorAdd [0, 2000, 0], _z, "", [_wall]] call AIC_fnc_footWay;
[_id, _none isEqualTo ["NONE", [], 0], format ["seven held towns in a row: %1", _none]] call AIC_T_check;
// the target itself is held; an assembly area 200 m before its edge, and one before another held town
private _own = [_on, _s1, _st, _stavros get "id"] call AIC_fnc_footWay;
_lakka set ["owner", sideUnknown];
private _stage = _st getPos [400, _st getDir _s1];
private _near = [_on, _s1, _stage, ""] call AIC_fnc_footWay;
[_id, (_own select 0) isEqualTo "DIRECT" && { (_near select 0) isEqualTo "DIRECT" }, format ["the held place is the target: %1; an assembly area 200 m before it: %2", _own select 0, _near select 0]] call AIC_T_check;

// an order with two legs (assembly area, then on from there): the first is clear, the second leads past a held place;
// when that place is free again and another one is held, far away, the point goes; the same when no place is held at all.
// With a wall of places in the way it keeps the point it had, and the record says that it was found for the other one
private _pair = [west, [3000, 0] call AIC_T_at, 2] call AIC_T_squad;
private _legs = [[3000, 300], [3000, 2000]] apply { _pair addWaypoint [_x call AIC_T_at, 0] };
private _before = count waypoints _pair;
private _by = [[[3060, 1200] call AIC_T_at, 500]];
private _far = [[[3000, -3000] call AIC_T_at, 500]];
private _shut = [-3, -2, -1, 0, 1, 2, 3] apply { [[3000 + 600 * _x, 1200] call AIC_T_at, 500] };
private _kept = [];
private _r2 = createHashMap;
private _said = [];
{
    _x params ["_leg", "_list"];
    if (_leg isNotEqualTo []) then { _pair setCurrentWaypoint _leg };
    sleep 0.5;
    _said pushBack [[_on, _pair, _r2, _list] call AIC_fnc_walkRound, count waypoints _pair - _before];
    if (_list isEqualTo _shut) then { _kept = +(_r2 get "walkRound") };
} forEach [[_legs select 0, _by], [_legs select 1, _by], [[], _by], [[], _far], [[], _by], [[], _shut], [[], []]];
sleep 0.5;
private _off2 = (waypointPosition [_pair, currentWaypoint _pair]) distance2D ([3000, 2000] call AIC_T_at);
[_id, _said isEqualTo [[false, 0], [true, 1], [false, 1], [true, 0], [true, 1], [false, 1], [true, 0]] && { _off2 < 5 }, format ["two legs: the first is clear, the second goes round, asked once, and the point goes when the place is free: %1; then it is on its way to a point %2 m from the target", _said, round _off2]] call AIC_T_check;
[_id, count _kept == 5 && { (_kept select 1) isEqualTo (_shut apply { _x select 0 }) } && { (_kept select 2) isNotEqualTo [] } && { (_kept select 4) isEqualTo (_by apply { _x select 0 }) },
    format ["no way round seven places: it keeps its point, found for the one before (asked about %1, found for %2)", count (_kept param [1, []]), count (_kept param [4, []])]] call AIC_T_check;
{ deleteVehicle _x } forEach (units _pair);
deleteGroup _pair;

// --- 2. what it costs: 45 orders, twelve held places, and the worst case: no way round for any of them.
// (each in one piece: a script of its own gets 3 ms a frame, and the clock would count the frames in between. The best of
// five: other programs on the PC, or other test servers, make a single run take twice as long)
private _twelve = [];
for "_i" from 0 to 11 do { _twelve pushBack [_z vectorAdd [-3000 + 550 * _i, 500 * (_i % 3), 0], 500] };
private _round = 1e6;
private _clear = 1e6;
private _t = 0;
for "_try" from 1 to 5 do {
    isNil {
        _t = diag_tickTime;
        for "_i" from 1 to 45 do { [_on, _z vectorAdd [40 * _i, 3000, 0], _z vectorAdd [20 * _i, -3000, 0], "", [_twelve]] call AIC_fnc_footWay };
        _round = _round min (1000 * (diag_tickTime - _t));
    };
    isNil {
        _t = diag_tickTime;
        for "_i" from 1 to 45 do { [_on, _z vectorAdd [40 * _i, 3000, 0], _z vectorAdd [3000, 3000, 0], "", [_twelve]] call AIC_fnc_footWay };
        _clear = _clear min (1000 * (diag_tickTime - _t));
    };
};
_t = diag_tickTime;
isNil { for "_i" from 1 to 45 do { [_on, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces } };
private _ask = 1000 * (diag_tickTime - _t) / 45;
diag_log text format ["AIC_TEST|%1|RESULT|45 orders, twelve held places: %2 ms with places in the way, %3 ms with none; the list of places %4 ms, once a cycle", _id, _round toFixed 1, _clear toFixed 1, _ask toFixed 2];
[_id, _round < 90 && { _clear < 30 }, format ["45 orders cost %1 ms at most", (_round max _clear) toFixed 1]] call AIC_T_check;
{ _x set ["owner", sideUnknown] } forEach [_stavros, _lakka];

// --- 3. orders: three squads on their way past a place, and those who belong near the enemy
private _lanes = [];
{
    _x params ["_name", "_c", "_dx"];
    private _from = [_dx, -2500] call AIC_T_at;
    private _to = [_from select 0, (_from select 1) + 1300, 0];
    private _side = _c get "side";
    private _held = [_c, [(_from select 0) + 60, (_from select 1) + 650, 0], "Held " + _name, 100, [east, sideUnknown] select (_name isEqualTo "B")] call _fnc_place;
    private _goal = [_c, _to, "Goal " + _name, 100, _side] call _fnc_place;
    private _g = [_side, _from, 6] call AIC_T_squad;
    { _x allowDamage false } forEach (units _g);
    _lanes pushBack createHashMapFromArray [["name", _name], ["c", _c], ["g", _g], ["from", _from], ["held", _held], ["goal", _goal], ["least", 1e9], ["told", -1], ["turned", -1], ["way", 0], ["early", false]];
} forEach [["A", _on, -2400], ["B", _on, 0], ["C", _off, 2400]];
// (who has the held place of lane A before him, 900 m to go past it, and another job)
private _aHeld = ((_lanes select 0) get "held") get "pos";
private _others = ["FEINT", "PATROL", "LOOKOUT", "RECON", "AMBUSH", "ATTACK"] apply {
    private _g = [west, _aHeld vectorAdd [-60, -640, 0], 2] call AIC_T_squad;
    [_x, _g]
};
sleep 1;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach [_on, _off];
{
    _x params ["_task", "_g"];
    private _r = (_on get "groupData") get (hashValue _g);
    private _past = _aHeld vectorAdd [-60, 650, 0];
    if (_task isEqualTo "ATTACK") then {
        // (its target is the held place itself)
        [_on, _g, "ATTACK", _aHeld, ((_lanes select 0) get "held") get "id", true] call AIC_fnc_issueOrder;
    } else {
        { _r set _x } forEach [["task", _task], ["taskPos", _past], ["taskTime", time], ["lastMoveTime", time], ["objective", ""], ["reconPos", _past], ["reconStart", time]];
        _g addWaypoint [_past, 0];
    };
    [_g, true] call AIC_fnc_setMarch;
    _x pushBack count waypoints _g;
} forEach _others;
{ [_x get "c", _x get "g", "DEFEND", (_x get "goal") get "pos", (_x get "goal") get "id", true] call AIC_fnc_issueOrder } forEach _lanes;
{ [_x] call AIC_fnc_monitorOrders } forEach [_on, _off];
private _fnc_point = { params ["_l"]; ((((_l get "c") get "groupData") getOrDefault [hashValue (_l get "g"), createHashMap]) getOrDefault ["walkRound", []]) param [2, []] };
private _wrong = _others select { (((_on get "groupData") getOrDefault [hashValue (_x select 1), createHashMap]) getOrDefault ["walkRound", []]) param [2, []] isNotEqualTo [] || { count waypoints (_x select 1) > (_x select 2) } };
[_id, _wrong isEqualTo [], format ["feint, patrol, lookout, scout, ambush and an attack on the held place itself keep their way (%1 do not)", _wrong apply { _x select 0 }]] call AIC_T_check;
{ private _g = _x select 1; { deleteVehicle _x } forEach (units _g); deleteGroup _g } forEach _others;
_lanes params ["_a", "_b", "_cc"];
[_id, [_a] call _fnc_point isNotEqualTo [] && { [_b] call _fnc_point isEqualTo [] } && { [_cc] call _fnc_point isEqualTo [] },
    format ["after the first look A goes round (%1), B knows of nobody (%2), C has the setting off (%3)", [_a] call _fnc_point, [_b] call _fnc_point, [_cc] call _fnc_point]] call AIC_T_check;

private _t0 = time;
private _next = 0;
private _fnc_past = { params ["_l"]; ((getPosATL leader (_l get "g")) select 1) > (((_l get "held") get "pos") select 1) + 100 };
waitUntil {
    sleep 0.5;
    {
        private _p = getPosATL leader (_x get "g");
        _x set ["least", (_x get "least") min (_p distance2D ((_x get "held") get "pos"))];
        _x set ["way", _p distance2D (_x get "from")];
        if ((_x get "turned") < 0 && { [_x] call _fnc_point isNotEqualTo [] }) then { _x set ["turned", time - _t0] };
    } forEach _lanes;
    if ((_b get "told") < 0) then {
        if ([_b] call _fnc_point isNotEqualTo []) then { _b set ["early", true] };
        if ((_b get "way") > 100) then { (_b get "held") set ["owner", east]; _b set ["told", time - _t0]; };
    };
    if (time >= _next) then { _next = time + 5; { [_x] call AIC_fnc_monitorOrders } forEach [_on, _off]; };
    (_lanes findIf { !([_x] call _fnc_past) }) < 0 || { time - _t0 > 420 }
};
{
    diag_log text format ["AIC_TEST|%1|INFO|%2: past the place %3 after %4 s, %5 m from its middle at the nearest; known after %6 s, turned after %7 s", _id, _x get "name", [_x] call _fnc_past, round (time - _t0), round (_x get "least"), round (_x get "told"), round (_x get "turned")];
} forEach _lanes;
[_id, [_a] call _fnc_past && { (_a get "least") > 350 }, format ["A: known when the order is given, the squad keeps %1 m off its middle", round (_a get "least")]] call AIC_T_check;
[_id, !(_b get "early") && { (_b get "told") > 0 } && { (_b get "turned") >= (_b get "told") } && { (_b get "turned") - (_b get "told") < 7 } && { [_b] call _fnc_past } && { (_b get "least") > 350 },
    format ["B: known when it had come 100 m, it turns %1 s later and keeps %2 m off", round ((_b get "turned") - (_b get "told")), round (_b get "least")]] call AIC_T_check;
[_id, [_cc] call _fnc_past && { (_cc get "least") < 150 }, format ["C: setting off, it walks past at %1 m", round (_cc get "least")]] call AIC_T_check;
