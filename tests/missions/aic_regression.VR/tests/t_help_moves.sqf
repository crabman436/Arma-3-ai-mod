// help that gathers to retake a place (AIC_fnc_helpCycle) and finds the enemy at its assembly area gathers elsewhere
// (AIC_fnc_assaultCycle, setting "marchWhileScouting"). It stays help: when the place is given up, it is called off
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HELPMOVES";
private _c = [west, [
    ["helpTogether", true], ["useArtillery", false], ["useAir", false], ["useTransport", false], ["useAirlift", false], ["useParadrop", false],
    ["useHeadlessClients", false], ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["useRecon", true], ["marchWhileScouting", true],
    ["stagedAssaults", true], ["nightAssaults", false], ["cacheDistance", 0], ["manageGarrisons", false]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_est"];
    private _o = [_c, _at call AIC_T_at, _name, 150, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", west], ["urban", false], ["estPower", _est]];
    _o
};
["HmBase", [-2000, 0], 0] call _fnc_obj;
private _town = ["HmTown", [1800, 0], 8] call _fnc_obj;
private _tid = _town get "id";
private _tPos = _town get "pos";
private _squads = [-150, -50, 50, 150] apply { [west, [0, _x] call AIC_T_at, 8] call AIC_T_squad };
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x, "REINFORCE", _tPos, _tid, true] call AIC_fnc_issueOrder } forEach _squads;
_town set ["prevOwner", west];
_town set ["owner", east];
_town set ["lostTime", time];
[_c] call AIC_fnc_helpCycle;
private _fnc_assault = { (_c getOrDefault ["assaults", createHashMap]) getOrDefault [_tid, createHashMap] };
private _a = call _fnc_assault;
private _stage = +(_a getOrDefault ["stage", []]);
[_id, _stage isNotEqualTo [] && { (_a getOrDefault ["help", false]) isEqualTo true }, format ["setup: the place falls, its help gathers at %1", _stage apply { round _x }]] call AIC_T_check;
if (_stage isEqualTo []) exitWith {};

_c set ["knownEnemies", [createHashMapFromArray [
    ["pos", _stage], ["seenPos", _stage], ["known", []], ["type", "INF"], ["power", 1], ["count", 1], ["side", east], ["lastSeen", time], ["airborne", false], ["group", grpNull]
]]];
[_c] call AIC_fnc_assaultCycle;
_a = call _fnc_assault;
private _new = +(_a getOrDefault ["stage", []]);
[_id, _new isNotEqualTo [] && { (_new distance2D _stage) > 200 }, format ["an enemy is there: it gathers %1 m from the old place", if (_new isEqualTo []) then { "-" } else { round (_new distance2D _stage) }]] call AIC_T_check;
[_id, (_a getOrDefault ["help", false]) isEqualTo true && { "fell" in _a }, "and is still help for a place that fell"] call AIC_T_check;

_town set ["givenUntil", time + 600];
[_c] call AIC_fnc_helpCycle;
_a = call _fnc_assault;
[_id, count _a == 0 || { (_a getOrDefault ["callOff", false]) isEqualTo true }, "the place is given up: its help is called off"] call AIC_T_check;
[_c] call AIC_fnc_assaultCycle;
private _still = { (((_c get "groupData") getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isEqualTo "ATTACK" } count _squads;
[_id, count (call _fnc_assault) == 0 && { _still == 0 }, format ["nobody attacks it any more (%1 of 4 squads)", _still]] call AIC_T_check;
