/*
    Function: AIC_fnc_unitPicture

    Description:
        Where everybody is: one walk over allUnits for the steps of a commander
        cycle that need it (AIC_fnc_updateObjectives, AIC_fnc_dynSimCycle,
        AIC_fnc_cacheCycle), so that they do not each walk over every man on
        the map. The cycle takes it before AIC_fnc_updateObjectives and keeps
        it in the commander's "unitPicture" until AIC_fnc_cacheCycle is done.
        In a slow cycle a picture older than AIC_PICTURE_AGE s is taken again
        (a parked squad must not wake late because an enemy drove on in the
        meantime); outside a cycle every call looks afresh. Living men who are neither captive nor unconscious only. The positions are
        shared: read them, do not change them.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) take a new one and keep it (default false)

    Returns:
        HASHMAP - side -> [positions that count for a place (men on foot, crews
                  of vehicles and boats), other positions on the ground (in a
                  standing aircraft, a scout drone or a vehicle carried by
                  another), positions of men in the air]

    Example:
        ([_cmd] call AIC_fnc_unitPicture) getOrDefault [west, [[], [], []]];
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_keep", false, [false]]];

private _kept = _cmd getOrDefault ["unitPicture", []];
if (!_keep && { _kept isNotEqualTo [] } && { (time - (_kept select 0)) < AIC_PICTURE_AGE }) exitWith { _kept select 1 };

private _picture = createHashMap;
{
    if (alive _x && { !captive _x } && { (lifeState _x) isNotEqualTo "INCAPACITATED" }) then {
        private _rows = _picture getOrDefault [side group _x, [[], [], []], true];
        private _veh = objectParent _x;
        if (isNull _veh) then {
            (_rows select 0) pushBack getPosATL _x;
        } else {
            private _kind = 1;
            if (_veh isKindOf "Air") then {
                if (!isTouchingGround _veh && { !([_veh] call AIC_fnc_scoutDrone) }) then { _kind = 2; };
            } else {
                if (alive _veh && { isNull (isVehicleCargo _veh) }) then { _kind = 0; };
            };
            (_rows select _kind) pushBack getPosATL _veh;
        };
    };
} forEach allUnits;
if (_keep || { _kept isNotEqualTo [] }) then { _cmd set ["unitPicture", [time, _picture]]; };
_picture
