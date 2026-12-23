// after a saved game was loaded (AIC_fnc_afterLoad). A test server cannot save and load: the test takes the
// squads out of their records itself, as the engine is reported to do. Whether it does is not seen here
#include "\z\aic\addons\main\script_component.hpp"

private _id = "LOADED";
private _c = [west, [["autoObjectives", false], ["jevEnabled", false], ["useHeadlessClients", false], ["cacheDistance", 0], ["aggression", 0.77]]] call AIC_T_cmd;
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
[_id, (_a getVariable ["AIC_key", ""]) isEqualTo (hashValue _a) && { "Loaded" in (AIC_ns getOrDefault ["handlers", []]) }, "a squad carries its key, and the handler is there"] call AIC_T_check;

// --- nothing lost: he is left alone
private _again = [] call AIC_fnc_afterLoad;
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
_again = [] call AIC_fnc_afterLoad;
private _new = (AIC_ns get "commanders") getOrDefault [west, createHashMap];
[_id, _again isEqualTo [west] && { count _new > 0 } && { (_new get "born") isNotEqualTo (_c get "born") }, format ["records lost: he starts afresh (%1)", _again]] call AIC_T_check;
private _fnc_has = { ((_new getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _this, createHashMap]) getOrDefault ["group", grpNull] };
[_id, (_a call _fnc_has) isEqualTo _a && { (_b call _fnc_has) isEqualTo _b }, "both squads are under command again"] call AIC_T_check;
private _back = { alive _x } count (units _b);
[_id, _stored > 0 && { _alive == 6 - _stored } && { _back == 6 } && { isDamageAllowed (leader _b) }, format ["the stored men are back (%1 stored, %2 men there, now %3)", _stored, _alive, _back]] call AIC_T_check;
[_id, alive _man && { (_man getVariable ["AIC_down", -1]) < 0 }, "the wounded man is looked after"] call AIC_T_check;
private _place = [_new, _tid] call AIC_fnc_getObjective;
[_id, (_place getOrDefault ["owner", sideUnknown]) isEqualTo west && { (_place get "radius") == 210 } && { (_place get "priority") == 3 } && { (_place getOrDefault ["reconTime", -1]) == 12.5 },
    format ["the place is still ours (%1)", _place getOrDefault ["owner", "missing"]]] call AIC_T_check;
private _men = (([_new, AIC_BASE_ID] call AIC_fnc_getObjective) getOrDefault ["stock", createHashMap]) getOrDefault ["men", -1];
[_id, ((_new get "hq") distance2D _hq) < 1 && { _men == 7 } && { ([_new, "aggression"] call AIC_fnc_getSetting) == 0.77 } && { (_new getOrDefault ["wish", ""]) isEqualTo _tid },
    format ["headquarters, stock (%1), settings and wish are kept", _men]] call AIC_T_check;

// --- the thinking of the one before does not go on beside the new one
private _ghost = +_new;
_ghost set ["born", -1];
private _loop = [_ghost] spawn AIC_fnc_commanderLoop;
private _t = time;
waitUntil { sleep 0.5; scriptDone _loop || { time - _t > 20 } };
[_id, scriptDone _loop && { !scriptDone (_new getOrDefault ["loopHandle", scriptNull]) }, "a loop of an earlier commander ends, that of the new one runs"] call AIC_T_check;
if (!scriptDone _loop) then { terminate _loop; };

[west] call AIC_fnc_removeCommander;
{ deleteVehicle _x; } forEach ((units _a) + (units _b));
