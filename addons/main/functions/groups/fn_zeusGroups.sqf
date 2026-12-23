/*
    Function: AIC_fnc_zeusGroups

    Description:
        Groups of the commander's side that Zeus has placed. On a dedicated
        server they belong to his computer, and the commander commands only
        those of the server and of headless clients. With the setting
        "zeusGroups" the server takes them over, and they are under command
        from the next cycle on; without it Zeus is told once, in his chat,
        that they follow only him. Not a group with a player in it or with
        "AIC_exclude", not the crew of a drone (he may be flying it), and
        only of a player who is Zeus now. Server only.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - groups taken over

    Example:
        [_cmd] call AIC_fnc_zeusGroups;
*/

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { !isMultiplayer } || { count _cmd == 0 }) exitWith { 0 };
private _owners = ((allCurators apply { getAssignedCuratorUnit _x }) select { !isNull _x } apply { owner _x }) select { _x > 2 };
if (_owners isEqualTo []) exitWith { 0 };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _theirs = (groups _side) select {
    !local _x && { (groupOwner _x) in _owners } && { !(_x getVariable ["AIC_exclude", false]) }
    && { !(unitIsUAV (objectParent (leader _x))) }
    && { ((units _x) findIf { alive _x }) >= 0 } && { ((units _x) findIf { isPlayer _x }) < 0 }
};
if (([_cmd, "zeusGroups"] call AIC_fnc_getSetting) isEqualTo true) exitWith { { _x setGroupOwner 2 } count _theirs };

{
    private _owner = _x;
    private _new = _theirs select { (groupOwner _x) == _owner && { !(_x getVariable ["AIC_zeusTold", false]) } };
    if (_new isNotEqualTo []) then {
        { _x setVariable ["AIC_zeusTold", true]; } forEach _new;
        (format ["[AIC] %1 of your groups (%2) follow only you, not the commander of their side. The setting zeusGroups = true puts what Zeus places under his command.", count _new, _side]) remoteExec ["systemChat", _owner];
    };
} forEach (_owners arrayIntersect _owners);
0
