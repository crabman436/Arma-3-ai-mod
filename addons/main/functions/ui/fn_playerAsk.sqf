/*
    Function: AIC_fnc_playerAsk

    Description:
        On a player's machine: he has picked an entry of his support menu
        (CfgCommunicationMenu.hpp) and pointed at a place. Sends the request
        to the server (AIC_fnc_playerFire, AIC_fnc_playerTruck, AIC_fnc_playerJob), which decides
        and answers.

    Parameters:
        0: ARRAY  - position
        1: STRING - "HE", "SMOKE", "AMMO", "MEDIC", "RIDE" or "JOB"

    Returns:
        Nothing

    Example:
        [_pos, "HE"] call AIC_fnc_playerAsk;
*/

params [["_pos", [], [[]]], ["_kind", "HE", [""]]];

if (_kind isEqualTo "JOB") exitWith { [player] remoteExecCall ["AIC_fnc_playerJob", 2]; };
if (_kind in ["AMMO", "MEDIC", "RIDE"]) then {
    [player, _pos, _kind] remoteExecCall ["AIC_fnc_playerTruck", 2];
} else {
    [player, _pos, _kind] remoteExecCall ["AIC_fnc_playerFire", 2];
};
