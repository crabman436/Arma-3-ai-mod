/*
    Function: AIC_fnc_playerLook

    Description:
        On a player's machine: which enemies the leader of his squad knows of
        (AIC_fnc_hostileTargets), the nearest AIC_PLAYER_ROWS of them. The
        answer goes to the server (AIC_fnc_playerSeen). The time last seen is
        sent as an age: the server's clock differs. Asked by the server
        (AIC_fnc_playerEyes); a call from another player is ignored.

    Parameters:
        0: GROUP - the squad
        1: SIDE  - its side

    Returns:
        ARRAY - the rows that were sent

    Example:
        [_group, west] remoteExecCall ["AIC_fnc_playerLook", owner (leader _group)];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_side", sideUnknown, [sideUnknown]]];

private _leader = leader _group;
if (isNull _leader || { !local _leader } || { isMultiplayer && { isRemoteExecuted } && { remoteExecutedOwner != 2 } }) exitWith { [] };
private _rows = [_leader, _side, AIC_INTEL_RANGE] call AIC_fnc_hostileTargets;
if (count _rows > AIC_PLAYER_ROWS) then {
    private _byDist = [];
    { _byDist pushBack [(_x select 0) distance2D _leader, _forEachIndex]; } forEach _rows;
    _byDist sort true;
    _rows = (_byDist select [0, AIC_PLAYER_ROWS]) apply { _rows select (_x select 1) };
};
{
    private _at = _x select 6;
    _x set [6, if (_at > 0) then { (time - _at) max 0 } else { -1 }];
} forEach _rows;
// (also when there is none: what he saw before is over)
if (!isServer) then { [_group, _rows] remoteExecCall ["AIC_fnc_playerSeen", 2]; };
_rows
