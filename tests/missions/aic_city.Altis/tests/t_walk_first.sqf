// whoever has an order sets off on foot at once and the truck comes after him (setting "walkFirst"). In final-long squads stood
// 81 squad-minutes with an attack order in hand: until a truck was free, and until it was beside them. Three cases at once,
// one side each (they are friends here), about 15 min:
// 1. 3.7 km to go, the only truck 3 km away: today's way (west, setting off) and the new one (independent) side by side
// 2. every vehicle is out (east): it does not wait for one, and arrives on foot
// 3. an enemy near while the truck comes (east, after 2): nobody gets in and nobody stands about; when he is gone they ride
#include "\z\aic\addons\main\script_component.hpp"
private _id = "WALKFIRST";
private _sides = [west, independent, east];
{ private _a = _x; { if (_a isNotEqualTo _x) then { _a setFriend [_x, 1] } } forEach _sides } forEach _sides;
private _set = [["ridesForAttack", true], ["transportWaves", true], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useHeadlessClients", false], ["manageDynSim", false],
    ["cacheDistance", 0], ["fortifyObjectives", false]];
private _today = [west, _set + [["walkFirst", false]]] call AIC_T_cmd;
private _new = [independent, _set + [["walkFirst", true]]] call AIC_T_cmd;
private _east = [east, _set + [["walkFirst", true]]] call AIC_T_cmd;
private _cmds = [_today, _new, _east];
private _fnc_rec = { params ["_c", "_g"]; (_c get "groupData") getOrDefault [hashValue _g, createHashMap] };
// the same truck for every side
private _fnc_truck = {
    params ["_side", "_pos"];
    private _v = createVehicle ["B_Truck_01_transport_F", _pos, [], 0, "NONE"];
    private _g = [_side, _pos getPos [8, 90], 1] call AIC_T_squad;
    _g addVehicle _v;
    (leader _g) assignAsDriver _v;
    (leader _g) moveInDriver _v;
    [_v, _g]
};
// a road so far from a place, in the first direction that has one
private _fnc_road = {
    params ["_from", "_m", "_dirs"];
    private _all = (_dirs apply { [_from getPos [_m, _x], 300] call AIC_fnc_roadPos }) select { !surfaceIsWater _x && { isOnRoad _x } && { abs ((_x distance2D _from) - _m) < (0.13 * _m) max 250 } };
    _all param [0, []]
};
private _fnc_town = {
    params ["_c", "_pos", "_name", "_owner", ["_base", false]];
    private _o = if (_base) then { [_c, _pos, _name, 300, 5, "BASE", true, 0] call AIC_fnc_addObjective } else { [_c, _pos, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective };
    _o set ["owner", _owner];
    _o
};

// ---------------------------------------------------------------- what is watched
private _watched = [];
private _threat = []; // the squad that has an enemy near, and where he is seen from it
private _said = time;
private _fnc_watch = {
    params ["_name", "_c", "_g", "_v", "_obj"];
    private _l = leader _g;
    private _w = createHashMapFromArray [["name", _name], ["c", _c], ["g", _g], ["v", _v], ["goal", _obj get "pos"], ["t0", time], ["left0", _l distance2D (_obj get "pos")], ["nearer", -1],
        ["aboard", -1], ["there", -1], ["stood", 0], ["halt", -1], ["haltAt", -1], ["rode", false], ["last", getPosATL _l], ["lastT", time]];
    _watched pushBack _w;
    [_c, _g, "ATTACK", _obj get "pos", _obj get "id"] call AIC_fnc_issueOrder;
    _w
};
private _fnc_s = { round (time - (_this get "t0")) };
private _fnc_tick = {
    sleep 4;
    if (_threat isNotEqualTo []) then {
        _threat params ["_w", "_dir"];
        (_w get "c") set ["knownEnemies", [createHashMapFromArray [["pos", (leader (_w get "g")) getPos [300, _dir]], ["lastSeen", time], ["type", "INF"], ["power", 8], ["strength", 8], ["airborne", false], ["group", grpNull]]]];
    };
    {
        private _c = _x;
        { [_c] call _x } forEach [AIC_fnc_updateGroups, AIC_fnc_drainOrders, AIC_fnc_transportCycle, AIC_fnc_ridesAhead, AIC_fnc_monitorOrders];
    } forEach _cmds;
    private _say = time - _said >= 30;
    if (_say) then { _said = time };
    {
        private _w = _x;
        private _men = (units (_w get "g")) select { alive _x };
        private _l = leader (_w get "g");
        private _s = _w call _fnc_s;
        private _left = _l distance2D (_w get "goal");
        private _in = { !isNull objectParent _x } count _men;
        private _task = ([_w get "c", _w get "g"] call _fnc_rec) getOrDefault ["task", ""];
        private _far = if (isNull (_w get "v")) then { -1 } else { round ((_w get "v") distance2D _l) };
        if ((_w get "nearer") < 0 && { (_w get "left0") - _left >= 30 }) then { _w set ["nearer", _s] };
        if (_in > 0) then { _w set ["rode", true] };
        if ((_w get "halt") < 0 && { _task isEqualTo "TRANSPORTED" }) then { _w set ["halt", _far]; _w set ["haltAt", _s] };
        if ((_w get "aboard") < 0 && { _in == count _men }) then { _w set ["aboard", _s] };
        if ((_w get "there") < 0 && { _left < 1000 }) then { _w set ["there", _s] };
        // (how long he stood before he halted for his truck)
        if (_in > 0 || { (_l distance2D (_w get "last")) >= 8 }) then {
            _w set ["last", getPosATL _l];
            _w set ["lastT", time];
        } else {
            if ((_w get "halt") < 0) then { _w set ["stood", (_w get "stood") max round (time - (_w get "lastT"))] };
        };
        if (_say) then {
            diag_log text format ["AIC_TEST|%1|TRACE|%2 %3 s: %4, %5 of %6 aboard, %7 m to go, vehicle %8 m away, %9 km/h", _id, _w get "name", _s, _task, _in, count _men, round _left, _far, round (speed vehicle _l)];
        };
    } forEach _watched;
};

// ---------------------------------------------------------------- 1. the truck is 3 km away
private _start = [14039, 18600, 0];
private _aim = [12950, 15041, 0];
// (to the side of the way or ahead: from straight behind it needs as much longer as the squad has gained)
private _depot = [_start, 3000, [165, 155, 175, 145, 185]] call _fnc_road;
if (_depot isEqualTo []) exitWith { [_id, false, "setup: no road 3 km from the squad"] call AIC_T_check };
private _bays = [];
{ private _p = getPosATL _x; if (count _bays < 2 && { (_bays findIf { (_x distance2D _p) < 25 }) < 0 }) then { _bays pushBack [_p select 0, _p select 1, 0] } } forEach (_depot nearRoads 150);
if (count _bays < 2) exitWith { [_id, false, format ["setup: %1 places for two trucks", count _bays]] call AIC_T_check };
private _runs = [];
{
    _x params ["_name", "_c", "_side", "_at"];
    [_c, _depot, "Walk base " + _name, _side, true] call _fnc_town;
    private _town = [_c, _aim, "Walk aim " + _name, east] call _fnc_town;
    ([_side, _bays select _forEachIndex] call _fnc_truck) params ["_v"];
    private _g = [_side, [_at, 100] call AIC_fnc_roadPos, 7] call AIC_T_squad;
    _runs pushBack [_name, _c, _g, _v, _town];
} forEach [["today", _today, west, _start getPos [35, 270]], ["walk first", _new, independent, _start getPos [35, 90]]];

// ---------------------------------------------------------------- 2. every vehicle is out
private _far = [16584, 16104, 0];
private _edge = [_far, 3500, [20, 40, 0, 60, 340, 80]] call _fnc_road;
if (_edge isEqualTo []) exitWith { [_id, false, "setup: no road 3.5 km from the second target"] call AIC_T_check };
[_east, _edge, "Walk base out", east, true] call _fnc_town;
private _town = [_east, _far, "Walk aim out", west] call _fnc_town;
private _alone = [east, _edge, 6] call AIC_T_squad;
// (on its way home for ever, and with too little fuel for a ride: today a squad waits for such a one up to 100 s per km)
([east, [[12282, 15732, 0], 200] call AIC_fnc_roadPos] call _fnc_truck) params ["_out", "_outG"];
_out setFuel 0.15;
_out lock 2;
sleep 3;
{ [_x] call AIC_fnc_registerGroups; [_x] call AIC_fnc_updateGroups } forEach _cmds;
private _fnc_out = { { ([_east, _outG] call _fnc_rec) set _x } forEach [["task", "RTB"], ["taskTime", time], ["lastMoveTime", time]] };
call _fnc_out;

private _w1 = (_runs select 0) call _fnc_watch;
private _w2 = (_runs select 1) call _fnc_watch;
private _w3 = ["no vehicle", _east, _alone, objNull, _town] call _fnc_watch;
private _toTruck = [_w1, _w2] apply { round ((_x get "v") distance2D leader (_x get "g")) };
[_id, selectMin _toTruck > 2500 && { selectMax _toTruck < 3500 } && { ([_w1, _w2] findIf { (_x get "left0") < 3300 || { (_x get "left0") > 4300 } }) < 0 } && { (_w3 get "left0") > AIC_WAVE_DISTANCE },
    format ["setup: trucks %1 m away, %2 m to go; the third squad has %3 m to go", _toTruck, [_w1, _w2] apply { round (_x get "left0") }, round (_w3 get "left0")]] call AIC_T_check;
while { (_w3 call _fnc_s) < 60 } do { call _fnc_out; call _fnc_tick };
[_id, (_w2 get "nearer") >= 0 && { !(_w2 get "rode") }, format ["the truck is 3 km away: 30 m nearer %1 s after the order (-1: not within 60 s)", _w2 get "nearer"]] call AIC_T_check;
[_id, (_w1 get "nearer") < 0, format ["setting off: as today it stands and waits for its truck (30 m nearer after %1 s)", _w1 get "nearer"]] call AIC_T_check;
private _r3 = [_east, _alone] call _fnc_rec;
[_id, (_w3 get "nearer") >= 0 && { !("rideWait" in _r3) } && { ((_east getOrDefault ["orderQueue", []]) findIf { (_x param [1, grpNull]) isEqualTo _alone }) < 0 },
    format ["every vehicle is out: 30 m nearer %1 s after the order, it does not wait for one (%2)", _w3 get "nearer", _r3 getOrDefault ["rideWait", []]]] call AIC_T_check;
// (the long march is spared)
private _fnc_to = { params ["_r"]; _r getOrDefault [["taskPos", "stagePos"] select ((_r getOrDefault ["staged", false]) isEqualTo true), _far] };
[_alone, _far getPos [1500, _far getDir (leader _alone)]] call AIC_T_put;
_w3 set ["last", getPosATL leader _alone];
_w3 set ["lastT", time];
private _t = time;
while { (leader _alone) distance2D ([_r3] call _fnc_to) > 120 && { time - _t < 540 } } do { call _fnc_out; call _fnc_tick };
[_id, (leader _alone) distance2D ([_r3] call _fnc_to) <= 120 && { !(_w3 get "rode") }, format ["it arrives on foot (%1 m from its assembly area after %2 s)", round ((leader _alone) distance2D ([_r3] call _fnc_to)), round (time - _t)]] call AIC_T_check;
[_id, (_w3 get "stood") <= 60, format ["and never stood longer than 60 s on the way (%1 s)", _w3 get "stood"]] call AIC_T_check;
_watched = _watched select { (_x get "name") isNotEqualTo "no vehicle" };
{ deleteVehicle _x } forEach (units _alone);

// ---------------------------------------------------------------- 3. an enemy near while the truck comes
private _shed = [_edge, 1000, [270, 300, 240, 330, 210, 90, 0]] call _fnc_road;
if (_shed isEqualTo []) then { [_id, false, "setup: no road 1 km from the third squad"] call AIC_T_check } else {
    ([east, _shed] call _fnc_truck) params ["_v"];
    private _g = [east, _edge, 6] call AIC_T_squad;
    sleep 2;
    [_east] call AIC_fnc_registerGroups;
    [_east] call AIC_fnc_updateGroups;
    private _w = ["enemy near", _east, _g, _v, _town] call _fnc_watch;
    while { (_v distance2D leader _g) > 650 && { (_w call _fnc_s) < 150 } } do { call _fnc_out; call _fnc_tick };
    [_id, (_v distance2D leader _g) <= 650 && { !(_w get "rode") } && { (_w get "nearer") >= 0 }, format ["setup: the truck comes while they walk (%1 m away after %2 s, 30 m nearer after %3 s)", round (_v distance2D leader _g), _w call _fnc_s, _w get "nearer"]] call AIC_T_check;
    // (he stays on their list for less than 2 min: then the truck gives up)
    private _from = getPosATL leader _g;
    _threat = [_w, ((leader _g) getDir _far) + 90];
    _t = time;
    while { time - _t < 75 } do { call _fnc_out; call _fnc_tick };
    private _gone = round ((leader _g) distance2D _from);
    [_id, !(_w get "rode"), format ["an enemy 300 m away: nobody gets in (truck %1 m away)", round (_v distance2D leader _g)]] call AIC_T_check;
    [_id, _gone >= 60, format ["and they walk on meanwhile, %1 m in 75 s", _gone]] call AIC_T_check;
    _threat = [];
    _east set ["knownEnemies", []];
    _t = time;
    while { (_w get "aboard") < 0 && { time - _t < 240 } } do { call _fnc_out; call _fnc_tick };
    [_id, (_w get "aboard") >= 0, format ["he is gone: they are aboard %1 s later", if ((_w get "aboard") < 0) then { "not" } else { round (time - _t) }]] call AIC_T_check;
    _watched = _watched select { (_x get "name") isNotEqualTo "enemy near" };
};

// ---------------------------------------------------------------- 1. how it ends
while { ((_w1 get "there") < 0 || { (_w2 get "there") < 0 }) && { (_w1 call _fnc_s) < 1300 } } do { call _fnc_out; call _fnc_tick };
diag_log text format (["AIC_TEST|%1|INFO|today: %2 | walk first: %3", _id] + ([_w1, _w2] apply { private _w = _x; ["nearer", "stood", "halt", "haltAt", "aboard", "there"] apply { [_x, _w get _x] } }));
[_id, (_w2 get "halt") >= 0 && { (_w2 get "halt") <= 330 }, format ["it halts for the truck only when that is near (%1 m away, %2 s after the order)", _w2 get "halt", _w2 get "haltAt"]] call AIC_T_check;
[_id, (_w2 get "stood") <= 60, format ["and never stood longer than 60 s before (%1 s)", _w2 get "stood"]] call AIC_T_check;
[_id, (_w1 get "aboard") >= 0 && { (_w2 get "aboard") >= 0 }, format ["both ride in the end: all aboard after %1 s today, %2 s when they walk first", _w1 get "aboard", _w2 get "aboard"]] call AIC_T_check;
[_id, (_w1 get "there") >= 0 && { (_w2 get "there") >= 0 } && { (_w2 get "there") <= (_w1 get "there") + 30 }, format ["within 1 km of the target after %1 s today, %2 s when they walk first", _w1 get "there", _w2 get "there"]] call AIC_T_check;
