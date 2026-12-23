// what a side holds when its commander starts (setting "readyFromStart", AIC_fnc_readyStart):
// a base and a town are dug in, mined and watched within two minutes, with the commander's own
// loop; a village with an enemy 900 m away gets nothing, one taken later is dug in as always
#include "\z\aic\addons\main\script_component.hpp"

private _id = "READY";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
_af set [2, 0];

// --- who could see it -------------------------------------------------------------------------------
private _flat = _af;
private _guard = [west, _flat, 1] call AIC_T_squad;
private _man = leader _guard;
_man setPosATL _flat;
_man disableAI "MOVE";
sleep 2;
private _eye = eyePos _man;
private _openDir = [];
for "_d" from 180 to 345 step 15 do {
    if (!lineIntersects [_eye, ATLToASL ((_flat getPos [120, _d]) vectorAdd [0, 0, 0.5]), _man]
        && { !terrainIntersectASL [_eye, ATLToASL ((_flat getPos [120, _d]) vectorAdd [0, 0, 0.5])] }) exitWith { _openDir pushBack _d };
};
if (_openDir isEqualTo []) exitWith { [_id, "no open ground at the airfield"] call AIC_T_skip };
private _open = _flat getPos [120, _openDir select 0];
private _wall = createVehicle ["Land_CncWall4_F", _flat getPos [4, 90], [], 0, "CAN_COLLIDE"];
_wall setDir 90;
sleep 1;
private _behind = _flat getPos [120, 90];
{ diag_log text format ["AIC_TEST|READY|INFO|%1: sight %2", _x select 0, [_man, "VIEW"] checkVisibility [eyePos _man, ATLToASL ((_x select 1) vectorAdd [0, 0, 1])]] } forEach [["open", _open], ["behind a wall", _behind]];
[_id, !([[_open], 1, [_man]] call AIC_fnc_unseen), "a man 120 m away in the open would see it"] call AIC_T_check;
[_id, [[_behind], 1, [_man]] call AIC_fnc_unseen, "not behind a wall"] call AIC_T_check;
[_id, !([[_flat getPos [10, 90]], 1, [_man]] call AIC_fnc_unseen), "but close to him nothing appears there either"] call AIC_T_check;
[_id, [[_flat getPos [AIC_READY_SEEN + 100, 0]], 1, [_man]] call AIC_fnc_unseen && { [[_open], 1] call AIC_fnc_unseen }, "far away, and with no player at all, it does"] call AIC_T_check;
{ deleteVehicle _x } forEach [_man, _wall];

// --- how the objects are shared out: two bases, eighteen towns 1 to 18 km from the enemy ------------------
private _fake = createHashMapFromArray [["side", west], ["settings", createHashMapFromArray [["fortifyMaxObjects", 400]]], ["groupData", createHashMap]];
private _mine = [];
for "_i" from 0 to 19 do {
    _mine pushBack (createHashMapFromArray [["id", str _i], ["owner", west], ["isBase", _i > 17], ["radius", 1], ["priority", 1 + (_i % 3)], ["pos", [-20000 - 1000 * _i, -20000, 0]]]);
};
_fake set ["objectives", _mine + [createHashMapFromArray [["owner", east], ["pos", [-19000, -20000, 0]]]]];
private _given = [_fake, _mine] call AIC_fnc_fortShares;
private _parts = _mine apply { (_x get "fortShare") select 1 };
[_id, _given <= 300 && { _given >= 280 } && { (_parts select [18, 2]) isEqualTo [50, 50] } && { (_parts select 0) == 28 } && { (selectMin _parts) >= 4 }
    && { ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17] findIf { (_parts select _x) > (_parts select (_x - 1)) }) < 0 },
    format ["%1 of 400 objects for 20 places, the bases first, then by the way to the enemy: %2", _given, _parts]] call AIC_T_check;

// --- mines wait for vehicles of ours that are still to come along ------------------------------------------
private _car = (["B_MRAP_01_F", _flat getPos [30, 90]] call AIC_T_veh) select 0;
private _carRec = createHashMapFromArray [["group", group driver _car], ["taskPos", _flat getPos [900, _openDir select 0]]];
_fake set ["groupData", createHashMapFromArray [["car", _carRec]]];
private _on = _flat getPos [500, _openDir select 0];
_on set [2, 0];
[_id, [_fake, _on] call AIC_fnc_oursComing && { !([_fake, _flat getPos [500, (_openDir select 0) + 180]] call AIC_fnc_oursComing) }
    && { !([_fake, _on getPos [600, (_openDir select 0) + 90]] call AIC_fnc_oursComing) } && { !([_fake, _flat getPos [1300, _openDir select 0]] call AIC_fnc_oursComing) },
    "a car on its way comes along there, but not behind it, beside its way or beyond its goal"] call AIC_T_check;
[_fake, "x", _on, 0, objNull, true] call AIC_fnc_layMines;
private _fnc_lie = { { !isNull (_x select 1) } count (((_fake get "minefields") select 0) get "mines") };
sleep 5;
private _before = call _fnc_lie;
_carRec set ["taskPos", getPosATL _car];
sleep 4;
private _after = call _fnc_lie;
[_id, _before == 0 && { _after == AIC_MINES }, format ["with the car still to come %1 mines on its way, %2 when it stays", _before, _after]] call AIC_T_check;
_fake set ["enabled", false];
{ deleteVehicle (_x select 1) } forEach (((_fake get "minefields") select 0) get "mines");
{ deleteVehicle _x } forEach (crew _car);
deleteVehicle _car;

// --- the places --------------------------------------------------------------------------------------
private _towns = [];
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    if ((_p distance2D _af) > 2000 && { (_towns findIf { ((_x select 1) distance2D _p) < 2000 }) < 0 }) then { _towns pushBack [text _x, _p] };
} forEach (nearestLocations [_af, ["NameVillage", "NameCity"], 9000]);
// the town: with a road the enemy would come by
private _from = [];
private _t = _towns findIf {
    private _p = _x select 1;
    _from = _p getPos [3500, _af getDir _p];
    !surfaceIsWater _from && { ([_p, 200, _from] call AIC_fnc_wayIn) isNotEqualTo [] }
};
if (_t < 0 || { count _towns < 3 }) exitWith { [_id, "not enough towns near the airfield"] call AIC_T_skip };
(_towns deleteAt _t) params ["_town", "_pos"];
// (the other two away from the enemy's place)
_towns = _towns select { ((_x select 1) distance2D _from) > 2500 };
if (count _towns < 2) exitWith { [_id, "not enough towns away from the enemy's place"] call AIC_T_skip };
(_towns select 0) params ["_near", "_nPos"];
(_towns select 1) params ["_later", "_lPos"];

private _m = createMarker ["aic_base_west", _af];
_m setMarkerShape "ELLIPSE";
_m setMarkerSize [300, 300];
_m setMarkerText "Airbase";
{ [west, _af getPos [60, _x], 8] call AIC_T_squad } forEach [0, 180];
private _squads = [0, 1, 2] apply { [west, _pos getPos [20 + 20 * _x, 120 * _x], [10, 9, 8] select _x] call AIC_T_squad };
private _eng = (units (_squads select 0)) select 4;
{ { _x setUnitTrait ["engineer", _x isEqualTo _eng]; _x setUnitTrait ["explosiveSpecialist", false] } forEach units _x } forEach _squads;
[west, _nPos, 8] call AIC_T_squad;
// (they stand still and nobody shoots: only the place is asked about)
private _foeDir = [_nPos, [900], _pos getDir _nPos] call AIC_T_dryDir;
private _foe = [east, _nPos getPos [900, _foeDir max 0], 6] call AIC_T_squad;
{ _x disableAI "ALL"; _x allowDamage false } forEach units _foe;
_foe setCombatMode "BLUE";
sleep 3;

private _c = [west, createHashMapFromArray [["autoObjectives", false], ["jevEnabled", false], ["aggression", 0], ["loopInterval", 30], ["useTransport", false], ["dynamicSquads", true],
    ["useHeadlessClients", false], ["useRecon", false], ["lookouts", true], ["commandPost", false], ["garrisonMovesPerCycle", 0], ["useQRF", false], ["plannedWithdrawal", false]]] call AIC_fnc_createCommander;
private _t0 = time;
private _obj = [_c, _pos, _town, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
private _nObj = [_c, _nPos, _near, 200, 2, "LOCATION"] call AIC_fnc_addObjective;
// (more important than the village: that is dug in by then too, and the six objects a time go to one place first)
private _lObj = [_c, _lPos, _later, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
private _theirs = [_c, _from, "Their place", 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_theirs set ["owner", east];
private _base = ((_c get "objectives") select { (_x getOrDefault ["isBase", false]) && { ((_x get "pos") distance2D _af) < 100 } }) param [0, createHashMap];
private _objId = _obj get "id";
AIC_T_readyDt = [];
private _eh = addMissionEventHandler ["EachFrame", { AIC_T_readyDt pushBack diag_deltaTime }];

// --- a truck stands where the town's last gun is to go: it waits for that ---------------------------------
waitUntil { sleep 0.01; "fort" in _obj || { time - _t0 > 30 } };
private _spots = (((_obj getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]) select { (_x select 0) isEqualTo "STATIC" }) apply { _x select 2 };
private _gunPos = _spots param [(count _spots) - 1, _pos];
private _truck = createVehicle ["B_Truck_01_transport_F", _gunPos, [], 0, "CAN_COLLIDE"];
sleep 38;
(boundingBoxReal [_truck, "Geometry"]) params ["_lo", "_hi"];
private _in = (nearestObjects [_gunPos, [], 9]) select {
    (_truck worldToModel (ASLToAGL getPosASL _x)) params ["_px", "_py"];
    (_x getVariable ["AIC_fortSide", sideUnknown]) isEqualTo west && { _px > (_lo select 0) } && { _px < (_hi select 0) } && { _py > (_lo select 1) } && { _py < (_hi select 1) }
};
[_id, _spots isNotEqualTo [] && { _in isEqualTo [] } && { alive _truck } && { (damage _truck) < 0.05 }, format ["nothing is put into a truck that stands where a gun is to go (%1, damage %2)", _in apply { typeOf _x }, damage _truck]] call AIC_T_check;
deleteVehicle _truck;

// --- the place taken later ----------------------------------------------------------------------------
private _late = [west, _lPos, 8] call AIC_T_squad;
// (the village with the enemy near it: asked before the usual digging in may begin, AIC_FORT_HOLD after it was taken)
waitUntil { sleep 1; time - _t0 > AIC_FORT_HOLD - 5 };
private _nHeld = time - (_nObj getOrDefault ["fortHeldSince", -1e6]);
private _nCount = count (((_nObj getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]) select { !isNull _x });
private _nReady = "readyUntil" in _nObj;
waitUntil { sleep 1; time - _t0 > 122 };
private _dt = AIC_T_readyDt;
AIC_T_readyDt = [];
private _fnc_worst = { params ["_l"]; private _s = +_l; _s sort false; (_s select [0, 5]) apply { round (1000 * _x) } };
private _fnc_mean = { params ["_l"]; private _sum = 0; { _sum = _sum + _x } forEach _l; (1000 * _sum / ((count _l) max 1)) toFixed 1 };
private _stats = _c getOrDefault ["readyStats", [0, 0, 0, 0]];
private _objects = { ((_this getOrDefault ["fort", createHashMap]) getOrDefault ["objects", []]) select { !isNull _x } };
private _left = { private _f = _this getOrDefault ["fort", createHashMap]; ((_f getOrDefault ["items", []]) select [_f getOrDefault ["next", 0]]) select { (_x select 2) isNotEqualTo "PARK" } };
{
    _x params ["_what", "_o", "_least"];
    private _n = count (_o call _objects);
    private _guns = (_o call _objects) select { _x isKindOf "StaticWeapon" };
    [_id, _n >= _least && { (_o call _left) isEqualTo [] }, format ["%1 is dug in after two minutes: %2 objects, %3 still to come", _what, _n, count (_o call _left)]] call AIC_T_check;
    private _men = { alive gunner _x } count _guns;
    [_id, _men >= 2, format ["%1: %2 of %3 guns are manned", _what, _men, count _guns]] call AIC_T_check;
} forEach [["the base", _base, 20], ["the town", _obj, 12]];
private _parks = _base getOrDefault ["parkPlaces", []];
private _onPark = (((_base getOrDefault ["fort", createHashMap]) getOrDefault ["items", []]) select {
    private _p = _x select 2;
    _p isEqualType [] && { (_parks findIf { ((_x select 0) distance2D _p) < 6 }) >= 0 }
}) apply { _x select 1 };
[_id, _parks isNotEqualTo [] && { _onPark isEqualTo [] }, format ["nothing stands on the base's %1 parking places (%2)", count _parks, _onPark]] call AIC_T_check;
[_id, (_stats select 0) >= 32 && { (_stats select 0) <= 2 * (count (_base call _objects) + count (_obj call _objects)) }, format ["%1 objects, %2 ms a step of %3, %4 ms at most (%5 steps measured)", _stats select 0,
    ((_stats select 2) / ((_stats select 1) max 1)) toFixed 2, AIC_READY_STEP, (_stats select 3) toFixed 1, _stats select 1]] call AIC_T_check;

// --- mines, ambush team, lookouts -----------------------------------------------------------------------
private _entry = (_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_objId, createHashMap];
private _team = _entry getOrDefault ["group", grpNull];
private _spot = _entry getOrDefault ["spot", [0, 0, 0]];
private _field = ((_c getOrDefault ["minefields", []]) select { (_x get "objective") isEqualTo _objId }) param [0, createHashMap];
private _outs = _c getOrDefault ["lookouts", createHashMap];
private _look = _outs getOrDefault [_objId, grpNull];
private _lookSpot = ((_c get "groupData") getOrDefault [hashValue _look, createHashMap]) getOrDefault ["taskPos", [0, 0, 0]];
[_id, !isNull _team && { (_entry getOrDefault ["state", ""]) isEqualTo "WAIT" } && { ((units _team) findIf { (_x distance2D _spot) > 30 }) < 0 },
    format ["the ambush team lies at its spot (%1, %2 m from it)", _entry getOrDefault ["state", "none"], (units _team) apply { round (_x distance2D _spot) }]] call AIC_T_check;
private _lie = { !isNull (_x select 1) } count (_field getOrDefault ["mines", []]);
[_id, _lie == AIC_MINES, format ["%1 mines lie on the road", _lie]] call AIC_T_check;
[_id, !isNull _look && { ((units _look) findIf { (_x distance2D _lookSpot) > 30 }) < 0 } && { (_lookSpot distance2D _pos) > 300 },
    format ["the lookouts are at theirs (%1 m from it, %2 m from the town)", (units _look) apply { round (_x distance2D _lookSpot) }, round (_lookSpot distance2D _pos)]] call AIC_T_check;

// --- where nothing may come of itself ---------------------------------------------------------------------
[_id, (_nObj getOrDefault ["owner", sideUnknown]) isEqualTo west && { _nHeld > 60 } && { _nHeld < AIC_FORT_HOLD } && { _nCount == 0 } && { !_nReady },
    format ["%1 with an enemy 900 m away: nothing of itself (%2 objects %3 s after it was taken, owner %4)", _near, _nCount, round _nHeld, _nObj getOrDefault ["owner", sideUnknown]]] call AIC_T_check;
private _taken = _lObj getOrDefault ["fortHeldSince", -1];
[_id, _taken - _t0 > 30 && { count (_lObj call _objects) == 0 } && { !("readyUntil" in _lObj) }, format ["%1, taken after %2 s: nothing yet (%3 objects)", _later, round (_taken - _t0), count (_lObj call _objects)]] call AIC_T_check;
private _tEnd = _taken + AIC_FORT_HOLD + 100;
if (_taken < 0) then { _tEnd = time };
waitUntil { sleep 2; time > _tEnd };
private _n = count (_lObj call _objects);
[_id, _n > 0 && { _n <= 3 * AIC_FORT_PER_CYCLE }, format ["then it is dug in as always: %1 objects 100 s after its two minutes", _n]] call AIC_T_check;
removeMissionEventHandler ["EachFrame", _eh];
diag_log text format ["AIC_TEST|READY|INFO|frames of the first two minutes: %1 ms on average, longest %2; after them %3 ms, longest %4", [_dt] call _fnc_mean, [_dt] call _fnc_worst, [AIC_T_readyDt] call _fnc_mean, [AIC_T_readyDt] call _fnc_worst];
AIC_T_readyDt = nil;
