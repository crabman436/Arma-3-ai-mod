// F34: two hulls that are put into each other are thrown apart by the engine and the crews die at once, at no damage to the vehicle.
// So nothing AIC puts down may stand in a vehicle (AIC_fnc_hullRoom): a fuel container of a base that is dug in
// (AIC_fnc_fortifyCycle), a truck put straight into its parking place (AIC_fnc_monitorVehiclePosts), a stack of a
// depot (AIC_fnc_depotCycle). Each waits until there is room, and is put down then
#include "\z\aic\addons\main\script_component.hpp"

private _id = "BODIES";
private _hemtt = "B_Truck_01_transport_F";
private _fuel = AIC_FORT_FUEL select 0;
private _c = [west, [
    ["fortifyObjectives", true], ["fortifyMaxObjects", 50], ["garrisonManStatics", false], ["readyFromStart", false], ["useTransport", false],
    ["useAir", false], ["useHeadlessClients", false], ["jevEnabled", false], ["cacheDistance", 0], ["supplyDepots", true], ["limitedSupplies", true]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
// a truck with a man at the wheel and three in the back, who stay where they are
private _fnc_truck = {
    params ["_p", ["_dir", 0]];
    private _v = createVehicle [_hemtt, _p, [], 0, "CAN_COLLIDE"];
    _v setDir _dir;
    _v setPosATL [_p select 0, _p select 1, 0.1];
    private _g = [west, _p getPos [30, 90], 4] call AIC_T_squad;
    { if (_forEachIndex == 0) then { _x moveInDriver _v } else { _x moveInCargo _v }; _x disableAI "MOVE" } forEach (units _g);
    _g setVariable ["AIC_T_men", units _g];
    [_v, _g]
};
// (the men themselves, not who is in the squad: a commander gives passengers a squad of their own)
private _fnc_all = { _this getVariable ["AIC_T_men", []] };
private _fnc_men = { { alive _x } count (_this call _fnc_all) };
// (from where its wheels stood: `distance` from a vehicle to a place is measured from its middle, 2 m up)
private _fnc_moved = { params ["_v", "_from"]; (getPosATL _v) distance _from };
private _fnc_box = { (boundingBoxReal [_this, "Geometry"]) params ["_lo", "_hi"]; [_lo select 0, _hi select 0, _lo select 1, _hi select 1] };

// --- how much room is enough --------------------------------------------------------------------------
private _far = [0, 4000] call AIC_T_at;
([_far] call _fnc_truck) params ["_stands", "_standsMen"];
([_far getPos [100, 90]] call _fnc_truck) params ["_other", "_otherMen"];
private _tank = createVehicle [_fuel, _far getPos [200, 90], [], 0, "CAN_COLLIDE"];
sleep 2;
private _nose = (_other call _fnc_box) select 3;
private _long = _tank call _fnc_box;
diag_log text format ["AIC_TEST|BODIES|INFO|left, right, back, front of a truck %1, of a fuel container %2", (_other call _fnc_box) apply { _x toFixed 1 }, _long apply { _x toFixed 1 }];
private _asks = [
    ["nose to tail, middles 8 m apart", _other, 8, 0, 0, false], ["9.5 m", _other, 9.5, 0, 0, false], ["12 m", _other, 12, 0, 0, true],
    ["side by side 2.5 m", _other, 2.5, 90, 0, false], ["4 m", _other, 4, 90, 0, true], ["across, 5 m beside it", _other, 5, 90, 90, false], ["8 m", _other, 8, 90, 90, true],
    ["a crate 5 m in front", [1, 1], 5, 0, 0, false], ["7 m", [1, 1], 7, 0, 0, true]
];
private _said = _asks apply { _x params ["", "_what", "_m", "_to", "_dir"]; [_what, (getPosATL _stands) getPos [_m, _to], _dir] call AIC_fnc_hullRoom };
[_id, _said isEqualTo (_asks apply { _x select 5 }), format ["room beside a truck, %1: %2", _asks apply { _x select 0 }, _said]] call AIC_T_check;
private _gun = createVehicle ["B_HMG_01_high_F", (getPosATL _other) getPos [4, 0], [], 0, "CAN_COLLIDE"];
private _atGun = [_other, getPosATL _other, 0] call AIC_fnc_hullRoom;
private _atTank = [_other, (getPosATL _tank) getPos [6, 0], 0] call AIC_fnc_hullRoom;
_stands setDamage 1;
sleep 0.5;
[_id, _atGun && { !_atTank } && { !([_other, (getPosATL _stands) getPos [8, 0], 0] call AIC_fnc_hullRoom) }, "a tripod gun does not count, a container and a wreck do"] call AIC_T_check;
{ deleteVehicle _x } forEach ((_standsMen call _fnc_all) + (_otherMen call _fnc_all) + [_stands, _other, _tank, _gun]);

// --- a base is dug in: the fuel container's place is 2.2 m before a truck's nose, its long side towards it; the
// repair container's is 10 m from the truck's middle, as near as the plan puts one to a parking place -------------
private _at = [2000, 3000] call AIC_T_at;
([_at] call _fnc_truck) params ["_truck", "_men"];
private _lies = [90, 0] select ((_long select 3) - (_long select 2) > (_long select 1) - (_long select 0));
private _spot = _at getPos [_nose + 2.2, 0];
_spot set [2, 0];
private _spot2 = _at getPos [10, 180];
_spot2 set [2, 0];
private _base = [_c, _at, "BodiesBase", 200, 1, "MARKER", false, 0] call AIC_fnc_addObjective;
{ _base set _x } forEach [
    ["owner", west], ["fortHeldSince", time - 1000],
    ["fort", createHashMapFromArray [["side", west], ["items", [["SERVICE", _fuel, _spot, _lies, "FUEL"], ["SERVICE", AIC_FORT_REPAIR select 0, _spot2, _lies, "REPAIR"]]], ["next", 0], ["objects", []], ["service", _spot], ["kind", "BASE"], ["done", false]]]
];
_c set ["objectives", [_base]];
private _guard = [west, _at getPos [60, 180], 2] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_dig = { _c set ["fortifyTime", -1e6]; [_c] call AIC_fnc_fortifyCycle; { !isNull _x && { alive _x } } count ((_base get "fort") get "objects") };
private _was = getPosATL _truck;
private _made = call _fnc_dig;
private _repair = (nearestObjects [_spot2, [AIC_FORT_REPAIR select 0], 3]) isNotEqualTo [];
sleep 3;
[_id, _made == 1 && { _repair } && { (_men call _fnc_men) == 4 } && { alive _truck } && { ([_truck, _was] call _fnc_moved) < 1 },
    format ["a truck stands with its nose 2.2 m from where the fuel container is to go, the repair container's place is 10 m from its middle: %1 made (repair: %2), %3 of 4 men alive, the truck %4 m off", _made, _repair, _men call _fnc_men, ([_truck, _was] call _fnc_moved) toFixed 1]] call AIC_T_check;
{ deleteVehicle _x } forEach ((_men call _fnc_all) + [_truck]);
sleep 0.5;
[_id, (call _fnc_dig) == 2, "the fuel container is there once the truck has left"] call AIC_T_check;
_c set ["objectives", []];

// --- a truck in the park is put straight, another one stands 8 m before its place ---------------------------
_at = [-2000, 3000] call AIC_T_at;
([_at getPos [20, 200], 30] call _fnc_truck) params ["_parks", "_parksMen"];
([_at getPos [8, 0]] call _fnc_truck) params ["_ahead", "_aheadMen"];
sleep 1;
private _rec = [_parksMen] call AIC_fnc_newGroupRecord;
_gd set [hashValue _parksMen, _rec];
{ _rec set _x } forEach [["inPark", true], ["task", "DEFEND"], ["taskPos", _at], ["garrisonDone", true], ["garrisonToken", _parksMen getVariable ["AIC_orderToken", 0]]];
_parks setVariable ["AIC_vehPost", [_at, 0]];
_was = getPosATL _ahead;
[_c, _parksMen, _rec] call AIC_fnc_monitorVehiclePosts;
sleep 3;
[_id, (_parksMen call _fnc_men) == 4 && { (_aheadMen call _fnc_men) == 4 } && { ([_ahead, _was] call _fnc_moved) < 1 } && { (_parks distance2D _at) > 15 },
    format ["another truck 8 m before its place: it stays %1 m off for now, %2 and %3 of 4 men alive, the other one moved %4 m", round (_parks distance2D _at), _parksMen call _fnc_men, _aheadMen call _fnc_men, ([_ahead, _was] call _fnc_moved) toFixed 1]] call AIC_T_check;
{ deleteVehicle _x } forEach ((_aheadMen call _fnc_all) + [_ahead]);
sleep 0.5;
[_c, _parksMen, _rec] call AIC_fnc_monitorVehiclePosts;
sleep 1;
[_id, (_parks distance2D _at) < 1 && { (abs ((((getDir _parks) + 180) % 360) - 180)) < 3 } && { (_parksMen call _fnc_men) == 4 }, format ["put straight once that one is gone: %1 m from its place, bearing %2", (_parks distance2D _at) toFixed 1, round (getDir _parks)]] call AIC_T_check;
{ deleteVehicle _x } forEach ((_parksMen call _fnc_all) + [_parks]);

// --- a stack of a depot, 5 m before a truck's middle ------------------------------------------------------
_at = [3500, 3000] call AIC_T_at;
([_at] call _fnc_truck) params ["_waits", "_waitsMen"];
private _depotBase = [_c, _at, "BodiesDepot", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _depotBase set _x } forEach [["owner", west], ["isBase", true], ["parkPlaces", []]];
_c set ["objectives", [_depotBase]];
private _stack = _at getPos [5, 0];
_stack set [2, 0];
private _depot = [_depotBase] call AIC_fnc_depotAt;
{ _depot set _x } forEach [["spots", createHashMapFromArray [["fuel", [[_stack, 0]]]]], ["stock", createHashMapFromArray [["fuel", 100]]]];
sleep 1;
_was = getPosATL _waits;
private _fnc_stacks = { [_c] call AIC_fnc_depotCycle; { !isNull _x && { alive _x } } count (((_depot get "stacks") getOrDefault ["fuel", []])) };
private _up = call _fnc_stacks;
private _high = 0;
for "_i" from 1 to 30 do { sleep 0.1; _high = _high max ((getPosATL _waits) select 2) };
[_id, _up == 0 && { _high < 1.5 } && { ([_waits, _was] call _fnc_moved) < 1 } && { (_waitsMen call _fnc_men) == 4 }, format ["a stack that is to stand 5 m before a truck's middle: %1 made, the truck %2 m high at most, %3 m off", _up, _high toFixed 1, ([_waits, _was] call _fnc_moved) toFixed 1]] call AIC_T_check;
{ deleteVehicle _x } forEach ((_waitsMen call _fnc_all) + [_waits]);
sleep 0.5;
[_id, (call _fnc_stacks) == 1, "it is there once the truck has left"] call AIC_T_check;

{ deleteVehicle _x } forEach ((_depot get "stacks") getOrDefault ["fuel", []]);
{ deleteVehicle _x } forEach (((_base get "fort") get "objects") + (units _guard));
_c set ["objectives", []];
_c set ["enabled", false];
