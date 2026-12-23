// a town the mission maker has built on open ground is a town (AIC_fnc_placedHouses): built-up area,
// blocks, and an attack that reckons with houses. The VR map has no house of its own
#include "\z\aic\addons\main\script_component.hpp"
private _id = "PLACED";
private _c = [west, []] call AIC_T_cmd;
private _at = [2000, -2000] call AIC_T_at;
[_id, ([_at, 400] call AIC_fnc_placedHouses) isEqualTo [], "no house there"] call AIC_T_check;
private _empty = [createHashMapFromArray [["pos", _at], ["radius", 400]]] call AIC_fnc_garrisonLayout;

// sixteen houses in four rows round the middle, 60 m apart, the farthest 127 m from it
private _houses = [];
for "_i" from 0 to 15 do {
    private _p = _at vectorAdd [-90 + 60 * (_i % 4), -90 + 60 * floor (_i / 4), 0];
    _houses pushBack (createVehicle ["Land_i_House_Small_01_V1_F", _p, [], 0, "CAN_COLLIDE"]);
};
// none of these is a house: a wall, a hidden house, a tower the general has built
private _wall = createVehicle ["Land_BagFence_Long_F", _at vectorAdd [150, 0, 0], [], 0, "CAN_COLLIDE"];
private _tower = createVehicle ["Land_Cargo_Patrol_V1_F", _at vectorAdd [170, 0, 0], [], 0, "CAN_COLLIDE"];
_tower setVariable ["AIC_fortSide", west, true];
private _hidden = createVehicle ["Land_i_House_Small_01_V1_F", _at vectorAdd [200, 0, 0], [], 0, "CAN_COLLIDE"];
_hidden hideObjectGlobal true;
sleep 0.5;
private _found = [_at, 400] call AIC_fnc_placedHouses;
[_id, count _found == 16 && { (_found findIf { !(_x in _houses) }) < 0 }, format ["sixteen houses, not the wall, the hidden one or our own tower (%1)", count _found]] call AIC_T_check;
[_id, ((_found select 0) distance2D _at) <= ((_found select 15) distance2D _at), "nearest first"] call AIC_T_check;

// (another radius: the lie of a place is kept by position and radius)
private _obj = [_c, _at, "Placed", 390, 2, "MARKER"] call AIC_fnc_addObjective;
_obj set ["owner", east];
private _l = [_obj] call AIC_fnc_garrisonLayout;
[_id, (_empty get "houses") == 0 && { (_empty get "builtR") == 400 } && { (_l get "houses") == 16 } && { (_l get "builtR") < 200 },
    format ["built up to %1 m (before: %2 m), %3 houses", round (_l get "builtR"), _empty get "builtR", _l get "houses"]] call AIC_T_check;
// (this one is no large place; one laid out as such gets a post beside a house)
private _big = createHashMapFromArray [["pos", _at], ["radius", 390], ["layout", +_l]];
{ (_big get "layout") set _x; } forEach [["large", true], ["builtR", 390]];
private _post = [_big, 90, "core"] call AIC_fnc_garrisonPost;
private _nearest = selectMin (_houses apply { _x distance2D (_post param [0, [0, 0, 0]]) });
[_id, _nearest < 8, format ["a squad's post is beside a house (%1 m)", _nearest]] call AIC_T_check;
private _g = [west, _at vectorAdd [-1200, 0, 0], 6] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, _g, _at, _obj get "id"] call AIC_fnc_assaultFor;
[_id, (_obj getOrDefault ["urban", -1]) isEqualTo true, format ["an attack on it is one on houses (%1)", _obj getOrDefault ["urban", -1]]] call AIC_T_check;

{ deleteVehicle _x; } forEach (_houses + [_wall, _tower, _hidden] + (units _g));
[west] call AIC_fnc_removeCommander;
