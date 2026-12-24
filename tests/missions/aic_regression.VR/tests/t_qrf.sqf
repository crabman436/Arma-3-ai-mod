// who is the quick-reaction force of a base, and how long (AIC_fnc_garrisonQrf, settings "useQRF",
// "qrfMinVehicleGroups", "qrfKeepTime"). A village that asks for help: t_alarm_help
private _id = "QRF";
private _c = [west, [["manageDynSim", false], ["useTransport", false], ["useMorale", false], ["qrfMinVehicleGroups", 2], ["qrfKeepTime", 600]]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [0, 0] call AIC_T_at;
private _base = [_c, _pos, "QrfBase", 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_base set ["owner", west];
_base set ["isBase", true];
private _bid = _base get "id";
private _crews = [["B_MRAP_01_hmg_F", 60], ["B_APC_Wheeled_01_cannon_F", 120]] apply { ([_x select 0, _pos getPos [_x select 1, 90]] call AIC_T_veh) select 1 };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _recs = _crews apply { _gd getOrDefault [hashValue _x, createHashMap] };
[_id, (_recs findIf { !((_x getOrDefault ["type", ""]) in ["MOTOR", "MECH"]) }) < 0 && { ((_recs select 1) getOrDefault ["power", 0]) > ((_recs select 0) getOrDefault ["power", 0]) },
    format ["setup: an armed car and a stronger APC (%1)", _recs apply { [_x getOrDefault ["type", ""], _x getOrDefault ["power", 0]] }]] call AIC_T_check;
{ _x set ["home", _bid]; _x set ["task", "IDLE"] } forEach _recs;
// [how many of the two are there, setting "useQRF"] -> who has the job (0 car, 1 APC)
private _fnc_who = {
    params ["_which", ["_on", true]];
    private _entries = _which apply { [_crews select _x, _recs select _x] };
    [_c, _entries, [_base], createHashMapFromArray [[_bid, _base]], west, _on, false, ["IDLE", "DEFEND", "PATROL"]] call AIC_fnc_garrisonQrf;
    private _who = [];
    { if ((_x getOrDefault ["role", ""]) isEqualTo "QRF") then { _who pushBack _forEachIndex } } forEach _recs;
    _who
};
private _w = [[1]] call _fnc_who;
[_id, _w isEqualTo [], format ["a lone APC is none: two are asked for (%1)", _w]] call AIC_T_check;
_set set ["qrfMinVehicleGroups", 1];
_w = [[1]] call _fnc_who;
[_id, _w isEqualTo [1], format ["with one asked for it is (%1)", _w]] call AIC_T_check;
_set set ["qrfMinVehicleGroups", 2];
_w = [[0, 1], false] call _fnc_who;
[_id, _w isEqualTo [] && { !("qrfBase" in (_recs select 1)) }, format ["switched off it loses the job (%1)", _w]] call AIC_T_check;
_w = [[0, 1]] call _fnc_who;
[_id, _w isEqualTo [1] && { ((_recs select 1) getOrDefault ["qrfBase", ""]) isEqualTo _bid }, format ["of two the stronger one gets it (%1)", _w]] call AIC_T_check;
_w = [[1]] call _fnc_who;
[_id, _w isEqualTo [1], format ["the car has left, the APC was chosen just now: it keeps the job (%1)", _w]] call AIC_T_check;
(_recs select 1) set ["qrfSince", time - 610];
_w = [[1]] call _fnc_who;
[_id, _w isEqualTo [], format ["ten minutes later it is one of the base's again (%1)", _w]] call AIC_T_check;
[[0, 1]] call _fnc_who;
(_recs select 1) set ["task", "ATTACK"];
_w = [[0, 1]] call _fnc_who;
[_id, !(1 in _w), format ["sent into an attack it is none any more (%1)", _w]] call AIC_T_check;

// --- tanks count for the number, but are never the force (2, 3 and 4 are tanks) ---------------------
(_recs select 1) set ["task", "IDLE"];
private _tanks = [60, 100, 140] apply { (["B_MBT_01_cannon_F", _pos getPos [_x, 270]] call AIC_T_veh) select 1 };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_crews append _tanks;
_recs append (_tanks apply { _gd getOrDefault [hashValue _x, createHashMap] });
{ _x set ["home", _bid]; _x set ["task", "IDLE"] } forEach _recs;
private _apcPower = (_recs select 1) getOrDefault ["power", 0];
[_id, ((_recs select [2, 3]) findIf { (_x getOrDefault ["type", ""]) isNotEqualTo "ARMOR" || { (_x getOrDefault ["power", 0]) <= _apcPower } || { (_x getOrDefault ["strength", 0]) < 0.7 } }) < 0
    && { ((_recs select 1) getOrDefault ["type", ""]) isEqualTo "MECH" } && { (_recs findIf { "role" in _x }) < 0 },
    format ["setup: the APC and three tanks, each stronger than it, nobody has the job (%1)", _recs apply { [_x getOrDefault ["type", ""], _x getOrDefault ["power", 0], _x getOrDefault ["role", ""]] }]] call AIC_T_check;
_w = [[2, 3, 4]] call _fnc_who;
[_id, _w isEqualTo [], format ["three tanks alone: none (%1)", _w]] call AIC_T_check;
_w = [[1]] call _fnc_who;
[_id, _w isEqualTo [], format ["the APC alone: none, as without tanks (%1)", _w]] call AIC_T_check;
_w = [[1, 2, 3]] call _fnc_who;
[_id, _w isEqualTo [1], format ["two tanks and the APC: it is the APC (%1)", _w]] call AIC_T_check;
(_recs select 1) set ["qrfSince", time - 610];
_w = [[1, 2]] call _fnc_who;
[_id, _w isEqualTo [1], format ["ten minutes later it still is, one tank is left there (%1)", _w]] call AIC_T_check;
_w = [[1]] call _fnc_who;
[_id, _w isEqualTo [], format ["the last tank has left too: none (%1)", _w]] call AIC_T_check;
