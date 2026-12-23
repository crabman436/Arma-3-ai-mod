/*
 * Name: AIC_fnc_mineHold
 * Description:
 *   Stops vehicles of ours short of a mined spot they drive towards (one
 *   script per commander, started by AIC_fnc_mineCycle, runs while there are
 *   such spots). They wait until it is cleared: AIC_MINE_WAIT s at most, a
 *   third of that when there is nobody who could do it, longer while men are
 *   on their way or at work. After that they are left alone for as long. Under
 *   fire, with another order or without a commander they drive on at once (and
 *   stop again if that leads them back to the mines).
 *   Vehicle variable "AIC_mineHeld" = [spot, since, order token]: the scripts
 *   that look for stuck or late vehicles leave them alone.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd] spawn AIC_fnc_mineHold;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _held = [];
// (not one that stands for another reason: AIC_fnc_followWatch, AIC_fnc_columnWatch, AIC_fnc_holdVehicle)
private _fnc_go = {
    if (alive _this && {!(_this getVariable ["AIC_followHeld", false])} && {!(_this getVariable ["AIC_columnHeld", false])} && {!(_this getVariable ["AIC_vehHeld", false])}) then {[_this, "forceSpeed", -1] call AIC_fnc_do};
};
private _fnc_rec = {(_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue (group (driver _this)), createHashMap]};

while {
    ((_cmd getOrDefault ["mineSpots", []]) isNotEqualTo [] || {_held isNotEqualTo []}) && {(_cmd getOrDefault ["enabled", true]) isEqualTo true}
} do {
    private _spots = _cmd getOrDefault ["mineSpots", []];
    {
        private _v = _x;
        (_v getVariable ["AIC_mineHeld", [createHashMap, -1e6, -1]]) params ["_spot", "_since", "_token"];
        private _rec = _v call _fnc_rec;
        private _open = ((_spot getOrDefault ["mines", []]) findIf {!isNull _x && {mineActive _x}}) < 0;
        private _wait = switch (true) do {
            case (!isNull (_spot getOrDefault ["team", grpNull])): {4 * AIC_MINE_WAIT};
            case ((_spot getOrDefault ["again", -1]) < 0): {AIC_MINE_WAIT / 3};
            default {AIC_MINE_WAIT};
        };
        // (after a try that failed the next team gets its chance)
        private _late = (time - (_since max (_spot getOrDefault ["tried", -1e6]))) > _wait || {(time - _since) > 4 * AIC_MINE_WAIT};
        private _other = count _rec == 0 || {((group driver _v) getVariable ["AIC_orderToken", 0]) isNotEqualTo _token};
        if (_open || {!alive _v} || {_late} || {_other} || {(time - (_rec getOrDefault ["lastHit", -1e6])) < 15}) then {
            _v setVariable ["AIC_mineHeld", nil];
            if (!_open && {_late}) then {_v setVariable ["AIC_minePast", time + AIC_MINE_WAIT]};
            // the wait is no delay of his (AIC_fnc_supplyCycle)
            if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {_rec set ["taskTime", (_rec getOrDefault ["taskTime", time]) + time - _since]};
            _v call _fnc_go;
        } else {
            // (waiting is no standstill: AIC_fnc_monitorOrders)
            _rec set ["lastMoveTime", time];
            // (let go by another script, or handed to another machine)
            if ((abs (speed _v)) > 3) then {[_v, "forceSpeed", 0] call AIC_fnc_do};
        };
    } forEach _held;
    _held = _held select {!isNull _x && {(_x getVariable ["AIC_mineHeld", []]) isNotEqualTo []}};
    {
        private _spot = _x;
        private _pos = _spot get "pos";
        {
            private _d = driver _x;
            if (!alive _d || {isPlayer _d} || {(side group _d) isNotEqualTo _side} || {_x isKindOf "StaticWeapon"} || {(speed _x) < 3} || {_x in _held}
                || {(_x getVariable ["AIC_minePast", -1]) > time} || {(_x distance2D _pos) < 25}) then {continue};
            private _v = velocity _x;
            private _off = abs ((((_v select 0) atan2 (_v select 1)) - (_x getDir _pos) + 540) % 360 - 180);
            if (_off > 50 || {count (_x call _fnc_rec) == 0} || {(time - ((_x call _fnc_rec) getOrDefault ["lastHit", -1e6])) < 15}) then {continue};
            _x setVariable ["AIC_mineHeld", [_spot, time, (group _d) getVariable ["AIC_orderToken", 0]]];
            [_x, "forceSpeed", 0] call AIC_fnc_do;
            _held pushBack _x;
            ["%1: %2 waits %3 m short of the mines at %4", [_side, typeOf _x, round (_x distance2D _pos), mapGridPosition _pos]] call AIC_fnc_log;
        } forEach (_pos nearEntities [["LandVehicle"], AIC_MINE_HOLD]);
    } forEach _spots;
    sleep 1;
};
{
    _x setVariable ["AIC_mineHeld", nil];
    _x call _fnc_go;
} forEach _held;
