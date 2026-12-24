// the operation's reserve when things do not go to plan (AIC_fnc_operationCycle,
// AIC_fnc_allocateForces): sent in while the stance is BALANCED, needed at home while it is
// DEFENSIVE, its waiting place attacked, lost or given up; and men of the operation are never stored as data. A
// new one formed at its own place takes the patrol there first, not the squads with posts (setting "keepPosts")
private _id = "OPRESERVE";
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false]
]] call AIC_T_cmd;
private _fnc_place = {
    params ["_name", "_at", "_prio", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, _prio, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _base = ["ResBase", [-2500, 0], 1, west] call _fnc_place;
_base set ["isBase", true];
private _village = ["ResVillage", [800, 0], 1, west] call _fnc_place;
private _mill = ["ResMill", [900, 1200], 1, west] call _fnc_place;
private _town = ["ResTown", [1800, 0], 5, east] call _fnc_place;
private _tid = _town get "id";
private _vid = _village get "id";
private _squads = [];
// (numbers 5 to 7 are the reserve: they stand at the village)
for "_i" from 0 to 11 do {
    private _from = if (_i in [5, 6, 7]) then { _village get "pos" } else { _basePos };
    _squads pushBack ([west, _from vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40, 0], 8] call AIC_T_squad);
};
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _attackers = _squads select [0, 5];
private _reserve = _squads select [5, 3];
private _fnc_give = {
    params ["_groups", "_task", "_obj"];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", _task], ["objective", _obj get "id"], ["taskPos", _obj get "pos"], ["taskTime", time]];
    } forEach _groups;
};
// an attack under way that has what it needs, three squads held back at the village
private _fnc_state = {
    params ["_reserveTo"];
    [_attackers, "ATTACK", _town] call _fnc_give;
    [_reserve, "DEFEND", _village] call _fnc_give;
    { (_x call _fnc_rec) set ["opReserve", true] } forEach _reserve;
    private _men = [];
    { _men append (units _x) } forEach _attackers;
    { _x setVariable ["AIC_operation", 7] } forEach _men;
    _c set ["operation", createHashMapFromArray [
        ["n", 7], ["main", _tid], ["supports", []], ["place", _vid], ["start", time],
        ["men", createHashMapFromArray [[_tid, _men]]], ["lossShare", 0], ["reserveTo", _reserveTo], ["reserveWhy", ""]
    ]];
    { _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["estPower", 4]];
    _c set ["threats", []];
};
// (4 m apart: at random places some stood in one another, and twice two of the eight were dead a moment later)
private _fnc_home = {
    { private _row = _forEachIndex; { _x setPosATL (_basePos vectorAdd [4 * _forEachIndex - 14, -40 - 5 * _row, 0]) } forEach (units _x) } forEach _attackers;
};
private _fnc_sent = {
    params ["_plan", "_tasks", "_obj"];
    { private _g = _x; (_plan findIf { (_x get "group") isEqualTo _g && { (_x get "task") in _tasks } && { (_x get "objective") == (_obj get "id") } }) >= 0 } count _reserve
};

// --- sent in while the big fight has pushed the stance to BALANCED ---------------------------
[""] call _fnc_state;
_c set ["stance", "BALANCED"];
private _n = [[_c] call AIC_fnc_allocateForces, ["ATTACK"], _town] call _fnc_sent;
[_id, _n == 0, format ["BALANCED: the reserve waits until it is sent in (%1 of 3 go)", _n]] call AIC_T_check;
[_tid] call _fnc_state;
_n = [[_c] call AIC_fnc_allocateForces, ["ATTACK"], _town] call _fnc_sent;
[_id, _n == 3, format ["BALANCED: sent in, %1 of 3 reserve squads go", _n]] call AIC_T_check;
[_id, { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } count _reserve == 0, "they are an ordinary force then"] call AIC_T_check;

// --- on the defensive: a strong enemy at another place of ours -------------------------------
[""] call _fnc_state;
_c set ["stance", "DEFENSIVE"];
private _at = _mill get "pos";
_c set ["threats", [createHashMapFromArray [
    ["pos", _at], ["power", 30], ["groundPower", 30], ["armorPower", 0], ["aaLevel", 0], ["hasArty", false], ["vel", [0, 0, 0]],
    ["newestSeen", time], ["minErr", 5], ["count", 3], ["contacts", []]
]]];
_c set ["threatGridTime", -1];
_c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
// (REINFORCE: a DEFEND target farther off)
_n = [[_c] call AIC_fnc_allocateForces, ["DEFEND", "REINFORCE"], _mill] call _fnc_sent;
[_id, _n > 0, format ["DEFENSIVE: %1 of 3 reserve squads help the place that is attacked", _n]] call AIC_T_check;

// --- the place where it waits is attacked: it stays and fights, and is not sent away ----------
[""] call _fnc_state;
_c set ["stance", "OFFENSIVE"];
{ (_x call _fnc_rec) set ["taskTime", time - 1000] } forEach _reserve;
{ _village set _x } forEach [["owner", sideUnknown], ["prevOwner", west], ["estPower", 10]];
{ { _x setPosATL ((_town get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach _attackers;
_c set ["assaults", createHashMapFromArray [[_tid, createHashMapFromArray [["id", _tid], ["key", "t"], ["pos", _town get "pos"], ["stage", []], ["state", "GO"], ["time", time], ["goTime", time], ["contactTime", time]]]]];
(_c get "settings") set ["keepPressure", false];
[_c] call AIC_fnc_scoreObjectives;
[_c] call AIC_fnc_operationCycle;
private _op = _c get "operation";
_n = [[_c] call AIC_fnc_allocateForces, ["DEFEND", "REINFORCE"], _village] call _fnc_sent;
[_id, (_op get "place") == _vid && { (_op get "reserveTo") == "" } && { _n == 3 }, format ["its place is attacked: %1 of 3 squads defend it ('%2'), it is not sent to '%3'", _n, _op get "place", _op get "reserveTo"]] call AIC_T_check;
_village set ["owner", west];
[_c] call AIC_fnc_operationCycle;
[_id, (_op get "reserveTo") == _tid, format ["it held: the reserve goes where it goes well ('%1')", _op get "reserveTo"]] call AIC_T_check;
(_c get "settings") set ["keepPressure", true];
_c set ["assaults", createHashMap];
call _fnc_home;

// --- enemies near the place where it waits: that is its job then, and no second reserve forms
[""] call _fnc_state;
_c set ["stance", "OFFENSIVE"];
// (an attack that is under way and gets on)
_c set ["assaults", createHashMapFromArray [[_tid, createHashMapFromArray [["id", _tid], ["key", "t"], ["pos", _town get "pos"], ["stage", []], ["state", "GO"], ["time", time], ["goTime", time], ["contactTime", time]]]]];
private _fnc_held = { _squads select { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } };
private _fnc_new = { // squads that join the reserve in this plan
    { (_x call _fnc_rec) deleteAt "opReserve" } forEach (_squads - _reserve);
    private _had = call _fnc_held;
    { _x set ["taskTime", time - 1000] } forEach ((_squads - _attackers - _reserve) apply { _x call _fnc_rec });
    [_c] call AIC_fnc_garrisonStatus;
    [_c] call AIC_fnc_allocateForces;
    count ((call _fnc_held) - _had)
};
private _quiet = call _fnc_new;
_c set ["threats", [createHashMapFromArray [
    ["pos", (_village get "pos") vectorAdd [0, 250, 0]], ["power", 20], ["groundPower", 20], ["armorPower", 0], ["aaLevel", 0], ["hasArty", false], ["vel", [0, 0, 0]],
    ["newestSeen", time], ["minErr", 5], ["count", 3], ["contacts", []]
]]];
_c set ["threatGridTime", -1];
_c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
private _busy = call _fnc_new;
_c set ["threats", []];
_c set ["threatRev", (_c getOrDefault ["threatRev", 0]) + 1];
{ (_x call _fnc_rec) set ["brokenUntil", time + 600] } forEach _reserve;
private _shaken = call _fnc_new;
{ (_x call _fnc_rec) set ["brokenUntil", -1] } forEach _reserve;
private _back = call _fnc_new;
{ (_x call _fnc_rec) deleteAt "opReserve" } forEach _reserve;
private _gone = call _fnc_new;
[_id, _quiet == 0 && { _busy == 0 } && { _gone > 0 }, format ["the reserve counts its squads also when they have enemies to look after: %1 new ones without, %2 with enemies near its place; %3 once there is no reserve", _quiet, _busy, _gone]] call AIC_T_check;
[_id, _shaken > 0 && { _back == 0 }, format ["its squads are broken: others take their place (%1), none once they are back (%2)", _shaken, _back]] call AIC_T_check;
// (two of the three squads at the village have posts, the third one patrols)
private _marked = call _fnc_held;
private _walker = _reserve select 2;
// (a sixth squad for the attack: with the reserve kept back it cannot have more, so it takes none of the village.
// The patrol is the farthest from the middle, and more than the 200 m up to which all count as equally
// near: by the distance alone it would come last)
private _sixth = (_squads select 8) call _fnc_rec;
private _sixthWas = ["task", "objective", "taskPos", "taskTime"] apply { [_x, _sixth getOrDefault [_x, ""]] };
[[_squads select 8], "ATTACK", _town] call _fnc_give;
private _walkerWas = getPosATL leader _walker;
{ _x setPosATL ((_village get "pos") vectorAdd [4 * _forEachIndex - 14, -260, 0]) } forEach units _walker;
private _homes = _reserve apply { (_x call _fnc_rec) getOrDefault ["home", ""] };
{ (_x call _fnc_rec) set ["home", _vid] } forEach _reserve;
{ { _x setVariable ["AIC_garrisonSpot", getPosATL _x] } forEach units _x } forEach (_reserve - [_walker]);
private _who = [false, true] apply {
    (_c get "settings") set ["keepPosts", _x];
    { (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads;
    [_reserve, "DEFEND", _village] call _fnc_give;
    [[_walker], "PATROL", _village] call _fnc_give;
    call _fnc_new;
    private _in = (call _fnc_held) arrayIntersect _reserve;
    [count _in, _walker in _in]
};
(_c get "settings") set ["keepPosts", false];
[_id, (_who select 0) in [[1, false], [2, false]] && { (_who select 1) in [[1, true], [2, true]] }, format ["a reserve formed at its own place, squads of the village in it and whether the patrol is one of them: off %1, on %2", _who select 0, _who select 1]] call AIC_T_check;
{ { _x setVariable ["AIC_garrisonSpot", nil] } forEach units _x; (_x call _fnc_rec) set ["home", _homes select _forEachIndex] } forEach _reserve;
{ _x setPosATL (_walkerWas vectorAdd [4 * _forEachIndex, 0, 0]) } forEach units _walker;
{ _sixth set _x } forEach _sixthWas;
{ (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads;
{ (_x call _fnc_rec) set ["opReserve", true] } forEach _marked;
[_reserve, "DEFEND", _village] call _fnc_give;
_c set ["assaults", createHashMap];

// --- its place is attacked in the moment the main attack is won: it does not leave either -------
// (first with the next aim known, then with a supporting attack that becomes the main one)
private _millId = _mill get "id";
private _fnc_won = {
    params ["_supports", "_assaults", "_holder", ["_there", true]];
    [""] call _fnc_state;
    // (nor one of the others, whom the planner has put into the reserve meanwhile)
    if (!_there) then { { (_x call _fnc_rec) deleteAt "opReserve" } forEach _squads };
    _c set ["stance", "OFFENSIVE"];
    _c set ["assaults", _assaults];
    _c deleteAt "operationPause";
    { _village set _x } forEach [["owner", _holder], ["prevOwner", west], ["estPower", 10]];
    _town set ["owner", west];
    _mill set ["owner", east];
    { (_c get "operation") set _x } forEach [["supports", _supports], ["next", _millId]];
    { (_x call _fnc_rec) set ["readyFor", [_millId, time - 60]] } forEach _reserve;
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _o = _c get "operation";
    [_o getOrDefault ["main", ""], _o getOrDefault ["place", ""], _o getOrDefault ["reserveTo", "-"], { ((_x call _fnc_rec) getOrDefault ["opReserve", false]) isEqualTo true } count _reserve]
};
private _won = [[], createHashMap, sideUnknown] call _fnc_won;
[_id, _won isEqualTo [_millId, _vid, "", 3], format ["the main attack is won while its place is attacked: it stays (main attack, place, sent to, squads: %1)", _won]] call AIC_T_check;
_n = { "readyFor" in (_x call _fnc_rec) } count _reserve;
[_id, _n == 0, format ["it is not ready for the next attack any more: that order takes its whole time later (%1 of 3 still are)", _n]] call AIC_T_check;
private _plan = [_c] call AIC_fnc_allocateForces;
_n = [_plan, ["ATTACK"], _mill] call _fnc_sent;
[_id, _n == 0, format ["%1 of 3 squads leave for the next attack, %2 are told to defend the place", _n, [_plan, ["DEFEND", "REINFORCE"], _village] call _fnc_sent]] call AIC_T_check;
_won = [[], createHashMap, sideUnknown, false] call _fnc_won;
[_id, (_won select 0) == _millId && { (_won select 1) != _vid }, format ["with nobody waiting there the new reserve gathers at a quiet place (%1)", _won]] call AIC_T_check;
private _under = createHashMapFromArray [[_millId, createHashMapFromArray [["id", _millId], ["key", "m"], ["pos", _mill get "pos"], ["stage", []], ["state", "STAGE"], ["time", time]]]];
_won = [[_millId], _under, sideUnknown] call _fnc_won;
[_id, _won isEqualTo [_millId, _vid, "", 3], format ["the same when a supporting attack becomes the main one (%1)", _won]] call AIC_T_check;
_won = [[], createHashMap, west] call _fnc_won;
[_id, (_won select 0) == _millId && { (_won select 2) == _millId }, format ["with its place quiet it goes along at once (%1)", _won]] call AIC_T_check;
_n = { private _k = (_x call _fnc_rec) getOrDefault ["readyFor", ["", time]]; (_k select 0) == _millId && { time - (_k select 1) >= 60 } } count _reserve;
[_id, _n == 3, format ["the minute it has known that counts for %1 of 3 squads", _n]] call AIC_T_check;
// (a broken squad is no reserve that could go along)
{ (_x call _fnc_rec) deleteAt "opReserve" } forEach (_squads - _reserve);
{ (_x call _fnc_rec) set ["brokenUntil", time + 600] } forEach _reserve;
_won = [[], createHashMap, west] call _fnc_won;
{ (_x call _fnc_rec) set ["brokenUntil", -1] } forEach _reserve;
[_id, (_won select 0) == _millId && { (_won select 2) == "" }, format ["all of it is broken: nobody goes along, a new one can form (%1)", _won]] call AIC_T_check;

// --- it was sent in and has joined, only one squad still has the mark: a new one can form when that one is of no use ---
_town set ["owner", east];
_c deleteAt "operationPause";
{ { _x setPosATL ((_town get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach _attackers;
private _fnc_after = { // where the reserve goes after the next cycle, with this one squad: [broken until, task, record "recover"]
    params [["_until", -1], ["_task", "DEFEND"], ["_recover", createHashMap]];
    [_tid] call _fnc_state;
    _c set ["stance", "OFFENSIVE"];
    _c set ["assaults", createHashMapFromArray [[_tid, createHashMapFromArray [["id", _tid], ["key", "t"], ["pos", _town get "pos"], ["stage", []], ["state", "GO"], ["time", time], ["goTime", time], ["contactTime", time]]]]];
    { (_c get "operation") set _x } forEach [["next", _millId], ["headway", [0, time]]];
    { (_x call _fnc_rec) deleteAt "opReserve" } forEach (_squads - [_reserve select 0]);
    private _r = (_reserve select 0) call _fnc_rec;
    { _r set _x } forEach [["brokenUntil", _until], ["task", _task], ["recover", _recover]];
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    _r set ["brokenUntil", -1];
    _r deleteAt "recover";
    (_c getOrDefault ["operation", createHashMap]) getOrDefault ["reserveTo", "-"]
};
private _to4 = [[], [time + 600], [-1, "RETREAT"], [-1, "IDLE", createHashMapFromArray [["phase", "WAIT"]]]] apply { _x call _fnc_after };
[_id, _to4 isEqualTo [_tid, "", "", ""], format ["one squad of the reserve that was sent in is not there yet: no new one; it is broken, on the run, gone back for new men: a new one can form (sent to: %1)", _to4]] call AIC_T_check;
// (it broke on its way into the main attack, which fails: a supporting attack is the main one now, and
// the reserve is not tied to the place nobody attacks any more)
[_tid] call _fnc_state;
_c set ["stance", "OFFENSIVE"];
[_attackers, "ATTACK", _mill] call _fnc_give;
{ { _x setPosATL ((_mill get "pos") vectorAdd [random 20, random 20, 0]) } forEach (units _x) } forEach _attackers;
_op = _c get "operation";
_op set ["supports", [_millId]];
_op set ["men", createHashMapFromArray [[_millId, (_op get "men") get _tid]]];
_c set ["assaults", createHashMapFromArray [[_millId, createHashMapFromArray [["id", _millId], ["key", "m"], ["pos", _mill get "pos"], ["stage", []], ["state", "GO"], ["time", time], ["goTime", time], ["contactTime", time]]]]];
_town set ["failedUntil", time + 600];
{ (_x call _fnc_rec) set ["brokenUntil", time + 600] } forEach _reserve;
[_c] call AIC_fnc_scoreObjectives;
[_c] call AIC_fnc_operationCycle;
{ (_x call _fnc_rec) set ["brokenUntil", -1] } forEach _reserve;
_town deleteAt "failedUntil";
_op = _c getOrDefault ["operation", createHashMap];
[_id, (_op getOrDefault ["main", ""]) == _millId && { (_op getOrDefault ["reserveTo", _tid]) in ["", _millId] }, format ["it broke on its way into the main attack, that failed, and '%1' is the main one now: it is not tied to the old place ('%2')", _op getOrDefault ["main", ""], _op getOrDefault ["reserveTo", "-"]]] call AIC_T_check;
call _fnc_home;
_town set ["owner", east];
_mill set ["owner", west];
_c set ["assaults", createHashMap];
_c deleteAt "operationPause";

// --- the place where it waits is lost --------------------------------------------------------
[""] call _fnc_state;
_c set ["stance", "OFFENSIVE"];
_village set ["owner", east];
[_c] call AIC_fnc_scoreObjectives;
[_c] call AIC_fnc_operationCycle;
private _new = (_c get "operation") getOrDefault ["place", ""];
[_id, _new == (_mill get "id"), format ["its place is lost: it waits at the next one (%1)", _new]] call AIC_T_check;
_village set ["owner", west];

// --- the place where it waits is given up as hopeless (AIC_fnc_frontPostures): it leaves with the others
// and does not go back alone, whether the enemy is in there already or not -------------------------------
{
    _x params ["_holder", "_what"];
    [""] call _fnc_state;
    _c set ["stance", "OFFENSIVE"];
    { _village set _x } forEach [["owner", _holder], ["prevOwner", west], ["estPower", 10], ["giveSince", time - 200]];
    _village deleteAt "givenUntil";
    _c set ["knownEnemies", [createHashMapFromArray [["pos", [1000, 0] call AIC_T_at], ["power", 400], ["lastSeen", time], ["type", "INF"]]]];
    { (_x call _fnc_rec) set ["lastHit", time] } forEach _reserve;
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_frontPostures;
    private _out = { ((_x call _fnc_rec) getOrDefault ["objective", ""]) != _vid } count _reserve;
    [_c] call AIC_fnc_operationCycle;
    private _waits = (_c get "operation") getOrDefault ["place", ""];
    private _orders = [_c] call AIC_fnc_allocateForces;
    private _back = [_orders, ["DEFEND", "REINFORCE", "ATTACK"], _village] call _fnc_sent;
    _n = [_orders, ["DEFEND"], _mill] call _fnc_sent;
    [_id, (_village getOrDefault ["givenUntil", -1]) > time && { _out == 3 } && { _waits == _millId } && { _back == 0 } && { _n == 3 },
        format ["its place is given up (%1): %2 of 3 squads leave, %3 are sent back, %4 wait at the next one ('%5')", _what, _out, _back, _n, _waits]] call AIC_T_check;
} forEach [[sideUnknown, "the enemy is in it"], [west, "he is not in it yet"]];
{ _village deleteAt _x } forEach ["givenUntil", "giveSince", "posture"];
_village set ["owner", west];
_c set ["knownEnemies", []];

// --- men of the running operation are not stored as data (their objects are counted) ---------
[""] call _fnc_state;
private _g = _attackers select 0;
private _rec = _g call _fnc_rec;
(_c get "settings") set ["cacheDistance", 600];
[[_g], "DEFEND", _base] call _fnc_give;
_rec set ["garrisonDone", true];
_rec set ["lastEngaged", -1e6];
[_c, _g, true] call AIC_fnc_setGroupSim;
[_c] call AIC_fnc_cacheCycle;
_rec set ["cacheSeen", time - 1000];
[_c] call AIC_fnc_cacheCycle;
private _stored = count (_rec getOrDefault ["cache", []]);
_c set ["operation", createHashMap];
[_c] call AIC_fnc_cacheCycle;
_rec set ["cacheSeen", time - 1000];
[_c] call AIC_fnc_cacheCycle;
private _after = count (_rec getOrDefault ["cache", []]);
[_id, _stored == 0 && { _after == 7 }, format ["a squad of the operation is not stored (%1 men), once it is over it is (%2)", _stored, _after]] call AIC_T_check;
