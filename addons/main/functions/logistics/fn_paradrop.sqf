/*
    Function: AIC_fnc_paradrop

    Description:
        Drops units out of a flying aircraft by parachute (server only). Every
        unit gets its own parachute (AIC_PARA_CHUTE, an engine parachute
        vehicle created for it), so nobody needs one equipped and the unit's
        own backpack is left alone. The jump order follows the given array,
        one man every AIC_PARA_SPACING s ("a stick"): each is taken out of
        the aircraft, put just behind and below it, seated in his parachute
        and given part of the aircraft's speed. A unit that cannot be seated
        in a parachute (no parachute vehicle could be made) gets the
        parachute backpack AIC_PARA_BACKPACK for the jump instead and his own
        backpack (with its contents, or none if he had none) back once he is
        down, also when he died on the way. Units no longer
        aboard or dead are skipped. Damage is off for the first 3 s of a
        jump (no collision with the aircraft). Empty parachutes are deleted
        once their man is down (AIC_PARA_CLEANUP s after landing, or after
        AIC_PARA_TIMEOUT s whatever happens). Duplicate calls within 60 s skip
        units already marked with unit variable "AIC_paraBusy" (cleared on
        skip or landing cleanup).
        Runs in its own scheduled script: returns at once.

    Parameters:
        0: ARRAY  - units to drop (in jump order)
        1: OBJECT - the aircraft they are in

    Returns:
        SCRIPT - handle of the drop script (scriptNull if nothing to do)

    Example:
        [units _paraGroup, _plane] call AIC_fnc_paradrop;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_units", [], [[]]], ["_veh", objNull, [objNull]]];

if (!isServer || { isNull _veh }) exitWith { scriptNull };
_units = _units select {
    alive _x
    && { (objectParent _x) isEqualTo _veh }
    && { (_x getVariable ["AIC_paraBusy", -1e6]) < (time - 60) }
};
if (_units isEqualTo []) exitWith { scriptNull };
{ _x setVariable ["AIC_paraBusy", time]; } forEach _units;

[_units, _veh] spawn {
    params ["_units", "_veh"];
    // [unit, parachute or objNull, saved backpack or [], dmgAt, landedAt, cleaned]
    private _jumped = [];
    private _fnc_restoreDmg = {
        {
            private _dmgAt = _x select 3;
            if (_dmgAt >= 0 && { time >= _dmgAt }) then {
                private _du = _x select 0;
                if (!isNull _du) then { [_du, "allowDamage", true] call AIC_fnc_do; };
                _x set [3, -1];
            };
        } forEach _jumped;
    };
    {
        private _u = _x;
        if (!alive _u || { (objectParent _u) isNotEqualTo _veh }) then {
            if (!isNull _u) then { _u setVariable ["AIC_paraBusy", nil]; };
            continue;
        };

        // leaves the aircraft for good (no automatic get-in again)
        [_u, "unassignVehicle"] call AIC_fnc_do;
        [[_u], "allowGetIn", false] call AIC_fnc_do;
        [_u, "allowDamage", false] call AIC_fnc_do;
        [_u, "moveOut"] call AIC_fnc_do;
        // a jumper on a headless client gets the commands a moment later
        private _remote = !local _u;
        if (_remote) then { private _w = time + 1.5; waitUntil { sleep 0.1; isNull objectParent _u || { time > _w } }; };

        // just behind and below the aircraft, clear of the airframe
        private _exit = (getPosASL _veh) vectorAdd ((vectorDir _veh) vectorMultiply -12) vectorAdd [0, 0, -4];
        _u setPosASL _exit;

        private _chute = createVehicle [AIC_PARA_CHUTE, ASLToAGL _exit, [], 0, "FLY"];
        private _saved = [];
        if (!isNull _chute) then {
            _chute setPosASL _exit;
            _chute setDir (getDir _veh);
            [_u, "moveInDriver", _chute] call AIC_fnc_do;
            if (_remote) then { private _w = time + 1.5; waitUntil { sleep 0.1; (objectParent _u) isEqualTo _chute || { time > _w } }; };
        };
        if (isNull _chute || { (objectParent _u) isNotEqualTo _chute }) then {
            // no parachute vehicle: a parachute backpack for the jump, his own back later
            if (!isNull _chute) then { deleteVehicle _chute; _chute = objNull; };
            private _bp = backpack _u;
            // what he had ("" = no backpack): given back once he is down, dead or alive
            _saved = [_bp, backpackItems _u];
            if (_bp isNotEqualTo "" && { _bp isNotEqualTo AIC_PARA_BACKPACK }) then { removeBackpackGlobal _u; };
            if ((backpack _u) isNotEqualTo AIC_PARA_BACKPACK) then { _u addBackpackGlobal AIC_PARA_BACKPACK; };
        } else {
            [_chute, "setVelocity", ((velocity _veh) vectorMultiply 0.3)] call AIC_fnc_do;
        };
        _jumped pushBack [_u, _chute, _saved, time + 3, -1, false];
        call _fnc_restoreDmg;
        sleep AIC_PARA_SPACING;
    } forEach _units;

    // down: damage back on, empty parachutes go, borrowed parachute backpacks are swapped back
    private _t0 = time;
    waitUntil {
        sleep 1;
        call _fnc_restoreDmg;
        {
            _x params ["_u", "_chute", "_saved", "_dmgAt", "_landedAt", "_cleaned"];
            if (_cleaned) then { continue };
            if (_landedAt < 0) then {
                private _alt = if (surfaceIsWater (getPosASL _u)) then { (getPosASL _u) select 2 } else { (getPosATL _u) select 2 };
                private _landed = !alive _u
                    || { isNull objectParent _u && { isTouchingGround _u || { _alt < 2 } } };
                if (_landed || { (time - _t0) > AIC_PARA_TIMEOUT }) then {
                    _landedAt = time;
                    _x set [4, _landedAt];
                };
            };
            if (_landedAt >= 0 && { (time - _landedAt) >= AIC_PARA_CLEANUP }) then {
                if (_dmgAt >= 0 && { !isNull _u }) then {
                    [_u, "allowDamage", true] call AIC_fnc_do;
                    _x set [3, -1];
                };
                private _timedOut = (time - _t0) > AIC_PARA_TIMEOUT;
                private _forceDone = (time - _t0) > (AIC_PARA_TIMEOUT + 15);
                private _inChute = !isNull _chute && { !isNull _u } && { (objectParent _u) isEqualTo _chute };
                if (!isNull _u && { _inChute || { !isNull attachedTo _u } }) then {
                    if (_timedOut || { !alive _u }) then {
                        if (_inChute) then { [_u, "moveOut"] call AIC_fnc_do; };
                        if (!isNull attachedTo _u) then { detach _u; };
                    };
                    if (!_forceDone) then { continue };
                };
                if (!isNull _chute && { (crew _chute) isEqualTo [] || { _forceDone && { _inChute } } }) then { deleteVehicle _chute; };
                if (!isNull _u && { !isNull objectParent _u } && { !_forceDone }) then { continue };
                if (_saved isNotEqualTo [] && { !isNull _u } && { isNull objectParent _u }) then {
                    _saved params ["_bp", "_items"];
                    if (_bp isNotEqualTo AIC_PARA_BACKPACK) then {
                        if (local _u) then {
                            if ((backpack _u) isEqualTo AIC_PARA_BACKPACK) then { removeBackpackGlobal _u; };
                            if (_bp isNotEqualTo "") then {
                                _u addBackpackGlobal _bp;
                                clearAllItemsFromBackpack _u;
                                { _u addItemToBackpack _x; } forEach _items;
                            };
                        } else {
                            private _ops = [];
                            if ((backpack _u) isEqualTo AIC_PARA_BACKPACK) then { _ops pushBack ["removeBackpack"]; };
                            if (_bp isNotEqualTo "") then {
                                _ops pushBack ["addBackpack", _bp];
                                _ops pushBack ["clearAllItemsFromBackpack"];
                                { _ops pushBack ["addItemToBackpack", _x]; } forEach _items;
                            };
                            if (_ops isNotEqualTo []) then { [_u, "batch", _ops] call AIC_fnc_do; };
                        };
                    };
                };
                if (!isNull _u) then { _u setVariable ["AIC_paraBusy", nil]; };
                _x set [5, true];
            };
        } forEach _jumped;
        (_jumped findIf { !(_x select 5) }) < 0
    };
};
