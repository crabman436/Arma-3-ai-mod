/*
 * Name: AIC_fnc_deadlyGun
 * Description:
 *   Is a static weapon too dangerous to send the next man to (setting
 *   "gunLossPause")? After two men of a side hit at it within AIC_GUN_LOSS_TIME s
 *   nobody goes there for "gunLossPause" s. AIC_fnc_groupEvent notes them on
 *   the gun ("AIC_gunLosses": [time, side, shooter, his vehicle, known to us, m he shot
 *   from]), so the gun counts and not the squad they came from. Each side has its own.
 *   A loss does not count any more once the one who shot is out: a man dead, badly
 *   wounded or a prisoner, a vehicle destroyed or without a crew, if the
 *   commander had a contact with him in it ("knownEnemies"); or he was seen since
 *   more than AIC_GUN_GONE m away, and AIC_GUN_MOVED m farther than he shot from.
 *   All are forgotten when the attack is over: nobody hit at the gun for
 *   AIC_BRIEF_CALM s, no enemy seen within that distance of it and no squad near
 *   it under fire in that time.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: OBJECT  - the static weapon
 *
 * Returns:
 *   BOOL - true: nobody is sent to it now
 *
 * Example:
 *   if ([_cmd, _gun] call AIC_fnc_deadlyGun) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_gun", objNull, [objNull]]];

private _losses = _gun getVariable ["AIC_gunLosses", []];
if (_losses isEqualTo [] || {count _cmd == 0}) exitWith {false};
private _pause = [_cmd, "gunLossPause"] call AIC_fnc_getSetting;
if (!(_pause isEqualType 0) || {_pause <= 0}) exitWith {false};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _contacts = (_cmd getOrDefault ["knownEnemies", []]) select {_x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}};

// (whoever took the place starts anew; two places can share a gun, so the other side's stay on it)
_losses = _losses select {(_now - (_x select 0)) < (AIC_GUN_LOSS_TIME + _pause)};
private _others = _losses select {(_x select 1) isNotEqualTo _side};
_losses = _losses select {
    _x params ["_at", "_of", "_man", "_veh", "_known", ["_from", 0]];
    private _keep = _of isEqualTo _side;
    if (_keep) then {
        private _far = false;
        private _gone = AIC_GUN_GONE max (_from + AIC_GUN_MOVED);
        {
            private _them = _x getOrDefault ["known", []];
            if ((!isNull _man && {_man in _them}) || {!isNull _veh && {_veh in _them}}) exitWith {
                _known = true;
                _far = (_x getOrDefault ["lastSeen", -1e6]) > _at && {((_x get "pos") distance2D _gun) > _gone};
            };
        } forEach _contacts;
        _x set [4, _known];
        // (a body cleared away is objNull; one who was never seen has "known" false)
        private _out = if (isNull _veh) then {
            !alive _man || {(_man getVariable ["AIC_down", -1]) >= 0} || {captive _man}
        } else {
            !alive _veh || {((crew _veh) findIf {alive _x}) < 0}
        };
        _keep = !(_far || {_known && {_out}});
    };
    _keep
};

private _range = AIC_GUN_GONE;
{_range = _range max ((_x param [5, 0]) + AIC_GUN_MOVED)} forEach _losses;
if (_losses isNotEqualTo [] && {(_now - ((_losses select -1) select 0)) > AIC_BRIEF_CALM}
    && {(_contacts findIf {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_BRIEF_CALM && {((_x get "pos") distance2D _gun) < _range}}) < 0}
    && {((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
        _x isEqualType createHashMap && {(_now - (_x getOrDefault ["lastHit", -1e6])) < AIC_BRIEF_CALM}
            && {((leader (_x getOrDefault ["group", grpNull])) distance2D _gun) < AIC_GUN_FIGHT}
    }) < 0}) then {_losses = []};

_gun setVariable ["AIC_gunLosses", _others + _losses];

private _deadly = false;
for "_i" from 1 to (count _losses - 1) do {
    private _second = (_losses select _i) select 0;
    if ((_second - ((_losses select (_i - 1)) select 0)) <= AIC_GUN_LOSS_TIME && {(_now - _second) < _pause}) exitWith {_deadly = true};
};
_deadly
