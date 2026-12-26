// roads round the places the enemy holds (setting "safeRoads", AIC_fnc_safeRoads): a truck with a
// squad, an armed car and a truck for the wounded go from the airfield to a place 2 to 4 km away. The
// enemy holds a place in the middle of the shortest road. They share one question, take the road round
// it and all get there. Then a place with the enemy all round it: the squad gets off before him. Before
// that: one more enemy place on the way round itself, far from the straight line, and the next way keeps clear of it
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SAFE_ROAD";
// (the independents are the enemy here: the mission's sides are friends otherwise, and a place of
// theirs would be no danger to anybody; put back at the end)
private _friendI = west getFriend independent;
independent setFriend [west, 0];
west setFriend [independent, 0];
private _fnc_friends = { independent setFriend [west, _friendI]; west setFriend [independent, _friendI]; };
private _hq = [14566, 16654, 0];
private _c = [west, [["safeRoads", true], ["useAir", false], ["useArtillery", false], ["useAirlift", false], ["dynamicSquads", false], ["cacheDistance", 0], ["manageDynSim", false], ["useRecon", false], ["fortifyObjectives", false], ["useQRF", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_place = {
    params ["_name", "_at", "_r", "_owner"];
    private _o = [_c, _at, _name, _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
([_c, _hq, "RoadHq", 250, 1, "BASE"] call AIC_fnc_addObjective) set ["owner", west];
// the engine's own way
private _fnc_path = {
    params ["_a", "_b"];
    private _box = [[]];
    private _agent = calculatePath ["wheeled_APC", "SAFE", _a, _b];
    _agent setVariable ["AIC_T_path", _box];
    _agent addEventHandler ["PathCalculated", {
        params ["_agent", "_path"];
        private _box = _agent getVariable ["AIC_T_path", [[]]];
        if (count _path > count (_box select 0)) then { _box set [0, _path] };
    }];
    private _until = time + 20;
    waitUntil { sleep 0.25; (_box select 0) isNotEqualTo [] || { time > _until } };
    _box select 0
};
private _fnc_ask = {
    params ["_a", "_b"];
    private _dangers = [_c, _a, _b, true] call AIC_fnc_roadDangers;
    private _answer = ["WAIT", [], 0];
    private _until = time + 200;
    while { (_answer select 0) isEqualTo "WAIT" && { time < _until } } do {
        _answer = [_c, _a, _b, _dangers] call AIC_fnc_safeRoute;
        if ((_answer select 0) isEqualTo "WAIT") then { sleep 0.25 };
    };
    _answer + [count _dangers]
};

// a place with a road round the middle of the shortest one
private _start = [_hq, 150] call AIC_fnc_roadPos;
private _mid = createHashMap;
private _target = [];
private _t = time;
{
    _x params ["_name", "_to"];
    private _t0 = time;
    private _to = [_to, 200] call AIC_fnc_roadPos;
    private _path = [_start, _to] call _fnc_path;
    if (count _path < 3) then { continue };
    private _m = 0;
    for "_i" from 1 to (count _path - 1) do { _m = _m + ((_path select _i) distance2D (_path select (_i - 1))) };
    private _half = 0;
    private _at = [];
    for "_i" from 1 to (count _path - 1) do {
        _half = _half + ((_path select _i) distance2D (_path select (_i - 1)));
        if (_half > _m / 2) exitWith { _at = +(_path select _i) };
    };
    _at set [2, 0];
    private _o = ["Mid" + _name, _at, 100, independent] call _fnc_place;
    ([_start, _to] call _fnc_ask) params ["_state", "_via", "_long", "_n"];
    diag_log text format ["AIC_TEST|%1|INFO|%2: %3 m by %4 points, enemy at %5: %6 %7, %8 m, %9 dangers, answer after %10 s", _id, _name, round _m, count _path, mapGridPosition _at, _state, _via apply { mapGridPosition _x }, round _long, _n, round (time - _t0)];
    if (_state isEqualTo "VIA" && { _long < 6000 }) exitWith { _mid = _o; _target = _to };
    _o set ["owner", west];
} forEach [["Stavros", [12950, 15041, 0]], ["Athira", [14039, 18728, 0]], ["Lakka", [12282, 15732, 0]], ["Anthrakia", [16584, 16104, 0]], ["Telos", [16207, 17296, 0]], ["Neochori", [12502, 14337, 0]]];
[_id, _target isNotEqualTo [], format ["there is a place with a road round the enemy (after %1 s)", round (time - _t)]] call AIC_T_check;
if (_target isEqualTo []) exitWith { call _fnc_friends; };
private _place = _mid get "pos";
private _keep = (_mid get "radius") + AIC_ROAD_OFF;
private _own = ["RoadTarget", _target, 150, west] call _fnc_place;

// --- a place that is attacked counts too while nobody has seen who holds it
private _fnc_counts = {
    params ["_owner", "_attacked"];
    _mid set ["owner", _owner];
    _c set ["assaults", createHashMapFromArray ([[], [[_mid get "id", createHashMapFromArray [["id", _mid get "id"]]]]] select _attacked)];
    private _n = { (_x select 0) isEqualTo _place } count ([_c, _start, _target] call AIC_fnc_roadDangers);
    _mid set ["owner", independent];
    _c set ["assaults", createHashMap];
    _n
};
private _counts = [[sideUnknown, true], [sideUnknown, false], [west, true], [independent, false]] apply { _x call _fnc_counts };
[_id, _counts isEqualTo [1, 0, 0, 1], format ["on that road the place counts as a danger when it is attacked and nobody knows its owner, or an enemy holds it (attacked %1, not attacked %2, ours %3, the enemy's %4)", _counts select 0, _counts select 1, _counts select 2, _counts select 3]] call AIC_T_check;

// --- an enemy place on the way round itself: the next answer keeps clear of it, or there is none. (The map of
// t_shut_road: to the far side of Neochori, with the enemy there and beside it. The way round leads so far out
// that a place on it is not among those near the straight line: tanks sent round one village drove through the next)
_mid set ["owner", west];
private _nPos = [12502, 14337, 0];
private _nGoal = [_nPos getPos [850, 222], 200] call AIC_fnc_roadPos;
private _sides = [["DetourTarget", _nPos, 400, independent] call _fnc_place];
{
    private _out = _x;
    { _sides pushBack ([format ["DetourSide%1_%2", _out, _x], _nPos getPos [_out + 200, (_hq getDir _nPos) + _x], 250, independent] call _fnc_place) } forEach [90, -90];
} forEach (AIC_ROUTE_OUT select [0, 2]); // (the way farthest out is open)
private _added = [];
private _beyond = 0;
private _through = [];
private _states = [];
for "_try" from 1 to 6 do {
    ([_start, _nGoal] call _fnc_ask) params ["_state", "_via", "_long"];
    _states pushBack [_state, _via apply { mapGridPosition _x }, round _long];
    if (_state isNotEqualTo "VIA") exitWith {};
    private _on = [_via select 0, _nGoal] call _fnc_path;
    private _way = ([_start, _via select 0] call _fnc_path) + _on;
    {
        private _p = _x get "pos";
        private _m = selectMin (_way apply { _x distance2D _p });
        // (100 + AIC_ROAD_OFF, less near the start and the goal; 50 m for a road that is measured again)
        if (_m < (400 min (0.8 * ((_p distance2D _start) min (_p distance2D _nGoal)))) - 50) then { _through pushBack [_try, mapGridPosition _p, round _m] };
    } forEach _added;
    // the point itself, then the middle of the road behind it
    private _new = +(if (_try % 2 == 1 || { count _on < 3 }) then { _via select 0 } else { _on select (floor (count _on / 2)) });
    _new set [2, 0];
    _added pushBack ([format ["DetourOn%1", _try], _new, 100, independent] call _fnc_place);
    if (([_c, _start, _nGoal] call AIC_fnc_roadDangers) findIf { (_x select 0) isEqualTo _new } < 0) then { _beyond = _beyond + 1 };
};
[_id, _through isEqualTo [] && { (_states select 0 select 0) isEqualTo "VIA" } && { !((_states select -1 select 0) isEqualTo "WAIT") }, format ["an enemy place on the way round: the next way keeps clear of it, or there is none (%1, through one %2)", _states, _through]] call AIC_T_check;
[_id, _beyond > 0, format ["(%1 of these %2 places are not near the straight line)", _beyond, count _added]] call AIC_T_check;
{ _x set ["owner", west] } forEach (_sides + _added);
_mid set ["owner", independent];

// --- they set out
private _fnc_on = { params ["_cls", "_m", "_dir"]; [_cls, [_hq getPos [_m, _dir], 150] call AIC_fnc_roadPos] call AIC_T_veh };
(["B_Truck_01_transport_F", 40, 0] call _fnc_on) params ["_truck", "_tGrp"];
(["B_MRAP_01_hmg_F", 110, 90] call _fnc_on) params ["_car", "_cGrp"];
(["B_Truck_01_transport_F", 150, 180] call _fnc_on) params ["_help", "_hGrp"];
(["B_Truck_01_transport_F", 190, 270] call _fnc_on) params ["_truck2", "_tGrp2"];
private _squad = [west, _truck getPos [25, 90], 8] call AIC_T_squad;
private _squad2 = [west, _truck2 getPos [25, 90], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c set ["routes", createHashMap];
private _tRec = _tGrp call _fnc_rec;
private _cRec = _cGrp call _fnc_rec;
private _hRec = _hGrp call _fnc_rec;
private _wps = count waypoints _tGrp;
private _ok = [
    [_c, _tGrp, _squad, _target, "DEFEND", _target, _own get "id"] call AIC_fnc_orderTransport,
    [_c, _cGrp, "DEFEND", _target, _own get "id", true] call AIC_fnc_issueOrder,
    [_c, _hRec, "EVAC", _target, 150] call AIC_fnc_errandStart
];
[_id, _ok isEqualTo [true, true, true], format ["the three have their orders %1", _ok]] call AIC_T_check;
private _drop = +(_tRec get "dropPos");
private _limit = (_squad call _fnc_rec) get "rideLimit";
_t = time;
waitUntil { sleep 0.5; (_c getOrDefault ["roadsAsked", []]) isEqualTo [] || { time - _t > 200 } };
private _fnc_via = { ((_this getOrDefault ["roadVia", []]) param [1, []]) apply { mapGridPosition _x } };
private _vias = [_tRec, _cRec, _hRec] apply { _x call _fnc_via };
[_id, _vias findIf { _x isEqualTo [] } < 0, format ["all three are led round it after %1 s: %2", round (time - _t), _vias]] call AIC_T_check;
[_id, count (_c get "routes") <= 2, format ["%1 question(s) for the three", count (_c get "routes")]] call AIC_T_check;
private _iU = _tRec get "wpUnload";
[_id, waypointType [_tGrp, _iU] isEqualTo "TR UNLOAD" && { ((waypointPosition [_tGrp, _iU]) distance2D _drop) < 30 } && { _iU == (_tRec get "wpLoad") + 2 } && { (waypointType [_tGrp, _tRec get "wpLoad"]) isEqualTo "LOAD" },
    format ["the truck picks up, drives past the point and lets them out (%1)", (waypoints _tGrp) apply { waypointType _x }]] call AIC_T_check;
[_id, ((_squad call _fnc_rec) get "rideLimit") >= _limit && { ((_hRec get "errand") getOrDefault ["via", []]) isNotEqualTo [] }, format ["the ride may take longer (%1 s, before %2 s), the errand knows the way back", (_squad call _fnc_rec) get "rideLimit", _limit]] call AIC_T_check;

// --- a truck that is to tow a broken car home from there goes round it as well (AIC_fnc_towCycle)
(["B_MRAP_01_F", [_target, 100] call AIC_fnc_roadPos] call AIC_T_veh) params ["_broken", "_bGrp"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_towCycle;
{ if ("wheel" in (toLowerANSI _x)) then { _broken setHitPointDamage [_x, 1] } } forEach ((getAllHitPointsDamage _broken) param [0, []]);
_broken setHitPointDamage ["HitEngine", 0.95];
sleep 1;
private _wRec = _tGrp2 call _fnc_rec;
[_wRec, true] call AIC_fnc_setIdle;
[_c] call AIC_fnc_towCycle;
private _tows = "tow" in _wRec;
_t = time;
waitUntil { sleep 0.5; (_c getOrDefault ["roadsAsked", []]) isEqualTo [] || { time - _t > 200 } };
if (_tows) then {
    [_id, (_wRec call _fnc_via) isNotEqualTo [], format ["a truck that goes to tow a car home is led round it as well (after %1 s: %2)", round (time - _t), _wRec call _fnc_via]] call AIC_T_check;
} else { [_id, format ["no truck goes for the broken car (%1 m away, can move: %2)", round (_truck2 distance2D _broken), canMove _broken]] call AIC_T_skip };
[_wRec, true] call AIC_fnc_setIdle;
{ deleteVehicle _x } forEach ((units _bGrp) + [_broken]);
[_c] call AIC_fnc_towCycle;

// --- the enemy all round another place
_mid set ["owner", west];
private _far = [[12502, 14337, 0], 200] call AIC_fnc_roadPos;
if ((_far distance2D _target) < 500) then { _far = [[14039, 18728, 0], 200] call AIC_fnc_roadPos };
private _own2 = ["RoadFar", _far, 100, west] call _fnc_place;
private _ring = [0, 45, 90, 135, 180, 225, 270, 315] apply { [format ["Ring%1", _x], _far getPos [700, _x], 150, independent] call _fnc_place };
[_c, _tGrp2, _squad2, _far, "DEFEND", _far, _own2 get "id"] call AIC_fnc_orderTransport;
private _tRec2 = _tGrp2 call _fnc_rec;
private _drop2 = +(_tRec2 get "dropPos");
private _t2 = time;
private _fnc_ringGap = { private _p = _this; selectMin (_ring apply { (_p distance2D (_x get "pos")) - (_x get "radius") }) };

// --- on the way
private _near = [1e9, 1e9, 1e9];
private _there = [-1, -1, -1];
private _gap2 = 1e9;
private _out2 = [];
private _asked2 = -1;
private _cycle = -100;
private _log = time;
_t = time;
waitUntil {
    sleep 1;
    if (time - _cycle > 12) then {
        _cycle = time;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_transportCycle;
        [_c] call AIC_fnc_freeVehicles;
        [_c] call AIC_fnc_monitorOrders;
    };
    // (on the way there only: the place in the middle is ours by now, and the truck may drive home through it)
    {
        if ((_there select _forEachIndex) < 0) then { _near set [_forEachIndex, (_near select _forEachIndex) min (_x distance2D _place)] };
    } forEach [_truck, _car, _help];
    if ((_there select 0) < 0 && { ((units _squad) findIf { alive _x && { !isNull objectParent _x } }) < 0 } && { ((leader _squad) distance2D _drop) < 300 }) then { _there set [0, round (time - _t)] };
    if ((_there select 1) < 0 && { (_car distance2D _target) < 350 }) then { _there set [1, round (time - _t)] };
    if ((_there select 2) < 0 && { (_help distance2D _target) < 200 }) then { _there set [2, round (time - _t)] };
    if (_asked2 < 0 && { (_c getOrDefault ["roadsAsked", []]) isEqualTo [] }) then { _asked2 = time - _t2 };
    if (_out2 isEqualTo []) then {
        if ((_truck2 distance2D _hq) > 400) then { _gap2 = _gap2 min ((getPosATL _truck2) call _fnc_ringGap) };
        if ((_truck2 distance2D _hq) > 700 && { ((units _squad2) findIf { alive _x && { !isNull objectParent _x } }) < 0 }) then { _out2 = [round (time - _t2), getPosATL (leader _squad2)] };
    };
    if (time - _log > 20) then {
        _log = time;
        diag_log text format ["AIC_TEST|%1|INFO|t=%2 m to the enemy %3, to the target %4, arrived %5; second truck %6 m from its pickup, %7 m to the ring", _id, round (time - _t), [_truck, _car, _help] apply { round (_x distance2D _place) }, [_truck, _car, _help] apply { round (_x distance2D _target) }, _there, round (_truck2 distance2D _hq), round ((getPosATL _truck2) call _fnc_ringGap)];
    };
    ((_there findIf { _x < 0 }) < 0 && { _out2 isNotEqualTo [] }) || { time - _t > 420 }
};
[_id, (_there findIf { _x < 0 }) < 0, format ["squad, car and truck are there after %1 s", _there]] call AIC_T_check;
[_id, selectMin _near > _keep - 60, format ["none of them came near the enemy: %1 m at least (the shortest road leads through him, %2 m to keep)", _near apply { round _x }, _keep]] call AIC_T_check;
private _new = _tRec2 getOrDefault ["dropPos", _drop2];
[_id, _out2 isNotEqualTo [], format ["no road leads round the ring: the second squad is out after %1 s (answer after %2 s)", _out2 param [0, -1], round _asked2]] call AIC_T_check;
[_id, _out2 isNotEqualTo [] && { _gap2 > AIC_ROAD_OFF - 60 } && { ((_out2 select 1) distance2D _far) < AIC_ROAD_WALK + 200 }, format ["before the enemy: %1 m from his places at least, %2 m to go, its drop was %3 m from the place", round _gap2, if (_out2 isEqualTo []) then { -1 } else { round ((_out2 select 1) distance2D _far) }, round (_drop2 distance2D _far)]] call AIC_T_check;
// the same order again (GO, the reserve goes in, "stuck"): it walks on and is not driven past the enemy by the
// truck that has just let it off. Without the note of it the truck would come
private _fnc_free = { [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_transportCycle; (_tRec2 getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT" };
_t = time;
waitUntil { sleep 3; (call _fnc_free) || { time - _t > 60 } };
private _sRec2 = _squad2 call _fnc_rec;
(_c get "settings") set ["transportMinDistance", 600];
// (on its way home it takes nobody, and it would walk for that reason alone)
[_tRec2, true] call AIC_fnc_setIdle;
// (nor does it take a truck that has driven too far by now, while the others were waited for: beside the squad again)
private _beside = [getPosATL leader _squad2, 150] call AIC_fnc_roadPos;
_truck2 setVehiclePosition [_beside, [], 0, "NONE"];
sleep 2;
private _tasks = [_tRec2, _sRec2] apply { _x getOrDefault ["task", ""] };
[_c, _squad2, "DEFEND", _far, _own2 get "id", true] call AIC_fnc_issueOrder;
[_id, (_sRec2 getOrDefault ["task", ""]) isEqualTo "DEFEND" && { "roadWalk" in _sRec2 }, format ["the same order again: it walks the rest, %1 m (%2, before %3)", round ((leader _squad2) distance2D _far), _sRec2 getOrDefault ["task", ""], _tasks]] call AIC_T_check;
_sRec2 deleteAt "roadWalk";
[_c, _squad2, "DEFEND", _far, _own2 get "id", true] call AIC_fnc_issueOrder;
[_id, (_sRec2 getOrDefault ["task", ""]) isEqualTo "TRANSPORTED", format ["(without the note it would ride again: %1)", _sRec2 getOrDefault ["task", ""]]] call AIC_T_check;
[_id, ({ alive _x } count [_truck, _car, _help, _truck2]) == 4, "all vehicles are whole"] call AIC_T_check;
call _fnc_friends;
