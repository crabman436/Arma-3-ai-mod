/*
 * Name: AIC_fnc_layMines
 * Description:
 *   An engineer lays AIC_MINES anti-tank mines on a road, one after the
 *   other, each in a strip of its own across the whole width (10 m at most;
 *   scheduled). Such a mine goes off only under a vehicle of 7 t or more,
 *   not beside it: with all of them near the middle a lorry that kept to
 *   its side drove past them. They are known to his side,
 *   and AIC_fnc_mineWatch opens the way when vehicles of ours come along.
 *   Commander key "minefields": list of HashMaps "pos", "objective",
 *   "mines" [[position, object], ...], "open". A field from the start of the
 *   commander also has "first" (time until which vehicles of ours that are
 *   still to come along keep it open) and "laid": AIC_fnc_mineWatch lays it.
 *   He stops when his squad gets another order, and when the ambush opens
 *   fire (AIC_fnc_ambushWatch takes his mark "AIC_laying" away): the mines he
 *   has laid by then stay.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id
 *   2: ARRAY   - road position
 *   3: NUMBER  - direction of the road
 *   4: OBJECT  - the engineer
 *   5: BOOL    - (optional) all of them at once, from the start of the
 *                commander (AIC_fnc_readyStart); default false
 *
 * Returns:
 *   BOOL - they lie there (at once: false when a player could see it, there
 *          is no field then)
 *
 * Example:
 *   [_cmd, _objId, _road, _dir, _engineer] spawn AIC_fnc_layMines;
 */

#include "\z\aic\addons\main\script_component.hpp"

params ["_cmd", "_objId", "_road", "_dir", "_man", ["_atOnce", false]];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _field = createHashMapFromArray [["pos", _road], ["objective", _objId], ["mines", []], ["open", false]];
private _spots = [];
private _width = 5 max ((getRoadInfo (roadAt _road)) param [1, 7]) min 10;
private _half = ceil (AIC_MINES / 2);
for "_i" from 0 to (AIC_MINES - 1) do {
    // strip 0, 2, 1, 3 from the left edge, each mine in the middle of its own
    private _strip = if (_i < _half) then {2 * _i} else {2 * (_i - _half) + 1};
    private _p = (_road getPos [(_i - (AIC_MINES - 1) / 2) * 7, _dir]) getPos [((_strip + 0.5) / AIC_MINES - 0.5) * _width, _dir + 90];
    _p set [2, 0];
    _spots pushBack _p;
};
private _fnc_known = {
    private _fields = _cmd getOrDefault ["minefields", [], true];
    _fields pushBack _field;
    if (scriptDone (_cmd getOrDefault ["mineWatch", scriptNull])) then {_cmd set ["mineWatch", [_cmd] spawn AIC_fnc_mineWatch]};
};
private _fnc_lay = {
    params ["_p"];
    private _mine = createMine ["ATMine", _p, [], 0];
    _side revealMine _mine;
    (_field get "mines") pushBack [_p, _mine];
    if (count (_field get "mines") == 1) then {call _fnc_known};
};
if (_atOnce) exitWith {
    private _hidden = [_spots] call AIC_fnc_unseen;
    if (_hidden) then {
        {_field set _x} forEach [["mines", _spots apply {[_x, objNull]}], ["open", true], ["first", time + AIC_READY_TIME], ["laid", false]];
        call _fnc_known;
    };
    _hidden
};
private _g = group _man;
private _token = _g getVariable ["AIC_orderToken", 0];
private _fnc_same = {alive _man && {(group _man) isEqualTo _g} && {(_g getVariable ["AIC_orderToken", 0]) isEqualTo _token}};
// (nor for a commander that has been switched off: nobody looks after the mines then, AIC_fnc_mineWatch)
private _fnc_on = {call _fnc_same && {_man getVariable ["AIC_laying", false]} && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}};
_man setVariable ["AIC_laying", true];
[_man, "setUnitPos", "AUTO"] call AIC_fnc_do;
{
    private _p = _x;
    // (in one piece: an order that comes just now has sent him somewhere else)
    isNil {if (call _fnc_on) then {[_man, "doMove", _p] call AIC_fnc_do}};
    if !(call _fnc_on) exitWith {};
    // (he may come from his place in the ambush, crouched)
    private _until = time + 30 + (_man distance2D _p);
    waitUntil {sleep 1; !(call _fnc_on) || {time > _until} || {(_man distance2D _p) < 3}};
    if !(call _fnc_on) exitWith {};
    if ((_man distance2D _p) > 12) then {continue};
    [_man, "playActionNow", "PutDown"] call AIC_fnc_do;
    sleep 5;
    if !(call _fnc_on) exitWith {};
    [_p] call _fnc_lay;
} forEach _spots;
if (isNull _man) exitWith {};
_man setVariable ["AIC_laying", nil];
isNil {
    private _p = _man getVariable ["AIC_ambushPos", []];
    if (call _fnc_same && {_p isNotEqualTo []}) then {[_man, "doMove", _p] call AIC_fnc_do};
};
["%1: %2 mines on the road at %3", [_side, count (_field get "mines"), mapGridPosition _road]] call AIC_fnc_log;
