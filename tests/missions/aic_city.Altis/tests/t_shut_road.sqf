// no road to an attack but past other places the enemy holds (setting "shutRoads", AIC_fnc_safeRoads): the map
// of the battle in which five gun cars were lost that way. A gun car, an APC and a tank at the airfield are sent
// to attack Neochori, whose assembly area lies behind Stavros and Lakka. They do not drive past these: they give
// the order back at once, the planner sends them to no such attack until one of the two places is taken, and with
// the setting off they drive on as before. Then Stavros and Lakka are ours and the assembly area is on the far
// side of Neochori itself: they assemble on the near side, off the road, each at a spot of its own, are in place
// there, and go in from that side, each to a place of its own. An army of vehicles alone that turned round has not
// lost: the next operation goes for another place at once, and none of them is its reserve for an attack they cannot
// join. Nobody is there to shoot: this is about the way they drive
#include "\z\aic\addons\main\script_component.hpp"
private _id = "SHUT_ROAD";
// (the independents are the enemy here: the mission's sides are friends otherwise, and a place of
// theirs would be no danger to anybody; put back at the end)
private _friendI = west getFriend independent;
independent setFriend [west, 0];
west setFriend [independent, 0];
private _fnc_friends = { independent setFriend [west, _friendI]; west setFriend [independent, _friendI]; };
private _hq = [14566, 16654, 0];
private _c = [west, [["safeRoads", true], ["shutRoads", true], ["useAir", false], ["useArtillery", false], ["useAirlift", false], ["useTransport", false], ["dynamicSquads", false], ["cacheDistance", 0],
    ["manageDynSim", false], ["useRecon", false], ["fortifyObjectives", false], ["useQRF", false], ["manageGarrisons", false], ["nightAssaults", false], ["orderDelay", 0], ["aggression", 1], ["operations", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_place = {
    params ["_name", "_at", "_r", "_owner"];
    private _o = [_c, _at, _name, _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _home = [_c, _hq, "ShutHq", 250, 1, "BASE"] call AIC_fnc_addObjective;
_home set ["owner", west];
private _target = ["ShutTarget", [12502, 14337, 0], 400, independent] call _fnc_place;
private _inWay = [["ShutStavros", [12950, 15041, 0], 200, independent] call _fnc_place, ["ShutLakka", [12282, 15732, 0], 200, independent] call _fnc_place];
private _tid = _target get "id";
private _pos = _target get "pos";

private _vehs = [["B_MRAP_01_hmg_F", 40, 0], ["B_APC_Wheeled_01_cannon_F", 110, 90], ["B_MBT_01_cannon_F", 150, 180]] apply {
    _x params ["_cls", "_m", "_dir"];
    [_cls, [_hq getPos [_m, _dir], 150] call AIC_fnc_roadPos] call AIC_T_veh
};
private _groups = _vehs apply { _x select 1 };
private _squads = [30, 60] apply { [west, _hq getPos [_x, 270], 8] call AIC_T_squad };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _recs = _groups apply { _x call _fnc_rec };
[_id, (_recs apply { _x getOrDefault ["type", ""] }) isEqualTo ["MOTOR", "MECH", "ARMOR"], format ["a gun car, an APC and a tank under command (%1)", _recs apply { _x getOrDefault ["type", ""] }]] call AIC_T_check;

private _fnc_grid = { if (count _this < 2) then { "nowhere" } else { mapGridPosition _this } };
// everybody attacks, with the assembly area at a place of the test's choice; the roads are looked at
private _fnc_attack = {
    params ["_stage", "_who", ["_foot", _squads]];
    [_c, (_foot + _who) select 0, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder;
    private _a = (_c get "assaults") getOrDefault [_tid, createHashMap];
    { _a set _x } forEach [["stage", +_stage], ["dir", _pos getDir _stage], ["state", "STAGE"], ["slots", 0], ["roadSpots", []], ["key", format ["shut@%1", round (diag_tickTime * 10)]]];
    // (the vehicles first: side by side on the same approach)
    { [_c, _x, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder } forEach (_who + _foot);
    private _goals = _who apply { +((_x call _fnc_rec) getOrDefault ["stagePos", []]) };
    private _t = time;
    waitUntil { sleep 0.5; (_c getOrDefault ["roadsAsked", []]) isEqualTo [] || { time - _t > 240 } };
    diag_log text format ["AIC_TEST|%1|INFO|assembly area %2: after %3 s %4", _id, mapGridPosition _stage, round (time - _t), _who apply {
        private _r = _x call _fnc_rec;
        [_r get "type", _r get "task", "to", (_r getOrDefault ["stagePos", []]) call _fnc_grid, "via", ((_r getOrDefault ["roadVia", []]) param [1, []]) apply { mapGridPosition _x }, "from its own side", "roadSide" in _r, "shut", keys (_r getOrDefault ["roadShut", createHashMap])]
    }];
    _goals
};
private _fnc_home = { { [_x call _fnc_rec, true] call AIC_fnc_setIdle; (_x call _fnc_rec) deleteAt "roadShut"; (_x call _fnc_rec) deleteAt "roadSide"; } forEach _groups; };
private _t0 = time;

// --- the assembly area of that battle: behind two enemy villages
private _behind = [11971, 14747, 0];
[_behind, _groups] call _fnc_attack;
private _shut = _recs apply { _tid in ([_c, _x] call AIC_fnc_roadShut) };
[_id, _shut isEqualTo [true, true, true] && { (_recs findIf { (_x get "task") isNotEqualTo "IDLE" }) < 0 }, format ["no road there but past two enemy villages: all three give the order back (%1, %2, after %3 s)", _shut, _recs apply { _x get "task" }, round (time - _t0)]] call AIC_T_check;
[_id, (_squads findIf { ((_x call _fnc_rec) get "task") isNotEqualTo "ATTACK" }) < 0, "the squads on foot keep it"] call AIC_T_check;

// the planner: not there. (Without the notes it would send them: else this shows nothing)
private _fnc_sent = {
    _c set ["stance", "OFFENSIVE"];
    private _plan = [_c] call AIC_fnc_allocateForces;
    { private _g = _x; (_plan findIf { (_x get "group") isEqualTo _g && { (_x get "task") isEqualTo "ATTACK" } && { (_x getOrDefault ["objective", ""]) isEqualTo _tid } }) >= 0 } count _groups
};
private _with = call _fnc_sent;
private _notes = _recs apply { _x getOrDefault ["roadShut", createHashMap] };
{ _x deleteAt "roadShut" } forEach _recs;
private _without = call _fnc_sent;
{ _x set ["roadShut", _notes select _forEachIndex] } forEach _recs;
[_id, _with == 0, format ["the planner sends none of them to that attack (%1 of 3)", _with]] call AIC_T_check;
[_id, _without > 0, format ["(without the note of it it would send %1)", _without]] call AIC_T_check;
(_inWay select 1) set ["owner", west];
_shut = _recs apply { _tid in ([_c, _x] call AIC_fnc_roadShut) };
[_id, _shut isEqualTo [false, false, false] && { (_recs findIf { count (_x getOrDefault ["roadShut", createHashMap]) > 0 }) < 0 }, format ["one of the villages is ours: the road is worth another look (%1)", _shut]] call AIC_T_check;
(_inWay select 1) set ["owner", independent];

// vehicles alone: the operation against that town ends, the next one goes for another place at once
call _fnc_home;
{ [_x call _fnc_rec, true] call AIC_fnc_setIdle } forEach _squads;
(_c get "assaults") deleteAt _tid;
(_c get "settings") set ["operations", true];
_c set ["stance", "OFFENSIVE"];
{ _x set ["score", 0] } forEach _inWay;
_target set ["score", 5];
[_c] call AIC_fnc_operationCycle;
private _first = (_c getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""];
[_behind, _groups, []] call _fnc_attack;
private _left = _recs apply { _x get "task" };
private _assault = (_c get "assaults") getOrDefault [_tid, createHashMap];
_assault set ["time", time - 70];
[_c] call AIC_fnc_assaultCycle;
{ _x set ["score", 3 - _forEachIndex] } forEach _inWay;
[_c] call AIC_fnc_operationCycle;
private _second = (_c getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""];
private _wait = round ((_c getOrDefault ["operationPause", -1]) - time);
[_id, _first isEqualTo _tid && { _left isEqualTo ["IDLE", "IDLE", "IDLE"] } && { _second in (_inWay apply { _x get "id" }) } && { _wait <= 0 }, format ["vehicles alone: the attack on %1 is put off (%2, for %3 s), the next one goes to %4 at once (pause %5 s)", _first, _target getOrDefault ["failReason", ""], round ((_target getOrDefault ["failedUntil", -1]) - time), _second, _wait max 0]] call AIC_T_check;
[_id, (_target getOrDefault ["failReason", ""]) isEqualTo "roads", "the reason is the road"] call AIC_T_check;

// none of them is the reserve for that attack, and one that is already is let go
private _fnc_op = {
    params ["_to"];
    _c set ["operation", createHashMapFromArray [["n", 9], ["main", _tid], ["supports", []], ["place", _home get "id"], ["start", time], ["men", createHashMap], ["lossShare", 0], ["reserveTo", _to], ["reserveWhy", ""]]];
};
private _fnc_reserve = { { (_x getOrDefault ["opReserve", false]) isEqualTo true } count _recs };
_target set ["failedUntil", -1];
{ _x set ["opReserve", true] } forEach _recs;
[_tid] call _fnc_op;
private _sentThere = call _fnc_sent;
[_id, _sentThere == 0 && { call _fnc_reserve == 0 }, format ["the reserve is sent to that attack: they are free for something else (%1 still reserve, %2 sent there)", call _fnc_reserve, _sentThere]] call AIC_T_check;
(_c get "settings") set ["manageGarrisons", true];
[""] call _fnc_op;
call _fnc_sent;
private _resWith = call _fnc_reserve;
_notes = _recs apply { _x getOrDefault ["roadShut", createHashMap] };
{ _x deleteAt "roadShut"; _x deleteAt "opReserve" } forEach _recs;
call _fnc_sent;
private _resWithout = call _fnc_reserve;
{ _x set ["roadShut", _notes select _forEachIndex]; _x deleteAt "opReserve" } forEach _recs;
(_c get "settings") set ["manageGarrisons", false];
[_id, _resWith == 0, format ["none of them is kept as the reserve for it (%1)", _resWith]] call AIC_T_check;
diag_log text format ["AIC_TEST|%1|INFO|without the notes %2 of 3 would be the reserve (0: the check above shows nothing)", _id, _resWithout];

// a village in the way falls: that attack may begin again at once
{ _x set ["failReason", "roads"]; _x set ["failedUntil", time + 500] } forEach [_target];
(_inWay select 1) set ["owner", west];
{ [_c, _x] call AIC_fnc_roadShut } forEach _recs;
[_id, (_target get "failedUntil") < time && { !("failReason" in _target) }, "a village in the way falls: the attack that was put off may begin again"] call AIC_T_check;
(_inWay select 1) set ["owner", independent];
(_c get "settings") set ["operations", false];
_c set ["operation", createHashMap];
_c deleteAt "operationPause";
(_c get "assaults") deleteAt _tid;

// switched off: on they drive
call _fnc_home;
(_c get "settings") set ["shutRoads", false];
private _goals = [_behind, _groups] call _fnc_attack;
private _same = [0, 1, 2] apply { ((_recs select _x) get "task") isEqualTo "ATTACK" && { ((_recs select _x) get "stagePos") isEqualTo (_goals select _x) } && { !("roadSide" in (_recs select _x)) } };
[_id, _same isEqualTo [true, true, true], format ["shutRoads off: they drive on to where they were sent (%1)", _same]] call AIC_T_check;
(_c get "settings") set ["shutRoads", true];

// --- the villages are ours, the assembly area lies on the far side of the target
{ _x set ["owner", west] } forEach _inWay;
// (more enemy places to its left and right, where the roads round it would be: AIC_ROUTE_OUT)
{
    private _out = _x;
    { [format ["ShutSide%1_%2", _out, _x], _pos getPos [_out + 200, (_hq getDir _pos) + _x], 250, independent] call _fnc_place } forEach [90, -90];
} forEach AIC_ROUTE_OUT;
private _near = [];
private _round = [];
for "_try" from 1 to 12 do {
    call _fnc_home;
    [_pos getPos [850, 222], _groups] call _fnc_attack;
    _near = [0, 1, 2] select { "roadSide" in (_recs select _x) };
    if (count _near == 3) exitWith {};
    // (one that found a road round it: the enemy is there as well, and once more)
    private _new = [];
    {
        if !("roadSide" in _x) then { _new append ((_x getOrDefault ["roadVia", []]) param [1, []]) };
    } forEach _recs;
    _new = _new select { private _p = _x; (_round findIf { (_x distance2D _p) < 150 }) < 0 };
    if (_new isEqualTo []) exitWith {};
    {
        private _p = _x;
        if ((_round findIf { (_x distance2D _p) < 150 }) >= 0) then { continue };
        _round pushBack _p;
        [format ["ShutRound%1", count _round], [_p select 0, _p select 1, 0], 250, independent] call _fnc_place;
    } forEach _new;
};
[_id, count _near == 3, format ["no road leads round the target any more (%1 more enemy places on the way): %2 of 3 are to assemble on their own side", count _round, count _near]] call AIC_T_check;
if (count _near < 3) exitWith { call _fnc_friends; };
private _spots = _recs apply { _x get "stagePos" };
private _off = _spots apply { _x distance2D _pos };
private _apart = [_spots select 0 distance2D (_spots select 1), (_spots select 0) distance2D (_spots select 2), (_spots select 1) distance2D (_spots select 2)];
[_id, selectMin _off > 780 && { selectMax _off < 1450 } && { selectMin _apart > 30 }, format ["they assemble on the near side: %1 m from the middle of the target, %2 m apart, %3 of 3 off the road", _off apply { round _x }, _apart apply { round _x }, { !isOnRoad _x } count _spots]] call AIC_T_check;

// they get there, and never into the target
private _gap = 1e9;
private _cycle = -100;
private _there = [-1, -1, -1];
private _t = time;
waitUntil {
    sleep 1;
    if (time - _cycle > 12) then { _cycle = time; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; };
    {
        private _v = _x select 0;
        _gap = _gap min (_v distance2D _pos);
        if ((_there select _forEachIndex) < 0 && { (_v distance2D (_spots select _forEachIndex)) < 110 }) then { _there set [_forEachIndex, round (time - _t)] };
        if (!canMove _v && { isNil { _v getVariable "AIC_T_broke" } }) then {
            _v setVariable ["AIC_T_broke", true];
            diag_log text format ["AIC_TEST|%1|INFO|%2 cannot drive any more after %3 s, %4 m from its place, crew %5: %6", _id, typeOf _v, round (time - _t), round (_v distance2D (_spots select _forEachIndex)), count crew _v,
                ((getAllHitPointsDamage _v) param [0, []]) select { (_v getHitPointDamage _x) > 0.5 }];
        };
    } forEach _vehs;
    (_there findIf { _x < 0 }) < 0 || { time - _t > 420 }
};
[_id, (_there findIf { _x < 0 }) < 0, format ["all three are in place there (after %1 s)", _there]] call AIC_T_check;
[_id, _gap > 500, format ["none of them drove into the target (%1 m from its middle at least)", round _gap]] call AIC_T_check;
// (one that broke down on the way there, off the road, is given up by its crew: nothing to do with the road)
private _sound = [0, 1, 2] select { isNil { ((_vehs select _x) select 0) getVariable "AIC_T_broke" } };
if (count _sound < 2) exitWith { [_id, "two of three broke down on the way there"] call AIC_T_skip; call _fnc_friends; };
[_id, (_sound findIf { private _r = _recs select _x; (_r get "task") isNotEqualTo "ATTACK" || { (_r get "staged") isNotEqualTo true } }) < 0,
    format ["they still belong to the attack (%1)", [0, 1, 2] apply { private _v = (_vehs select _x) select 0; private _r = _recs select _x; [_r get "type", _r get "task", _r getOrDefault ["staged", false], "can drive", canMove _v, "crew", count crew _v] }]] call AIC_T_check;

// GO: they give fire from that side, not from the far one
// (as the first, the fourth and the seventh of a big attack: the same lane, another approach each)
private _a = (_c get "assaults") get _tid;
{ _a set _x } forEach [["state", "GO"], ["goTime", time], ["hasInf", true], ["urban", true]];
{ _x set ["assaultLane", 0]; _x set ["assaultAxis", _forEachIndex] } forEach _recs;
{ [_c, _x, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder } forEach _groups;
private _turn = _sound apply {
    private _p = (_recs select _x) getOrDefault ["overwatchPos", []];
    if (count _p < 2) then { 999 } else { round abs ((((_pos getDir _p) - (_pos getDir (_spots select _x)) + 540) % 360) - 180) }
};
[_id, selectMax _turn < 110, format ["on GO they fire from the side they are on (%1 degrees round the target)", _turn]] call AIC_T_check;
private _give = _sound apply { private _p = (_recs select _x) getOrDefault ["overwatchPos", []]; [_p, [0, 0, 0]] select (count _p < 2) };
private _gaps = [];
{ private _n = _forEachIndex; for "_k" from _n + 1 to (count _give) - 1 do { _gaps pushBack (_x distance2D (_give select _k)) } } forEach _give;
[_id, (_gaps select 0) > 25, format ["each from a place of its own (%1 m apart)", _gaps apply { round _x }]] call AIC_T_check;
[_id, ({ alive (_x select 0) } count _vehs) == 3, "all vehicles are whole"] call AIC_T_check;
call _fnc_friends;
