// nobody is picked up where a place the enemy holds looks on (setting "hiddenPickup", AIC_fnc_placeSees). In pair4-on a
// squad was called back 440 m from the edge of Stavros and stood waiting for a truck 2 km away: six of its eight men were
// shot within 65 s. The same spot here, nobody there to shoot: this is about where they wait and get in. About 12 min:
// 1. setting off, a truck 250 m away: it is ordered right to that spot (the way it was)
// 2. the same with the setting on: they go on foot first, and get in out of view
// 3. the only truck is 2 km away: the same, it comes after them and they halt out of view
// 4. a hill between Stavros and the squad, 350 m from its edge: picked up at once
// 5. the point where truck and squad would meet is in view: it is moved on along the squad's way
// 6. there is no such point before the end of its way: the truck waits, and comes when the squad is out of view
#include "\z\aic\addons\main\script_component.hpp"
private _id = "PICKUP_VIEW";
// (the independents are the enemy here: the mission's sides are friends otherwise; put back at the end)
private _friendI = west getFriend independent;
independent setFriend [west, 0];
west setFriend [independent, 0];
private _c = [west, [["hiddenPickup", true], ["walkFirst", true], ["ridesForAttack", true], ["useParadrop", false], ["useAirlift", false], ["useAir", false], ["useArtillery", false], ["useHeadlessClients", false],
    ["manageDynSim", false], ["cacheDistance", 0], ["fortifyObjectives", false], ["dynamicSquads", false], ["useQRF", false], ["manageGarrisons", false], ["orderDelay", 0], ["operations", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _held = [12950, 15041, 0];
private _r = 200;
private _town = [_c, _held, "View Stavros", _r, 1, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", independent];
private _fnc_home = {
    params ["_at", "_name"];
    private _o = [_c, _at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", west];
    _o
};
private _home = [[15900, 17100, 0], "View home"] call _fnc_home;
private _south = [[11300, 13600, 0], "View south"] call _fnc_home;

// what a man on a roof in the middle and one at the near edge see of a truck there: [in view within 700 m, m from the edge]
private _fnc_view = {
    params ["_p"];
    private _edge = _held getPos [0.8 * _r, _held getDir _p];
    private _top = AGLToASL [_p select 0, _p select 1, 2.5];
    private _open = !terrainIntersectASL [_top, AGLToASL [_held select 0, _held select 1, 8]] || { !terrainIntersectASL [_top, AGLToASL [_edge select 0, _edge select 1, 2]] };
    private _m = round ((_p distance2D _held) - _r);
    [_open && { _m < 700 }, _m]
};
private _fnc_new = {
    params ["_at", "_truckAt", ["_road", false]];
    private _g = [west, _at, 8] call AIC_T_squad;
    private _p = if (_road) then { [_truckAt, 250] call AIC_fnc_roadPos } else { private _e = _truckAt findEmptyPosition [0, 40, "B_Truck_01_transport_F"]; [_e, _truckAt] select (_e isEqualTo []) };
    (["B_Truck_01_transport_F", _p] call AIC_T_veh) params ["_v", "_t"];
    sleep 2;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
    (_t call _fnc_rec) set ["task", "IDLE"];
    _c deleteAt "transportPool";
    [_g, _t, _v]
};
private _fnc_order = { params ["_g", "_o"]; [_c, _g, "DEFEND", _o get "pos", _o get "id"] call AIC_fnc_issueOrder; (_g call _fnc_rec) getOrDefault ["task", ""] };
private _fnc_gone = {
    params ["_g", "_t", "_v"];
    { deleteVehicle _x } forEach ((units _g) + (units _t));
    deleteVehicle _v;
    sleep 1;
    [_c] call AIC_fnc_registerGroups;
    [_c] call AIC_fnc_updateGroups;
};
// until they are aboard or the time is up: [task on the way, where the squad was when the ride was ordered, where the truck
// was to stop, m walked by then, s after which it was ordered, s after which all were aboard (-1: not)]
private _fnc_watch = {
    params ["_g", "_t", "_v", "_max"];
    private _t0 = time;
    private _from = getPosATL leader _g;
    private _out = ["", [], [], -1, -1, -1];
    private _said = time;
    while { time - _t0 < _max && { (_out select 5) < 0 } && { ({ alive _x } count units _g) > 0 } } do {
        sleep 4;
        { [_c] call _x } forEach [AIC_fnc_updateGroups, AIC_fnc_drainOrders, AIC_fnc_transportCycle, AIC_fnc_ridesAhead, AIC_fnc_monitorOrders];
        private _rec = _g call _fnc_rec;
        private _task = _rec getOrDefault ["task", ""];
        private _l = leader _g;
        if (_task isEqualTo "TRANSPORTED" && { (_out select 4) < 0 }) then {
            private _tRec = (_rec getOrDefault ["transport", grpNull]) call _fnc_rec;
            _out = [_out select 0, getPosATL _l, _tRec getOrDefault ["pickupPos", getPosATL _v], round (_l distance2D _from), round (time - _t0), -1];
        };
        if ((_out select 4) < 0) then { _out set [0, _task] };
        if (((units _g) findIf { alive _x && { isNull objectParent _x } }) < 0) then { _out set [5, round (time - _t0)] };
        if (time - _said >= 30) then {
            _said = time;
            diag_log text format ["AIC_TEST|%1|TRACE|%2 s: %3, %4 of %5 aboard, %6 m walked, in view %7, truck %8 m away (%9)", _id, round (time - _t0), _task, { !isNull objectParent _x } count units _g, count units _g,
                round (_l distance2D _from), [getPosATL _l] call _fnc_view, round (_v distance2D _l), ((_t call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]];
        };
    };
    _out
};

private _spot = [13354, 15537, 0];
private _dir = _spot getDir (_home get "pos");
([_spot] call _fnc_view) params ["_open", "_m"];
[_id, _open && { _m > 400 } && { _m < 480 }, format ["setup: Stavros looks at the squad from %1 m from its edge (%2)", _m, _open]] call AIC_T_check;

// ---------------------------------------------------------------- 1. setting off
(_c get "settings") set ["hiddenPickup", false];
private _all = [_spot, _spot getPos [250, _dir]] call _fnc_new;
private _task = [_all select 0, _home] call _fnc_order;
private _at = ((_all select 1) call _fnc_rec) getOrDefault ["pickupPos", [0, 0, 0]];
[_id, _task isEqualTo "TRANSPORTED" && { ([_at] call _fnc_view) select 0 }, format ["setting off: the truck is ordered to a spot in view (task %1, %2 m from the edge)", _task, ([_at] call _fnc_view) select 1]] call AIC_T_check;
_all call _fnc_gone;
(_c get "settings") set ["hiddenPickup", true];

// ---------------------------------------------------------------- 2. a truck beside them, 3. one 2 km away
{
    _x params ["_name", "_far", "_road", "_max"];
    _all = [_spot, _spot getPos [_far, _dir], _road] call _fnc_new;
    _all params ["_g", "_t", "_v"];
    private _way = round (_v distance2D leader _g);
    _task = [_g, _home] call _fnc_order;
    [_id, _task isEqualTo "DEFEND" && { ((_t call _fnc_rec) getOrDefault ["errand", createHashMap]) isEqualTo createHashMap } && { ((_t call _fnc_rec) getOrDefault ["task", ""]) isNotEqualTo "TRANSPORT" },
        format ["%1 (%2 m): no truck is ordered to where they stand (task %3)", _name, _way, _task]] call AIC_T_check;
    ([_g, _t, _v, _max] call _fnc_watch) params ["_on", "_where", "_stop", "_gone", "_s", "_in"];
    [_id, _s >= 0 && { !(([_where] call _fnc_view) select 0) }, if (_s < 0) then { format ["%1: no ride within %2 s", _name, _max] } else { format ["%1: they halt for it out of view, %2 m on and %3 m from the edge, %4 s after the order", _name, _gone, ([_where] call _fnc_view) select 1, _s] }] call AIC_T_check;
    [_id, _s >= 0 && { !(([_stop] call _fnc_view) select 0) }, format ["%1: and it stops out of view (%2 m from the edge)", _name, if (_s < 0) then { "never" } else { ([_stop] call _fnc_view) select 1 }]] call AIC_T_check;
    [_id, _in >= 0, format ["%1: all are aboard %2 s after the order (task before %3)", _name, _in, _on]] call AIC_T_check;
    _all call _fnc_gone;
} forEach [["a truck beside them", 250, false, 300], ["a truck far away", 2000, true, 420]];

// ---------------------------------------------------------------- 4. a hill between
_spot = [12950, 14491, 0];
([_spot] call _fnc_view) params ["_open", "_m"];
_all = [_spot, _spot getPos [200, 240]] call _fnc_new;
_task = [_all select 0, _south] call _fnc_order;
[_id, !_open && { _m < 400 } && { _task isEqualTo "TRANSPORTED" }, format ["a hill between, %1 m from the edge (in view: %2): picked up at once (task %3)", _m, _open, _task]] call AIC_T_check;
_all call _fnc_gone;

// ---------------------------------------------------------------- 5. where they meet
private _near = _held getPos [800, 350];
_all = [_near getPos [1000, 260], _near getPos [2560, 45], true] call _fnc_new;
_all params ["_g", "_t", "_v"];
private _to = _near getPos [3000, 80];
_to set [2, 0];
private _meet = [_v, leader _g, _to, 1200] call AIC_fnc_meetPlace;
private _tRec = _t call _fnc_rec;
[_c, _tRec, [_g], _to] call AIC_fnc_meetDrive;
private _now = (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["pos", []];
[_id, ([_meet] call _fnc_view) select 0, format ["setup: they would meet in view, %1 m from the edge", ([_meet] call _fnc_view) select 1]] call AIC_T_check;
[_id, _now isNotEqualTo [] && { !(([_now] call _fnc_view) select 0) } && { (_now distance2D _to) < (_meet distance2D _to) } && { (_now distance2D _meet) < 1000 },
    format ["the truck drives to a point farther on that is not (%1 m farther, %2 m from the edge)", if (_now isEqualTo []) then { "none" } else { round (_now distance2D _meet) }, if (_now isEqualTo []) then { "none" } else { ([_now] call _fnc_view) select 1 }]] call AIC_T_check;
_all call _fnc_gone;

// ---------------------------------------------------------------- 6. no hidden point on its way
_spot = [13354, 15537, 0];
private _short = _spot getPos [1250, _dir];
_short set [2, 0];
private _last = [_short, "View end"] call _fnc_home;
_all = [_spot, _spot getPos [1000, _dir], true] call _fnc_new;
_all params ["_g", "_t", "_v"];
_task = [_g, _last] call _fnc_order;
private _rec = _g call _fnc_rec;
_tRec = _t call _fnc_rec;
_rec set ["rideMeet", [_t, time, "DEFEND", _short, _last get "id", _short]];
[_c, _tRec, [_g], _short] call AIC_fnc_meetDrive;
private _fnc_goal = { (_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["pos", [0, 0, 0]] };
_now = call _fnc_goal;
[_id, _task isEqualTo "DEFEND" && { (_now distance2D _v) < 310 } && { !(([_now] call _fnc_view) select 0) }, format ["no hidden point before the end of its way: the truck waits near where it is (%1 m from there, %2 m from the edge; task %3)", round (_now distance2D _v), ([_now] call _fnc_view) select 1, _task]] call AIC_T_check;
[_g, [12950, 14491, 0]] call AIC_T_put;
// (as if the squad had come nearer all the time: a truck that is where it was sent does not ask for a new place then)
if ("errand" in _tRec) then { (_tRec get "errand") set ["lastD", 1e6] };
[_c] call AIC_fnc_meetCycle;
_now = call _fnc_goal;
[_id, "rideMeet" in _rec && { (_now distance2D _v) > 500 } && { !(([_now] call _fnc_view) select 0) }, format ["the squad is out of view: the truck comes (to a point %1 m from where it waited, %2 m from the squad)", round (_now distance2D _v), round (_now distance2D leader _g)]] call AIC_T_check;
_all call _fnc_gone;
independent setFriend [west, _friendI];
west setFriend [independent, _friendI];
