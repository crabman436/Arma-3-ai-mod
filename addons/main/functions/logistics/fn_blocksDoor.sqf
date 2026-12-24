/*
 * Name: AIC_fnc_blocksDoor
 * Description:
 *   Whether a vehicle standing at a place would be in somebody's way in or
 *   out: with a door of a building less than AIC_PARK_DOOR m from its outline
 *   (3.4 x 8 m), or in front of the open gate of a hangar, up to
 *   AIC_PARK_GATE m from it. Doors are the "Door_<n>_trigger" points of the
 *   building's model (config "numberOfDoors"); a building without them is
 *   asked for its exits.
 *
 * Parameters:
 *   0: ARRAY  - place (the middle of the vehicle) [x, y, 0]
 *   1: NUMBER - bearing the vehicle stands along
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if !([_place, getDir _house] call AIC_fnc_blocksDoor) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_pos", [], [[]]], ["_dir", 0, [0]]];

if (count _pos < 2) exitWith {false};
((nearestTerrainObjects [_pos, ["HOUSE", "BUILDING", "HOSPITAL", "FUELSTATION", "CHURCH", "CHAPEL"], 75, false, true]) + ([_pos, 75] call AIC_fnc_placedHouses)) findIf {
    private _b = _x;
    // (a terminal or a big hangar reaches far from its middle)
    (boundingBoxReal [_b, "Geometry"]) params ["_lo", "_hi"];
    private _half = (((_hi select 0) - (_lo select 0)) max ((_hi select 1) - (_lo select 1))) / 2;
    private _off = _b distance2D _pos;
    private _doors = [];
    if (_off < 1.5 * _half + 10) then {
        for "_i" from 1 to (getNumber (configOf _b >> "numberOfDoors")) do {
            private _at = _b selectionPosition [format ["Door_%1_trigger", _i], "Memory"];
            if (_at isNotEqualTo [0, 0, 0]) then {_doors pushBack (_b modelToWorld _at)};
        };
        if (_doors isEqualTo []) then {
            for "_i" from 0 to 5 do {
                private _at = _b buildingExit _i;
                if (_at isEqualTo [0, 0, 0]) exitWith {};
                _doors pushBack _at;
            };
        };
    };
    // the door seen from the vehicle: so far to its side and so far ahead or behind
    (_doors findIf {
        private _d = _pos distance2D _x;
        private _a = (_pos getDir _x) - _dir;
        abs (_d * sin _a) < 1.7 + AIC_PARK_DOOR && {abs (_d * cos _a) < 4 + AIC_PARK_DOOR}
    }) >= 0
    || {
        // a hangar: nothing of it between its middle and the place, so its gate is there
        ((toLowerANSI typeOf _b) find "hangar") >= 0 && {
            private _c = getPosWorld _b;
            _off < _half + AIC_PARK_GATE && {
                ((lineIntersectsSurfaces [
                    [_c select 0, _c select 1, (getTerrainHeightASL _c) + 1.8], [_pos select 0, _pos select 1, (getTerrainHeightASL _pos) + 1.8],
                    objNull, objNull, true, 5, "GEOM", "NONE"
                ]) findIf {(_x select 2) isEqualTo _b}) < 0
            }
        }
    }
} >= 0
