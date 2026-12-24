// what no place needs joins the attacks (setting "spareTroopsAttack", AIC_fnc_allocateForces): 24 squads
// in a base that wants two. Without the setting the fixed share stays back; with it only what the base
// wants and some more, by the aggression, at least half of that share. When a place wants half the army
// as much stays back as without the setting, for three minutes also when it wants less again; a place of
// ours that is fought over wants what it wanted before
#include "\z\aic\addons\main\script_component.hpp"

private _id = "SPARE";
private _basePos = [-3000, 0] call AIC_T_at;
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 8], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["operations", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _base = [_c, _basePos, "SpareBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
{ _base set _x } forEach [["owner", west], ["isBase", true]];
private _bid = _base get "id";
private _town = [_c, [2500, 0] call AIC_T_at, "SpareTown", 300, 5, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", east];
private _squads = [];
for "_i" from 0 to 23 do { _squads pushBack ([west, _basePos vectorAdd [(_i % 6) * 40 - 100, floor (_i / 6) * 40 - 80, 0], 8] call AIC_T_squad); };
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _recs = _squads apply { _gd getOrDefault [hashValue _x, createHashMap] };
if ((_recs findIf { count _x == 0 }) >= 0) exitWith { [_id, false, "setup: 24 squads under command"] call AIC_T_check };
private _all = 0;
{ _all = _all + (_x get "power") } forEach _recs;

// the share of the power that attacks when a new plan adds nobody any more
private _fnc_share = {
    params ["_on", "_aggression", ["_wants", 0], ["_forget", true]];
    if (_forget) then { _c deleteAt "wantsMost" };
    _set set ["spareTroopsAttack", _on];
    _set set ["aggression", _aggression];
    _base set ["garrison", _wants];
    { private _r = _x; { _r set _x } forEach [["task", "DEFEND"], ["objective", _bid], ["home", _bid], ["taskPos", _basePos], ["taskTime", time - 1000]] } forEach _recs;
    _c set ["assaults", createHashMap];
    _c set ["orderQueue", []];
    private _n = 0;
    private _old = -1;
    for "_i" from 1 to 8 do {
        { _town set _x } forEach [["estPower", 20], ["ownerTime", time], ["reconTime", time]];
        _c set ["stance", "OFFENSIVE"];
        [_c] call AIC_fnc_scoreObjectives;
        {
            private _new = _x;
            private _r = _gd getOrDefault [hashValue (_new get "group"), createHashMap];
            { _r set _x } forEach [["task", _new get "task"], ["objective", _new get "objective"], ["taskPos", _new get "pos"], ["taskTime", time]];
        } forEach ([_c] call AIC_fnc_allocateForces);
        _n = 0;
        { if ((_x get "task") isEqualTo "ATTACK") then { _n = _n + (_x get "power") } } forEach _recs;
        if (_n == _old) then { break };
        _old = _n;
    };
    _n / _all
};
private _fnc_pct = { (_this * 100) toFixed 0 };

private _off = [false, 1] call _fnc_share;
private _on = [true, 1] call _fnc_share;
private _rest = (1 - _on) * _all;
private _want = ((_c get "garrisons") getOrDefault [_bid, createHashMap]) getOrDefault ["desired", 0];
[_id, _want > 0 && { _want < 0.15 * _all }, format ["setup: the base wants %1 of %2 power", round _want, round _all]] call AIC_T_check;
[_id, _off > 0.55 && { _off <= 0.7 }, format ["setting off: %1 pct attack, a third stays back", _off call _fnc_pct]] call AIC_T_check;
[_id, _on > _off + 0.1 && { _on <= 1.05 * (1 - AIC_KEEP_SHARE_HIGH * AIC_SPARE_LEAST_HIGH) } && { _rest >= _want }, format ["with it %1 pct attack, %2 power stays with the base", _on call _fnc_pct, round _rest]] call AIC_T_check;
private _calm = [true, 0.3] call _fnc_share;
private _calmOff = [false, 0.3] call _fnc_share;
[_id, _calmOff > 0 && { _calm > _calmOff } && { _calm < _on }, format ["a careful general keeps more back (%1 pct attack, without the setting %2)", _calm call _fnc_pct, _calmOff call _fnc_pct]] call AIC_T_check;
private _need = [true, 1, 0.5 * _all] call _fnc_share;
// (the enemy has just gone: it wants little again)
private _after = [true, 1, 0, false] call _fnc_share;
{ _y set [1, time - AIC_SPARE_MEMORY - 5] } forEach (_c getOrDefault ["wantsMost", createHashMap]);
private _later = [true, 1, 0, false] call _fnc_share;
private _needOff = [false, 1, 0.5 * _all] call _fnc_share;
// (no check of its own: here the squads of the base may not leave it below what it wants, with and without the setting)
diag_log text format ["AIC_TEST|%1|INFO|when the base wants half the army %2 pct attack, without the setting %3", _id, _need call _fnc_pct, _needOff call _fnc_pct];
[_id, _after > 0 && { _after <= _off + 0.01 } && { _later > _off + 0.1 }, format ["when it wants little again no more go than without the setting (%1 pct), three minutes later they do (%2)", _after call _fnc_pct, _later call _fnc_pct]] call AIC_T_check;

// a village of ours that wants half the army, far from the town: the enemy gets into it
private _village = [_c, [-3000, 3000] call AIC_T_at, "SpareVillage", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _village set _x } forEach [["owner", west], ["prevOwner", west], ["garrison", 0.5 * _all]];
private _held = [true, 1] call _fnc_share;
_village set ["owner", sideUnknown];
private _fought = [true, 1, 0, false] call _fnc_share;
_village set ["prevOwner", east];
private _never = [true, 1, 0, false] call _fnc_share;
[_id, _held > 0 && { _held <= _off + 0.01 } && { _fought <= _held + 0.01 } && { _never > _fought + 0.1 }, format ["a village that wants half the army: %1 pct attack while we hold it (no more than without the setting), %2 while it is fought over, %3 when it was never ours", _held call _fnc_pct, _fought call _fnc_pct, _never call _fnc_pct]] call AIC_T_check;
