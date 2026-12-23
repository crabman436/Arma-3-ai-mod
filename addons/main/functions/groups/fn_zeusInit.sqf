/*
    Function: AIC_fnc_zeusInit

    Description:
        postInit on every machine with a player: tells the server when this
        player, as Zeus, gives a group a waypoint (AIC_fnc_zeusOrder). The
        game runs a curator's event handlers only on the machine of the
        player who is Zeus, so they are added here to every curator module,
        as its own module does; one that is created later gets them within
        10 s.

    Parameters:
        None

    Returns:
        Nothing

    Example:
        Called automatically by the engine (CfgFunctions postInit = 1).
*/

if (!hasInterface) exitWith {};
[] spawn {
    private _known = [];
    while { true } do {
        {
            _x addEventHandler ["CuratorWaypointPlaced", {
                params ["", ["_group", grpNull, [grpNull]], ["_index", -1, [0]]];
                if (isServer) exitWith { [_group, _index] call AIC_fnc_zeusOrder; };
                // (a moment later: the server must have the waypoint before it hears of it)
                [_group, _index] spawn { sleep 1; _this remoteExecCall ["AIC_fnc_zeusOrder", 2]; };
            }];
        } forEach (allCurators - _known);
        _known = +allCurators;
        sleep 10;
    };
};
