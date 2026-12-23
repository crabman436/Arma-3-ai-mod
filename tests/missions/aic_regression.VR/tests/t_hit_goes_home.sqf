// a gunship that is badly hit, out of ammunition or low on fuel breaks its strike off and flies to its base (setting
// "gunshipsGoHome", AIC_fnc_monitorOrders), where it is seen to; before, it went on and then circled until ten minutes
// after the order. One that is fit goes on, and so does a hit one with the setting off
private _id = "HITHOME";
private _c = [west, [["gunshipsGoHome", false], ["useTransport", false], ["manageGarrisons", false], ["replanOnContact", false], ["manageDynSim", false]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
// (the commander's own base: the middle of the map when he is made before there are any groups)
private _home = ([_c, "BASE_HQ"] call AIC_fnc_getObjective) getOrDefault ["pos", [0, 0] call AIC_T_at];
private _target = [0, 3000] call AIC_T_at;

private _heli = createVehicle ["B_Heli_Attack_01_dynamicLoadout_F", [0, 1500] call AIC_T_at, [], 0, "FLY"];
private _g = createVehicleCrew _heli;
_g setCombatMode "BLUE";
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _r = _gd get (hashValue _g);

// on a strike since a minute ago, in this state: what the next look makes of it
private _fnc_look = {
    params ["_damage", "_fuel", "_ammo", ["_ago", 60]];
    { deleteWaypoint _x } forEachReversed (waypoints _g);
    _heli setDamage _damage;
    _heli setFuel _fuel;
    _heli setVehicleAmmo _ammo;
    private _wp = _g addWaypoint [_target, 0];
    _wp setWaypointType "MOVE";
    { _r set _x } forEach [["task", "SUPPORT"], ["taskPos", _target], ["taskTime", time - _ago], ["lastPos", getPosATL _heli], ["lastMoveTime", [time, time - _ago] select (_ago > 60)], ["objective", ""], ["landTries", 0]];
    [_c] call AIC_fnc_monitorOrders;
    private _to = _r getOrDefault ["taskPos", []];
    [_r getOrDefault ["task", ""], if (count _to < 2) then { -1 } else { round (_to distance2D _home) }]
};
private _fit = [0, 1, 1] call _fnc_look;
[_id, !isTouchingGround _heli && { (_r getOrDefault ["type", ""]) isEqualTo "HELI" } && { (_fit select 0) isEqualTo "SUPPORT" }, format ["setup, off: fit, in the air: %1", _fit]] call AIC_T_check;
private _hit = [0.4, 1, 1] call _fnc_look;
[_id, (_hit select 0) isEqualTo "SUPPORT", format ["off: hit, it goes on (%1)", _hit]] call AIC_T_check;
_set set ["gunshipsGoHome", true];
_fit = [0.1, 1, 1] call _fnc_look;
[_id, (_fit select 0) isEqualTo "SUPPORT", format ["on: a scratch (0.1), it goes on (%1)", _fit]] call AIC_T_check;
{
    _x params ["_name", "_state"];
    private _is = _state call _fnc_look;
    [_id, (_is select 0) isEqualTo "RTB" && { (_is select 1) >= 0 } && { (_is select 1) < 500 }, format ["on: %1: %2, m from the base", _name, _is]] call AIC_T_check;
} forEach [["hit (0.4)", [0.4, 1, 1]], ["hit, and it has hovered for 300 s", [0.4, 1, 1, 300]], ["no ammunition", [0, 1, 0]], ["fuel 0.2", [0, 0.2, 1]]];

{ deleteVehicle _x } forEach ((units _g) + [_heli]);
