// the squads of the first plan all ride: the next plan sends more all the same (AIC_fnc_allocateForces, 7b).
// Not to a place whose attack has failed meanwhile, and squads lost on the way do not keep the place under attack
#include "\z\aic\addons\main\script_component.hpp"

private _id = "KEEPSENDING";
private _basePos = [-2500, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false]
]] call AIC_T_cmd;
private _base = [_c, _basePos, "KsBase", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _base set _x } forEach [["owner", west], ["isBase", true], ["urban", false]];
private _tPos = [2500, 0] call AIC_T_at;
private _town = [_c, _tPos, "KsTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["urban", false]];
private _tid = _town get "id";
private _squads = [];
for "_i" from 0 to 43 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 8) * 30 - 105, floor (_i / 8) * 30 - 75, 0], 4] call AIC_T_squad); };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
_c set ["stance", "OFFENSIVE"];

// the squads that a plan newly sends to the town, with so much of the enemy known there
private _first = [];
private _fnc_new = {
    params [["_est", 5]];
    { (_gd getOrDefault [hashValue _x, createHashMap]) deleteAt "opReserve" } forEach _squads;
    { _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", _est]];
    // (what the base can spare, reckoned afresh as in every cycle)
    [_c, true] call AIC_fnc_garrisonCycle;
    [_c] call AIC_fnc_scoreObjectives;
    private _plan = [_c] call AIC_fnc_allocateForces;
    (_plan select { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } && { !((_x get "group") in _first) } }) apply { _x get "group" }
};
private _fnc_all = {
    params ["_task"];
    {
        private _r = _gd get hashValue _x;
        { _r set _x } forEach [["task", _task], ["objective", _tid], ["taskPos", +_tPos], ["taskTime", time],
            ["final", [createHashMap, createHashMapFromArray [["task", "ATTACK"], ["pos", +_tPos], ["objective", _tid]]] select (_task == "TRANSPORTED")]];
    } forEach _first;
};

{ _town set _x } forEach [["ownerTime", time], ["reconTime", time], ["reconContacts", 0], ["estPower", 5]];
[_c] call AIC_fnc_scoreObjectives;
private _op = [_c] call AIC_fnc_operationCycle;
_first = call _fnc_new;
[_id, (_op getOrDefault ["main", ""]) isEqualTo _tid && { _first isNotEqualTo [] } && { count _first < 40 }, format ["setup: an operation goes for the town, the first plan sends %1 of %2 squads", count _first, count _squads]] call AIC_T_check;

["ATTACK"] call _fnc_all;
private _walk = count (call _fnc_new);
["TRANSPORTED"] call _fnc_all;
private _ride = count (call _fnc_new);
[_id, _walk > 0 && { _ride > 0 }, format ["all of them ride, nobody has got off yet: the next plan sends %1 more (%2 if they walk)", _ride, _walk]] call AIC_T_check;

_town set ["failedUntil", time + 900];
private _failed = count (call _fnc_new);
_town deleteAt "failedUntil";
[_id, _failed == 0, format ["the attack failed while they rode: nobody is sent after them (%1)", _failed]] call AIC_T_check;

// far too strong for a new attack: only one that is under way would get more
{ { deleteVehicle _x } forEach units _x } forEach _first;
sleep 0.5;
private _lost = count ([5000] call _fnc_new);
[_id, _lost == 0, format ["the squads are lost on the way: the town does not count as under attack any more (%1 sent)", _lost]] call AIC_T_check;
