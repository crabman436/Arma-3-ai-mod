/*
 * Name: AIC_fnc_postBuild
 * Description:
 *   Puts up a command post: camo net, table with a radio, sandbags, a radio
 *   mast and a generator behind it. The last two are what it cannot work
 *   without: explosives bring them down (small radios and antennas of the
 *   game cannot be destroyed).
 *
 * Parameters:
 *   0: SIDE   - side
 *   1: ARRAY  - position (ATL)
 *   2: NUMBER - direction the table faces
 *
 * Returns:
 *   ARRAY - [all objects, those it does not work without]
 *
 * Example:
 *   ([west, _pos, 90] call AIC_fnc_postBuild) params ["_objects", "_vital"];
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_side", west, [west]], ["_pos", [], [[]]], ["_dir", 0, [0]]];

private _objects = [];
private _vital = [];
private _net = ["CamoNet_BLUFOR_open_F", "CamoNet_OPFOR_open_F", "CamoNet_INDP_open_F"] param [[west, east, independent] find _side, "CamoNet_BLUFOR_open_F"];
{
    _x params ["_list", "_far", "_off", "_turn", "_up", "_isVital"];
    private _i = _list findIf {isClass (configFile >> "CfgVehicles" >> _x)};
    if (_i < 0) then {continue};
    private _p = _pos getPos [_far, _dir + _off];
    _p set [2, _up];
    private _o = createVehicle [_list select _i, _p, [], 0, "CAN_COLLIDE"];
    if (isNull _o) then {continue};
    _o setDir (_dir + _turn);
    _o setPosATL _p;
    if (_up > 0) then {_o enableSimulationGlobal false} else {_o setVectorUp (surfaceNormal _p)};
    _o setVariable ["AIC_postSide", _side, true];
    _objects pushBack _o;
    if (_isVital) then {_vital pushBack _o};
} forEach [
    [[_net], 0, 0, 0, 0, false],
    [AIC_POST_TABLE, 0, 0, 0, 0, false],
    [AIC_POST_RADIO, 0, 0, 180, 0.82, false],
    [AIC_POST_ANTENNA, 9, 180, 0, 0, true],
    [AIC_POST_GENERATOR, 5, 215, 90, 0, true],
    [["Land_BagFence_Long_F"], 4, 0, 0, 0, false],
    [["Land_BagFence_Long_F"], 4, 90, 90, 0, false],
    [["Land_BagFence_Long_F"], 4, 270, 90, 0, false]
];
[_objects, _vital]
