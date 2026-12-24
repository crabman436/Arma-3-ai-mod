// an assault whose time is up goes on while it is getting somewhere (AIC_fnc_assaultCycle, assault "look"): one more
// block clear than ever before, or fewer of the enemy seen there by somebody inside while it kept its own strength. One
// that stands still ends as before, and none runs for ever
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GOESON";
private _c = [west, [
    ["manageGarrisons", false], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false], ["operations", false],
    ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false]
]] call AIC_T_cmd;
private _base = [_c, [-1500, 0] call AIC_T_at, "GoBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _town = [_c, [1500, 0] call AIC_T_at, "GoTown", 200, 2, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
_town set ["urban", false];
private _tid = _town get "id";
private _tPos = _town get "pos";
// (nobody moves: with the first assault squad near the town the clock starts anew)
private _squads = [];
for "_i" from 0 to 3 do { _squads pushBack ([west, [300, _i * 40] call AIC_T_at, 4] call AIC_T_squad) };
{ { _x disableAI "MOVE" } forEach units _x } forEach _squads;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _blocks = [];
for "_i" from 0 to 11 do { _blocks pushBack [format ["go%1", _i], _tPos vectorAdd [(_i % 4) * 60 - 90, floor (_i / 4) * 60 - 60, 0]] };

// an assault of four squads, one of them inside the town and there to cover the others. Each look: [s since it went in,
// enemy power seen at the town, blocks clear, power of each squad, role of the squad inside].
// Returns the s at which it was called off, -1 when it is still under way
private _inner = _squads select 3;
private _fnc_run = {
    params ["_looks", ["_large", false], ["_inside", true]];
    { _x setPosATL ((if (_inside) then { _tPos } else { [300, 120] call AIC_T_at }) vectorAdd [_forEachIndex * 3, 30, 0]) } forEach units _inner;
    _c set ["assaults", createHashMap];
    { _town deleteAt _x } forEach ["failedUntil", "failReason", "attackBoost"];
    {
        private _r = _gd getOrDefault [hashValue _x, createHashMap];
        { _r set _x } forEach [["type", "INF"], ["task", "ATTACK"], ["objective", _tid], ["taskPos", +_tPos], ["taskTime", time], ["staged", false]];
    } forEach _squads;
    private _a = [_c, _squads select 0, _tPos, _tid] call AIC_fnc_assaultFor;
    { _a set _x } forEach [["state", "GO"], ["urban", false], ["hasInf", true], ["rolesTried", true], ["blocks", [[], +_blocks] select _large]];
    private _ended = -1;
    {
        _x params ["_age", "_seen", ["_clear", 0], ["_power", 8], ["_role", "SBF"]];
        _a set ["roles", createHashMapFromArray [[hashValue _inner, _role]]];
        _c set ["knownEnemies", [[], [createHashMapFromArray [
            ["pos", _tPos vectorAdd [0, 500, 0]], ["power", _seen], ["lastSeen", time], ["type", "INF"], ["airborne", false], ["group", grpNull]
        ]]] select (_seen > 0)];
        _a set ["cleared", (_blocks apply { _x select 0 }) select [0, _clear]];
        { (_gd get (hashValue _x)) set ["power", _power] } forEach _squads;
        _a set ["contactTime", -1];
        _a set ["goTime", time - AIC_ASSAULT_APPROACH - _age];
        [_c] call AIC_fnc_assaultCycle;
        if !(_tid in (_c get "assaults")) exitWith { _ended = _age };
    } forEach _looks;
    _ended
};
private _up = AIC_ASSAULT_ABORT + 10;
private _half = AIC_ASSAULT_STALL + 10;

private _r = [[[10, 20], [500, 20], [_half, 20], [1500, 20], [_up - 20, 20], [_up, 20]]] call _fnc_run;
[_id, _r == _up && { (_town getOrDefault ["failReason", ""]) isEqualTo "failed" }, format ["it stands still: called off after %1 s, as before (%2, '%3')", AIC_ASSAULT_ABORT, _r, _town getOrDefault ["failReason", ""]]] call AIC_T_check;

private _next = _up + AIC_ASSAULT_STALL;
_r = [[[10, 20], [_half, 20], [1500, 20, 1], [_up, 20, 1], [2400, 20, 1], [_next - 20, 20, 1], [_next, 20, 1]], true] call _fnc_run;
[_id, _r == _next, format ["a town, its first block is clear: it goes on past %1 s, and ends %2 s later without another one (%3)", AIC_ASSAULT_ABORT, AIC_ASSAULT_STALL, _r]] call AIC_T_check;
_r = [[[10, 20], [_half, 20], [1500, 20, 1], [_up, 20, 0], [2400, 20, 0]], true] call _fnc_run;
[_id, _r == -1, format ["the block is lost again just before the look: it goes on all the same (%1)", _r]] call AIC_T_check;
_r = [[[10, 20], [500, 20, 1], [_half, 20, 1], [1500, 20, 0], [1600, 20, 1], [_up, 20, 1]], true] call _fnc_run;
[_id, _r == _up, format ["one block in the first quarter of an hour, lost and taken again since: that is no more than before (%1)", _r]] call AIC_T_check;

_r = [[[10, 20], [500, 20], [_half, 10], [1500, 10], [_up, 10], [2400, 10]]] call _fnc_run;
[_id, _r == -1, format ["half as many of the enemy seen there as in the first quarter of an hour, all of our own still there: it goes on (%1)", _r]] call AIC_T_check;
_r = [[[10, 20], [500, 20], [_half, 10], [1500, 10], [_up, 10]], false, false] call _fnc_run;
[_id, _r == _up, format ["the same, but nobody of ours is inside to see them: called off (%1)", _r]] call AIC_T_check;
_r = [[[10, 40, 0, 8, "ASSAULT"], [500, 20], [_half, 20], [1500, 20], [_up, 20]]] call _fnc_run;
[_id, _r == _up, format ["twice as many were seen, but before the first of the assault got there: called off (%1)", _r]] call AIC_T_check;
_r = [[[10, 20], [500, 20], [_half, 10], [1500, 10], [_up, 10, 0, 4]]] call _fnc_run;
[_id, _r == _up, format ["half of our own are gone too: called off (%1)", _r]] call AIC_T_check;
_r = [[[10, 20], [500, 20], [_half, 20], [1500, 5], [_up, 5]]] call _fnc_run;
[_id, _r == _up, format ["as many as before were seen once, fewer at the end: called off (%1)", _r]] call AIC_T_check;
_r = [[[10, 20], [500, 20], [_half, 0], [1500, 0], [_up, 0]]] call _fnc_run;
[_id, _r == _up, format ["nobody was seen at all: that says nothing, called off (%1)", _r]] call AIC_T_check;

// (it is getting somewhere at every look)
private _last = AIC_ASSAULT_LAST + 10;
_r = [[[10, 80], [_half, 40], [_up, 20], [2400, 20], [_last, 10]]] call _fnc_run;
[_id, _r == _last, format ["a village: over after %1 s, whatever it has got (%2)", AIC_ASSAULT_LAST, _r]] call AIC_T_check;
private _lastTown = AIC_ASSAULT_LAST + AIC_ASSAULT_BLOCK * count _blocks + 10;
_r = [[[10, 20], [_half, 20, 1], [_up, 20, 2], [_last, 20, 3], [_lastTown - 20, 20, 4], [_lastTown, 20, 5]], true] call _fnc_run;
[_id, _r == _lastTown, format ["a town of %1 blocks: after %2 s (%3)", count _blocks, _lastTown - 10, _r]] call AIC_T_check;
