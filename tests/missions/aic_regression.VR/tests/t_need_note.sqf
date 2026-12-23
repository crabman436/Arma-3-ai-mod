// what the strength an attack needs is made of, for the log (AIC_fnc_needNote, objective "needFrom"): enemies seen in
// the place, near it, older sightings, men farther out who belong to the same group, what is remembered and what is
// only assumed. Each comes under its own name, together they are what the need was worked out from, and saying it
// changes nothing. An attack of real squads that is too weak says it (t_tempo)
#include "\z\aic\addons\main\script_component.hpp"

private _id = "NEEDNOTE";
private _c = [west, [
    ["carefulCounters", true], ["helpTogether", false], ["carefulWalkIns", false], ["jevEnabled", false], ["aggression", 0.8], ["useHeadlessClients", false], ["manageGarrisons", false], ["cacheDistance", 0]
]] call AIC_T_cmd;
private _at = [600, 0] call AIC_T_at;
private _town = [_c, _at, "NnTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["prevOwner", west], ["urban", true], ["estPower", 25], ["estTime", time], ["ownerTime", time]];
private _line = "";
private _fnc_contact = { // [m east of the middle, power, s since it was seen]
    params ["_dx", "_power", "_ago"];
    createHashMapFromArray [["pos", _at vectorAdd [_dx, 0, 0]], ["power", _power], ["lastSeen", time - _ago], ["type", "INF"], ["airborne", false], ["known", []]]
};
private _fnc_need = { // -> the numbers of the line, in their order
    [_c] call AIC_fnc_clusterThreats;
    [_c] call AIC_fnc_updateObjectives;
    { _town set _x } forEach [["owner", east], ["guardMost", 30], ["lostTime", time - 1], ["reconTime", -1e6], ["reconContacts", 0]];
    [_c, [_town], _c get "threats", [], createHashMap, [-1500, 0] call AIC_T_at, "", true, "OFFENSIVE", 1, 8] call AIC_fnc_buildTargets;
    _line = [_c, _town] call AIC_fnc_needNote;
    (_line regexFind ["[0-9]+\.[0-9]+"]) apply { parseNumber ((_x select 0) select 0) }
};
[_id, ([_c, _town] call AIC_fnc_needNote) isEqualTo "", "nothing worked out yet: nothing is said"] call AIC_T_check;

_c set ["knownEnemies", [[100, 4, 10], [600, 6, 10], [550, 5, 300], [940, 3, 10]] apply { _x call _fnc_contact }]; // (the last one is 490 m from the middle of the others: one group up to 500 m, and more than 900 m from the town)
private _is = call _fnc_need;
private _parts = _is select [3, 6];
private _same = true;
{ if (abs (_x - (_parts param [_forEachIndex, -1])) > 0.2) then { _same = false } } forEach [4, 6, 5, 3, 7, 5];
[_id, count _is == 9 && { _same }, format ["4 in it, 6 near it, 5 seen 5 min ago, 3 farther out, 25 remembered, 30 assumed: each has its own part (%1)", _line]] call AIC_T_check;
private _sum = 0;
{ _sum = _sum + _x } forEach _parts;
private _need = _town getOrDefault ["attackNeed", 0];
[_id, count _is == 9 && { abs (_sum - (_is select 1)) < 0.5 } && { abs ((_is select 1) * (_is select 2) - _need) < 0.5 } && { _need > 0 },
    format ["the parts add up to %1 (known %2), and times %3 that is the need (%4)", _sum, _is param [1, -1], _is param [2, -1], _need]] call AIC_T_check;

private _before = str [_town, _c get "knownEnemies"];
[_c, _town] call AIC_fnc_needNote;
[_id, _before isEqualTo str [_town, _c get "knownEnemies"], "saying it changes nothing"] call AIC_T_check;

_town set ["needFrom", ["help", 20, 0, 0, 1.5, 6]];
_town set ["attackNeed", 24];
_line = [_c, _town] call AIC_fnc_needNote;
[_id, "less 6.0 for ours inside" in _line && { "(help)" in _line }, format ["help for a place that is fought over: what our men in there are worth is named (%1)", _line]] call AIC_T_check;
