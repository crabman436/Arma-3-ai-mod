// after a saved game was loaded (AIC_fnc_afterLoad). A test server cannot save and load: the test takes the
// squads out of their records itself, as the engine is reported to do. Whether it does is not seen here
#include "\z\aic\addons\main\script_component.hpp"

private _id = "LOADED";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["cacheDistance", 0], ["limitedSupplies", true], ["supplyDepots", true], ["aggression", 0.77]]] call AIC_T_cmd;
private _a = [west, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
private _b = [west, [60, 0] call AIC_T_at, 6] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _town = [_c, [900, 0] call AIC_T_at, "LoadTown", 210, 3, "MARKER"] call AIC_fnc_addObjective;
_town set ["owner", west];
_town set ["reconTime", 12.5];
private _tid = _town get "id";
private _hq = +(_c get "hq");
private _base = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
[_c, _base, "fuel", 0] call AIC_fnc_baseStock;
(_base get "stock") set ["men", 7];
_c set ["wish", _tid];
// two stacks of ammunition stand there (AIC_fnc_depotCycle)
private _slots = [40, 44] apply { [[(_hq select 0) + _x, _hq select 1, 0], 0] };
private _boxes = _slots apply {
    private _o = createVehicle [AIC_DEPOT_AMMO select 0, _x select 0, [], 0, "CAN_COLLIDE"];
    _o setPosATL (_x select 0);
    _o
};
private _depot = [_base] call AIC_fnc_depotAt;
_depot set ["spots", createHashMapFromArray [["ammo", _slots]]];
(_depot get "stacks") set ["ammo", +_boxes];
(_depot get "shown") set ["ammo", 2];
private _ammo = [_c, _base, "ammo", 0] call AIC_fnc_baseStock;
// a sandbag wall dug in there, and the main base is lost: "hq" is in the town meanwhile
private _wall = createVehicle ["Land_BagFence_Long_F", [900, 60] call AIC_T_at, [], 0, "CAN_COLLIDE"];
_wall setVariable ["AIC_fortSide", west, true];
_town set ["fort", createHashMapFromArray [
    ["side", west], ["kind", "OTHER"], ["items", [["PROP", "Land_BagFence_Long_F", getPosATL _wall, 0, ""]]], ["next", 1], ["objects", [_wall]], ["service", []], ["done", true]
]];
_base set ["owner", east];
_c set ["hq", +(_town get "pos")];
[_id, (_a getVariable ["AIC_key", ""]) isEqualTo (hashValue _a) && { "Loaded" in (AIC_ns getOrDefault ["handlers", []]) }, "a squad carries its key, and the handler is there"] call AIC_T_check;

// --- nothing lost: he is left alone
// (inside isNil, as the handler of the mod does it: nothing comes in between)
private _again = [];
isNil { _again = ([] call AIC_fnc_afterLoad) + ([true] call AIC_fnc_afterLoad); };
private _now = (AIC_ns get "commanders") getOrDefault [west, createHashMap];
[_id, _again isEqualTo [] && { (_now get "born") isEqualTo (_c get "born") }, format ["records whole: nothing happens (%1)", _again]] call AIC_T_check;

// --- one squad is stored as data, one man of the other lies wounded, and all records lose their squads
// (only a parked squad is stored; the deleted men are gone a frame later)
_b enableDynamicSimulation true;
private _stored = [_c, _b] call AIC_fnc_cacheGroup;
sleep 0.5;
private _alive = { alive _x } count (units _b);
private _man = (units _a) select 2;
_man setVariable ["AIC_down", time, true];
_man setUnconscious true;
{ _x set ["group", grpNull]; } forEach (values (_c get "groupData"));
(_town get "fort") set ["objects", [objNull]];
(_depot get "stacks") set ["ammo", [objNull, objNull]];
private _first = [];
isNil { _first = [] call AIC_fnc_afterLoad; };
private _seen = +((_depot get "stacks") get "ammo");
// (a cycle that was saved half way goes on in the second between the two steps)
[_c] call AIC_fnc_registerGroups;
isNil { _again = [true] call AIC_fnc_afterLoad; };
private _new = (AIC_ns get "commanders") getOrDefault [west, createHashMap];
// (he thinks; not during the checks)
private _thinks = !scriptDone (_new getOrDefault ["loopHandle", scriptNull]);
if (_thinks) then { terminate (_new get "loopHandle"); };
[_id, _first isEqualTo [west] && { _again isEqualTo [west] } && { count _new > 0 } && { (_new get "born") isNotEqualTo (_c get "born") }, format ["records lost: he starts afresh (%1, %2)", _first, _again]] call AIC_T_check;
private _fnc_has = { ((_new getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _this, createHashMap]) getOrDefault ["group", grpNull] };
[_id, (_a call _fnc_has) isEqualTo _a && { (_b call _fnc_has) isEqualTo _b }, "both squads are under command again"] call AIC_T_check;
private _back = { alive _x } count (units _b);
[_id, _stored > 0 && { _alive == 6 - _stored } && { _back == 6 } && { isDamageAllowed (leader _b) }, format ["the stored men are back (%1 stored, %2 men there, now %3)", _stored, _alive, _back]] call AIC_T_check;
[_id, alive _man && { ((_new getOrDefault ["wounded", []]) findIf { (_x get "unit") isEqualTo _man }) >= 0 }, "the wounded man lives, and the new one looks after him"] call AIC_T_check;
private _place = [_new, _tid] call AIC_fnc_getObjective;
[_id, (_place getOrDefault ["owner", sideUnknown]) isEqualTo west && { (_place get "radius") == 210 } && { (_place get "priority") == 3 } && { (_place getOrDefault ["reconTime", -1]) == 12.5 },
    format ["the place is still ours (%1)", _place getOrDefault ["owner", "missing"]]] call AIC_T_check;
[_id, ((_place getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]) isEqualTo [_wall], "what was dug in there is known"] call AIC_T_check;
private _nb = [_new, AIC_BASE_ID] call AIC_fnc_getObjective;
[_id, ((_nb getOrDefault ["pos", [0, 0, 0]]) distance2D _hq) < 1 && { (_nb get "owner") isEqualTo east } && { ((_new get "hq") distance2D (_town get "pos")) < 1 } && { (_place get "owner") isEqualTo west },
    format ["the main base is where it was, and still lost (%1)", _nb getOrDefault ["owner", "missing"]]] call AIC_T_check;
private _there = [_nb] call AIC_fnc_depotAt;
[_id, _seen isEqualTo _boxes && { (((_there get "stacks") getOrDefault ["ammo", []]) select { alive _x }) isEqualTo _boxes }, format ["the stacks of the store are found again and still stand there (%1)", _seen]] call AIC_T_check;
// (his first look after the store, as if the base were ours: a stack that is not found counts as blown up)
_nb set ["owner", west];
[_new] call AIC_fnc_depotCycle;
_nb set ["owner", east];
private _left = [_new, _nb, "ammo", 0] call AIC_fnc_baseStock;
[_id, _ammo > 0 && { _left == _ammo }, format ["nothing of it is written off (%1 before, %2 now)", _ammo, _left]] call AIC_T_check;
private _men = (([_new, AIC_BASE_ID] call AIC_fnc_getObjective) getOrDefault ["stock", createHashMap]) getOrDefault ["men", -1];
[_id, _men == 7 && { ([_new, "aggression"] call AIC_fnc_getSetting) == 0.77 } && { (_new getOrDefault ["wish", ""]) isEqualTo _tid },
    format ["stock (%1), settings and wish are kept", _men]] call AIC_T_check;

// --- the thinking of the one before does not go on beside the new one
private _ghost = +_new;
_ghost set ["born", -1];
private _loop = [_ghost] spawn AIC_fnc_commanderLoop;
private _t = time;
waitUntil { sleep 0.5; scriptDone _loop || { time - _t > 20 } };
[_id, scriptDone _loop && { _thinks }, "a loop of an earlier commander ends, that of the new one runs"] call AIC_T_check;
if (!scriptDone _loop) then { terminate _loop; };

[west] call AIC_fnc_removeCommander;
{ deleteVehicle _x; } forEach ([_wall] + _boxes + (units _a) + (units _b));
