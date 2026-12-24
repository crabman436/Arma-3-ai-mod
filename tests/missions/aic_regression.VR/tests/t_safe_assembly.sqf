// an attack assembles on a side of its target that is reached without coming past other places the enemy
// holds (setting "safeAssembly", AIC_fnc_assaultFor). The second layout is the one of a long battle on Altis,
// turned round: two towns lie before the target, and the way to its assembly area led between them.
// (each spot is moved to cover within 200 m, not the same each time: the layouts were tried with 3000 random
// shifts by hand, and what is checked here held in all of them)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SAFEASM";
private _c = [west, [["useTransport", false], ["useAir", false], ["dynamicSquads", false], ["blockAssaults", false], ["nightAssaults", false], ["safeAssembly", true]]] call AIC_T_cmd;
private _set = _c get "settings";
private _target = [0, -900] call AIC_T_at;
private _obj = [_c, _target, "SaTarget", 400, 3, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
_obj set ["urban", false];
private _oid = _obj get "id";
// places that can be put anywhere (out of the way: far off, and ours)
private _others = [];
for "_i" from 1 to 40 do { _others pushBack ([_c, [3900, 3900] call AIC_T_at, format ["SaOther%1", _i], 200, 1, "MARKER"] call AIC_fnc_addObjective) };
private _squad = [west, _target vectorAdd [0, 2000, 0], 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;

// places the enemy holds, m from the target -> where the attack of a squad that stands there assembles:
// [place, degrees off the straight way, how the way there looks without coming past him or through the target,
// ms, m from the edge of the next place, how the ways to the approaches on both sides look]
private _fnc_plan = {
    params ["_held", "_from", "_on"];
    _set set ["safeAssembly", _on];
    {
        private _at = _held param [_forEachIndex, []];
        _x set ["owner", [east, west] select (_at isEqualTo [])];
        _x set ["pos", if (_at isEqualTo []) then { [3900, 3900] call AIC_T_at } else { _target vectorAdd [_at select 0, _at select 1, 0] }];
    } forEach _others;
    private _start = _target vectorAdd [_from select 0, _from select 1, 0];
    { _x setPosATL (_start vectorAdd [2 * _forEachIndex, 0, 0]) } forEach units _squad;
    (_c getOrDefault ["assaults", createHashMap]) deleteAt _oid;
    // (in one piece: a script of its own gets 3 ms a frame, and the clock would count the frames in between)
    private _a = createHashMap;
    private _ms = 0;
    isNil {
        private _t0 = diag_tickTime;
        _a = [_c, _squad, _target, _oid] call AIC_fnc_assaultFor;
        _ms = 1000 * (diag_tickTime - _t0);
    };
    private _stage = _a getOrDefault ["stage", []];
    if (_stage isEqualTo []) exitWith { [[], 0, "none", _ms, 0, []] };
    private _start2 = getPosATL leader _squad;
    private _all = ([_c, AIC_FOOT_OFF, _oid] call AIC_fnc_enemyPlaces) + [[_target, 400 + AIC_FOOT_OFF]];
    private _off = ((_target getDir _stage) - (_target getDir _start2) + 540) % 360 - 180;
    private _edge = 1e9;
    { _edge = _edge min ((_stage distance2D (_x get "pos")) - 200) } forEach (_others select { (_x get "owner") isEqualTo east });
    private _sides = ((_a get "axes") select { _x != 0 }) apply {
        [_x, ([_c, _start2, _target getPos [_target distance2D _stage, (_target getDir _stage) + _x], "", [_all]] call AIC_fnc_footWay) select 0]
    };
    [_stage, round _off, ([_c, _start2, _stage, "", [_all]] call AIC_fnc_footWay) select 0, _ms, round _edge, _sides]
};

// --- the side that lies nearest is behind three places ----------------------------------------------------
private _row = [[-650, 1050], [350, 1100], [1250, 1350]];
private _was = [_row, [0, 2000], false] call _fnc_plan;
[_id, (_was select 2) isEqualTo "NONE", format ["without the setting: %1 degrees to the side, the way there: %2", _was select 1, _was select 2]] call AIC_T_check;
private _now = [_row, [0, 2000], true] call _fnc_plan;
[_id, (_now select 2) isNotEqualTo "NONE" && { (_now select 4) >= AIC_PLACE_KEEP_OFF - 5 }, format ["with it: %1 degrees to the side, the way there: %2, %3 m from the edge of the next place", _now select 1, _now select 2, _now select 4]] call AIC_T_check;

// --- two towns before the target, as in the battle -------------------------------------------------------
_now = [[[-448, 704], [220, 1395]], [-848, 1513], true] call _fnc_plan;
[_id, (_now select 2) isNotEqualTo "NONE" && { (_now select 4) >= AIC_PLACE_KEEP_OFF - 5 }, format ["as in the battle: %1 degrees to the side, the way there: %2, %3 m from the edge of the next place", _now select 1, _now select 2, _now select 4]] call AIC_T_check;

// --- every side with room is shut, one that is a little nearer to a place is not ---------------------------
_now = [[[-1100, 200], [1350, 1000], [600, 1000]], [0, 2000], true] call _fnc_plan;
[_id, (_now select 2) isNotEqualTo "NONE" && { (_now select 4) >= AIC_FOOT_OFF - 5 },
    format ["rather %1 m from the edge of a place (%2) than a way between his places", _now select 4, _now select 2]] call AIC_T_check;

// --- a way round costs: of two sides the one with the shorter way ------------------------------------------
private _long = [[-100, 750], [450, 850]];
_was = [_long, [0, 2000], false] call _fnc_plan;
_now = [_long, [0, 2000], true] call _fnc_plan;
[_id, abs ((_was select 1) - (_now select 1)) > 30 && { (_now select 2) isNotEqualTo "NONE" }, format ["a long way round counts: %1 degrees to the side instead of %2", _now select 1, _was select 1]] call AIC_T_check;

// --- the squad stands near the target, the HQ behind two places: asked is the squad's way, not the HQ's --------
private _hq = +(_c get "hq");
_c set ["hq", _target vectorAdd [0, 3000, 0]];
_now = [[[-350, 900], [0, 1700]], [-736, 425], true] call _fnc_plan;
[_id, (_now select 2) isNotEqualTo "NONE", format ["a squad near the target, the HQ behind two places: %1 degrees from the squad, the way there: %2", _now select 1, _now select 2]] call AIC_T_check;
_c set ["hq", _hq];

// --- the approaches to both sides are reached as well -------------------------------------------------------
_now = [[[-750, 750], [-1400, 600]], [0, 2000], true] call _fnc_plan;
[_id, (_now select 2) isNotEqualTo "NONE" && { (_now select 5) isNotEqualTo [] } && { ((_now select 5) findIf { (_x select 1) isEqualTo "NONE" }) < 0 },
    format ["the approaches to the sides that are used, and the ways there: %1", _now select 5]] call AIC_T_check;

// --- a squad behind the target is led round it to the assembly area, and straight at it when the attack starts --
private _rec = (_c get "groupData") get (hashValue _squad);
private _fnc_led = {
    params ["_from", "_staged", "_on"];
    _set set ["safeAssembly", _on];
    private _at = _target vectorAdd [0, -_from, 0];
    { _x setPosATL (_at vectorAdd [2 * _forEachIndex, 0, 0]) } forEach units _squad;
    for "_i" from count waypoints _squad - 1 to 1 step -1 do { deleteWaypoint [_squad, _i] };
    private _w = _squad addWaypoint [_target vectorAdd [0, 800, 0], 0];
    _squad setCurrentWaypoint _w;
    _rec deleteAt "walkRound";
    _rec set ["staged", _staged];
    [[_c, _squad, _rec, [_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces, _target] call AIC_fnc_walkRound, count waypoints _squad - 1]
};
private _led = [[450, true, true], [650, true, true], [1200, true, true], [1200, false, true], [1200, true, false]] apply { _x call _fnc_led };
[_id, _led isEqualTo [[true, 2], [true, 2], [true, 2], [false, 1], [false, 1]], format ["450, 650 and 1200 m behind the target it goes round it; not when the attack has started, nor without the setting: %1", _led]] call AIC_T_check;

// --- the same with a real order: the point half way that keeps squads apart does not lie in the target ---------
private _fnc_ordered = {
    params ["_on"];
    [[], [0, 2000], _on] call _fnc_plan;
    private _a = (_c get "assaults") get _oid;
    { _x setPosATL (_target vectorAdd [2 * _forEachIndex, -1200, 0]) } forEach units _squad;
    [_squad, _target, 400, "INF", [], _a, _rec] call AIC_fnc_orderAssault;
    private _m = [];
    { if (_forEachIndex >= currentWaypoint _squad) then { _m pushBack round ((waypointPosition _x) distance2D _target) } } forEach waypoints _squad;
    _rec deleteAt "walkRound";
    [selectMin _m, [_c, _squad, _rec, [_c, AIC_FOOT_OFF] call AIC_fnc_enemyPlaces, _target] call AIC_fnc_walkRound]
};
private _orders = [true, false] apply { [_x] call _fnc_ordered };
[_id, ((_orders select 0) select 0) > 550 && { (_orders select 0) select 1 } && { ((_orders select 1) select 0) < 550 } && { !((_orders select 1) select 1) },
    format ["ordered from 1200 m behind the target, nearest waypoint to its middle and led round it: %1, without the setting %2", _orders select 0, _orders select 1]] call AIC_T_check;
for "_i" from count waypoints _squad - 1 to 1 step -1 do { deleteWaypoint [_squad, _i] };
_rec deleteAt "walkRound";
_rec set ["staged", false];
_set set ["safeAssembly", true];

// --- nothing in the way: as ever, straight ahead -------------------------------------------------------------
_was = [[], [0, 2000], false] call _fnc_plan;
_now = [[], [0, 2000], true] call _fnc_plan;
private _aside = [[[1500, 600]], [0, 2000], true] call _fnc_plan;
[_id, abs (_now select 1) < 25 && { abs (_was select 1) < 25 } && { abs (_aside select 1) < 25 }, format ["no other place, or one off the way: straight ahead (%1, without %2, one aside %3 degrees)", _now select 1, _was select 1, _aside select 1]] call AIC_T_check;

// --- he holds places all round it: it is attacked all the same ------------------------------------------------
private _ring = [0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330] apply { [1550 * sin _x, 1550 * cos _x] };
_was = [_ring, [0, 2900], false] call _fnc_plan;
_now = [_ring, [0, 2900], true] call _fnc_plan;
[_id, (_now select 0) isNotEqualTo [] && { (_now select 2) isEqualTo "NONE" }, format ["a ring of twelve places: it still has an assembly area, %1 degrees to the side (without the setting %2)", _now select 1, _was select 1]] call AIC_T_check;
[_id, (_now select 3) < 60, format ["one plan costs %1 ms with twelve places round it, %2 ms without the setting", (_now select 3) toFixed 1, (_was select 3) toFixed 1]] call AIC_T_check;
private _many = [];
for "_i" from 0 to 39 do { _many pushBack [(1000 + 90 * _i) * sin (137.5 * _i), (1000 + 90 * _i) * cos (137.5 * _i)] };
_was = [_many, [0, 2000], false] call _fnc_plan;
_now = [_many, [0, 2000], true] call _fnc_plan;
[_id, (_now select 0) isNotEqualTo [] && { (_now select 3) < 100 }, format ["and %1 ms with forty places all over the map, %2 ms without the setting", (_now select 3) toFixed 1, (_was select 3) toFixed 1]] call AIC_T_check;
