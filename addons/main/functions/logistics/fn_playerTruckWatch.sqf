/*
    Function: AIC_fnc_playerTruckWatch

    Description:
        Looks after a truck a player's squad has asked for (server, spawned by
        AIC_fnc_playerTruck; the group's variable "AIC_truck" is the truck for
        as long as it runs).
          To the squad: AIC_fnc_errandState says when it is there. If it is
          lost or had better turn round, the squad is told so.
          "AMMO": magazines for the weapons the men have in hand are put into
          its load, it waits AIC_PLAYER_TRUCK_WAIT s and drives home.
          "RIDE": it waits as long for the leader; once he is aboard it leaves
          with everybody, or without those who are not in after
          AIC_PLAYER_RIDE_LATE s. It stops at the place, or where enemies are
          known ahead, and drives home when they are out, or after
          AIC_PLAYER_TRUCK_WAIT s with whoever is still in it; they are told
          20 s before.
        Everything is said in the chat of the squad's players.

    Parameters:
        0: HASHMAP - commander
        1: HASHMAP - group record of the truck
        2: OBJECT  - the truck
        3: GROUP   - the squad
        4: STRING  - "AMMO" or "RIDE"
        5: ARRAY   - where to ("RIDE")

    Returns:
        Nothing

    Example:
        [_cmd, _rec, _truck, _group, "RIDE", _to] spawn AIC_fnc_playerTruckWatch;
*/

#include "\z\aic\addons\main\script_component.hpp"

params ["_cmd", "_rec", "_truck", "_group", "_job", "_to"];

private _fnc_tell = {
    private _players = (units _group) select { isPlayer _x };
    if (_players isNotEqualTo []) then { ("[AIC] " + _this) remoteExec ["systemChat", _players]; };
};
private _fnc_state = { [_cmd, _rec] call AIC_fnc_errandState };
private _fnc_aboard = { (crew _truck) select { alive _x && { (group _x) isEqualTo _group } } };
// waits until it is there: "" or the reason why it does not get there
private _fnc_drive = {
    private _why = "";
    waitUntil {
        sleep 2;
        (call _fnc_state) params ["_state", "_detail"];
        if (_state in ["LOST", "BACK"]) then { _why = _detail; };
        _state isNotEqualTo "GO"
    };
    // (there is within a distance: let it stop)
    private _stop = time + 20;
    if (_why isEqualTo "") then { waitUntil { sleep 1; time > _stop || { !alive _truck } || { abs (speed _truck) < 3 } }; };
    _why
};
// it is over: home, or free for other jobs if it cannot
private _fnc_end = {
    _group setVariable ["AIC_truck", nil];
    if (((_rec getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isNotEqualTo "PLAYER") exitWith {};
    if (((call _fnc_state) select 0) isEqualTo "LOST") exitWith {
        _rec deleteAt "errand";
        if ((_rec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then { [_rec, true] call AIC_fnc_setIdle; };
    };
    [_cmd, _rec] call AIC_fnc_errandEnd;
};

private _why = call _fnc_drive;
if (_why isNotEqualTo "") exitWith {
    (format ["Your truck does not come: %1.", _why]) call _fnc_tell;
    call _fnc_end;
};

if (_job isEqualTo "AMMO") exitWith {
    private _mags = createHashMap;
    {
        private _man = _x;
        {
            _x params ["_weapon", "_loaded", "_n"];
            if (_weapon isEqualTo "") then { continue };
            // (the kind he has loaded, else the first that fits)
            private _mag = if (_loaded isEqualTo []) then { (compatibleMagazines [_weapon, "this"]) param [0, ""] } else { _loaded select 0 };
            if (_mag isNotEqualTo "") then { _mags set [_mag, (_mags getOrDefault [_mag, 0]) + _n]; };
        } forEach [
            [primaryWeapon _man, primaryWeaponMagazine _man, AIC_PLAYER_MAGS],
            [handgunWeapon _man, handgunMagazine _man, 2],
            [secondaryWeapon _man, secondaryWeaponMagazine _man, 1]
        ];
    } forEach ((units _group) select { alive _x });
    { _truck addMagazineCargoGlobal [_x, _y]; } forEach _mags;
    [_truck, "setAmmoCargo", ((getAmmoCargo _truck) - AIC_AMMO_SQUAD) max 0] call AIC_fnc_do;
    (format ["The ammunition truck is at grid %1. Open its load, the magazines for your squad are in it. It leaves in %2 min.", mapGridPosition _truck, round (AIC_PLAYER_TRUCK_WAIT / 60)]) call _fnc_tell;
    private _until = time + AIC_PLAYER_TRUCK_WAIT;
    waitUntil { sleep 2; time > _until || { ((call _fnc_state) select 0) isNotEqualTo "THERE" } };
    call _fnc_end;
};

if (_job isEqualTo "MEDIC") exitWith {
    // (ACE makes its own bandages of the kits, and treats in its own way)
    private _ace = isClass (configFile >> "CfgPatches" >> "ace_medical");
    _truck addItemCargoGlobal ["FirstAidKit", AIC_PLAYER_KITS * ({ alive _x } count (units _group))];
    _truck addItemCargoGlobal ["Medikit", 1];
    (format ["The medical truck is at grid %1, with first aid kits in its load. %2It leaves in %3 min.", mapGridPosition _truck,
        ["Its crew treats whoever is hurt and stays beside it. ", ""] select _ace, round (AIC_PLAYER_TRUCK_WAIT / 60)]) call _fnc_tell;
    private _until = time + AIC_PLAYER_TRUCK_WAIT;
    private _next = time + AIC_PLAYER_HEAL;
    waitUntil {
        sleep 1;
        if (!_ace && { time >= _next }) then {
            _next = time + AIC_PLAYER_HEAL;
            // (one after the other, the worst first; who lies unconscious is for the revive of the mission)
            private _hurt = ((units _group) select {
                alive _x && { (lifeState _x) isNotEqualTo "INCAPACITATED" } && { (_x distance _truck) < AIC_PLAYER_HEAL_NEAR }
                && { damage _x > 0.05 || { ((getAllHitPointsDamage _x) param [2, []]) findIf { _x > 0.05 } >= 0 } }
            }) apply { [damage _x, netId _x, _x] };
            if (_hurt isNotEqualTo [] && { alive (driver _truck) }) then {
                _hurt sort false;
                private _man = (_hurt select 0) select 2;
                _man setDamage 0;
                if (isPlayer _man) then { "[AIC] The crew of the truck has treated you." remoteExec ["systemChat", _man]; };
            };
        };
        time > _until || { ((call _fnc_state) select 0) isNotEqualTo "THERE" }
    };
    call _fnc_end;
};

(format ["Your truck is at grid %1. Get in with your squad, it waits %2 min for you.", mapGridPosition _truck, round (AIC_PLAYER_TRUCK_WAIT / 60)]) call _fnc_tell;
private _until = time + AIC_PLAYER_TRUCK_WAIT;
private _late = -1;
waitUntil {
    sleep 1;
    private _in = call _fnc_aboard;
    if (_late < 0 && { (leader _group) in _in }) then { _late = time + AIC_PLAYER_RIDE_LATE; };
    private _all = ({ alive _x } count (units _group)) == count _in;
    (_late > 0 && { _all || { time > _late } }) || { _late < 0 && { time > _until } } || { ((call _fnc_state) select 0) isEqualTo "LOST" }
};
if (_late < 0 || { (call _fnc_aboard) isEqualTo [] } || { ((call _fnc_state) select 0) isEqualTo "LOST" }) exitWith {
    "Your truck does not wait any longer." call _fnc_tell;
    call _fnc_end;
};

if ([_cmd, _rec, "PLAYER", _to, AIC_PLAYER_TRUCK_NEAR] call AIC_fnc_errandStart) then {
    (format ["We drive to grid %1.", mapGridPosition _to]) call _fnc_tell;
    _why = call _fnc_drive;
    if (alive _truck) then {
        // (it stands: also when it had better not go on)
        if (_why isNotEqualTo "" && { ((call _fnc_state) select 0) isNotEqualTo "LOST" }) then { [_rec get "group"] call AIC_fnc_clearWaypoints; };
        (if (_why isEqualTo "") then { "We are there. Get out." } else { format ["We do not go on: %1. Get out here.", _why] }) call _fnc_tell;
        _until = time + AIC_PLAYER_TRUCK_WAIT;
        waitUntil { sleep 1; (call _fnc_aboard) isEqualTo [] || { time > _until - 20 } || { !alive _truck } };
        if (alive _truck && { (call _fnc_aboard) isNotEqualTo [] }) then { "The truck drives home in 20 s. Get out now." call _fnc_tell; };
        waitUntil { sleep 1; (call _fnc_aboard) isEqualTo [] || { time > _until } || { !alive _truck } };
    };
};
call _fnc_end;
