// night (settings "blackout", "handFlares", AIC_fnc_nightCycle): no lights near the enemy,
// flares for a squad without night vision
private _id = "DARK";
private _date = date;
setDate [2035, 6, 21, 1, 0];
sleep 2;
private _c = [west, [["blackout", true], ["handFlares", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _road = [[14600, 16760, 0], 200] call AIC_fnc_roadPos;
(["B_MRAP_01_F", _road] call AIC_T_veh) params ["_car", "_carG"];
(["B_MRAP_01_F", [[16000, 17000, 0], 300] call AIC_fnc_roadPos] call AIC_T_veh) params ["_away", "_awayG"];
private _squad = [west, _road getPos [60, 90], 6] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_id, ([] call AIC_fnc_timeToNight) == 0, "it is night"] call AIC_T_check;
{ _x setBehaviour "SAFE"; (_x addWaypoint [(getPosATL leader _x) getPos [1500, 180], 0]) setWaypointBehaviour "SAFE"; } forEach [_carG, _awayG];
private _t = time;
waitUntil { sleep 2; (isLightOn _car && { isLightOn _away }) || { time - _t > 40 } };
[_id, isLightOn _car && { isLightOn _away }, format ["driving at night both have their lights on (%1, %2)", isLightOn _car, isLightOn _away]] call AIC_T_check;
private _known = createHashMapFromArray [["pos", (getPosATL _car) getPos [900, 270]], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]];
_c set ["knownEnemies", [_known]];
([_c] call AIC_fnc_nightCycle) params ["_dark"];
sleep 15;
[_id, _dark == 1 && { !isLightOn _car } && { isLightOn _away }, format ["near an enemy the lights go out and stay out (%1), far away they stay on (%2)", isLightOn _car, isLightOn _away]] call AIC_T_check;
[_id, (vectorMagnitude velocity _car) > 1, format ["it drives on in the dark (%1 km/h)", round speed _car]] call AIC_T_check;
// another man takes the wheel: he drives dark, the first one may use lights again
private _first = driver _car;
private _second = _carG createUnit ["B_Soldier_F", getPosATL _car, [], 5, "NONE"];
// (the car is stopped for it: at 60 km/h he does not seem to survive getting out)
isNil { _car setVelocity [0, 0, 0]; moveOut _first; };
sleep 1;
_second moveInDriver _car;
sleep 1;
_known set ["pos", (getPosATL _car) getPos [900, 270]];
_known set ["lastSeen", time];
[_c] call AIC_fnc_nightCycle;
[_id, !(_second checkAIFeature "LIGHTS") && { _first checkAIFeature "LIGHTS" }, format ["a new driver drives dark, the one before is free again (may use lights: %1, %2; the first is alive: %3)", _second checkAIFeature "LIGHTS", _first checkAIFeature "LIGHTS", alive _first]] call AIC_T_check;
// before a change of owner he gets them back where he is (AIC_fnc_hcBalance, AIC_fnc_callHome), then he is told again
[units _carG] call AIC_fnc_lightsBack;
private _back = _second checkAIFeature "LIGHTS";
_known set ["lastSeen", time];
[_c] call AIC_fnc_nightCycle;
[_id, _back && { !(_second checkAIFeature "LIGHTS") }, format ["let go for a hand-over he may use lights (%1), after the next look he drives dark again (may use lights: %2)", _back, _second checkAIFeature "LIGHTS"]] call AIC_T_check;
_c set ["knownEnemies", []];
[_c] call AIC_fnc_nightCycle;
_t = time;
waitUntil { sleep 2; isLightOn _car || { time - _t > 30 } };
[_id, isLightOn _car, "nobody there any more: lights on again"] call AIC_T_check;

// flares
private _rec = _gd get hashValue _squad;
private _foe = (getPosATL leader _squad) getPos [150, 90];
_c set ["knownEnemies", [createHashMapFromArray [["pos", _foe], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
_rec set ["lastEngaged", time];
[_id, (([_c] call AIC_fnc_nightCycle) select 1) == 0 && { ([[_squad]] call AIC_fnc_nightVisionShare) == 1 }, "a squad with night vision sends up none"] call AIC_T_check;
{ _x unlinkItem (hmd _x); } forEach units _squad;
sleep 1;
_rec set ["lastEngaged", time];
([_c] call AIC_fnc_nightCycle) params ["", "_n"];
sleep 1;
private _seen = nearestObjects [[_foe select 0, _foe select 1, 100], ["FlareBase"], 250];
[_id, _n == 1 && { _seen isNotEqualTo [] }, format ["without it one goes up over the enemy (%1, %2 m from him, %3 m up)", _seen apply { typeOf _x }, _seen apply { round (_x distance2D _foe) }, _seen apply { round ((getPosATL _x) select 2) }]] call AIC_T_check;
_t = time;
waitUntil { sleep 1; (nearestObjects [[_foe select 0, _foe select 1, 100], ["FlareBase"], 300]) isEqualTo [] || { time - _t > 90 } };
diag_log text format ["AIC_TEST|DARK|INFO|the flare burns for %1 s", round (time - _t)];
[_id, (([_c] call AIC_fnc_nightCycle) select 1) == 0, "not another one at once"] call AIC_T_check;
setDate [2035, 6, 21, 12, 0];
sleep 2;
[_c] call AIC_fnc_nightCycle;
[_id, (([_c] call AIC_fnc_nightCycle) isEqualTo [0, 0]) && { count (_c getOrDefault ["darkDrivers", createHashMap]) == 0 }, "by day nothing of it"] call AIC_T_check;
setDate _date;
