// the next attack is ready when the first town falls (setting "keepPressure"): while it goes well
// there the next aim is known and the reserve is kept for it, unless the attack gets stuck or
// becomes expensive, also when the attackers are thrown out again; a lost base comes before the
// next aim; after the capture the force sets out together, the reserve also when nobody else
// can be spared, and its orders are only a signal ("orderDelay" counts from when it was told
// what it is kept for); those who come later come in
// waves; the vehicles are for the attack, not for what is left of a beaten squad
#include "\z\aic\addons\main\script_component.hpp"

private _id = "NEXTREADY";
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false],
    ["blockAssaults", false], ["feints", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_prio", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _base = ["NrBase", [-2500, 0], 1, west] call _fnc_obj;
_base set ["isBase", true];
private _village = ["NrVillage", [800, 0], 1, west] call _fnc_obj;
private _main = ["NrMain", [1800, 0], 5, east] call _fnc_obj;
// (more than 5 km from the first town: no supporting attack)
private _next = ["NrNext", [-2500, 5500], 4, east] call _fnc_obj;
private _mid = _main get "id";
private _nid = _next get "id";
private _squads = [];
for "_i" from 0 to 23 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad); };
private _truck = (["B_Truck_01_transport_F", _basePos vectorAdd [0, -200, 0]] call AIC_T_veh) select 1;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _strong = 20; // what is thought to be in the next place
private _fnc_plan = {
    { _x set ["ownerTime", time]; _x set ["reconTime", time]; } forEach [_main, _next];
    _main set ["estPower", 20];
    _next set ["estPower", _strong];
    _c set ["stance", "OFFENSIVE"];
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _p = [_c] call AIC_fnc_allocateForces;
    {
        private _r = (_x get "group") call _fnc_rec;
        { _r set [_x select 0, _x select 1] } forEach [["task", _x get "task"], ["objective", _x get "objective"], ["taskPos", _x get "pos"], ["taskTime", time]];
    } forEach _p;
    _p
};
private _fnc_on = { params ["_oid"]; _squads select { private _r = _x call _fnc_rec; (_r getOrDefault ["task", ""]) == "ATTACK" && { (_r getOrDefault ["objective", ""]) == _oid } } };
private _fnc_reserve = { _squads select { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } };
private _fnc_op = { _c getOrDefault ["operation", createHashMap] };
// what a squad was told to make ready for: [objective, time]
private _fnc_told = { (_this call _fnc_rec) getOrDefault ["readyFor", ["", 0]] };

// --- it goes well in the first town ----------------------------------------------------------------
for "_i" from 1 to 6 do { call _fnc_plan; };
private _attackers = [_mid] call _fnc_on;
private _first = count (call _fnc_reserve);
[_id, ((call _fnc_op) getOrDefault ["main", ""]) == _mid && { _attackers isNotEqualTo [] } && { _first > 0 } && { !("next" in (call _fnc_op)) },
    format ["setup: %1 squads attack the first town, %2 are the reserve", count _attackers, _first]] call AIC_T_check;
if (_attackers isEqualTo []) exitWith {};
// (the assault is planned while they are still outside: who is in there already gets none)
_c set ["assaults", createHashMap];
private _a = [_c, _attackers select 0, _main get "pos", _mid] call AIC_fnc_assaultFor;
if !(_mid in (_c get "assaults")) exitWith { [_id, false, "setup: an assault on the first town"] call AIC_T_check };
{ _a set _x } forEach [["state", "GO"], ["goTime", time], ["contactTime", time]];
{ { _x setPosATL ((_main get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x); } forEach _attackers;

_set set ["keepPressure", false];
[_c] call AIC_fnc_operationCycle;
[_id, ((call _fnc_op) getOrDefault ["reserveTo", ""]) == _mid && { !("next" in (call _fnc_op)) } && { (_squads findIf { "readyFor" in (_x call _fnc_rec) }) < 0 }, "setting off: the reserve goes in as soon as it goes well, nobody is told anything beforehand"] call AIC_T_check;
_set set ["keepPressure", true];
(call _fnc_op) set ["reserveTo", ""];

for "_i" from 1 to 4 do { call _fnc_plan; };
private _op = call _fnc_op;
private _res = call _fnc_reserve;
[_id, (_op getOrDefault ["next", ""]) == _nid && { (_op get "reserveTo") == "" } && { count _res >= _first } && { ([_nid] call _fnc_on) isEqualTo [] },
    format ["the next aim is known ('%1'), the reserve is kept for it (%2 squads, %3 before), nobody goes there yet", _op getOrDefault ["next", ""], count _res, _first]] call AIC_T_check;

[_c] call AIC_fnc_operationCycle;
private _know = _squads select { ((_x call _fnc_told) select 0) == _nid };
[_id, _res isNotEqualTo [] && { count _know == count _res } && { (_res findIf { !(_x in _know) }) < 0 }, format ["the %1 squads of the reserve are told what they are kept for, nobody else is (%2)", count _res, count _know]] call AIC_T_check;

// the first town needs it after all
private _fnc_sent = {
    [_c] call AIC_fnc_operationCycle;
    private _to = (call _fnc_op) get "reserveTo";
    (call _fnc_op) set ["reserveTo", ""];
    _to == _mid
};
_op set ["headway", [1, time - AIC_NEXT_HOLD - 5]];
private _stuck = call _fnc_sent;
_op set ["headway", [1, time]];
private _calm = call _fnc_sent;
[_id, _stuck && { !_calm }, format ["it goes in when the attack does not get on (%1), not while it does (%2)", _stuck, !_calm]] call AIC_T_check;

// also when nobody is in there any more, or many fall between two looks (the attack may lose half)
private _men = (_op get "men") getOrDefault [_mid, []];
private _sent = +_men;
private _fnc_lost = { // share of the men sent who are dead
    _men resize 0;
    _men append _sent;
    for "_i" from 1 to round (_this / (1 - _this) * count _sent) do { _men pushBack objNull };
};
private _fnc_go = { params ["_to"]; { { _x setPosATL (_to vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach _attackers };
0.35 call _fnc_lost;
private _dear = call _fnc_sent;
0.42 call _fnc_lost;
private _inside = call _fnc_sent;
[_basePos] call _fnc_go;
private _over = call _fnc_sent;
0 call _fnc_lost;
_op set ["headway", [1, time - AIC_NEXT_HOLD - 5]];
private _out1 = call _fnc_sent;
_op set ["headway", [1, time]];
private _out2 = call _fnc_sent;
[_main get "pos"] call _fnc_go;
[_id, _dear && { _inside } && { !_over }, format ["a third of the men lost at once: it goes in (%1), with 42 %% lost as long as somebody is in the place (%2), not when all are out (%3)", _dear, _inside, !_over]] call AIC_T_check;
[_id, _out1 && { !_out2 }, format ["thrown out again and nothing moves for four minutes: it goes in (%1), not at once (%2)", _out1, !_out2]] call AIC_T_check;

// a base of ours is lost meanwhile: it is attacked at once, and there is no next aim until it is ours
private _was = _squads apply { private _r = _x call _fnc_rec; ["task", "objective", "taskPos", "taskTime", "opReserve"] apply { [_x, _r getOrDefault [_x, false]] } };
private _lost = [_c, [-2500, -2500] call AIC_T_at, "NrLost", 200, 3, "BASE", true, 0] call AIC_fnc_addObjective;
private _lid = _lost get "id";
{ _lost set _x } forEach [["owner", east], ["prevOwner", west], ["estPower", 8], ["ownerTime", time], ["reconTime", time]];
// (a third of the attackers is to spare)
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _basePos], ["taskTime", time - 1000]];
} forEach (_attackers select [0, ceil (count _attackers / 3)]);
call _fnc_plan;
private _none = !("next" in _op);
call _fnc_plan;
private _back = count ([_lid] call _fnc_on);
_c set ["objectives", (_c get "objectives") select { (_x get "id") isNotEqualTo _lid }];
{ private _r = _x call _fnc_rec; { _r set _x } forEach (_was select _forEachIndex) } forEach _squads;
_op set ["reserveTo", ""];
[_c] call AIC_fnc_operationCycle;
[_id, _none && { _back > 0 } && { (_op getOrDefault ["next", ""]) == _nid }, format ["a base is lost: no next aim (%1), %2 squads go to retake it; when it is ours again '%3' is next", _none, _back, _op getOrDefault ["next", ""]]] call AIC_T_check;
_op set ["reserveTo", ""];
_op deleteAt "reserveSent";

// it has joined: another one forms once that attack gets on, not before
{ (_x call _fnc_rec) deleteAt "opReserve" } forEach _res;
_op set ["reserveTo", _mid];
_op set ["headway", [1, time - AIC_NEXT_HOLD - 5]];
[_c] call AIC_fnc_operationCycle;
private _all = (_op get "reserveTo") == _mid;
_op set ["headway", [1, time]];
[_c] call AIC_fnc_operationCycle;
[_id, _all && { (_op get "reserveTo") == "" } && { "reserveSent" in _op }, format ["it has joined the attack: a second one forms when that one gets on again ('%1'), not before (%2)", _op get "reserveTo", _all]] call AIC_T_check;
_op deleteAt "reserveSent";
{ (_x call _fnc_rec) set ["opReserve", true] } forEach _res;
[_c] call AIC_fnc_operationCycle;
// (they have known it for a minute, the first one for longer than an order takes)
{ (_x call _fnc_told) set [1, time - ([60, 200] select (_forEachIndex == 0))] } forEach _res;
private _told = _res apply { +(_x call _fnc_told) };

// --- the town is taken -------------------------------------------------------------------------------
_strong = 300;
_main set ["owner", west];
_c set ["assaults", createHashMap];
{ private _r = _x call _fnc_rec; _r set ["task", "DEFEND"]; _r set ["consolidateUntil", time + 1000]; } forEach _attackers;
call _fnc_plan;
_op = call _fnc_op;
[_id, (_op getOrDefault ["main", ""]) == _nid && { (_op get "n") == 2 } && { (_op getOrDefault ["reserveTo", ""]) == _nid }, format ["the next operation starts in the same cycle ('%1', number %2)", _op getOrDefault ["main", ""], _op getOrDefault ["n", 0]]] call AIC_T_check;
[_id, "gather" in _op && { ([_nid] call _fnc_on) isEqualTo [] } && { count (call _fnc_reserve) == count _res }, format ["too few are free for it: nobody sets out alone (%1)", count ([_nid] call _fnc_on)]] call AIC_T_check;
// (the places behind can spare nobody: the reserve alone is enough for a weak place, and goes at once)
_strong = 8;
private _before = _squads apply { private _r = _x call _fnc_rec; ["task", "objective", "taskPos", "taskTime"] apply { [_x, _r getOrDefault [_x, false]] } };
private _ours = ((_c get "objectives") select { (_x getOrDefault ["owner", sideUnknown]) isEqualTo west }) apply { [_x, _x getOrDefault ["garrison", 0]] };
{ (_x select 0) set ["garrison", 1000] } forEach _ours;
call _fnc_plan;
private _alone = [_nid] call _fnc_on;
[_id, "left" in _op && { (_res findIf { !(_x in _alone) }) < 0 }, format ["nobody else can be spared: the reserve sets out for a weak place all the same (%1 squads, %2 of the reserve)", count _alone, count _res]] call AIC_T_check;
{ (_x select 0) set ["garrison", _x select 1] } forEach _ours;
{ private _r = _x call _fnc_rec; { _r set _x } forEach (_before select _forEachIndex) } forEach _squads;
{ (_x call _fnc_rec) set ["opReserve", true] } forEach _res;
{ _op deleteAt _x } forEach ["left", "wave"];
_op set ["gather", time];
_strong = 20;
private _orders = call _fnc_plan;
private _out = [_nid] call _fnc_on;
[_id, "left" in _op && { !("gather" in _op) } && { (_res findIf { !(_x in _out) }) < 0 } && { (call _fnc_reserve) isEqualTo [] }, format ["enough are free: %1 squads set out in one plan, all %2 of the reserve with them", count _out, count _res]] call AIC_T_check;
// the orders for it, with their delay: for the reserve it began when it was told
private _after = _squads apply { private _r = _x call _fnc_rec; ["task", "objective", "taskPos", "taskTime"] apply { [_x, _r getOrDefault [_x, false]] } };
{ private _r = _x call _fnc_rec; { _r set _x } forEach (_before select _forEachIndex) } forEach _squads;
private _hq = _c getOrDefault ["hq", []];
private _fnc_whole = { // s an attack order takes to this squad
    AIC_DELAY_ATTACK + (if (count _hq >= 2) then { AIC_DELAY_PER_KM * ((getPosATL ([_this, false] call AIC_fnc_groupLeader)) distance2D _hq) / 1000 } else { 0 })
};
private _fnc_queued = { // [due, written] of the order that waits for this squad
    private _g = _this;
    private _e = ((_c getOrDefault ["orderQueue", []]) select { count _x >= 8 && { (_x select 1) isEqualTo _g } }) param [0, []];
    if (_e isEqualTo []) then { [-1, -1] } else { [_e select 0, _e select 7] }
};
_c set ["orderQueue", []];
_c deleteAt "orderQueueIndex";
_set set ["orderDelay", 1];
{ [_c, _x get "group", _x get "task", _x get "pos", _x get "objective"] call AIC_fnc_queueOrder } forEach (_orders select { (_x get "objective") == _nid });
private _others = _out - _res;
private _bad = _others select { (_x call _fnc_queued) params ["_due", "_written"]; _due < 0 || { abs (_due - _written - (_x call _fnc_whole)) > 1 } };
[_id, _others isNotEqualTo [] && { _bad isEqualTo [] }, format ["%1 squads that hear of it only now wait the whole delay (%2 do not)", count _others, count _bad]] call AIC_T_check;
_bad = _res select {
    (_x call _fnc_queued) params ["_due", "_written"];
    private _from = (_told select (_res find _x)) select 1;
    _due < 0 || { _x isNotEqualTo (_res select 0) && { abs (_due - ((_from + (_x call _fnc_whole)) max _written)) > 1 } }
};
private _left = _res apply { (_x call _fnc_queued) params ["_due", "_written"]; round (_due - _written) };
[_id, count _res > 1 && { _bad isEqualTo [] } && { (_left select 0) == 0 }, format ["the reserve has known it for a minute: only the rest of the delay, the first squad, told long ago, goes at once (%1 s)", _left]] call AIC_T_check;
private _second = _res param [1, _res select 0];
[_c, _second, "ATTACK", _main get "pos", _mid] call AIC_fnc_queueOrder;
(_second call _fnc_queued) params ["_due", "_written"];
[_id, _due >= 0 && { abs (_due - _written - (_second call _fnc_whole)) < 1 }, format ["sent somewhere else than it was told: the whole delay (%1 s)", round (_due - _written)]] call AIC_T_check;
_set set ["orderDelay", 0];
_c set ["orderQueue", []];
_c deleteAt "orderQueueIndex";
{ private _r = _x call _fnc_rec; { _r set _x } forEach (_after select _forEachIndex) } forEach _squads;

// --- who comes later -----------------------------------------------------------------------------------
// (one squad is free, all the others are out or stay where they are)
private _late = _squads select (_squads findIf { !(_x in _attackers) });
private _keep = (_out - [_late]) select [0, 5];
{
    private _r = _x call _fnc_rec;
    if (_x in _keep) then { continue };
    { _r set [_x select 0, _x select 1] } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _basePos], ["taskTime", time]];
    if (_x isEqualTo _late) then { _r deleteAt "consolidateUntil"; _r set ["home", ""]; _r set ["objective", ""] } else { _x setVariable ["AIC_hold", true] };
} forEach _squads;
// (two of them are the new reserve, which comes before any wave: the free one is not needed for it)
[_c] call AIC_fnc_operationCycle;
{
    private _r = _x call _fnc_rec;
    _r set ["opReserve", true];
    _r set ["objective", _op get "place"];
} forEach ((_squads select { !(_x in (_keep + _attackers)) && { _x isNotEqualTo _late } }) select [0, 2]);
_op set ["left", time - 10];
_op set ["wave", time - 10];
call _fnc_plan;
private _waits = !(_late in ([_nid] call _fnc_on));
_op set ["wave", time - AIC_NEXT_GATHER - 10];
{ private _r = _late call _fnc_rec; _r set _x } forEach [["task", "DEFEND"], ["objective", ""], ["home", ""], ["taskTime", time]];
call _fnc_plan;
private _goes = _late in ([_nid] call _fnc_on);
[_id, _waits && { _goes } && { count (call _fnc_reserve) == 2 } && { count (_keep arrayIntersect ([_nid] call _fnc_on)) == count _keep }, format ["a single squad does not follow at once (%1), with the next wave it does (%2); the %3 on their way go on (%4 in reserve)", _waits, _goes, count _keep, count (call _fnc_reserve)]] call AIC_T_check;

// --- one truck -------------------------------------------------------------------------------------------
_set set ["useTransport", true];
_set set ["transportMinDistance", 1000];
{ _x setVariable ["AIC_hold", nil] } forEach _squads;
private _remnant = _attackers select 0;
private _full = _late;
{ deleteVehicle _x } forEach ((units _remnant) select [1]);
{ _x setPosATL (_basePos vectorAdd [0, 2500, 0]) } forEach (units _remnant);
{ _x setPosATL (_basePos vectorAdd [60, -160, 0]) } forEach (units _full);
sleep 1;
[_c] call AIC_fnc_updateGroups;
_c set ["orderQueue", []];
private _rr = _remnant call _fnc_rec;
private _fr = _full call _fnc_rec;
{ private _r = _x; { _r set _x } forEach [["task", "DEFEND"], ["objective", ""], ["taskPos", getPosATL leader (_r get "group")], ["taskTime", time - 100], ["lastEngaged", -1e6]] } forEach [_rr, _fr];
private _fnc_ask = {
    _rr set ["recover", createHashMapFromArray [["phase", "WAIT"], ["spot", getPosATL leader _remnant], ["base", _base get "id"], ["place", ""], ["time", time - AIC_RECOVER_WAIT - 5], ["tryTime", -1e6]]];
    [_c] call AIC_fnc_recoverCycle;
    (_rr getOrDefault ["recover", createHashMap]) getOrDefault ["phase", ""]
};
_op set ["left", time];
private _p1 = call _fnc_ask;
_op set ["left", time - AIC_NEXT_RIDES - 5];
_fr set ["rideWait", [time, time]];
private _p2 = call _fnc_ask;
_fr deleteAt "rideWait";
[_id, _p1 == "WAIT" && { _p2 == "WAIT" }, format ["the attack has just left, a squad waits for a ride: the last man of another one gets no truck (%1, %2)", _p1, _p2]] call AIC_T_check;
[_c, _full, "ATTACK", _next get "pos", _nid, true] call AIC_fnc_issueOrder;
[_id, (_fr get "task") == "TRANSPORTED", format ["the squad gets it (%1)", _fr get "task"]] call AIC_T_check;
[_c, _full, "DEFEND", _basePos, _base get "id", true] call AIC_fnc_issueOrder;
[_c, _truck, "DEFEND", _basePos, _base get "id", true] call AIC_fnc_issueOrder;
{ private _r = _x call _fnc_rec; _r deleteAt "rideAbortTime"; _r deleteAt "rideFailTime"; } forEach [_full, _truck, _remnant];
private _p3 = call _fnc_ask;
[_id, _p3 == "RIDE", format ["nobody else wants it: he is fetched (%1)", _p3]] call AIC_T_check;
