// pursuit (setting "pursuit", AIC_fnc_pursuitCycle / pursueWatch): vehicles at a place just
// taken go after the enemy who leaves it, not too far, and come back
private _id = "PURSUIT";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 250;
private _c = [west, [["pursuit", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
private _objId = _obj get "id";
_obj set ["owner", east];
_obj set ["prevOwner", sideUnknown];
private _squad = [west, [_pos getPos [40, 0], 40] call AIC_fnc_roadPos, 8] call AIC_T_squad;
(["B_MRAP_01_hmg_F", [_pos getPos [120, 330], 60] call AIC_fnc_roadPos] call AIC_T_veh) params ["_car", "_carG"];
(["B_APC_Wheeled_01_cannon_F", [_pos getPos [150, 60], 60] call AIC_fnc_roadPos] call AIC_T_veh) params ["_apc", "_apcG"];
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_updateObjectives;
[_id, (_obj getOrDefault ["owner", sideUnknown]) isEqualTo west, "the place is taken"] call AIC_T_check;
{ [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach [_squad, _carG, _apcG];
private _fnc_task = { (_gd getOrDefault [hashValue _this, createHashMap]) getOrDefault ["task", ""] };

// nobody seen leaving: nothing happens
_c set ["knownEnemies", []];
[_id, ([_c] call AIC_fnc_pursuitCycle) == 0, "nobody seen leaving, nobody goes"] call AIC_T_check;

// a squad on its way out, too strong as far as we know
private _out = [_pos, [400, 650, 900, 1300, 1700, 1950, 2300, 2600], 200] call AIC_T_dryDir;
if (_out < 0) exitWith { [_id, "no dry way out of the town"] call AIC_T_skip; };
private _run = [_pos getPos [650, _out], 200] call AIC_fnc_roadPos;
private _foe = [east, _run, 6] call AIC_T_squad;
{ _x allowDamage false; _x disableAI "AUTOTARGET"; _x disableAI "TARGET"; } forEach units _foe;
_foe setBehaviour "CARELESS";
_foe setCombatMode "BLUE";
private _known = createHashMapFromArray [["pos", getPosATL leader _foe], ["lastSeen", time], ["type", "INF"], ["power", 500], ["group", _foe]];
_c set ["knownEnemies", [_known]];
[_id, ([_c] call AIC_fnc_pursuitCycle) == 0, "too strong an enemy is let go"] call AIC_T_check;
_known set ["power", 4];
_known set ["vel", ((getPosATL leader _foe) vectorFromTo _pos) vectorMultiply 3];
[_id, ([_c] call AIC_fnc_pursuitCycle) == 0, "one who comes towards the place is met there, not outside"] call AIC_T_check;
_known set ["vel", [0, 0, 0]];
private _n = [_c] call AIC_fnc_pursuitCycle;
[_id, _n == 2 && { (_carG call _fnc_task) isEqualTo "PURSUE" } && { (_apcG call _fnc_task) isEqualTo "PURSUE" } && { (_squad call _fnc_task) isEqualTo "DEFEND" }, format ["both vehicles go after him, the squad holds the place (%1)", [_carG, _apcG, _squad] apply { _x call _fnc_task }]] call AIC_T_check;
[_id, ([_c] call AIC_fnc_pursuitCycle) == 0, "once for each capture"] call AIC_T_check;
private _wp = _foe addWaypoint [_pos getPos [2600, _out], 0];
private _t = time;
private _near = 1e9;
private _cycle = time;
waitUntil {
    sleep 2;
    _known set ["pos", getPosATL leader _foe];
    _known set ["lastSeen", time];
    if (time - _cycle > 20) then { _cycle = time; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; [_c] call AIC_fnc_freeVehicles; };
    _near = _near min (_car distance2D leader _foe) min (_apc distance2D leader _foe);
    _near < 300 || { time - _t > 240 }
};
[_id, _near < 300, format ["they get near him (%1 m after %2 s, he is %3 m from the place)", round _near, round (time - _t), round ((leader _foe) distance2D _pos)]] call AIC_T_check;
// he gets away: past the limit
{ _x setPosATL ((_pos getPos [_r + 1700, _out]) vectorAdd [_forEachIndex * 2, 0, 0]); } forEach units _foe;
_known set ["pos", getPosATL leader _foe];
_known set ["lastSeen", time];
_t = time;
waitUntil { sleep 2; ((_carG call _fnc_task) != "PURSUE" && { (_apcG call _fnc_task) != "PURSUE" }) || { time - _t > 60 } };
[_id, (_carG call _fnc_task) isEqualTo "DEFEND" && { (_apcG call _fnc_task) isEqualTo "DEFEND" }, format ["not farther than the limit: they turn round after %1 s (%2)", round (time - _t), [_carG, _apcG] apply { _x call _fnc_task }]] call AIC_T_check;
{ deleteVehicle _x; } forEach units _foe;
_c set ["knownEnemies", []];
_t = time;
waitUntil { sleep 5; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; [_c] call AIC_fnc_freeVehicles; ((_car distance2D _pos) < _r + 60 && { (_apc distance2D _pos) < _r + 60 }) || { time - _t > 300 } };
[_id, (_car distance2D _pos) < _r + 60 && { (_apc distance2D _pos) < _r + 60 }, format ["and are back at the place after %1 s (%2 m, %3 m)", round (time - _t), round (_car distance2D _pos), round (_apc distance2D _pos)]] call AIC_T_check;
