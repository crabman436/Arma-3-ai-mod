// F14: one HE mission a cycle is fired by one battery, not by every battery in
// range. F15: the vehicle alongside and the dismounts behind a vehicle on
// overwatch do not mask its suppressive fire; a friendly in front of it does.
private _id = "F14";
private _east = [east, [0, 0] call AIC_T_at, 4] call AIC_T_squad;
{ _x disableAI "PATH"; } forEach units _east;
private _mortars = [];
private _mGroups = [];
for "_i" from 0 to 2 do {
    (["B_Mortar_01_F", [_i * 60, -1200] call AIC_T_at] call AIC_T_veh) params ["_v", "_g"];
    _mortars pushBack _v;
    _mGroups pushBack _g;
};
private _c = [west, [["useArtillery", true], ["useAir", false], ["useSmoke", false], ["useIllumination", false], ["artyCooldown", 60], ["orderDelay", 0]]] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
private _gd = _c get "groupData";
private _types = _mGroups apply { (_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["type", ""] };
[_id, _types isEqualTo ["ARTY", "ARTY", "ARTY"], format ["setup: three batteries (%1)", _types]] call AIC_T_check;
private _tPos = [0, 0] call AIC_T_at;
_c set ["threats", [createHashMapFromArray [
    ["pos", _tPos], ["power", 8], ["count", 4], ["radius", 20],
    ["contacts", [createHashMapFromArray [["pos", _tPos], ["type", "INF"], ["lastSeen", time], ["err", 5], ["known", units _east], ["group", _east]]]]
]]];
private _busy = { ({ (_x getVariable ["AIC_gunBusy", -1]) > time } count _mortars) };
private _r = [_c] call AIC_fnc_supportCycle;
[_id, (_r param [0, false]) isEqualTo true, format ["the mission is fired (%1)", _r]] call AIC_T_check;
[_id, (call _busy) == 1, format ["by one battery (%1 of 3 firing)", call _busy]] call AIC_T_check;

// ---------------------------------------------------------------- F15
_id = "F15";
private _obj = createHashMapFromArray [["id", "T"], ["pos", _tPos], ["radius", 150]];
private _assault = createHashMapFromArray [["id", "T"], ["pos", _tPos], ["state", "GO"], ["goTime", time], ["dir", 90], ["roles", createHashMap]];
(["B_APC_Wheeled_01_cannon_F", [-500, 0] call AIC_T_at] call AIC_T_veh) params ["_apcA", "_gA"];
(["B_APC_Wheeled_01_cannon_F", [-498, 15] call AIC_T_at] call AIC_T_veh) params ["_apcB", "_gB"];
{ _x setDir 90; } forEach [_apcA, _apcB];
private _dis = [west, [-515, 5] call AIC_T_at, 3] call AIC_T_squad;
sleep 1;
{ { deleteWaypoint _x; } forEachReversed (waypoints _x); } forEach [_gA, _gB];
private _rows = [_gA, _gB] apply { createHashMapFromArray [["group", _x], ["overwatch", true], ["task", "ATTACK"]] };
_c set ["knownEnemies", [createHashMapFromArray [["pos", _tPos], ["lastSeen", time], ["known", []], ["group", _east]]]];
private _jobs = { ((_this getVariable ["AIC_suppress", [[]]]) select 0) apply { _x select 0 } };
private _n = [_c, _assault, _rows, _obj] call AIC_fnc_suppressFor;
[_id, _n == 2 && { _apcA in (_gA call _jobs) } && { _apcB in (_gB call _jobs) },
    format ["two APCs 15 m apart with men behind them both suppress (%1 groups; %2, %3)", _n, _gA call _jobs, _gB call _jobs]] call AIC_T_check;
// they do open fire (AIC_fnc_suppressWatch applies the same rule)
AIC_T_sbfShots = 0;
{ _x addEventHandler ["Fired", { AIC_T_sbfShots = AIC_T_sbfShots + 1; }]; } forEach [_apcA, _apcB];
private _t = time;
waitUntil { sleep 1; AIC_T_sbfShots >= 5 || { time - _t > 60 } };
[_id, AIC_T_sbfShots >= 5, format ["and open fire (%1 rounds in %2 s)", AIC_T_sbfShots, round (time - _t)]] call AIC_T_check;
// a man in front of the first one, on its line: that one holds its fire
{ _x setVariable ["AIC_suppress", nil]; } forEach [_gA, _gB];
private _front = [west, [-480, 0] call AIC_T_at, 1] call AIC_T_squad;
(leader _front) disableAI "PATH";
(leader _front) setPosATL ((_apcA getPos [18, _apcA getDir _tPos]) vectorAdd [0, 0, 0]);
sleep 0.5;
(_c get "knownEnemies") select 0 set ["lastSeen", time];
[_c, _assault, _rows, _obj] call AIC_fnc_suppressFor;
[_id, !(_apcA in (_gA call _jobs)), format ["a man 18 m in front masks the fire (%1)", _gA call _jobs]] call AIC_T_check;
{ _x setVariable ["AIC_suppress", nil]; } forEach [_gA, _gB];
