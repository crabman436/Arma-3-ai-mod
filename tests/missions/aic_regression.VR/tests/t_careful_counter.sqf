// the counter-attack after a loss (setting "carefulCounters", AIC_fnc_lostTo, AIC_fnc_allocateForces): the lost place
// is thought to be held by what its garrison had, less with time, until a scout has reported from there. The scout
// goes first, also to a small village, and the attack is sized for what he found. Without a scout it is not made
// with too little, and the log says so. Off: the squads leave for the three men seen there at once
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
private _fnc_lost = { // [s since the loss, s since the last report (-1: none), contacts of it]
    params ["_ago", "_report", "_contacts"];
    { _town set _x } forEach [["guardMost", 30], ["lostTime", time - _ago], ["reconTime", [time - _report, -1e6] select (_report < 0)], ["reconContacts", _contacts]];
    round ([_c, _town] call AIC_fnc_lostTo)
};
private _is = [[0, -1, 0], [AIC_EST_HALF_LIFE, -1, 0], [AIC_LOST_TO_TIME + 1, -1, 0], [300, 60, 2], [300, 60, 0], [300, 60, -1], [300, 400, 2]] apply { _x call _fnc_lost };
[_id, _is isEqualTo [30, 15, 0, 0, 0, 24, 24], format ["a garrison of 30 was beaten: now, after 15 min, after 45 min; a scout has reported, he saw nobody, he was lost; the report is older than the loss: %1", _is]] call AIC_T_check;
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
[60, 5, 1] call _fnc_lost;
_town set ["estPower", 6];
private _then = call _fnc_plan;
[_id, (_then select 0) >= 2 && { (_then select 1) == 0 }, format ["he found 6: the attack is made (%1)", _then]] call AIC_T_check;
_set set ["useRecon", false];
_town set ["estPower", 3];
[60, -1, 0] call _fnc_lost;
private _blind = call _fnc_plan;
[_id, _blind isEqualTo [0, 0] && { (_town getOrDefault ["weakSaid", -1]) isEqualTo (_town get "lostTime") }, format ["no scouts: 48 are too few for the 29 thought to be there, no attack, and the log says so (%1)", _blind]] call AIC_T_check;
_set set ["useRecon", true];
_set set ["carefulCounters", false];
private _old = call _fnc_plan;
[_id, (_old select 0) >= 2 && { (_old select 1) == 0 }, format ["off: they leave at once for the 3 seen there (%1)", _old]] call AIC_T_check;
