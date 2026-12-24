// a place just taken (setting "secureCaptured", AIC_fnc_secureCycle): its buildings are
// searched, the defence faces the way the enemy went, a worn-out squad is relieved
private _id = "SECURE";
private _loc = (nearestLocations [[16780, 12600, 0], ["NameCityCapital", "NameCity", "NameVillage"], 1500]) param [0, locationNull];
if (isNull _loc) exitWith { [_id, "no town near Pyrgos' grid on this map"] call AIC_T_skip; };
private _pos = locationPosition _loc;
_pos = [_pos select 0, _pos select 1, 0];
private _r = 250;
private _c = [west, [["secureCaptured", true], ["manageDynSim", false], ["useTransport", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, text _loc, _r, 3, "LOCATION"] call AIC_fnc_addObjective;
private _objId = _obj get "id";
// (on dry land, and the way there too: the town lies on a bay)
private _bearing = [_pos, [300, 500, 700, 900, 1100, 1300, 1500, 1700], 30] call AIC_T_dryDir;
if (_bearing < 0) exitWith { [_id, "no dry way out of the town"] call AIC_T_skip; };
private _basePos = [_pos getPos [1500, _bearing], 150] call AIC_fnc_roadPos;
private _base = [_c, _basePos, "Base", 200, 2, "BASE"] call AIC_fnc_addObjective;
_base set ["isBase", true];
_base set ["owner", west];
private _baseId = _base get "id";

// taken from the enemy
_obj set ["owner", east];
_obj set ["prevOwner", sideUnknown];
private _squads = [0, 90, 180] apply { [west, [_pos getPos [50, _x], 40] call AIC_fnc_roadPos, 8] call AIC_T_squad };
private _fresh = [west, _basePos, 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_updateObjectives;
[_id, (_obj getOrDefault ["owner", sideUnknown]) isEqualTo west && { (time - (_obj getOrDefault ["takenTime", -1e6])) < 5 }, "the capture is noted"] call AIC_T_check;
{ [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder; } forEach _squads;
[_c, _fresh, "DEFEND", _basePos, _baseId, true] call AIC_fnc_issueOrder;
{ (_gd get hashValue _x) set ["home", _objId]; } forEach _squads;
(_gd get hashValue _fresh) set ["home", _baseId];

// the enemy went south
private _away = _pos getPos [1200, 180];
_c set ["knownEnemies", [
    createHashMapFromArray [["pos", _away], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]],
    createHashMapFromArray [["pos", _pos getPos [120, 45]], ["lastSeen", time - 400], ["type", "INF"], ["power", 4], ["group", grpNull]]
]];
{ (_gd get hashValue _x) set ["lastEngaged", -1e6]; } forEach _squads;
// one squad under fire: nobody searches. It only sees somebody far away: the others do
private _third = _gd get hashValue (_squads select 2);
_third set ["lastHit", time];
[_c] call AIC_fnc_secureCycle;
[_id, (_squads findIf { ((_gd get hashValue _x) get "task") isEqualTo "SEARCH" }) < 0, "a squad there is under fire: nobody searches"] call AIC_T_check;
_third set ["lastHit", -1e6];
_third set ["lastEngaged", time];
[_c] call AIC_fnc_secureCycle;
private _way = _obj getOrDefault ["enemyWay", []];
[_id, count _way >= 2 && { (_way distance2D _away) < 50 }, "the defence looks the way the enemy went"] call AIC_T_check;
private _searching = _squads select { ((_gd get hashValue _x) get "task") isEqualTo "SEARCH" };
[_id, count _searching == 2, format ["two of three squads search the buildings (%1)", _squads apply { (_gd get hashValue _x) get "task" }]] call AIC_T_check;

// those who search still count as its garrison
private _st = ([_c] call AIC_fnc_garrisonStatus) getOrDefault [_objId, createHashMap];
[_id, count (_st getOrDefault ["groups", []]) == 3, format ["the garrison counts three squads while two search (%1)", count (_st getOrDefault ["groups", []])]] call AIC_T_check;

// (nobody is seen any more: the squads watch the way he went)
_c set ["knownEnemies", []];

// men inside buildings, then back to the defence
private _inside = [];
private _watch = (_squads - _searching) select 0;
private _t = time;
private _cycle = time;
waitUntil {
    sleep 2;
    if (time - _cycle > 20) then { _cycle = time; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_monitorOrders; };
    {
        if (((_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isNotEqualTo "SEARCH") then { continue };
        {
            private _p = getPosASL _x;
            if (alive _x && { (lineIntersectsSurfaces [_p vectorAdd [0, 0, 1.6], _p vectorAdd [0, 0, 12], _x, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo [] }) then {
                private _b = nearestBuilding _x;
                _inside pushBackUnique _b;
            };
        } forEach units _x;
    } forEach _searching;
    (_searching findIf { ((_gd getOrDefault [hashValue _x, createHashMap]) getOrDefault ["task", ""]) isEqualTo "SEARCH" }) < 0 || { time - _t > 900 }
};
[_id, count _inside >= 4, format ["men have been inside %1 buildings", count _inside]] call AIC_T_check;
[_id, (_searching findIf { !(((_gd get hashValue _x) get "task") isEqualTo "DEFEND") }) < 0, format ["after %1 s both squads hold the place again", round (time - _t)]] call AIC_T_check;
private _posted = (units _watch) select { (_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo [] && { !(_x getVariable ["AIC_sentry", false]) } };
private _to = _pos getDir _away;
private _looks = { private _d = getDir _x; abs ((_d - _to + 540) % 360 - 180) < 100 } count _posted;
[_id, count _posted >= 3 && { _looks * 2 >= count _posted }, format ["most of the squad on watch looks that way (%1 of %2 at their posts)", _looks, count _posted]] call AIC_T_check;
[_c] call AIC_fnc_secureCycle;
[_id, (_squads findIf { ((_gd get hashValue _x) get "task") isEqualTo "SEARCH" }) < 0, "it is searched only once"] call AIC_T_check;

// one squad has lost five of eight men
private _worn = _squads select 0;
{ deleteVehicle _x; } forEach ((units _worn) select [3, 5]);
sleep 1;
_obj set ["takenTime", time - 600];
_c set ["knownEnemies", []];
[_c] call AIC_fnc_updateGroups;
private _rec = _gd get hashValue _worn;
_obj set ["desired", 1e3];
_c set ["garrisons", createHashMapFromArray [[_objId, createHashMapFromArray [["desired", 60], ["present", 19], ["threat", 0]]], [_baseId, createHashMapFromArray [["desired", 0], ["present", 8], ["surplus", 50], ["threat", 0]]]]];
[_c] call AIC_fnc_secureCycle;
[_id, count (_rec getOrDefault ["recover", createHashMap]) == 0 && { ((_gd get hashValue _fresh) getOrDefault ["objective", ""]) isEqualTo _objId }, format ["a fresh squad is sent for the worn-out one (%1 of its strength)", _rec getOrDefault ["strength", 1]]] call AIC_T_check;
// it is there
{ _x setPosATL (_pos getPos [20 + random 10, random 360]); } forEach units _fresh;
sleep 1;
[_c] call AIC_fnc_secureCycle;
[_id, ((_rec getOrDefault ["recover", createHashMap]) getOrDefault ["base", ""]) isEqualTo _baseId, "once it is there, the worn-out squad goes back"] call AIC_T_check;
// (the order home is the commander's, and it may come a minute late: its cycles run until the squad is on its way)
private _from = getPosATL leader _worn;
_t = time;
waitUntil {
    sleep 5;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_recoverCycle;
    [_c] call AIC_fnc_monitorOrders;
    ((leader _worn) distance2D _from) >= 40 || { time - _t > 240 }
};
// (1.5 km to walk: the first 60 m and the last 170, of which it walks into the base's 150)
[_id, [_worn, _basePos, 170, 20, 90] call AIC_T_shortcut, "it sets out"] call AIC_T_check;
_t = time;
waitUntil {
    sleep 10;
    [_c] call AIC_fnc_updateGroups;
    [_c] call AIC_fnc_recoverCycle;
    [_c] call AIC_fnc_monitorOrders;
    ({ alive _x } count units _worn) >= 8 || { time - _t > 1500 }
};
[_id, ({ alive _x } count units _worn) >= 8, format ["and is back to full strength at the base (%1 men after %2 s, %3 m from it)", { alive _x } count units _worn, round (time - _t), round ((leader _worn) distance2D _basePos)]] call AIC_T_check;
