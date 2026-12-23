/*
    Function: AIC_fnc_respawnCycle

    Description:
        Players of the commander's side can come back into the battle at the
        places he holds (setting "playerRespawn": 0 off, 1 his bases, 2 every
        place of his). They choose in the game's own respawn menu, for which
        the mission needs in its description.ext
            respawn = 3;
            respawnTemplates[] = {"MenuPosition"};
        (without it the mission maker is told: AIC_fnc_note). A place is on
        offer while he holds it, nobody attacks it (AIC_fnc_placeAttacked) and
        no enemy is known within AIC_CONVOY_DANGER m. The mission's own
        respawn positions and markers stay as they are. Server only, once per
        commander cycle. Commander key "respawns": objective id -> what
        BIS_fnc_addRespawnPosition returned.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: none any more, the commander goes

    Returns:
        NUMBER - places on offer now

    Example:
        [_cmd] call AIC_fnc_respawnCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
private _which = if (_end) then { 0 } else { [_cmd, "playerRespawn"] call AIC_fnc_getSetting };
private _there = _cmd getOrDefault ["respawns", createHashMap];
if (_which <= 0 && { count _there == 0 }) exitWith { 0 };
private _side = _cmd getOrDefault ["side", sideUnknown];

if (_which > 0) then {
    private _has = ["respawnTemplates", "respawnTemplates" + str _side] findIf {
        private _t = getMissionConfigValue [_x, []];
        _t isEqualType [] && { (_t findIf { _x isEqualType "" && { _x == "MenuPosition" } }) >= 0 }
    };
    if (_has < 0 && { isMultiplayer }) then {
        ["%1: ""playerRespawn"" needs the game's respawn menu. Write in description.ext: respawn = 3; respawnTemplates[] = {""MenuPosition""};", [_side]] call AIC_fnc_note;
    };
};

private _now = createHashMap; // objective id -> record
if (_which > 0) then {
    {
        private _pos = _x getOrDefault ["pos", []];
        if (
            count _pos >= 2 && { (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side }
            && { _which >= 2 || { (_x getOrDefault ["isBase", false]) isEqualTo true } }
            && { !([_cmd, _x get "id"] call AIC_fnc_placeAttacked) }
            && { ([_cmd, _pos, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isEqualTo [] }
        ) then { _now set [_x get "id", _x]; };
    } forEach (_cmd getOrDefault ["objectives", []]);
};
{
    if !(_x in _now) then {
        (_there get _x) call BIS_fnc_removeRespawnPosition;
        _there deleteAt _x;
    };
} forEach (keys _there);
{
    if (_x in _there) then { continue };
    private _pos = _y get "pos";
    // (not in a house or a vehicle)
    private _free = [_pos select 0, _pos select 1, 0] findEmptyPosition [0, 50, "B_Soldier_F"];
    if (_free isEqualTo [] || { surfaceIsWater _free }) then { continue };
    private _made = [_side, [_free select 0, _free select 1, 0], _y getOrDefault ["name", _x]] call BIS_fnc_addRespawnPosition;
    // (-1: the mission has one there itself)
    if ((_made select 1) >= 0) then { _there set [_x, _made]; };
} forEach _now;
_cmd set ["respawns", _there];
count _there
