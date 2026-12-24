// depots (AIC_fnc_depotCycle): stacks beside the supply spots show what a base has in store; they
// come and go with it, out of sight; one that was only pushed still counts, its neighbours stand and it
// is put back when no vehicle is near; one that was carried away or blown up takes its share with it;
// a convoy makes them grow; whoever takes the base has the same store
#include "\z\aic\addons\main\script_component.hpp"

private _id = "DEPOTS";
private _set = [
    ["supplyDepots", true], ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false],
    ["useTransport", false], ["manageGarrisons", true], ["supplyPoints", false]
];
private _c = [west, _set] call AIC_T_cmd;
private _e = [east, _set] call AIC_T_cmd;
private _pos = [1400, 0] call AIC_T_at;
// (the enemy knows the same base by another middle, as with a headquarters inside a base marker)
private _bases = [[_c, 0, 200], [_e, -200, 300]] apply {
    _x params ["_cmd", "_dy", "_r"];
    private _o = [_cmd, _pos vectorAdd [0, _dy, 0], "DepotFront", _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", west];
    _o set ["isBase", true];
    _o
};
_bases params ["_front", "_theirs"];
// three supply spots (the truck, what it has, where the others stop); a car parks behind the
// ammunition truck and faces the other way, one beside the fuel truck
private _spots = [[-100, 60, "ammo"], [0, 100, "fuel"], [100, 60, "repair"]] apply {
    _x params ["_dx", "_dy", "_what"];
    private _p = _pos vectorAdd [_dx, _dy, 0];
    [_p, 0, _what, ["ammo", "fuel", "repair"] find _what, "SUPPLY", _p vectorAdd [17, 0, 0]]
};
private _cars = [
    [_pos vectorAdd [-100, 47, 0], 180, "LIGHT", 3, "ROW"], [_pos vectorAdd [-8, 100, 0], 0, "LIGHT", 1, "ROW"]
];
// (the enemy has never parked anything there)
_front set ["parkPlaces", _spots + _cars];

private _things = ["ammo", "fuel", "repair"];
private _fnc_all = { (nearestObjects [_pos, [], 300]) select { alive _x && { (_x getVariable ["AIC_depot", ""]) isNotEqualTo "" } } };
private _fnc_count = { private _all = call _fnc_all; _things apply { private _w = _x; { (_x getVariable ["AIC_depot", ""]) isEqualTo _w } count _all } };
// (and a moment for the engine: what was deleted may be found until the next frame)
private _fnc_settle = { params ["_cmd"]; for "_i" from 1 to 8 do { [_cmd] call AIC_fnc_depotCycle }; sleep 0.2 };
private _fnc_store = { params ["_n", ["_what", _things]]; { ((_front get "depot") get "stock") set [_x, _n] } forEach _what; };
private _has = 0;
private _fnc_has = { params ["_cmd", "_o", "_w"]; [_cmd, _o, _w, 0] call AIC_fnc_baseStock };

// --- nobody drives to a base for what it has not got ------------------------------------------
// (a service point as a fortified place has one, with its own name for the ammunition)
(_c get "settings") set ["supplyPoints", true];
_front set ["fort", createHashMapFromArray [["service", _pos vectorAdd [0, -60, 0]], ["serviceHas", ["fuel", "Ammo", "repair"]]]];
private _fnc_offers = { private _p = ([_c] call AIC_fnc_supplyPoints) select { (_x select 3) isEqualTo "FORT" }; if (_p isEqualTo []) then { [] } else { (_p select 0) select 1 } };
private _all3 = call _fnc_offers;
{ [_c, _front, _x, 1000] call AIC_fnc_baseStock } forEach ["fuel", "ammo"];
private _one = call _fnc_offers;
(_c get "settings") set ["limitedSupplies", false];
private _free3 = call _fnc_offers;
[_id, _all3 isEqualTo ["fuel", "ammo", "repair"] && { _one isEqualTo ["repair"] } && { _free3 isEqualTo _all3 }, format ["the service point of a base offers %1, with fuel and ammunition used up %2, without limited supplies %3", _all3, _one, _free3]] call AIC_T_check;
{ _x params ["_k", "_v"]; (_c get "settings") set [_k, _v] } forEach [["limitedSupplies", true], ["supplyPoints", false]];
_front deleteAt "fort";
_front deleteAt "stock";
([_front] call AIC_fnc_depotAt) set ["stock", createHashMap];

// --- as many as the store is worth -----------------------------------------------------------
private _first = [_c] call AIC_fnc_depotCycle;
[_c] call _fnc_settle;
private _start = call _fnc_count;
[_id, _start isEqualTo [4, 4, 4] && { _first <= AIC_DEPOT_PER_CYCLE }, format ["a store of 70 percent: %1 stacks of ammunition, fuel, spare parts (%2 in the first cycle)", _start, _first]] call AIC_T_check;
[10] call _fnc_store;
[_c] call _fnc_settle;
private _full = call _fnc_count;
sleep 3;
private _where = (call _fnc_all) apply { [getPosATL _x, typeOf _x, vectorUp _x] };
private _t = diag_tickTime;
isNil { for "_i" from 1 to 50 do { [_c] call AIC_fnc_depotCycle } };
private _ms = (diag_tickTime - _t) * 1000 / 50;
[2] call _fnc_store;
[_c] call _fnc_settle;
private _low = call _fnc_count;
[_id, _full isEqualTo [5, 5, 5] && { (_low findIf { _x < 1 || { _x > 2 } }) < 0 }, format ["a full store: %1, one of 20 percent: %2", _full, _low]] call AIC_T_check;
[_id, _ms < 1, format ["a cycle in which nothing changes takes %1 ms", _ms toFixed 2]] call AIC_T_check;
[0] call _fnc_store;
[_c] call _fnc_settle;
[_id, (call _fnc_count) isEqualTo [0, 0, 0], format ["an empty store: %1", call _fnc_count]] call AIC_T_check;

// --- where they stand --------------------------------------------------------------------------
private _bad = [];
{
    _x params ["_p", "_cls"];
    {
        _x params ["_at", "_dir"];
        private _d = _at distance2D _p;
        private _a = (_at getDir _p) - _dir;
        // (3.5 m to each side of a parked vehicle, 18 m in front of it and 6 m behind its middle stay free)
        if ((abs (_d * sin _a)) < 3.5 && { _d * cos _a > -6 } && { _d * cos _a < 18 }) then { _bad pushBack [_cls, round (_d * sin _a), round (_d * cos _a)] };
    } forEach (_spots + _cars + (_spots apply { [_x select 5, 0] }));
} forEach _where;
private _gap = 1e9;
{ private _a = _x select 0; private _i = _forEachIndex; { if (_forEachIndex > _i) then { _gap = _gap min (_a distance2D (_x select 0)) } } forEach _where } forEach _where;
[_id, count _where == 15 && { _bad isEqualTo [] } && { _gap > 2.5 }, format ["%1 in all, none where a vehicle stands or drives out (%2), %3 m between two", count _where, _bad, _gap toFixed 1]] call AIC_T_check;
[_id, (_where findIf { ((_x select 2) select 2) < 0.98 || { abs ((_x select 0) select 2) > 0.3 } }) < 0, "all upright on the ground"] call AIC_T_check;

// --- nobody sees them come -------------------------------------------------------------------------
private _watch = createGroup [civilian, true];
private _man = _watch createUnit ["C_man_1", _pos vectorAdd [0, 70, 0], [], 0, "CAN_COLLIDE"];
_man disableAI "ALL";
_man setPosATL (_pos vectorAdd [0, 70, 0]);
AIC_watchers = [_man];
sleep 0.5;
[10, ["fuel"]] call _fnc_store;
[_c] call _fnc_settle;
private _seen = (call _fnc_count) select 1;
private _due = (_front get "depot") get "due";
_due set ["fuel", time - AIC_DEPOT_WAIT - 10];
[_c] call _fnc_settle;
private _close = (call _fnc_count) select 1;
_man setPosATL (_pos vectorAdd [0, 20, 0]);
sleep 0.5;
[_c] call _fnc_settle;
private _far = (call _fnc_count) select 1;
[_id, _seen == 0 && { _close == 0 } && { _far == 5 }, format ["with somebody 25 m away none appears (%1), nor after five minutes (%2); then with him 70 m away they do (%3)", _seen, _close, _far]] call AIC_T_check;
AIC_watchers = nil;
deleteVehicle _man;

// --- pushed, and carried away ---------------------------------------------------------------------------
// (a truck that backs too far: the fuel stack behind it stands 4 m nearer to the truck's place now)
private _tanks = (call _fnc_all) select { (_x getVariable "AIC_depot") isEqualTo "fuel" };
private _truckAt = (_spots select 1) select 0;
_tanks = [_tanks, [], { _x distance2D _truckAt }, "ASCEND"] call BIS_fnc_sortBy;
private _pushed = _tanks select 0;
private _places = _tanks apply { getPosATL _x };
private _fnc_move = {
    params ["_o", "_to"];
    _o setPosATL [_to select 0, _to select 1, 0.05];
    sleep 1;
    [_c] call _fnc_settle;
    // (a burning one would take a moment to set off the next)
    sleep 5;
    [_c] call _fnc_settle;
};
private _car = createVehicle ["B_MRAP_01_F", _truckAt vectorAdd [6, -1, 0], [], 0, "CAN_COLLIDE"];
private _from = getPosATL _pushed;
[_pushed, _from getPos [4, _from getDir _truckAt]] call _fnc_move;
private _moved = _pushed distance2D _from;
private _stand = { alive _x } count _tanks;
_has = [_c, _front, "fuel"] call _fnc_has;
[_id, count _tanks == 5 && { _moved > 2.5 } && { _moved < AIC_DEPOT_AWAY } && { _stand == 5 } && { _has == 10 } && { ((call _fnc_count) select 1) == 5 }, format ["a fuel stack pushed %1 m, a car beside it: %2 of %3 stand, %4 of 10 fillings in store, %5 stacks in all", _moved toFixed 1, _stand, count _tanks, _has toFixed 1, (call _fnc_count) select 1]] call AIC_T_check;
deleteVehicle _car;
sleep 0.5;
[_c] call _fnc_settle;
sleep 1;
_tanks = (call _fnc_all) select { (_x getVariable "AIC_depot") isEqualTo "fuel" };
private _back = { private _p = _x; (_tanks findIf { (_x distance2D _p) < 1 }) >= 0 } count _places;
_has = [_c, _front, "fuel"] call _fnc_has;
[_id, count _tanks == 5 && { _back == 5 } && { _has == 10 }, format ["the car has gone: %1 stacks, %2 of 5 places taken again, %3 of 10 fillings in store", count _tanks, _back, _has toFixed 1]] call AIC_T_check;
_pushed = _tanks select 0;
[_pushed, _from getPos [60, 0]] call _fnc_move;
_stand = { alive _x } count (_tanks - [_pushed]);
_has = [_c, _front, "fuel"] call _fnc_has;
[_id, _stand == 4 && { !alive _pushed } && { abs (_has - 8) < 0.1 } && { ((call _fnc_count) select 1) == 4 }, format ["carried 60 m away it is lost and cleared away (%1): %2 of the other 4 stand, %3 fillings left", !alive _pushed, _stand, _has toFixed 1]] call AIC_T_check;
[10, ["fuel"]] call _fnc_store;
[_c] call _fnc_settle;

// --- blown up -----------------------------------------------------------------------------------------
[10, ["ammo"]] call _fnc_store;
[_c] call _fnc_settle;
private _ammo = (call _fnc_all) select { (_x getVariable "AIC_depot") isEqualTo "ammo" };
private _fuel = (call _fnc_all) select { (_x getVariable "AIC_depot") isEqualTo "fuel" };
private _stood = _ammo apply { getPosATL _x };
{
    private _charge = createVehicle ["SatchelCharge_Remote_Ammo", (getPosATL _x) vectorAdd [1, 0, 0], [], 0, "CAN_COLLIDE"];
    _charge setPosATL ((getPosATL _x) vectorAdd [1, 0, 0]);
    triggerAmmo _charge;
} forEach [_ammo select 0, _fuel select 0];
sleep 5;
// (one that is thrown far away counts as lost)
private _left = { alive _x && { (_x distance2D (_stood select (_ammo find _x))) <= AIC_DEPOT_AWAY } } count _ammo;
[_c] call AIC_fnc_depotCycle;
_has = [_c, _front, "ammo"] call _fnc_has;
[_id, count _ammo == 5 && { _left < 5 } && { abs (_has - 2 * _left) < 0.1 }, format ["a charge beside the ammunition: %1 of %2 stacks left, %3 of 10 fillings in store", _left, count _ammo, _has toFixed 1]] call AIC_T_check;
[_id, count _fuel == 5 && { !alive (_fuel select 0) } && { ([_c, _front, "fuel"] call _fnc_has) < 9 }, format ["one beside the fuel: %1 of %2 stacks left, %3 fillings", { alive _x } count _fuel, count _fuel, ([_c, _front, "fuel"] call _fnc_has) toFixed 1]] call AIC_T_check;
[_c] call _fnc_settle;
[_id, ((call _fnc_count) select 0) == _left && { ({ !isNull _x && { !alive _x } } count _ammo) == 0 }, format ["they do not come back by themselves (%1), what is left of the others is cleared away", (call _fnc_count) select 0]] call AIC_T_check;
// (those of now: one that was only pushed has been replaced)
{ if ((_x getVariable "AIC_depot") isEqualTo "ammo") then { _x setDamage 1 } } forEach (call _fnc_all);
sleep 1;
[_c] call AIC_fnc_depotCycle;
[_id, ([_c, _front, "ammo"] call _fnc_has) == 0, format ["the last one gone: %1 in store", [_c, _front, "ammo"] call _fnc_has]] call AIC_T_check;
[_c] call _fnc_settle;

// --- the enemy takes the base with nothing in it: his convoy goes there first ----------------------------
[0] call _fnc_store;
[_c] call _fnc_settle;
{ _x set ["owner", east]; } forEach _bases;
// (another base of his, nearer, has less than half of everything but the men)
private _near = [_e, [700, 300] call AIC_T_at, "DepotNear", 200, 1, "MARKER"] call AIC_fnc_addObjective;
_near set ["owner", east];
_near set ["isBase", true];
{ [_e, _near, _x, 3] call AIC_fnc_baseStock } forEach _things;
private _got = _things apply { [_e, _theirs, _x] call _fnc_has };
private _men = [[_c, _front, "men"] call _fnc_has, [_e, _theirs, "men"] call _fnc_has];
[_e] call _fnc_settle;
private _before = call _fnc_count;
[_id, _got isEqualTo [0, 0, 0] && { _before isEqualTo [0, 0, 0] } && { (_men select 1) > 10 }, format ["taken with nothing in store: he has %1 and %2 stacks; men are each side's own (%3)", _got, _before, _men]] call AIC_T_check;
private _hqPos = ([_e, AIC_BASE_ID] call AIC_fnc_getObjective) get "pos";
(["O_Truck_03_transport_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["", "_tg"];
sleep 1;
[_e] call AIC_fnc_registerGroups;
[_e] call AIC_fnc_updateGroups;
private _n = [_e] call AIC_fnc_convoyCycle;
private _to = (((_e get "groupData") getOrDefault [hashValue _tg, createHashMap]) getOrDefault ["errand", createHashMap]) getOrDefault ["to", ""];
[_id, _n == 1 && { _to isEqualTo (_theirs get "id") }, format ["his first convoy goes there ('%1'), not to the nearer base that lacks as many things", _to]] call AIC_T_check;
_t = time;
waitUntil {
    sleep 5;
    [_e] call AIC_fnc_updateGroups;
    [_e] call AIC_fnc_convoyCycle;
    [_e] call AIC_fnc_depotCycle;
    ([_e, _theirs, "ammo"] call _fnc_has) > 3 || { time - _t > 300 }
};
[_e] call _fnc_settle;
private _grown = call _fnc_count;
[_id, _grown isEqualTo [2, 2, 2], format ["it has brought %1 fillings after %2 s: %3 stacks", _things apply { ([_e, _theirs, _x] call _fnc_has) toFixed 1 }, round (time - _t), _grown]] call AIC_T_check;

// --- and we take it back ------------------------------------------------------------------------------------
[_e, _theirs, "fuel", 100] call AIC_fnc_baseStock;
[_e] call _fnc_settle;
private _his = call _fnc_all;
private _was = _things apply { [_e, _theirs, _x] call _fnc_has };
{ _x set ["owner", west]; } forEach _bases;
[_c] call _fnc_settle;
[_e] call _fnc_settle;
_got = _things apply { [_c, _front, _x] call _fnc_has };
private _now = call _fnc_all;
[_id, _got isEqualTo _was && { (_got select 1) == 0 } && { count _his == 4 } && { count _now == 4 } && { (_now - _his) isEqualTo [] }, format ["taken back: we have %1 in store (he had %2) and the same %3 stacks", _got apply { _x toFixed 1 }, _was apply { _x toFixed 1 }, count _now]] call AIC_T_check;

// (what is a main base for us, with room for four times as much, is an ordinary one for him)
private _wasMain = _c getOrDefault ["mainBase", AIC_BASE_ID];
_c set ["mainBase", _front get "id"];
private _caps = [[_c, _front], [_e, _theirs]] apply { [_x select 0, _x select 1, "fuel"] call _fnc_has; (_front get "depot") get "cap" };
_c set ["mainBase", _wasMain];
(_front get "depot") set ["T_same", true];
private _here = { ((_x get "pos") distance2D _pos) < 400 } count (AIC_ns get "depots");
[_id, "T_same" in (_theirs get "depot") && { _caps isEqualTo [AIC_STOCK_MAIN * AIC_STOCK_LOADS, AIC_STOCK_LOADS] } && { _here == 1 },
    format ["one store for both, though their middles are 200 m apart; full is %1 fillings for us, %2 for him; stores there: %3", _caps select 0, _caps select 1, _here]] call AIC_T_check;

// --- switched off, and at the end --------------------------------------------------------------------------------
// (a base nobody has asked about yet, both sides with the setting off: as it was before)
{ (_x get "settings") set ["supplyDepots", false]; } forEach [_c, _e];
private _old = [_c, _e] apply {
    private _o = [_x, [-1400, 0] call AIC_T_at, "DepotOld", 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _x get "side"];
    _o set ["isBase", true];
    _o
};
[_c, _old select 0, "fuel", 6] call AIC_fnc_baseStock;
private _two = [[_c, _old select 0, "fuel"] call _fnc_has, [_e, _old select 1, "fuel"] call _fnc_has];
[_id, abs ((_two select 0) - 1) < 0.01 && { abs ((_two select 1) - 7) < 0.01 } && { !("depot" in (_old select 0)) }, format ["with the setting off each side has a store of its own at the same base: %1", _two]] call AIC_T_check;
(_e get "settings") set ["supplyDepots", true];
(_c get "settings") set ["supplyDepots", true];
[_c] call _fnc_settle;
(_c get "settings") set ["supplyDepots", false];
[_c] call _fnc_settle;
private _off = count (call _fnc_all);
(_c get "settings") set ["supplyDepots", true];
[_c] call _fnc_settle;
private _on = count (call _fnc_all);
[west] call AIC_fnc_removeCommander;
private _one = count (call _fnc_all);
[east] call AIC_fnc_removeCommander;
sleep 0.5;
[_id, _off == 0 && { _on > 0 } && { _one == _on } && { (call _fnc_all) isEqualTo [] }, format ["switched off %1 stacks, on again %2; one commander removed %3, both %4", _off, _on, _one, count (call _fnc_all)]] call AIC_T_check;
