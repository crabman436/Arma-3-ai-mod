// the next attack is ready when the first town falls (setting "keepPressure"): while it goes well
// there the next aim is known and the reserve is kept for it, unless the attack gets stuck or
// becomes expensive, also when the attackers are thrown out again; a lost base comes before the
// next aim; after the capture the force sets out together, the reserve also when nobody else
// can be spared, and its orders are only a signal ("orderDelay" counts from when it was told
// what it is kept for); those who come later come in
// waves; the vehicles are for the attack, not for what is left of a beaten squad.
// Those who hold the first town hear of the next attack meanwhile ("briefWhileHolding"), except
// its garrison, and not while it is attacked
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

// those who hold the first town (two of them are still on their way in)
private _holders = _attackers select { ((units _x) findIf { alive _x }) >= 0 && { !(((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true) } };
_main set ["takenTime", time];
{ private _r = _x call _fnc_rec; { _r set _x } forEach [["task", "DEFEND"], ["objective", _mid], ["consolidateUntil", time + 180]] } forEach _holders;
private _walkers = _holders select [0, 2];
{ private _r = _x call _fnc_rec; _r set ["task", "ATTACK"]; _r deleteAt "consolidateUntil" } forEach _walkers;
[_c] call AIC_fnc_garrisonStatus;
private _wants = ((_c get "garrisons") getOrDefault [_mid, createHashMap]) getOrDefault ["desired", 0];
private _fnc_heard = { _holders select { "briefed" in (_x call _fnc_rec) } };
private _fnc_power = { private _p = 0; { _p = _p + ((_x call _fnc_rec) get "power") } forEach _this; _p };
[_c] call AIC_fnc_briefHolders;
private _heard = call _fnc_heard;
private _stay = _holders - _heard;
[_id, _wants > 0 && { _heard isNotEqualTo [] } && { (_stay call _fnc_power) >= _wants } && { ((_stay select [1]) call _fnc_power) < _wants } && { (_walkers - _heard) isEqualTo [] },
    format ["%1 squads took the town: %2 stay as its garrison (%3 of %4 power), %5 hear of the next attack, both of those still on their way in too", count _holders, count _stay, _stay call _fnc_power, _wants, count _heard]] call AIC_T_check;
// one of the two is still outside the town, and those in there are the garrison it wants
private _passer = _walkers select 0;
private _pr = _passer call _fnc_rec;
{ _x setPosATL ((_main get "pos") vectorAdd [random 20, -(_main get "radius") - 100, 0]) } forEach (units _passer);
private _entry = (_c get "garrisons") get _mid;
private _fnc_free = { // the two on their way in: free for another job?
    params [["_want", _wants], ["_fit", 1], ["_on", true]];
    _entry set ["desired", _want];
    _pr set ["strength", _fit];
    _set set ["briefWhileHolding", _on];
    [_c] call AIC_fnc_briefHolders;
    private _p = [_c] call AIC_fnc_availableGroups;
    _walkers apply { _x in _p }
};
private _was1 = _pr getOrDefault ["strength", 1];
private _without = [_set getOrDefault ["passTheTown", false], call _fnc_free];
_set set ["passTheTown", true];
private _free5 = [call _fnc_free, [1000] call _fnc_free, [_wants, AIC_CONSOLIDATE_WORN_AT - 0.05] call _fnc_free, [_wants, 1, false] call _fnc_free, call _fnc_free];
_pr set ["strength", _was1];
// (the same squads defend it, but from 300 m outside: nobody guards it yet)
private _fnc_guards = { { { _x setPosATL (_this vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach (_holders - _walkers) };
((_main get "pos") vectorAdd [(_main get "radius") + 300, 0, 0]) call _fnc_guards;
private _away = call _fnc_free;
(_main get "pos") call _fnc_guards;
[_id, _without isEqualTo [false, [false, false]], format ["with passTheTown as it comes nobody goes on before he has walked in (%1)", _without]] call AIC_T_check;
// (the other one on its way in is the other half of its squad: they become one first, setting "wholeSquads")
_set set ["wholeSquads", true];
{ (_x call _fnc_rec) set ["teamId", 902] } forEach _walkers;
private _halves = [call _fnc_free];
((_walkers select 1) call _fnc_rec) set ["teamId", 0];
_halves pushBack (call _fnc_free);
_pr set ["teamId", 0];
_set set ["wholeSquads", false];
[_id, _halves isEqualTo [[false, false], [true, false]], format ["half of a squad whose other half walks in too waits for it, one that is alone goes on (%1)", _halves]] call AIC_T_check;
[_id, _free5 isEqualTo [[true, false], [false, false], [false, false], [false, false], [true, false]] && { _away isEqualTo [false, false] },
    format ["the town has its garrison: who is still outside is free at once, who is in it is not; nobody when it wants more, when he is worn, with the setting off (%1), or when its garrison is outside too (%2)", _free5, _away]] call AIC_T_check;
{ _x setPosATL ((_main get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _passer);
[_c] call AIC_fnc_briefHolders;
// (they were put down anew above: other squads are the nearest ones now, and those are the garrison)
_heard = call _fnc_heard;
_stay = _holders - _heard;
private _fnc_wait = { // s the order for this squad takes, told of the operation that long ago
    params ["_g", "_ago", "_to"];
    ((_g call _fnc_rec) getOrDefault ["briefed", [0, 0]]) set [1, time - _ago];
    _c set ["orderQueue", []];
    _c deleteAt "orderQueueIndex";
    [_c, _g, "ATTACK", (_to get "pos"), _to get "id"] call AIC_fnc_queueOrder;
    (_g call _fnc_queued) params ["_due", "_written"];
    _due - _written
};
private _one = _heard select 0;
private _w = _one call _fnc_whole;
private _waits3 = [[_one, 60, _next] call _fnc_wait, [_one, 200, _next] call _fnc_wait, [_one, 60, _village] call _fnc_wait, [_stay select 0, 60, _next] call _fnc_wait];
[_id, abs ((_waits3 select 0) - (_w - 60)) < 1 && { (_waits3 select 1) == 0 } && { abs ((_waits3 select 2) - _w) < 1 } && { abs ((_waits3 select 3) - ((_stay select 0) call _fnc_whole)) < 1 }
    && { (_stay call _fnc_power) >= _wants } && { ((_stay select [1]) call _fnc_power) < _wants },
    format ["told a minute ago: the rest of its %1 s, told long ago: at once; another place and a squad of the garrison: all of it (%2); the garrison is as big as the town wants (%3 of %4 power, %5 squads)", round _w, _waits3 apply { round _x }, _stay call _fnc_power, _wants, count _stay]] call AIC_T_check;
_c set ["orderQueue", []];
_c deleteAt "orderQueueIndex";
// what is left of those who had the town is no attack on it
private _known = _c getOrDefault ["knownEnemies", []];
private _fnc_seen = { // enemies near the town: [m from its middle, power, s since they were seen, in the air]; squads told then
    params ["_m", "_pow", ["_ago", 5], ["_air", false]];
    { (_x call _fnc_rec) set ["consolidateUntil", time + 20] } forEach (_holders - _walkers);
    _c set ["knownEnemies", [createHashMapFromArray [["pos", (_main get "pos") vectorAdd [0, _m, 0]], ["power", _pow], ["lastSeen", time - _ago], ["airborne", _air]]]];
    [_c] call AIC_fnc_briefHolders;
    count (call _fnc_heard)
};
private _fnc_short = { (_holders - _walkers) findIf { ((_x call _fnc_rec) get "consolidateUntil") > time + 21 } < 0 }; // nobody holds on longer
private _calm5 = [[800, 5], [100, _wants], [800, _wants, AIC_BRIEF_CALM + 5], [800, _wants, 5, true], [1000, _wants]] apply { [_x call _fnc_seen, call _fnc_short] };
[_id, _calm5 findIf { _x isNotEqualTo [count _heard, true] } < 0, format ["five beaten men 600 m outside, a force inside the town, one seen two minutes ago, aircraft, one too far off: %1 squads hear of the next attack all the same and nobody holds on longer (%2)", count _heard, _calm5]] call AIC_T_check;
// he comes for the town, as strong as its garrison; one of ours is still far out
private _farOne = _walkers select 1;
{ _x setPosATL ((_main get "pos") vectorAdd [random 20, -AIC_CONSOLIDATE_RANGE - 100, 0]) } forEach (units _farOne);
private _farTold = [[800, 5] call _fnc_seen, "briefed" in (_farOne call _fnc_rec), "stays" in (_farOne call _fnc_rec)];
[800, _wants] call _fnc_seen;
_main set ["takenTime", time - 200];
private _farFree = _farOne in ([_c] call AIC_fnc_availableGroups);
[_id, (_farTold select 1) && { !(_farTold select 2) } && { _farFree }, format ["one who is still far out when the town falls hears of it too (%1) and is free after three minutes, also while it is attacked (%2)", _farTold, _farFree]] call AIC_T_check;
{ _x setPosATL ((_main get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _farOne);
_main set ["takenTime", time - 100];
private _comes = [[800, _wants], [100, _wants], [800, 5], [100, _wants]] apply { _x call _fnc_seen };
[_id, _comes isEqualTo [0, 0, count _heard, count _heard], format ["he comes nearer and is in the town: nobody hears of another task; he has gone: they do (%1 squads told)", _comes]] call AIC_T_check;
[800, _wants] call _fnc_seen;
private _none = (call _fnc_heard) isEqualTo [];
private _on = (_holders - _walkers) findIf { ((_x call _fnc_rec) get "consolidateUntil") < time + 50 } < 0;
_main set ["takenTime", time - 200];
private _pool = [_c] call AIC_fnc_availableGroups;
private _in = _walkers findIf { _x in _pool } < 0;
[_id, _none && { _on } && { _in }, format ["the enemy comes for the town: what they were told does not count (%1), they hold on (%2), those on their way in come (%3)", _none, _on, _in]] call AIC_T_check;
_c set ["knownEnemies", []];
_main set ["takenTime", time - 100];
_main set ["alarmTime", time - 30];
[_c] call AIC_fnc_briefHolders;
_none = (call _fnc_heard) isEqualTo [];
_main set ["alarmTime", time - AIC_BRIEF_CALM - 5];
[_c] call AIC_fnc_briefHolders;
private _again = count (call _fnc_heard);
[_id, _none && { _again == count _heard }, format ["an alarm there: nobody is told (%1), two minutes later they are (%2)", _none, _again]] call AIC_T_check;
// a town that wants more than there are, and the setting off
((_c get "garrisons") get _mid) set ["desired", 1000];
[_c] call AIC_fnc_briefHolders;
_main set ["takenTime", time - 200];
_pool = [_c] call AIC_fnc_availableGroups;
private _all3 = (call _fnc_heard) isEqualTo [] && { _walkers findIf { _x in _pool } < 0 };
_set set ["briefWhileHolding", false];
[_c] call AIC_fnc_briefHolders;
_pool = [_c] call AIC_fnc_availableGroups;
private _off = _holders findIf { private _r = _x call _fnc_rec; "briefed" in _r || { "stays" in _r } } < 0 && { _walkers findIf { !(_x in _pool) } < 0 };
[_id, _all3 && { _off }, format ["all are needed as its garrison: nobody hears of it and nobody still on his way in gets another job (%1); setting off: neither (%2)", _all3, _off]] call AIC_T_check;
_set set ["briefWhileHolding", true];
_c set ["knownEnemies", _known];
{ _main deleteAt _x } forEach ["takenTime", "alarmTime", "briefWaits"];
[_c] call AIC_fnc_garrisonStatus;
{ private _r = _x call _fnc_rec; _r deleteAt "briefed"; _r set ["consolidateUntil", time + 1000] } forEach _holders;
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
