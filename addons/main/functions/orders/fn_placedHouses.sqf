/*
    Function: AIC_fnc_placedHouses

    Description:
        The houses the mission maker has put into a place, nearest first: the
        engine's nearestTerrainObjects knows only those of the map. A town built
        in the editor on open ground is a town too. A house is a building with
        AIC_PLACED_ROOMS places for men in it or more; what the general has built
        himself (AIC_fnc_fortifyCycle) and what is hidden or destroyed does not
        count.

    Parameters:
        0: ARRAY  - position
        1: NUMBER - radius (m)

    Returns:
        ARRAY - objects

    Example:
        private _houses = [_c, 300] call AIC_fnc_placedHouses;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_r", 0, [0]]];

if (count _pos < 2 || { _r <= 0 }) exitWith { [] };
// (getObjectType 1: part of the map. The few that are left are compared with the map's own to be sure)
private _placed = (nearestObjects [[_pos select 0, _pos select 1, 0], ["House", "Building"], _r, true]) select {
    (getObjectType _x) != 1 && { alive _x } && { !isObjectHidden _x } && { (_x getVariable ["AIC_fortSide", sideUnknown]) isEqualTo sideUnknown }
    && { count (_x buildingPos -1) >= AIC_PLACED_ROOMS }
};
if (_placed isEqualTo []) exitWith { [] };
_placed - (nearestTerrainObjects [[_pos select 0, _pos select 1, 0], [
    "HOUSE", "BUILDING", "CHURCH", "CHAPEL", "HOSPITAL", "FUELSTATION", "BUNKER", "FORTRESS", "RUIN", "LIGHTHOUSE", "VIEW-TOWER", "TRANSMITTER"
], _r + 50, false, true])
