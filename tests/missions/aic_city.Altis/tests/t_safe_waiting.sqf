// no road but past places the enemy holds, for drives that can wait (setting "safeWaiting", AIC_fnc_safeRoads):
// the map of t_shut_road, where every road from the airfield to a spot behind Stavros and Lakka leads past one of
// them. A truck for the wounded gives its errand up, no truck from there is sent again (AIC_fnc_roadClosed) until
// one of the two places is taken, and one for a man who would die drives. A gun car on its way to a quiet place of
// ours stays where it stood, is not taken for stuck (AIC_fnc_roadHolds), and goes when the road opens or the place
// is attacked. A truck on its way home waits as well, but not with a man of another group aboard, and a gun car on
// its way home is free for something else. Places to wait near an enemy place lie out of its sight (AIC_fnc_waitSpot),
// and a squad gets off before the enemy where he does not see its truck or not reach it (AIC_fnc_getOffSpot); a
// truck is driven there. With the setting off they drive on all the same. Nobody is there to shoot: this is about
// where they go
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SAFE_WAITING";
// (the independents are the enemy here: the mission's sides are friends otherwise; put back at the end)
private _friendI = west getFriend independent;
independent setFriend [west, 0];
west setFriend [independent, 0];
private _hq = [14566, 16654, 0];
private _c = [west, [["safeRoads", true], ["shutRoads", true], ["safeWaiting", true], ["useAir", false], ["useArtillery", false], ["useAirlift", false], ["useTransport", false], ["dynamicSquads", false], ["cacheDistance", 0],
    ["manageDynSim", false], ["useRecon", false], ["fortifyObjectives", false], ["useQRF", false], ["manageGarrisons", false], ["orderDelay", 0], ["operations", false], ["dropsApart", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_place = {
    params ["_name", "_at", "_r", "_owner"];
    private _o = [_c, _at, _name, _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _home = [_c, _hq, "WaitHq", 250, 1, "BASE"] call AIC_fnc_addObjective;
_home set ["owner", west];
private _behind = [11971, 14747, 0];
private _enemy = [["WaitTarget", [12502, 14337, 0], 400], ["WaitStavros", [12950, 15041, 0], 200], ["WaitLakka", [12282, 15732, 0], 200]] apply { [_x select 0, _x select 1, _x select 2, independent] call _fnc_place };
private _quiet = ["WaitQuiet", _behind, 100, west] call _fnc_place;
private _fnc_owner = { { _x set ["owner", _this] } forEach _enemy };

private _all = [["B_Truck_01_transport_F", 40, 0], ["B_Truck_01_transport_F", 90, 180], ["B_MRAP_01_hmg_F", 110, 90]] apply {
    _x params ["_cls", "_m", "_dir"];
    [_cls, [_hq getPos [_m, _dir], 150] call AIC_fnc_roadPos] call AIC_T_veh
};
// (a squad on the march beyond the two places: a truck is to pick it up there)
private _squad = [west, _behind getPos [60, 225], 4] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _recs = _all apply { (_x select 1) call _fnc_rec };
_recs params ["_t1", "_t2", "_car"];
(_all select 2) params ["_carVeh", "_carGrp"];
private _carAt = getPosATL _carVeh;
[_id, (_recs findIf { count _x == 0 }) < 0, format ["two trucks and a gun car under command (%1)", _recs apply { _x getOrDefault ["type", ""] }]] call AIC_T_check;
private _fnc_asked = {
    private _t = time;
    waitUntil { sleep 0.5; (_c getOrDefault ["roadsAsked", []]) isEqualTo [] || { time - _t > 240 } };
    round (time - _t)
};
private _fnc_goal = { private _g = _this; private _w = waypoints _g; if (_w isEqualTo []) then { [0, 0, 0] } else { waypointPosition (_w select (count _w - 1)) } };

// --- a truck for wounded who can wait
[_c, _t1, "EVAC", _behind, 60, [["urgent", false]]] call AIC_fnc_errandStart;
private _s = call _fnc_asked;
[_id, !("errand" in _t1) && { (_t1 get "task") isNotEqualTo "SUPPLY" }, format ["no road there but past the enemy: the truck gives the errand up (%1, after %2 s)", _t1 get "task", _s]] call AIC_T_check;
private _closed = [_t1, _t2] apply { [_c, _x, _behind] call AIC_fnc_roadClosed };
[_id, _closed isEqualTo [true, true], format ["neither it nor the other truck is sent there again (%1)", _closed]] call AIC_T_check;
[_id, !([_c, _t1, _hq getPos [2500, 0]] call AIC_fnc_roadClosed), "another place is not closed"] call AIC_T_check;
private _fnc_truck = { params ["_urgent"]; ([_c, _behind, AIC_EVAC_RANGE, "", 1, _urgent] call AIC_fnc_errandTruck) param [1, objNull] };
private _can = [false, true] apply { !isNull ([_x] call _fnc_truck) };
[_id, _can isEqualTo [false, true], format ["a truck is found only for a man who would die (%1)", _can]] call AIC_T_check;
(_enemy select 1) set ["owner", west];
private _open = [_c, _t1, _behind] call AIC_fnc_roadClosed;
(_enemy select 1) set ["owner", independent];
[_id, !_open && { !isNull ([false] call _fnc_truck) }, "one of the places in the way falls: the road is worth another look"] call AIC_T_check;

// --- one that is to pick up a squad on the march (setting "walkFirst": errand "MEET" with "squads")
_c deleteAt "roadClosed";
private _sRec = _squad call _fnc_rec;
[_c, _t1, "MEET", _behind, 60, [["squads", [_squad]]]] call AIC_fnc_errandStart;
_s = call _fnc_asked;
private _tried = time - (_sRec getOrDefault ["aheadTried", -1e6]);
[_id, count _sRec > 0 && { !("errand" in _t1) } && { _tried < 30 }, format ["a truck for a squad on the march turns round, and no other one is sent after that squad for a while (given up %1 s ago, after %2 s)", round _tried, _s]] call AIC_T_check;

// --- one for a man who would die
[_c, _t2, "EVAC", _behind, 60, [["urgent", true]]] call AIC_fnc_errandStart;
_s = call _fnc_asked;
[_id, "errand" in _t2 && { (_t2 get "task") isEqualTo "SUPPLY" }, format ["a man would die: the truck drives on (%1, after %2 s)", _t2 get "task", _s]] call AIC_T_check;
[_c, _t2, _home get "id"] call AIC_fnc_errandEnd;

// --- a gun car on its way to a quiet place
private _fnc_send = { [_c, _carGrp, "REINFORCE", _behind, _quiet get "id", true] call AIC_fnc_issueOrder; call _fnc_asked };
_s = call _fnc_send;
private _token = _carGrp getVariable ["AIC_orderToken", 0];
_car set ["home", _quiet get "id"];
private _coming = (([_c] call AIC_fnc_garrisonStatus) getOrDefault [_quiet get "id", createHashMap]) getOrDefault ["incoming", -1];
[_id, _coming == 0 && { (_car getOrDefault ["power", 0]) > 0 }, format ["it does not count as on its way there (%1; its power is %2)", _coming, _car getOrDefault ["power", 0]]] call AIC_T_check;
[_id, "roadHold" in _car && { (_car get "task") isEqualTo "REINFORCE" }, format ["a gun car on its way to a quiet place waits (%1, after %2 s)", _car get "task", _s]] call AIC_T_check;
private _far = 0;
for "_i" from 1 to 40 do {
    sleep 1;
    _far = _far max (_carVeh distance2D _carAt);
    if (_i % 10 == 0) then {
        _car set ["lastMoveTime", time - 1000];
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_monitorOrders;
    };
};
[_id, _far < 250 && { (_carVeh distance2D _carAt) < 90 }, format ["it stays where it stood (%1 m away at most, %2 m now)", round _far, round (_carVeh distance2D _carAt)]] call AIC_T_check;
[_id, (_carGrp getVariable ["AIC_orderToken", 0]) isEqualTo _token && { "roadHold" in _car }, "and is not taken for stuck"] call AIC_T_check;
// the place is attacked (fought over)
_quiet set ["prevOwner", west];
_quiet set ["owner", sideUnknown];
[_c] call AIC_fnc_monitorOrders;
_s = call _fnc_asked;
private _to = (_carGrp call _fnc_goal) distance2D _behind;
[_id, !("roadHold" in _car) && { (_car get "task") isEqualTo "REINFORCE" } && { _to < 400 }, format ["the place is attacked: it goes, past the enemy (its way ends %1 m from there, after %2 s)", round _to, _s]] call AIC_T_check;
_quiet set ["owner", west];
// the road opens
call _fnc_send;
private _held = "roadHold" in _car;
west call _fnc_owner;
[_c] call AIC_fnc_monitorOrders;
_s = call _fnc_asked;
_to = (_carGrp call _fnc_goal) distance2D _behind;
[_id, _held && { !("roadHold" in _car) } && { _to < 400 }, format ["the places in the way are ours: it goes (waited %1, its way ends %2 m from there)", _held, round _to]] call AIC_T_check;
independent call _fnc_owner;

// --- switched off: on they drive
(_c get "settings") set ["safeWaiting", false];
call _fnc_send;
_to = (_carGrp call _fnc_goal) distance2D _behind;
[_id, !("roadHold" in _car) && { _to < 400 }, format ["safeWaiting off: it drives on (its way ends %1 m from there)", round _to]] call AIC_T_check;
(_c get "settings") set ["safeWaiting", true];

// --- on the way home: a gun car, an empty truck, and one with somebody else's man in the back
[_c, _carGrp, "RTB", _behind, _quiet get "id", true] call AIC_fnc_issueOrder;
_s = call _fnc_asked;
[_id, (_car get "task") isEqualTo "IDLE", format ["a gun car on its way home is free for something else (%1, after %2 s)", _car get "task", _s]] call AIC_T_check;
(_all select 0) params ["_truck", "_truckGrp"];
[_c, _truckGrp, "RTB", _behind, _quiet get "id", true] call AIC_fnc_issueOrder;
_s = call _fnc_asked;
[_id, "roadHold" in _t1 && { (_t1 get "task") isEqualTo "RTB" }, format ["an empty truck on its way home waits (%1, after %2 s)", _t1 get "task", _s]] call AIC_T_check;
private _man = (createGroup [west, true]) createUnit ["B_Soldier_F", getPosATL _truck, [], 10, "NONE"];
_man moveInCargo _truck;
sleep 1;
[_c, _truckGrp, "RTB", _behind, _quiet get "id", true] call AIC_fnc_issueOrder;
_s = call _fnc_asked;
_to = (_truckGrp call _fnc_goal) distance2D _behind;
[_id, (objectParent _man) isEqualTo _truck && { !("roadHold" in _t1) || { ((_t1 get "roadHold") select 0) isNotEqualTo (_truckGrp getVariable ["AIC_orderToken", 0]) } } && { _to < 400 }, format ["with another group's man aboard it drives on (its way ends %1 m from there, after %2 s)", round _to, _s]] call AIC_T_check;
deleteVehicle _man;
[_t1, true] call AIC_fnc_setIdle;

// --- places to wait: 950 m from the middle of the target, from all sides
private _found = 0;
private _seen = [];
private _off = [];
private _ms = 0;
{
    private _dir = _x;
    private _c0 = ((_enemy select 0) get "pos") getPos [950, _dir];
    if (surfaceIsWater _c0) then { continue };
    private _t = diag_tickTime;
    private _spot = [_c, _c0, _dir, "B_MBT_01_cannon_F"] call AIC_fnc_waitSpot;
    _ms = _ms max (1000 * (diag_tickTime - _t));
    if (_spot isEqualTo []) then { continue };
    _found = _found + 1;
    _off pushBack round (_spot distance2D _c0);
    private _top = (AGLToASL _spot) vectorAdd [0, 0, 2.5];
    {
        private _p = _x get "pos";
        private _r = _x get "radius";
        private _edge = _p getPos [0.8 * _r, _p getDir _spot];
        if ((_p distance2D _spot) < AIC_ROAD_SEEN && { !terrainIntersectASL [_top, AGLToASL [_p select 0, _p select 1, 8]] || { !terrainIntersectASL [_top, AGLToASL [_edge select 0, _edge select 1, 1]] } }) then { _seen pushBack [_dir, _x get "name"] };
    } forEach _enemy;
} forEach [0, 45, 90, 135, 180, 225, 270, 315];
diag_log text format ["AIC_TEST|%1|INFO|waiting places: %2 of 8 sides have one, %3 m from where it would be without, %4 ms at most", _id, _found, _off, round _ms];
[_id, _found > 0 && { _seen isEqualTo [] }, format ["none of the enemy's places sees a vehicle that waits there (%1 places found, seen: %2)", _found, _seen]] call AIC_T_check;

// --- the choice of the spot itself: it is about the way on foot round the places as well. The line of points is no
// road; reckoned on the height map, from its first 200 m there is no way round them to the goal, farther on there is
private _line = [];
for "_i" from 0 to 20 do { _line pushBack ([13977, 15886, 0] getPos [50 * _i, 330]) };
private _aim = [[11649, 14747, 0], "", [[_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces]];
private _ask = { params ["_limits", "_walk"]; [_c, _line, "B_Truck_01_transport_F", [], _limits, _walk] call AIC_fnc_getOffSpot };
private _onFoot = { if (_this isEqualTo []) then { "" } else { (([_c, _this] + _aim) call AIC_fnc_footWay) select 0 } };
private _first = [[], []] call _ask;
private _round = [[], _aim] call _ask;
[_id, (_first call _onFoot) isEqualTo "NONE" && { (_round call _onFoot) in ["ROUND", "DIRECT"] }, format ["the first spot has no way round on foot (%1), so one %2 m farther back is taken that has (%3)", _first call _onFoot, if (_first isEqualTo [] || _round isEqualTo []) then { -1 } else { round (_first distance2D _round) }, _round call _onFoot]] call AIC_T_check;
private _short = [[[_line select 0, 150]], _aim] call _ask;
[_id, _short isNotEqualTo [] && { _first isNotEqualTo [] } && { (_short distance2D _first) < 20 } && { (_short distance2D (_line select 0)) < 170 }, format ["with 150 m allowed no spot has one: the first is taken (%1, %2)", _short, _first]] call AIC_T_check;

// --- a squad that gets off before the enemy: not in the open in front of the town, where the truck is shot
private _riders = [west, _hq getPos [60, 200], 4] call AIC_T_squad;
(_all select 1) params ["_bus", "_busGrp"];
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _rRec = _riders call _fnc_rec;
private _fnc_sees = {
    params ["_p"];
    private _top = (AGLToASL [_p select 0, _p select 1, 0]) vectorAdd [0, 0, 2.5];
    (_enemy select {
        private _q = _x get "pos";
        private _r = _x get "radius";
        private _edge = _q getPos [0.8 * _r, _q getDir _p];
        (_q distance2D _p) < _r + AIC_ROAD_SHOT - 20 && { !terrainIntersectASL [_top, AGLToASL [_q select 0, _q select 1, 8]] || { !terrainIntersectASL [_top, AGLToASL [_edge select 0, _edge select 1, 1]] } }
    }) apply { _x get "name" }
};
private _fnc_nearest = {
    params ["_p"];
    private _order = _enemy apply { [((_x get "pos") distance2D _p) - (_x get "radius"), _x get "name"] };
    _order sort true;
    _order select 0
};
private _where = [false, true] apply {
    (_c get "settings") set ["safeWaiting", _x];
    [_t2, true] call AIC_fnc_setIdle;
    [_rRec, true] call AIC_fnc_setIdle;
    { _rRec deleteAt _x } forEach ["roadWalk", "dropPos"];
    [_c, _busGrp, _riders, _behind, "DEFEND", _behind, _quiet get "id"] call AIC_fnc_orderTransport;
    call _fnc_asked;
    private _p = +(_rRec getOrDefault ["dropPos", []]);
    if !("roadWalk" in _rRec) then { _p = [] };
    _p
};
_where params ["_open0", "_hidden"];
[_id, _open0 isNotEqualTo [] && { _hidden isNotEqualTo [] }, format ["no road there but past the enemy: a squad gets off before him (setting off %1, on %2)", _open0, _hidden]] call AIC_T_check;
if (_open0 isNotEqualTo [] && { _hidden isNotEqualTo [] }) then {
    private _by = [_open0, _hidden] apply { [_x] call _fnc_sees };
    private _gaps = [_open0, _hidden] apply { [_x] call _fnc_nearest };
    diag_log text format ["AIC_TEST|%1|INFO|where the squad gets off: setting off %2, seen from %3, on %4, seen from %5; %6 m between them, a road %7", _id, _gaps select 0, _by select 0, _gaps select 1, _by select 1,
        round (_open0 distance2D _hidden), (_hidden nearRoads AIC_ROAD_POINT) isNotEqualTo []];
    [_id, (_by select 1) isEqualTo [], format ["no place of his that sees it is within %4 m (%1, seen from %2; with the setting off: seen from %3)", _gaps select 1, _by select 1, _by select 0, AIC_ROAD_SHOT]] call AIC_T_check;
    [_id, (_gaps select 1 select 0) > AIC_ROAD_OFF - 20 && { (_open0 distance2D _hidden) <= AIC_ROAD_BACK + AIC_ROAD_POINT + 20 } && { (_hidden distance2D _behind) <= AIC_ROAD_WALK } && { (_hidden nearRoads (AIC_ROAD_POINT + 20)) isNotEqualTo [] },
        format ["that spot lies back beside the road, %1 m from the other one, with %2 m to walk", round (_open0 distance2D _hidden), round (_hidden distance2D _behind)]] call AIC_T_check;
    // a second truck, asked for while the first is under way: the same road, but not the same spot; with drops kept
    // apart the commander knows both
    private _more = [west, _hq getPos [60, 120], 4] call AIC_T_squad;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    private _mRec = _more call _fnc_rec;
    private _was = [_t2 get "task", _t2 getOrDefault ["dropPos", []]];
    (_c get "settings") set ["dropsApart", true];
    [_c, _truckGrp, _more, _behind, "DEFEND", _behind, _quiet get "id"] call AIC_fnc_orderTransport;
    call _fnc_asked;
    (_c get "settings") set ["dropsApart", false];
    private _also = if ("roadWalk" in _mRec) then { +(_mRec getOrDefault ["dropPos", []]) } else { [] };
    private _apart = if (_also isEqualTo []) then { -1 } else { _also distance2D _hidden };
    [_id, (_was select 0) isEqualTo "TRANSPORT" && { _apart >= AIC_DROP_APART - 1 } && { _apart < 600 }, format ["a second truck a little later stops at a place of its own: %1 m from the first one's (that one: %2)", round _apart, _was]] call AIC_T_check;
    private _noted = ((_c getOrDefault ["drops", []]) select { (_x select 2) isEqualTo _truckGrp }) apply { _x select 0 };
    [_id, count _noted == 1 && { ((_noted select 0) distance2D _also) < 1 }, format ["and the commander knows that place (%1)", _noted]] call AIC_T_check;
    [_t1, true] call AIC_fnc_setIdle;
    [_mRec, true] call AIC_fnc_setIdle;
    // (the walk is limited: nearer than that spot there is none he cannot hit, so it is the one farthest from him)
    private _back = [];
    for "_i" from 0 to 24 do { _back pushBack (_open0 getPos [50 * _i, _open0 getDir _hidden]) };
    private _all0 = [_c, _back, "B_Truck_01_transport_F"] call AIC_fnc_getOffSpot;
    private _limit = if (_all0 isEqualTo []) then { 0 } else { (_all0 distance2D _open0) - 80 };
    private _best = [_c, _back, "B_Truck_01_transport_F", [], [[_open0, _limit]]] call AIC_fnc_getOffSpot;
    private _gap = if (_best isEqualTo []) then { 0 } else { ([_best] call _fnc_nearest) select 0 };
    [_id, _limit > 100 && { _best isNotEqualTo [] } && { (_best distance2D _open0) <= _limit + 20 } && { _gap > (_gaps select 0 select 0) }, format ["not more than %1 m back allowed: the best spot within that is taken, %2 m back and %3 m from the edge of the nearest place (the old stop: %4)", round _limit, if (_best isEqualTo []) then { -1 } else { round (_best distance2D _open0) }, round _gap, _gaps select 0]] call AIC_T_check;
    // (it really drives there: where the squad gets out is what counts)
    private _t0 = time;
    private _next = 0;
    waitUntil {
        sleep 1;
        if (time >= _next) then { _next = time + 10; { [_c] call _x } forEach [AIC_fnc_updateGroups, AIC_fnc_transportCycle] };
        ((_rRec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" && { ((units _riders) findIf { !isNull objectParent _x }) < 0 }) || { time - _t0 > 480 }
    };
    private _busAt = getPosATL _bus;
    [_id, ((units _riders) findIf { !isNull objectParent _x }) < 0 && { (_bus distance2D _hq) > AIC_ROAD_LEAST } && { ([_busAt] call _fnc_sees) isEqualTo [] },
        format ["the truck drives there and sets the squad down out of his reach: after %1 s, %2 m from that spot, %3 from the nearest place, seen from %4", round (time - _t0), round (_bus distance2D _hidden), [_busAt] call _fnc_nearest, [_busAt] call _fnc_sees]] call AIC_T_check;
};
[_id, ({ alive (_x select 0) } count _all) == 3, "all vehicles are whole"] call AIC_T_check;
independent setFriend [west, _friendI];
west setFriend [independent, _friendI];
