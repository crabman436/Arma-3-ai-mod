/*
    Function: AIC_fnc_offMap

    Description:
        Does a place lie outside of the map? The ground goes on there, without
        roads, houses or names, and nobody can see it on the map.

    Parameters:
        0: ARRAY - position

    Returns:
        BOOL

    Example:
        if (surfaceIsWater _p || { [_p] call AIC_fnc_offMap }) then { continue };
*/

params [["_pos", [0, 0], [[]]]];

_pos params [["_px", 0], ["_py", 0]];
_px < 0 || { _py < 0 } || { _px > worldSize } || { _py > worldSize }
