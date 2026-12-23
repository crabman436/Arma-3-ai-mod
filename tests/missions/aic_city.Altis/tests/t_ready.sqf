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
    ["useHeadlessClients", false], ["useRecon", false], ["commandPost", false], ["garrisonMovesPerCycle", 0], ["useQRF", false], ["plannedWithdrawal", false]]] call AIC_fnc_createCommander;
private _t0 = time;
private _obj = [_c, _pos, _town, 200, 3, "LOCATION"] call AIC_fnc_addObjective;
private _nObj = [_c, _nPos, _near, 200, 2, "LOCATION"] call AIC_fnc_addObjective;
private _lObj = [_c, _lPos, _later, 200, 1, "LOCATION"] call AIC_fnc_addObjective;
private _theirs = [_c, _from, "Their place", 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_theirs set ["owner", east];
private _base = ((_c get "objectives") select { (_x getOrDefault ["isBase", false]) && { ((_x get "pos") distance2D _af) < 100 } }) param [0, createHashMap];
private _objId = _obj get "id";
AIC_T_readyDt = [];
private _eh = addMissionEventHandler ["EachFrame", { AIC_T_readyDt pushBack diag_deltaTime }];

// --- the place taken later ----------------------------------------------------------------------------
sleep 40;
private _late = [west, _lPos, 8] call AIC_T_squad;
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
[_id, count (_field getOrDefault ["mines", []]) == AIC_MINES, format ["%1 mines lie on the road", count (_field getOrDefault ["mines", []])]] call AIC_T_check;
[_id, !isNull _look && { ((units _look) findIf { (_x distance2D _lookSpot) > 30 }) < 0 } && { (_lookSpot distance2D _pos) > 300 },
    format ["the lookouts are at theirs (%1 m from it, %2 m from the town)", (units _look) apply { round (_x distance2D _lookSpot) }, round (_lookSpot distance2D _pos)]] call AIC_T_check;

// --- where nothing may come of itself ---------------------------------------------------------------------
[_id, (_nObj getOrDefault ["owner", sideUnknown]) isEqualTo west && { count (_nObj call _objects) == 0 } && { !("readyUntil" in _nObj) }, format ["%1 with an enemy 900 m away: nothing (%2 objects, owner %3)", _near, count (_nObj call _objects), _nObj getOrDefault ["owner", sideUnknown]]] call AIC_T_check;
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
