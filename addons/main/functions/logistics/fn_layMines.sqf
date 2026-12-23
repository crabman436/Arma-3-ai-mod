/*
 * Name: AIC_fnc_layMines
 * Description:
 *   An engineer lays AIC_MINES anti-tank mines on a road, one after the
 *   other, staggered over its width (scheduled). They are known to his side,
 *   and AIC_fnc_mineWatch opens the way when vehicles of ours come along.
 *   Commander key "minefields": list of HashMaps "pos", "objective",
 *   "mines" [[position, object], ...], "open".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id
 *   2: ARRAY   - road position
 *   3: NUMBER  - direction of the road
 *   4: OBJECT  - the engineer
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   [_cmd, _objId, _road, _dir, _engineer] spawn AIC_fnc_layMines;
 */

#include "\z\aic\addons\main\script_component.hpp"

params ["_cmd", "_objId", "_road", "_dir", "_man"];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _field = createHashMapFromArray [["pos", _road], ["objective", _objId], ["mines", []], ["open", false]];
_man setVariable ["AIC_laying", true];
[_man, "setUnitPos", "AUTO"] call AIC_fnc_do;
for "_i" from 0 to (AIC_MINES - 1) do {
    if (!alive _man) exitWith {};
    private _p = (_road getPos [(_i - (AIC_MINES - 1) / 2) * 7, _dir]) getPos [1.4, _dir + ([90, -90] select (_i % 2))];
    _p set [2, 0];
    [_man, "doMove", _p] call AIC_fnc_do;
    // (he may come from his place in the ambush, crouched)
    private _until = time + 30 + (_man distance2D _p);
    waitUntil {sleep 1; !alive _man || {time > _until} || {(_man distance2D _p) < 3}};
    if (!alive _man || {(_man distance2D _p) > 12}) then {continue};
    [_man, "playActionNow", "PutDown"] call AIC_fnc_do;
    sleep 5;
    if (!alive _man) exitWith {};
    private _mine = createMine ["ATMine", _p, [], 0];
    _side revealMine _mine;
    (_field get "mines") pushBack [_p, _mine];
    if (count (_field get "mines") == 1) then {
        private _fields = _cmd getOrDefault ["minefields", [], true];
        _fields pushBack _field;
        if (scriptDone (_cmd getOrDefault ["mineWatch", scriptNull])) then {_cmd set ["mineWatch", [_cmd] spawn AIC_fnc_mineWatch]};
    };
};
if (isNull _man) exitWith {};
_man setVariable ["AIC_laying", nil];
private _p = _man getVariable ["AIC_ambushPos", []];
if (alive _man && {_p isNotEqualTo []}) then {[_man, "doMove", _p] call AIC_fnc_do};
["%1: %2 mines on the road at %3", [_side, count (_field get "mines"), mapGridPosition _road]] call AIC_fnc_log;
