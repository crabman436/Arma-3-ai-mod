// stuck vehicles (AIC_fnc_freeVehicles): trucks that start right at the runway lights of the
// main air base, where drivers got stuck for good, and one with lights in front of its bumper
#include "\z\aic\addons\main\script_component.hpp"
private _id = "STUCK";
private _c = [west, []] call AIC_T_cmd;
private _gd = _c get "groupData";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af = [_af select 0, _af select 1, 0];
private _to = getPosATL ((_af nearRoads 400) select 0);
private _base = [_c, _to, "Air base", 300, 5, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];

// where the runway lights stand: a truck beside three of them, spread over the field
private _lights = (nearestObjects [_af, ["Land_NavigLight", "Land_runway_edgelight", "Land_runway_edgelight_blue_F"], 1500]) select { (_x distance2D _to) > 250 };
diag_log text format ["AIC_TEST|%1|INFO|%2 lights: %3", _id, count _lights, (_lights apply { typeOf _x }) arrayIntersect (_lights apply { typeOf _x })];
private _trucks = [];
private _fnc_truck = {
    params ["_p", "_dir"];
    (["B_Truck_01_fuel_F", _p] call AIC_T_veh) params ["_v", "_g"];
    _v setDir _dir;
    _v setPosATL [_p select 0, _p select 1, 0.2];
    _trucks pushBack [_v, _g, getPosATL _v];
    _v
};
if (_lights isNotEqualTo []) then {
    {
        // (the light just in front of the bumper, the aim beyond it, nothing else in the way)
        private _i = floor (_x * ((count _lights) - 1));
        while { _i < count _lights && {
            private _l = _lights select _i;
            private _p = _l getPos [6.5, (_l getDir _to) + 180];
            ((nearestObjects [_p, [], 9]) findIf { _x isNotEqualTo _l && { ((boundingBoxReal _x) select 1 select 2) > 0.1 } && { !(_x isKindOf "Logic") } }) >= 0
        } } do { _i = _i + 1 };
        if (_i >= count _lights) then { continue };
        private _l = _lights select _i;
        private _dir = _l getDir _to;
        [_l getPos [6.5, _dir + 180], _dir] call _fnc_truck;
    } forEach [0.2, 0.5, 0.8];
};
// lights put in front of one on the grass
private _p = (selectBestPlaces [_af, 600, "meadow - houses - 10*sea", 40, 6]) apply { _x select 0 };
_p = _p param [0, _af getPos [300, 45]];
private _dir = _p getDir _to;
private _v = [_p, _dir] call _fnc_truck;
private _made = [-1.2, 0, 1.2] apply {
    private _o = createVehicle ["Land_NavigLight", [0, 0, 0], [], 0, "CAN_COLLIDE"];
    _o setPosATL ((_p getPos [6.5, _dir]) getPos [_x, _dir + 90]);
    _o
};
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
{ [_c, _x select 1, "DEFEND", _to, _base get "id", true] call AIC_fnc_issueOrder } forEach _trucks;
private _helped = 0;
private _t = time;
private _arrived = [];
private _said = 0;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    _helped = _helped + ([_c] call AIC_fnc_freeVehicles);
    { if ((_x select 0) distance2D (((_x select 0) getVariable ["AIC_vehPost", [_to]]) select 0) < 30) then { _arrived pushBackUnique _forEachIndex } } forEach _trucks;
    if (time - _t > 30 * _said) then {
        _said = _said + 1;
        diag_log text format ["AIC_TEST|%1|TRACE|t%2 %3", _id, round (time - _t), _trucks apply { format ["%1 km/h, %2 m from start, %3 m to go, wp %4, steps %5, dmg %6", round speed (_x select 0), round ((_x select 0) distance2D (_x select 2)), round ((_x select 0) distance2D (((_x select 0) getVariable ["AIC_vehPost", [_to]]) select 0)), currentWaypoint (_x select 1), ((_x select 0) getVariable ["AIC_jam", [0, 0, 0]]) select 2, (damage (_x select 0)) toFixed 2] }];
    };
    count _arrived == count _trucks || { time - _t > 400 }
};
[_id, count _arrived == count _trucks, format ["%1 of %2 trucks beside runway lights get to the base (%3 s, helped %4 times)", count _arrived, count _trucks, round (time - _t), _helped]] call AIC_T_check;
[_id, (_trucks findIf { !alive (_x select 0) || { damage (_x select 0) > 0.3 } }) < 0, "none is damaged by it"] call AIC_T_check;
{ deleteVehicle _x } forEach _made;
