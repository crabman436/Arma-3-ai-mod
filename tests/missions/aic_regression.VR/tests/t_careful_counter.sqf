// the counter-attack after a loss (setting "carefulCounters", AIC_fnc_lostTo, AIC_fnc_allocateForces): the lost place
// is thought to be held by what its garrison had, less with time, until a scout has reported from there. The scout
// goes first, also to a small village, and the attack is sized for what he found. Without a scout it is not made
// with too little, and the log says so; then the operation goes for another place at once instead of waiting for it.
// A scout who came back with the first enemies he saw tells only who is there at least: half of the garrison
// still counts. Off: the squads leave for the three men seen there at once
// A lost base: no scout when an enemy was seen in it a short time ago, and no long wait for one
#include "\z\aic\addons\main\script_component.hpp"

private _id = "CAREFULCOUNTER";
private _c = [west, [
    ["carefulCounters", true], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false], ["jevEnabled", false], ["aggression", 0.3],
    ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false], ["nightAssaults", false], ["marchWhileScouting", false],
    ["manageGarrisons", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _basePos = [-1500, 0] call AIC_T_at;
private _base = [_c, _basePos, "CcBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _town = [_c, [600, 0] call AIC_T_at, "CcTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["prevOwner", west], ["urban", false], ["estPower", 3], ["ownerTime", time]];
private _tid = _town get "id";

// --- who is thought to be there -----------------------------------------------------------------
private _fnc_lost = { // [s since the loss, s since the last report (-1: none), contacts of it, he stayed for his whole time]
    params ["_ago", "_report", "_contacts", ["_watched", true]];
    { _town set _x } forEach [["reconWatched", _watched], ["guardMost", 30], ["lostTime", time - _ago], ["reconTime", [time - _report, -1e6] select (_report < 0)], ["reconContacts", _contacts]];
    round ([_c, _town] call AIC_fnc_lostTo)
};
private _is = [[0, -1, 0], [AIC_EST_HALF_LIFE, -1, 0], [AIC_LOST_TO_TIME + 1, -1, 0], [300, 60, 2], [300, 60, 0], [300, 60, -1], [300, 400, 2], [300, 60, 2, false]] apply { _x call _fnc_lost };
[_id, _is isEqualTo [30, 15, 0, 0, 0, 24, 24, 12], format ["a garrison of 30 was beaten: now, after 15 min, after 45 min; a scout has watched it, he saw nobody, he was lost; the report is older than the loss; he left with the first enemies he saw: %1", _is]] call AIC_T_check;
_set set ["carefulCounters", false];
private _without = [60, -1, 0] call _fnc_lost;
_set set ["helpTogether", true];
private _help = [[60, -1, 0], [AIC_EST_HALF_LIFE + 1, -1, 0]] apply { _x call _fnc_lost };
_set set ["helpTogether", false];
_set set ["carefulCounters", true];
[_id, [_without, _help] isEqualTo [0, [AIC_WALKIN_GARRISON, 0]], format ["off nothing is assumed (%1), with helpTogether alone %2", _without, _help]] call AIC_T_check;

// --- the plan -----------------------------------------------------------------------------------
private _squads = [];
for "_i" from 0 to 11 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 4) * 40 - 60, floor (_i / 4) * 40 - 40, 0], 4] call AIC_T_squad) };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_c set ["stance", "OFFENSIVE"];
private _fnc_plan = { // -> [squads that attack the town, scouts to it]
    _c deleteAt "operation";
    _c set ["assaults", createHashMap];
    _town set ["reconGroup", ""];
    _town deleteAt "weakSaid";
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _plan = [_c] call AIC_fnc_allocateForces;
    ["ATTACK", "RECON"] apply { private _task = _x; { (_x get "task") == _task && { (_x get "objective") == _tid } } count _plan }
};
[60, -1, 0] call _fnc_lost;
private _first = call _fnc_plan;
[_id, _first isEqualTo [0, 1], format ["a village lost a minute ago: a scout goes first, nobody attacks yet (%1)", _first]] call AIC_T_check;
// (a base: 10 thought to be there, which these squads can take)
private _from = _town getOrDefault ["source", ""];
private _fnc_sighting = { // [s ago, m from the middle of the town, in the air]
    params ["_ago", "_m", "_air"];
    _c set ["knownEnemies", [createHashMapFromArray [["pos", (_town get "pos") vectorAdd [_m, 0, 0]], ["lastSeen", time - _ago], ["type", "INF"], ["power", 3], ["strength", 3], ["airborne", _air], ["group", grpNull]]]];
};
private _fnc_again = { // a new loss a minute ago
    [60, -1, 0] call _fnc_lost;
    _town set ["guardMost", 10];
    _town deleteAt "scoutWait";
};
call _fnc_again;
[60, 50, false] call _fnc_sighting;
private _seenVillage = call _fnc_plan;
[_id, _seenVillage isEqualTo [0, 1], format ["a village, an enemy seen in it a minute ago: a scout goes first all the same (%1)", _seenVillage]] call AIC_T_check;
_town set ["source", "BASE"];
private _seenBase = [[60, 50, false], [AIC_LOST_BASE_SEEN + 60, 50, false], [60, 600, false], [60, 50, true]] apply { call _fnc_again; _x call _fnc_sighting; call _fnc_plan };
(_seenBase select 0) params ["_goes", "_scouts"];
[_id, _goes >= 2 && { _scouts == 0 }, format ["a base, an enemy seen in it a minute ago: the attack is made without a scout (%1)", _seenBase select 0]] call AIC_T_check;
[_id, (_seenBase select [1, 3]) isEqualTo [[0, 1], [0, 1], [0, 1]], format ["seen longer ago, 600 m from it, or only a helicopter: a scout goes first (%1)", _seenBase select [1, 3]]] call AIC_T_check;
call _fnc_again;
_town set ["guardMost", 30];
[60, 50, false] call _fnc_sighting;
private _weakBase = call _fnc_plan;
[_id, _weakBase isEqualTo [0, 1], format ["an enemy seen in it, but too few for the 29 thought to be there: a scout looks all the same (%1)", _weakBase]] call AIC_T_check;
_c set ["knownEnemies", []];
call _fnc_again;
private _wait1 = call _fnc_plan;
private _until = (_town getOrDefault ["scoutWait", []]) param [1, -1];
[_id, _wait1 isEqualTo [0, 1] && { _until > time } && { _until <= time + AIC_LOST_BASE_WAIT }, format ["nobody seen in it: it waits for the scout, %1 s at most (%2)", round (_until - time), _wait1]] call AIC_T_check;
_town set ["scoutWait", [_town get "lostTime", time - 1]];
private _wait2 = call _fnc_plan;
[_id, (_wait2 select 0) >= 2 && { (_wait2 select 1) == 0 }, format ["then the attack is made (%1)", _wait2]] call AIC_T_check;
_town set ["source", _from];
_town deleteAt "scoutWait";
[60, 5, 1] call _fnc_lost;
_town set ["estPower", 6];
private _then = call _fnc_plan;
[_id, (_then select 0) >= 2 && { (_then select 1) == 0 }, format ["he found 6: the attack is made (%1)", _then]] call AIC_T_check;
private _needs = [true, false] apply { [60, 5, 1, _x] call _fnc_lost; call _fnc_plan; _town getOrDefault ["attackNeed", 0] };
[_id, (_needs select 0) > 0 && { (_needs select 1) > 2 * (_needs select 0) }, format ["he found 6 and stayed, or left with them: the attack is sized for %1", _needs]] call AIC_T_check;
_set set ["useRecon", false];
_town set ["estPower", 3];
[60, -1, 0] call _fnc_lost;
private _blind = call _fnc_plan;
[_id, _blind isEqualTo [0, 0] && { (_town getOrDefault ["weakSaid", -1]) isEqualTo (_town get "lostTime") }, format ["no scouts: 48 are too few for the 29 thought to be there, no attack, and the log says so (%1)", _blind]] call AIC_T_check;
// (another place he can afford: that is attacked in the next cycle, not after AIC_OP_STALE s. A lost base stays the aim)
private _other = [_c, [600, -1200] call AIC_T_at, "CcOther", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _other set _x } forEach [["owner", east], ["urban", false], ["estPower", 5], ["ownerTime", time], ["reconTime", time]];
private _oid = _other get "id";
private _fnc_cycle = { // -> [main attack, squads that attack the lost town, the other place]
    [_c] call AIC_fnc_scoreObjectives;
    _town set ["score", 50];
    _other set ["score", 20];
    [_c] call AIC_fnc_operationCycle;
    private _plan = [_c] call AIC_fnc_allocateForces;
    [(_c getOrDefault ["operation", createHashMap]) getOrDefault ["main", ""]] + ([_tid, _oid] apply { private _o = _x; { (_x get "task") == "ATTACK" && { (_x get "objective") == _o } } count _plan })
};
private _fnc_two = {
    { _c deleteAt _x } forEach ["operation", "operationPause"];
    _c set ["assaults", createHashMap];
    { _town deleteAt _x } forEach ["opSkipUntil", "tooWeak"];
    [call _fnc_cycle, call _fnc_cycle]
};
(call _fnc_two) params ["_c1", "_c2"];
[_id, (_c1 select [0, 2]) isEqualTo [_tid, 0] && { (_c2 select [0, 2]) isEqualTo [_oid, 0] } && { (_c2 select 2) >= 2 } && { (_town getOrDefault ["opSkipUntil", -1]) > time },
    format ["too weak for the lost town: the next cycle goes for the other place (%1, then %2)", _c1, _c2]] call AIC_T_check;
private _source = _town getOrDefault ["source", ""];
_town set ["source", "BASE"];
private _kept = (call _fnc_two) apply { _x select 0 };
_town set ["source", _source];
[_id, _kept isEqualTo [_tid, _tid], format ["a lost base stays the aim (%1)", _kept]] call AIC_T_check;
{ _other set _x } forEach [["owner", west], ["estPower", 0]];
_c deleteAt "operationPause";
_town deleteAt "opSkipUntil";
_set set ["useRecon", true];
_set set ["carefulCounters", false];
private _old = call _fnc_plan;
[_id, (_old select 0) >= 2 && { (_old select 1) == 0 }, format ["off: they leave at once for the 3 seen there (%1)", _old]] call AIC_T_check;
