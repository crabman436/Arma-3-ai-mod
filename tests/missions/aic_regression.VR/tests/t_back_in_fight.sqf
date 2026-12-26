// broken squads that need not go home (setting "backInTheFight", AIC_fnc_backToFight, AIC_fnc_recoverCycle). As in one
// of our battles: three squads stand at the rally spot, a kilometre from their base and 1.4 km from the town they broke
// at, and are fit again because others have joined them (5 of 5 men, 4 of 4, 4 of 5). The town has fallen meanwhile:
// they go there and not home. So does half a squad whose other half holds the town, and the two become one. While the
// assault still goes on they stay where they are and the plan may use them for anything but this assault. Nobody goes
// before his 600 s are over, into a place that is attacked, or with too few men. And nobody waits for a truck when
// home begins a few hundred metres away
#include "\z\aic\addons\main\script_component.hpp"

private _id = "BACK";
private _c = [west, [
    ["backInTheFight", true], ["fallBackTogether", true], ["dynamicSquads", true], ["cacheDistance", 0], ["manageDynSim", false], ["manageGarrisons", true],
    ["reserveRatio", 0], ["useQRF", false], ["useRecon", false], ["useMorale", true], ["operations", false], ["jevEnabled", false], ["orderDelay", 0],
    ["useAir", false], ["useTransport", true], ["useHeadlessClients", false], ["wholeSquads", false], ["keepPressure", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [0, 0] call AIC_T_at;
private _spot = [-1400, 0] call AIC_T_at;
private _basePos = [-2450, 0] call AIC_T_at;
private _town = [_c, _pos, "BackTown", 200, 5, "MARKER"] call AIC_fnc_addObjective;
private _tid = _town get "id";
private _base = [_c, _basePos, "BackBase", 600, 1, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];
private _bid = _base get "id";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_rc = { (_this call _fnc_rec) getOrDefault ["recover", createHashMap] };
private _fnc_men = { { alive _x } count (units _this) };
private _fnc_put = { params ["_g", "_at"]; { _x setPosATL (_at getPos [3 * _forEachIndex, 0]) } forEach (units _g) };
private _fnc_what = { private _r = _this call _fnc_rec; format ["%1 '%2' %3", _r getOrDefault ["task", ""], _r getOrDefault ["objective", ""], (_this call _fnc_rc) getOrDefault ["phase", "-"]] };
private _fnc_goes = { private _r = _this call _fnc_rec; !("recover" in _r) && { (_r getOrDefault ["task", ""]) in ["DEFEND", "TRANSPORTED"] } && { ((_r getOrDefault ["objective", ""]) isEqualTo _tid) } };

private _squads = [5, 4, 4] apply { [west, _spot, _x] call AIC_T_squad };
private _whole = [west, _spot getPos [60, 0], 8] call AIC_T_squad;
// F51: several cases put men on the same rally spot. The test sets losses by initialSize and by removing men from the split squad.
{ { _x allowDamage false } forEach units _x } forEach (_squads + [_whole]);
private _driver = (["B_Truck_01_transport_F", _basePos getPos [40, 0]] call AIC_T_veh) select 1;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
_squads params ["_s5", "_s4", "_s45"];
private _half = ([_c, _whole, 2, (units _whole) select [4, 4], true] call AIC_fnc_splitGroup) param [0, grpNull];
if (isNull _half) exitWith { [_id, false, "setup: a squad in two halves"] call AIC_T_check };
{ deleteVehicle _x } forEach ((units _half) select [2]);
sleep 0.5;

// everybody at the spot as long after the break as it takes, and the world as this case wants it
private _fnc_ready = {
    params ["_groups", ["_owner", west], ["_since", 700], ["_assault", ""]];
    _set set ["backInTheFight", true];
    // (the trucks AIC_fnc_findTransport found for the same squad less than 5 s ago: none was free then, and by the clock of this case
    // that is long past. Without this the last case is red whenever the squad of four was the last one to ask before)
    _c deleteAt "transportPool";
    { _c set _x } forEach [["knownEnemies", []], ["threats", []], ["orderQueue", []]];
    { _y deleteAt "recover" } forEach _gd;
    { _town set _x } forEach [["owner", _owner], ["prevOwner", [west, east] select (_owner isEqualTo west)], ["takenTime", [-1e6, time - 300] select (_owner isEqualTo west)]];
    {
        [_x, _spot getPos [20 * _forEachIndex, 90]] call _fnc_put;
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", "DEFEND"], ["objective", ""], ["taskPos", +_spot], ["taskTime", time - 200], ["home", _bid], ["lastEngaged", -1e6],
            ["brokenUntil", time + AIC_MORALE_BROKEN_TIME - _since], ["morale", 0.8], ["joinedAt", -1e6]];
        _r deleteAt "rejoin";
        _r set ["recover", createHashMapFromArray [
            ["phase", "WAIT"], ["spot", +_spot], ["base", _bid], ["place", ""], ["time", time - AIC_RALLY_MEET - 5], ["tryTime", -1e6], ["from", [[_tid, _assault]]]
        ]];
    } forEach _groups;
};

// --- the three squads ---------------------------------------------------------------------------------
{ (_x call _fnc_rec) set ["initialSize", [5, 4, 5] select _forEachIndex] } forEach _squads;
[_squads] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
[_id, ({ _x call _fnc_goes } count _squads) == 3, format ["5 of 5 men, 4 of 4 and 4 of 5, and the town is ours: they go there (%1)", _squads apply { _x call _fnc_what }]] call AIC_T_check;
[_id, ({ ((_x call _fnc_rec) getOrDefault ["home", ""]) isEqualTo _tid } count _squads) == 3, "and it is their home now"] call AIC_T_check;
{ [_c, _x, "IDLE", [], "", true] call AIC_fnc_issueOrder } forEach _squads;
[_squads] call _fnc_ready;
_set set ["backInTheFight", false];
[_c] call AIC_fnc_recoverCycle;
[_id, ({ _x call _fnc_goes } count _squads) == 0 && { ({ count (_x call _fnc_rc) > 0 } count _squads) == 3 }, format ["setting off: nobody does (%1)", _squads apply { _x call _fnc_what }]] call AIC_T_check;
{ private _r = _x call _fnc_rec; if ((_r getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") then { [_c, _x, "DEFEND", _spot, "", true] call AIC_fnc_issueOrder } } forEach _squads;
[_c, _driver, "IDLE", [], "", true] call AIC_fnc_issueOrder;

// --- not yet, not there, not with so few --------------------------------------------------------------
[[_s5], west, 500] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
[_id, ((_s5 call _fnc_rc) getOrDefault ["phase", ""]) == "WAIT" && { !("fit" in (_s5 call _fnc_rc)) } && { !("fitSince" in (_s5 call _fnc_rc)) },
    format ["500 s after the break it stays where it is, and its ten minutes have not begun (%1)", _s5 call _fnc_what]] call AIC_T_check;
[[_s5]] call _fnc_ready;
private _enemy = createHashMapFromArray [["pos", _pos getPos [500, 90]], ["power", 8], ["count", 8], ["type", "INF"], ["lastSeen", time], ["known", []], ["airborne", false]];
_c set ["knownEnemies", [+_enemy]];
[_c] call AIC_fnc_recoverCycle;
private _waits = _s5 call _fnc_what;
private _whyWaits = (_s5 call _fnc_rc) getOrDefault ["whyNot", ""];
private _fought = ((_s5 call _fnc_rc) getOrDefault ["phase", ""]) == "WAIT";
(_s5 call _fnc_rc) set ["fitSince", time - AIC_FIT_WAIT - 5];
_c set ["orderQueue", [[time + 200, _s5, "ATTACK", _pos getPos [3000, 90], "", false, time - 200, time]]];
[_c] call AIC_fnc_recoverCycle;
private _queued = ((_s5 call _fnc_rc) getOrDefault ["phase", ""]) == "WAIT";
_c set ["orderQueue", []];
[_id, _queued, format ["with an order on its way it does not go home (%1)", _s5 call _fnc_what]] call AIC_T_check;
[_c] call AIC_fnc_recoverCycle;
[_id, _fought && { ((_s5 call _fnc_rc) getOrDefault ["phase", ""]) in ["WALK", "RIDE"] }, format ["enemies 500 m from the town: it does not go there (%1), and after ten minutes it goes home (%2)", _waits, _s5 call _fnc_what]] call AIC_T_check;
(_s4 call _fnc_rec) set ["initialSize", 8];
[[_s4]] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
[_id, ((_s4 call _fnc_rc) getOrDefault ["phase", ""]) in ["WALK", "RIDE"], format ["4 of 8 men go home for new ones (%1)", _s4 call _fnc_what]] call AIC_T_check;
private _whyHome = (_s4 call _fnc_rc) getOrDefault ["whyNot", ""];
[_id, [_whyWaits, _whyHome] isEqualTo ["attacked", "few"], format ["and the log says why they do not go to the town (%1)", [_whyWaits, _whyHome]]] call AIC_T_check;
(_s4 call _fnc_rec) set ["initialSize", 4];

// --- half a squad, the other half is in the town ------------------------------------------------------
[[_half]] call _fnc_ready;
_set set ["useTransport", false];
[_whole, _pos] call _fnc_put;
private _wr = _whole call _fnc_rec;
{ _wr set _x } forEach [["task", "DEFEND"], ["objective", _tid], ["taskPos", +_pos], ["home", _tid], ["lastEngaged", -1e6], ["brokenUntil", -1], ["teamTime", time - AIC_TEAM_LIFETIME - 100]];
[_c] call AIC_fnc_teamCycle;
private _known = ((_half call _fnc_rec) getOrDefault ["teamId", 0]) > 0;
_c set ["knownEnemies", [+_enemy]];
[_c] call AIC_fnc_recoverCycle;
[_id, ((_half call _fnc_rc) getOrDefault ["phase", ""]) == "WALK", format ["half a squad goes home while the town of its other half is attacked (%1)", _half call _fnc_what]] call AIC_T_check;
[[_half]] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
[_id, _known && { _half call _fnc_goes }, format ["2 of 4 men go to their other half in the town (%1, still a team of it: %2)", _half call _fnc_what, _known]] call AIC_T_check;
// (a man or two of four count as fit for the rear only)
(_half call _fnc_rec) set ["strength", 0.25];
private _back = ([_c] call AIC_fnc_allocateForces) select { (_x get "group") isEqualTo _half };
[_id, _back isEqualTo [], format ["and nobody sends them to the rear on the way (%1)", _back apply { _x get "task" }]] call AIC_T_check;
_set set ["useTransport", true];
[_half, _pos getPos [250, 90]] call _fnc_put;
{ (_x call _fnc_rec) set ["teamTime", time - AIC_TEAM_MIN_APART - 10] } forEach [_whole, _half];
{ (_x call _fnc_rec) set ["lastEngaged", -1e6] } forEach [_whole, _half];
[_c] call AIC_fnc_teamCycle;
sleep 0.5;
[_id, _whole call _fnc_men == 6 && { _half call _fnc_men == 0 }, format ["and are one squad with it there (%1 and %2 men)", _whole call _fnc_men, _half call _fnc_men]] call AIC_T_check;

// --- the town still holds out: free, but not for this assault -----------------------------------------
{ private _r = _x call _fnc_rec; _r set ["task", "DEFEND"]; _r deleteAt "recover" } forEach [_s4, _s45, _whole];
_c set ["assaults", createHashMap];
{ _town set _x } forEach [["owner", east], ["ownerTime", time], ["reconTime", time], ["estPower", 2], ["failedUntil", -1]];
[_id, (_s5 call _fnc_men) == 5, "setup: all five men are still alive before the assault"] call AIC_T_check;
private _a = [_c, _s5, _pos, _tid] call AIC_fnc_assaultFor;
private _key = _a getOrDefault ["key", ""];
[[_s5], east, 700, _key] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
[_id, "fit" in (_s5 call _fnc_rc) && { ((_s5 call _fnc_rc) getOrDefault ["phase", ""]) == "WAIT" } && { _s5 in ([_c, [], true] call AIC_fnc_availableGroups) },
    format ["the assault goes on: the squad of five is free for the plan and stays at the spot (%1)", _s5 call _fnc_what]] call AIC_T_check;
(_s5 call _fnc_rec) set ["power", 12];
private _fnc_sent = {
    { _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["estPower", 2]];
    _c set ["stance", "OFFENSIVE"];
    [_c] call AIC_fnc_scoreObjectives;
    (([_c] call AIC_fnc_allocateForces) findIf { (_x get "group") isEqualTo _s5 && { (_x get "task") isEqualTo "ATTACK" } && { (_x get "objective") isEqualTo _tid } }) >= 0
};
// (nobody else is there to be sent, and its base has nobody to spare: that is no reason)
{ (_x call _fnc_rec) set ["brokenUntil", time + 1000] } forEach [_s4, _s45, _whole];
_base set ["garrison", 50];
private _same = call _fnc_sent;
_a set ["key", "another one"];
private _next = call _fnc_sent;
[_id, count _a > 0 && { !_same } && { _next }, format ["it is not sent into the assault it broke in (%1), into the next one it is (%2)", _same, _next]] call AIC_T_check;
(_s5 call _fnc_rec) set ["morale", 0.2];
(_s5 call _fnc_rc) deleteAt "fit";
[_c] call AIC_fnc_recoverCycle;
[_id, !("fit" in (_s5 call _fnc_rc)), "with its morale still broken it is not fit"] call AIC_T_check;
(_s5 call _fnc_rec) set ["morale", 0.8];
_set set ["useTransport", false];
[_c, _s5, "ATTACK", _pos, _tid, true] call AIC_fnc_issueOrder;
[_c] call AIC_fnc_recoverCycle;
[_id, !("recover" in (_s5 call _fnc_rec)), "with an order of the plan the recovery is over"] call AIC_T_check;
// (the same assault again, with the squad's recovery over: by an order, then as garrison of the held place it gathered at)
private _fnc_after = {
    // (no home: its base has nobody to spare, and it is no longer free of that)
    { (_s5 call _fnc_rec) set _x } forEach [["task", "IDLE"], ["objective", ""], ["taskTime", time - 1000], ["consolidateUntil", -1], ["home", ""]];
    _c set ["orderQueue", []];
    _a set ["key", _key];
    private _again = call _fnc_sent;
    { (_s5 call _fnc_rec) set _x } forEach [["task", "IDLE"], ["objective", ""], ["taskTime", time - 1000]];
    _a set ["key", "another one"];
    [_again, call _fnc_sent]
};
private _byOrder = call _fnc_after;
[_id, _byOrder isEqualTo [false, true], format ["and the assault it broke in stays shut to it, the next one does not (%1)", _byOrder]] call AIC_T_check;
_a set ["key", _key];
[[_s5], east, 700, _key] call _fnc_ready;
(_s5 call _fnc_rec) deleteAt "brokeIn";
(_s5 call _fnc_rc) set ["place", _bid];
[_c] call AIC_fnc_recoverCycle;
private _stays = !("recover" in (_s5 call _fnc_rec));
private _asGarrison = "brokeIn" in (_s5 call _fnc_rec);
private _fnc_has = { ((_s5 call _fnc_rec) getOrDefault ["brokeIn", []]) isEqualTo [[_tid, _key]] };
[_id, _stays && { _asGarrison } && { call _fnc_has }, format ["fit again in a held place it stays there (%1) and the assault is shut to it as well (%2)", _stays, _asGarrison]] call AIC_T_check;

// (the plan sends it to its base: a job like any other, though it is its home)
[[_s5], east, 700, _key] call _fnc_ready;
(_s5 call _fnc_rec) deleteAt "brokeIn";
[_c] call AIC_fnc_recoverCycle;
private _wasFit = "fit" in (_s5 call _fnc_rc);
[_c, _s5, "DEFEND", _basePos, _bid, true] call AIC_fnc_issueOrder;
[_c] call AIC_fnc_recoverCycle;
[_id, _wasFit && { !("recover" in (_s5 call _fnc_rec)) } && { call _fnc_has }, format ["an order to hold its base ends the recovery too (%1)", _s5 call _fnc_what]] call AIC_T_check;
// (it loses men at the spot)
[[_s5], east, 700, _key] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
_wasFit = "fit" in (_s5 call _fnc_rc);
(_s5 call _fnc_rec) set ["initialSize", 9];
[_c] call AIC_fnc_recoverCycle;
[_id, _wasFit && { !("fit" in (_s5 call _fnc_rc)) }, "with too few men left it is not fit any more"] call AIC_T_check;
(_s5 call _fnc_rec) set ["initialSize", 5];
// (no base to go home to: the commander's own HQ is one as well)
private _bases = (_c get "objectives") select { (_x getOrDefault ["isBase", false]) isEqualTo true && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo west } };
[[_s5], east, 700, _key] call _fnc_ready;
(_s5 call _fnc_rec) deleteAt "brokeIn";
(_s5 call _fnc_rc) set ["fitSince", time - AIC_FIT_WAIT - 5];
{ _x set ["owner", east] } forEach _bases;
[_c] call AIC_fnc_recoverCycle;
{ _x set ["owner", west] } forEach _bases;
[_id, !("recover" in (_s5 call _fnc_rec)) && { call _fnc_has }, format ["left alone without a base it is not free for that assault either (%1)", _s5 call _fnc_what]] call AIC_T_check;

// --- a real break, and a second one on the way back ---------------------------------------------------
[_s5, _pos getPos [300, 270]] call _fnc_put;
_c set ["threats", [createHashMapFromArray [["pos", _pos getPos [300, 90]], ["power", 16], ["count", 12], ["contacts", []]]]];
private _fnc_breaks = {
    params ["_task", "_objective"];
    { (_s5 call _fnc_rec) set _x } forEach [["task", _task], ["objective", _objective], ["morale", 0.8], ["brokenUntil", -1], ["initialSize", 60]];
    [_c] call AIC_fnc_updateGroups;
    [(_s5 call _fnc_rec) getOrDefault ["brokenUntil", -1], (_s5 call _fnc_rc) getOrDefault ["from", []]]
};
(_s5 call _fnc_rec) deleteAt "recover";
_a set ["key", _key];
(_c get "assaults") set [_tid, _a];
private _first = ["ATTACK", _tid] call _fnc_breaks;
private _second = ["DEFEND", _bid] call _fnc_breaks;
[_id, (_first select 0) > time && { (_first select 1) isEqualTo [[_tid, _key]] }, format ["a squad that breaks remembers the place and the assault (%1)", _first]] call AIC_T_check;
[_id, (_second select 0) > time && { (_second select 1) isEqualTo [[_tid, _key]] }, format ["and still does when it breaks again on its way (%1)", _second]] call AIC_T_check;
(_s5 call _fnc_rec) set ["initialSize", 5];

// --- the way home: 1050 m to the middle of the base, 150 m to where home begins -----------------------
(_s4 call _fnc_rec) set ["initialSize", 8];
_set set ["useTransport", true];
[_c, _driver, "IDLE", [], "", true] call AIC_fnc_issueOrder;
[[_s4], east] call _fnc_ready;
[_c] call AIC_fnc_recoverCycle;
private _on = (_s4 call _fnc_rc) getOrDefault ["phase", ""];
[[_s4], east] call _fnc_ready;
_set set ["backInTheFight", false];
[_c] call AIC_fnc_recoverCycle;
private _off = (_s4 call _fnc_rc) getOrDefault ["phase", ""];
[_id, _on == "WALK" && { _off == "RIDE" }, format ["with home 150 m away nobody waits for a truck (%1), setting off it is asked for (%2)", _on, _off]] call AIC_T_check;
