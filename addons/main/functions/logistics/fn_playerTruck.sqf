/*
    Function: AIC_fnc_playerTruck

    Description:
        Server: a player who leads a squad asks the commander for a truck
        (support menu, CfgCommunicationMenu.hpp; setting "playerTrucks").
          "AMMO" - an ammunition truck comes to him, with magazines for the
                   weapons of his squad in its load, and waits a while.
          "MEDIC" - any truck comes to him with first aid kits in its load;
                   its crew treats the hurt men of his squad beside it.
          "RIDE" - a truck with seats for his squad comes to him and drives
                   them to the place he points at.
        The nearest free truck within AIC_EVAC_RANGE goes (AIC_fnc_errandTruck,
        AIC_fnc_errandStart, kind "PLAYER"); AIC_fnc_playerTruckWatch looks
        after it. One truck at a time for a squad; none to a place with enemies
        known within AIC_CONVOY_DANGER m. He gets the answer, with the reason,
        in his chat. A call from another machine counts only for the player of
        that machine.

    Parameters:
        0: OBJECT - the player's unit
        1: ARRAY  - position he points at (only "RIDE" uses it)
        2: STRING - "AMMO", "MEDIC" or "RIDE"

    Returns:
        STRING - "" when a truck is on its way, else the reason why not

    Example:
        [player, _pos, "RIDE"] remoteExecCall ["AIC_fnc_playerTruck", 2];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_unit", objNull, [objNull]], ["_pos", [], [[]], [2, 3]], ["_job", "AMMO", [""]]];

if (!isServer || { isNil "AIC_ns" } || { isNull _unit } || { !alive _unit } || { count _pos < 2 } || { !(_pos isEqualTypeAll 0) }) exitWith { "no unit or no place" };
if (isMultiplayer && { isRemoteExecuted } && { (owner _unit) != remoteExecutedOwner }) exitWith { "not his own unit" };
if !(_job in ["AMMO", "MEDIC", "RIDE"]) exitWith { "no such request" };

private _group = group _unit;
private _cmd = (AIC_ns get "commanders") getOrDefault [side _group, createHashMap];
private _here = getPosATL _unit;
private _to = [_pos select 0, _pos select 1, 0];
private _ride = _job isEqualTo "RIDE";
private _fnc_danger = { ([_cmd, _this, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo [] };
private _why = switch (true) do {
    case (count _cmd == 0 || { ([_cmd, "playerTrucks"] call AIC_fnc_getSetting) isNotEqualTo true }): { "nobody takes requests for trucks" };
    case ((leader _group) isNotEqualTo _unit): { "only the leader of a squad can ask" };
    case (!isNull (_group getVariable ["AIC_truck", objNull])): { "one is with your squad already" };
    case (surfaceIsWater _here): { "no road leads to you" };
    case (_here call _fnc_danger): { "enemies are too close to you" };
    case (_ride && { surfaceIsWater _to }): { "the place is in the water" };
    case (_ride && { (_to distance2D _here) < AIC_PLAYER_RIDE_MIN }): { "you are nearly there" };
    case (_ride && { _to call _fnc_danger }): { "enemies are known at the place" };
    default { "" };
};

private _text = "";
if (_why isEqualTo "") then {
    private _seats = [0, { alive _x } count (units _group)] select _ride;
    ([_cmd, _here, AIC_EVAC_RANGE, ["", "ammo"] select (_job isEqualTo "AMMO"), _seats, false, true] call AIC_fnc_errandTruck) params [["_rec", createHashMap], ["_truck", objNull]];
    if (isNull _truck) exitWith { _why = ["no truck is free", "no truck with ammunition is free", format ["no truck with %1 seats is free", _seats]] select (["MEDIC", "AMMO", "RIDE"] find _job); };
    if !([_cmd, _rec, "PLAYER", _here, AIC_PLAYER_TRUCK_NEAR] call AIC_fnc_errandStart) exitWith { _why = "the truck cannot start"; };
    _group setVariable ["AIC_truck", _truck];
    [_cmd, _rec, _truck, _group, _job, _to] spawn AIC_fnc_playerTruckWatch;
    _text = format ["[AIC] %1 sets out to you, %2 m away.", getText (configOf _truck >> "displayName"), round (_truck distance2D _unit)];
    ["%1: %2 for %3 (%4), %5 m away", [_cmd get "side", typeOf _truck, groupId _group, _job, round (_truck distance2D _unit)]] call AIC_fnc_log;
};

if (isPlayer _unit) then {
    (if (_why isEqualTo "") then { _text } else { format ["[AIC] No truck: %1.", _why] }) remoteExec ["systemChat", _unit];
};
_why
