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
// on the march along the road north of the air base, where vehicles held to the road
// (forceFollowRoad) stood at [14599, 17000] and never got past it. Nobody helps them here:
// the commander is not told of them. They set out now and drive while the trucks do
private _march = [];
{
    (["B_APC_Wheeled_01_cannon_F", _x] call AIC_T_veh) params ["_m", "_g"];
    [_g] call AIC_fnc_clearWaypoints;
    [_g, true] call AIC_fnc_setMarch;
    private _wp = _g addWaypoint [[14455, 17800, 0], 0];
    _g setCurrentWaypoint _wp;
    _march pushBack _m;
} forEach [[14650, 16390, 0], [14620, 16370, 0]];
private _tm = time;
private _through = -1;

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
    if (_through < 0 && { (_march findIf { (_x distance2D [14455, 17800, 0]) > 60 }) < 0 }) then { _through = time - _tm };
    (count _arrived == count _trucks || { time - _t > 400 }) && { _through >= 0 || { time - _tm > 420 } }
};
[_id, count _arrived == count _trucks, format ["%1 of %2 trucks beside runway lights get to the base (%3 s, helped %4 times)", count _arrived, count _trucks, round (time - _t), _helped]] call AIC_T_check;
[_id, (_trucks findIf { !alive (_x select 0) || { damage (_x select 0) > 0.3 } }) < 0, "none is damaged by it"] call AIC_T_check;
{ deleteVehicle _x } forEach _made;
[_id, _through >= 0 && { _through <= 420 }, format ["two on the march get through 1.5 km without help (%1 s, %2 m to go)", round _through, _march apply { round (_x distance2D [14455, 17800, 0]) }]] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach _march;


// in the streets of Kavala, where vehicles got stuck in the big battle: no clear ground, so on
// the road, and farther along when it comes back to the same spot
{
    private _at = [_x select 0, _x select 1, 0];
    (["B_MRAP_01_hmg_F", _at] call AIC_T_veh) params ["_m", "_g"];
    _m setVehiclePosition [_at, [], 0, "NONE"];
    sleep 2;
    [_c] call AIC_fnc_registerGroups;
    [_g] call AIC_fnc_clearWaypoints;
    private _was = getPosATL _m;
    private _wp = _g addWaypoint [_at getPos [400, 45], 0];
    _g setCurrentWaypoint _wp;
    // (the driver needs a moment to find his way)
    private _t0 = time;
    waitUntil {
        sleep 0.5;
        time - _t0 > 40 || { !(((expectedDestination (driver _m)) param [1, "DoNotPlan"]) in ["DoNotPlan", "DoNotPlanFormation"]) }
    };
    private _plan = expectedDestination (driver _m);
    if (count _plan < 2) then {
        diag_log text format ["AIC_TEST|%1|TRACE|no driver at %2: %3, damage %4, crew %5 of %6, group %7", _id, _x, typeOf _m, damage _m, crew _m, units _g, _g];
        _plan = [_was, "no driver"];
    };
    private _far = [];
    {
        _m setVehiclePosition [_was, [], 0, "NONE"];
        _m setVelocity [0, 0, 0];
        sleep 1;
        private _now = getPosATL _m;
        _m setVariable ["AIC_jam", [_now, time - 60, _x, _now]];
        [_c] call AIC_fnc_freeVehicles;
        _far pushBack [round (_m distance2D _now), isOnRoad _m];
    } forEach [2, 5, 7];
    [_id, (_far findIf { (_x select 0) < 8 }) < 0 && { ((_far select 2) select 0) >= 38 }, format ["at %1 it is moved at once, and farther each time ([m, on the road]: %2; %3, %4 m to go)", _x, _far, _plan select 1, round ((_plan select 0) distance2D _was)]] call AIC_T_check;
    { deleteVehicle _x } forEach (crew _m);
    deleteVehicle _m;
} forEach [[3710, 13236], [3683, 13254], [3666, 13264]];

// at the east end of a highway bridge, where vehicles stood in the big battles: never set on the
// piece of road under the deck, and what was tried is not forgotten over a contact
private _onBridge = { ((_this nearRoads 20) findIf { (getRoadInfo _x) select 8 }) >= 0 };
private _at = [13711, 16114, 0];
if (_at call { ((_this nearRoads 80) findIf { (getRoadInfo _x) select 8 }) < 0 }) exitWith { [_id, "no bridge there on this map"] call AIC_T_skip; };
(["B_MRAP_01_hmg_F", _at] call AIC_T_veh) params ["_m", "_g"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_g] call AIC_fnc_clearWaypoints;
private _wp = _g addWaypoint [[13000, 15800, 0], 0];
_g setCurrentWaypoint _wp;
private _t0 = time;
waitUntil {
    sleep 0.5;
    time - _t0 > 40 || { !(((expectedDestination (driver _m)) param [1, "DoNotPlan"]) in ["DoNotPlan", "DoNotPlanFormation"]) }
};
private _went = [];
{
    _m setVehiclePosition [_at, [], 0, "NONE"];
    _m setVelocity [0, 0, 0];
    sleep 1;
    private _now = getPosATL _m;
    _m setVariable ["AIC_jam", [_now, time - 60, _x, _now]];
    [_c] call AIC_fnc_freeVehicles;
    _went pushBack [round (_m distance2D _now), _m call _onBridge];
} forEach [2, 5, 6, 7];
[_id, (_went findIf { _x params ["_far", "_under"]; _far < 8 || { _under } }) < 0, format ["beside a bridge it is set on ground or road away from it ([m, at the bridge]: %1)", _went]] call AIC_T_check;
private _rec = _gd getOrDefault [hashValue _g, createHashMap];
private _now = getPosATL _m;
_m setVariable ["AIC_jam", [_now, time - 60, 3, _now]];
_rec set ["lastEngaged", time];
[_c] call AIC_fnc_freeVehicles;
private _kept = (_m getVariable ["AIC_jam", [[], 0, -1, []]]) select 2;
_m setVehiclePosition [_now getPos [120, 90], [], 0, "NONE"];
[_c] call AIC_fnc_freeVehicles;
[_id, _kept == 3 && { isNil { _m getVariable "AIC_jam" } }, format ["a contact does not make it start with the first step again (step %1), another place does", _kept]] call AIC_T_check;
{ deleteVehicle _x } forEach (crew _m);
deleteVehicle _m;
