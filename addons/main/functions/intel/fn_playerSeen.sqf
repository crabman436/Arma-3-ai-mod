/*
    Function: AIC_fnc_playerSeen

    Description:
        Server end of AIC_fnc_playerLook: what the leader of a player's squad
        knows, kept in AIC_ns "playerSeen" (hashValue group -> [time, rows])
        for AIC_fnc_gatherIntel. Taken only from the machine the leader is on,
        and only enemies near him, whatever that machine says.

    Parameters:
        0: GROUP - the squad
        1: ARRAY - rows of AIC_fnc_hostileTargets, the time last seen as an age

    Returns:
        BOOL - taken

    Example:
        [_group, _rows] remoteExecCall ["AIC_fnc_playerSeen", 2];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_rows", [], [[]]]];

if (!isServer || { isNil "AIC_ns" } || { isNull _group }) exitWith { false };
if (isMultiplayer && { isRemoteExecuted } && { (owner (leader _group)) != remoteExecutedOwner }) exitWith { false };
private _leader = leader _group;
private _good = (_rows select [0, AIC_PLAYER_ROWS]) select {
    _x isEqualType [] && { count _x == 7 } && { (_x select 0) isEqualType [] } && { count (_x select 0) >= 2 }
    && { ((_x select 0) select [0, 2]) isEqualTypeAll 0 } && { (_x select 2) isEqualType sideUnknown }
    && { (_x select 4) isEqualType objNull } && { (_x select 5) isEqualType 0 } && { (_x select 6) isEqualType 0 }
    // (it may have gone some way since he saw it)
    && { ((_x select 4) distance2D _leader) < (AIC_INTEL_RANGE + 500) }
};
(AIC_ns getOrDefault ["playerSeen", createHashMap, true]) set [hashValue _group, [time, _good apply {
    _x params ["_pos", "", "_side", "", "_obj", "_err", "_age"];
    [[_pos select 0, _pos select 1, 0], "", _side, 0, _obj, _err, if (_age >= 0) then { (time - _age) max 0 } else { -1 }]
}]];
true
