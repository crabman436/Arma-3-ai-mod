/*
    Function: AIC_fnc_playerFire

    Description:
        Server: a player who leads a squad asks the commander's guns for fire
        or smoke (support menu, CfgCommunicationMenu.hpp). The nearest battery
        that is free and reaches the place fires (AIC_fnc_fireMission, which
        refuses fire within 150 m of own men). Refused: when the setting
        "playerFire" is 0, when the squad had its last mission less than that
        many seconds ago, farther than AIC_PLAYER_FIRE_RANGE m from the
        squad's leader. He gets the answer, with the reason, in his chat. A
        call from another machine counts only for the player of that machine.
        What is fired counts among the commander's own rounds ("heLog").

    Parameters:
        0: OBJECT - the player's unit
        1: ARRAY  - position
        2: STRING - (optional) "HE" (default) or "SMOKE"

    Returns:
        STRING - "" when the guns fire, else the reason why not

    Example:
        [player, _pos, "HE"] remoteExecCall ["AIC_fnc_playerFire", 2];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_unit", objNull, [objNull]], ["_pos", [], [[]], [2, 3]], ["_kind", "HE", [""]]];

if (!isServer || { isNil "AIC_ns" } || { isNull _unit } || { !alive _unit } || { count _pos < 2 } || { !(_pos isEqualTypeAll 0) }) exitWith { "no unit or no place" };
if (isMultiplayer && { isRemoteExecuted } && { (owner _unit) != remoteExecutedOwner }) exitWith { "not his own unit" };
if !(_kind in ["HE", "SMOKE"]) then { _kind = "HE"; };

private _group = group _unit;
private _cmd = (AIC_ns get "commanders") getOrDefault [side _group, createHashMap];
private _wait = if (count _cmd > 0) then { [_cmd, "playerFire"] call AIC_fnc_getSetting } else { 0 };
private _next = (_group getVariable ["AIC_fireNext", 0]) - time;
private _why = switch (true) do {
    case (_wait <= 0): { "nobody takes requests for fire" };
    case ((leader _group) isNotEqualTo _unit): { "only the leader of a squad can ask" };
    case (_next > 0): { format ["your squad has to wait another %1 s", ceil _next] };
    case ((_unit distance2D _pos) > AIC_PLAYER_FIRE_RANGE): { format ["too far away, at most %1 m from you", AIC_PLAYER_FIRE_RANGE] };
    default { "" };
};

if (_why isEqualTo "") then {
    private _batteries = [];
    {
        private _g = _y getOrDefault ["group", grpNull];
        if ((_y getOrDefault ["type", ""]) isEqualTo "ARTY" && { !isNull _g } && { ([_g, true, _kind, _pos] call AIC_fnc_artyGuns) isNotEqualTo [] }) then {
            _batteries pushBack [(leader _g) distance2D _pos, count _batteries, _g]; // (groups cannot be compared)
        };
    } forEach (_cmd getOrDefault ["groupData", createHashMap]);
    _batteries sort true;
    if (_batteries isEqualTo []) exitWith { _why = "no gun is free that reaches the place" };
    private _fired = (_batteries findIf { [_cmd, _x select 2, _pos, [AIC_PLAYER_FIRE_ROUNDS, AIC_SMOKE_ROUNDS] select (_kind isEqualTo "SMOKE"), _kind, false, 0, 30] call AIC_fnc_fireMission }) >= 0;
    if (_fired) then { _group setVariable ["AIC_fireNext", time + _wait]; } else { _why = "our own men are too close to the place"; };
};

if (isPlayer _unit) then {
    private _what = ["Artillery fire", "Smoke screen"] select (_kind isEqualTo "SMOKE");
    (if (_why isEqualTo "") then { format ["[AIC] %1 on its way to grid %2.", _what, mapGridPosition _pos] } else { format ["[AIC] %1 refused: %2.", _what, _why] }) remoteExec ["systemChat", _unit];
};
_why
