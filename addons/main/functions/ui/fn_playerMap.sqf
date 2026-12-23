/*
    Function: AIC_fnc_playerMap

    Description:
        On a player's machine: draws the places his commander fights for, each
        with a border in the colour of the side that holds it (yellow: fought
        over or not known). Local markers, so no other side sees them. Sent by
        the server (AIC_fnc_playerMapCycle); a call from another player is
        ignored. The markers of the call before go.

    Parameters:
        0: ARRAY - [[[x, y], radius, side, text], ...], [] = none

    Returns:
        NUMBER - markers there now

    Example:
        [[[[3000, 5500], 300, west, "Harbour"]]] call AIC_fnc_playerMap;
*/

params [["_places", [], [[]]]];

if (!hasInterface || { isMultiplayer && { isRemoteExecuted } && { remoteExecutedOwner != 2 } }) exitWith { 0 };
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
{ deleteMarkerLocal _x; } forEach (AIC_ns getOrDefault ["mapMarkers", []]);
private _markers = [];
{
    _x params ["_pos", "_radius", "_side", "_text"];
    private _color = [_side] call AIC_fnc_sideColor;
    // (a name that does not begin with aic_: AIC_fnc_checkMission takes those for the mission maker's)
    private _area = createMarkerLocal [format ["mapAIC_area_%1", _forEachIndex], _pos];
    _area setMarkerShapeLocal "ELLIPSE";
    _area setMarkerSizeLocal [_radius, _radius];
    _area setMarkerBrushLocal "Border";
    _area setMarkerColorLocal _color;
    private _icon = createMarkerLocal [format ["mapAIC_icon_%1", _forEachIndex], _pos];
    _icon setMarkerTypeLocal "mil_flag";
    _icon setMarkerSizeLocal [0.6, 0.6];
    _icon setMarkerColorLocal _color;
    _icon setMarkerTextLocal _text;
    _markers append [_area, _icon];
} forEach _places;
AIC_ns set ["mapMarkers", _markers];
count _markers
