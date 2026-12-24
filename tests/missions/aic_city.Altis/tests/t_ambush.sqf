// ambushes and mines (AIC_fnc_ambushCycle, AIC_fnc_ambushWatch, AIC_fnc_layMines, AIC_fnc_mineWatch):
// three squads hold a village with the enemy 3 km away. Half a squad with the engineer goes out to the
// road he would come by, lies down beside it and mines it; our own truck gets through, the enemy's does
// not; then the team goes home
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AMBUSH";
private _af = +(((call AIC_fnc_airfields) select 0) select 1);
private _pos = [];
private _from = [];
{
    private _p = locationPosition _x;
    _p = [_p select 0, _p select 1, 0];
    if ((_p distance2D _af) < 1200) then { continue };
    private _f = _p getPos [3000, _af getDir _p];
    if (!surfaceIsWater _f && { ([_p, 200, _f] call AIC_fnc_wayIn) isNotEqualTo [] }) exitWith { _pos = _p; _from = _f };
} forEach (nearestLocations [_af, ["NameVillage", "NameCity"], 6000]);
if (_pos isEqualTo []) exitWith { [_id, "no village with a road into it near the airfield"] call AIC_T_skip };

private _c = [west, [["ambushes", true], ["layMines", true], ["jevEnabled", false], ["useTransport", false], ["dynamicSquads", true], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _obj = [_c, _pos, "Village", 200, 3, "LOCATION"] call AIC_fnc_addObjective;
_obj set ["owner", west];
private _objId = _obj get "id";
private _theirs = [_c, _from, "Their place", 300, 3, "LOCATION"] call AIC_fnc_addObjective;
_theirs set ["owner", east];
private _squads = [];
for "_i" from 0 to 2 do { _squads pushBack ([west, _pos getPos [20 + 20 * _i, 120 * _i], [10, 9, 8] select _i] call AIC_T_squad) };
private _eng = (units (_squads select 0)) select 4;
{ { _x setUnitTrait ["engineer", _x isEqualTo _eng]; _x setUnitTrait ["explosiveSpecialist", false] } forEach units _x } forEach _squads;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{ (_x call _fnc_rec) set ["home", _objId]; [_c, _x, "DEFEND", _pos, _objId, true] call AIC_fnc_issueOrder } forEach _squads;
// one man of each squad mans a gun (noted as AIC_fnc_garrisonBuildings does it)
private _guns = _squads apply {
    // (on a clear spot, not in a house: a squad that has just lost a man sends nobody out)
    private _gunAt = (getPosATL leader _x) findEmptyPosition [8, 80, "B_HMG_01_high_F"];
    if (_gunAt isEqualTo []) then { _gunAt = (getPosATL leader _x) getPos [15, 90]; };
    private _gun = createVehicle ["B_HMG_01_high_F", _gunAt, [], 0, "NONE"];
    private _man = (units _x) select 1;
    _man moveInGunner _gun;
    _man setVariable ["AIC_gunnerOf", _gun];
    _gun setVariable ["AIC_gunner", _man];
    [_gun, _man, _x, _x getVariable ["AIC_orderToken", 0]]
};
sleep 1;
private _fnc_manned = {
    { _x params ["_gun", "_man", "_squad", "_token"]; (gunner _gun) isEqualTo _man && { (group _man) isEqualTo _squad } && { (_squad getVariable ["AIC_orderToken", 0]) == _token } } count _guns
};
[_id, (_guns findIf { !alive (_x select 1) || { (gunner (_x select 0)) isNotEqualTo (_x select 1) } }) < 0 && { (_squads apply { { alive _x } count units _x }) isEqualTo [10, 9, 8] }, format ["setup: a man at each gun, nobody hurt (alive %1, squads %2)", _guns apply { alive (_x select 1) }, _squads apply { { alive _x } count units _x }]] call AIC_T_check;

// --- the way in -------------------------------------------------------------------------------------
private _way = [_pos, 200, _from] call AIC_fnc_wayIn;
_way params ["_r", "_d"];
[_id, isOnRoad _r && { abs (((_pos getDir _r) - (_pos getDir _from) + 540) % 360 - 180) < 80 } && { (_r distance2D _pos) > 400 },
    format ["a road towards the enemy, %1 m out", round (_r distance2D _pos)]] call AIC_T_check;

// --- a team goes out ----------------------------------------------------------------------------------
[_c] call AIC_fnc_ambushCycle;
sleep 1;
private _entry = (_c getOrDefault ["ambushes", createHashMap]) getOrDefault [_objId, createHashMap];
private _team = _entry getOrDefault ["group", grpNull];
[_id, !isNull _team && { count units _team <= 6 } && { _eng in units _team } && { ((_team call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "AMBUSH" },
    format ["%1 men go, the engineer with them", count units _team]] call AIC_T_check;
[_id, ({ ((_x call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "DEFEND" } count _squads) == 3, "the rest stays at home"] call AIC_T_check;
private _out = (_team call _fnc_rec) getOrDefault ["sentOut", []];
[_id, (_out param [0, 0]) > 0 && { (_out select 0) isEqualTo ((_team call _fnc_rec) get "teamId") } && { (_out param [1, ""]) isEqualTo _objId }, format ["the commander knows them as men of that squad (%1)", _out]] call AIC_T_check;
private _manned = call _fnc_manned;
[_id, _manned == 3, format ["the men at the guns stay there, no squad got a new order (%1 of 3)", _manned]] call AIC_T_check;
{ _x params ["_gun", "_man"]; moveOut _man; _man setVariable ["AIC_gunnerOf", nil]; deleteVehicle _gun } forEach _guns;
if (isNull _team) exitWith {};
[_id, !(_team in ([_c] call AIC_fnc_availableGroups)) && { !([_c, _team, "ATTACK", _from, "", false] call AIC_fnc_issueOrder) }, "the planner leaves the team alone"] call AIC_T_check;
private _road = _entry get "road";
private _t0 = time;
// (the walk takes three to four minutes: its first 40 m and its last 40)
[_id, [_team, _entry get "spot", 40, 40, 120] call AIC_T_shortcut, "they set out for it"] call AIC_T_check;
waitUntil { sleep 2; (_entry get "state") != "GO" || { time - _t0 > 600 } };
[_id, (_entry get "state") == "WAIT", format ["in place after %1 s, %2 m from the road", round (time - _t0), round ((leader _team) distance2D _road)]] call AIC_T_check;
private _fields = [];
waitUntil { sleep 2; _fields = _c getOrDefault ["minefields", []]; time - _t0 > 900 || { _fields isNotEqualTo [] && { !(_eng getVariable ["AIC_laying", false]) } } };
private _field = _fields param [0, createHashMap];
private _mines = (_field getOrDefault ["mines", []]) apply { _x select 1 };
[_id, count _mines == AIC_MINES && { ({ mineActive _x && { isOnRoad getPosATL _x } } count _mines) >= AIC_MINES - 1 }, format ["%1 mines on the road", count _mines]] call AIC_T_check;
private _t1 = time;
waitUntil { sleep 2; (({ stance _x == "PRONE" } count units _team) >= count units _team - 1 && { combatMode _team == "GREEN" }) || { time - _t1 > 45 } };
private _prone = { stance _x == "PRONE" } count units _team;
[_id, _prone >= count units _team - 1 && { combatMode _team == "GREEN" }, format ["%1 of %2 lie down and hold their fire", _prone, count units _team]] call AIC_T_check;

// --- who comes along ----------------------------------------------------------------------------------
// (how far beside each mine the middle of the truck went by, + to its right; for the log. Three metres and more: it
// was beside the wheels)
private _spots = (_field getOrDefault ["mines", []]) apply { _x select 0 };
private _beside = [];
private _openAt = []; // [m to the middle of the field when it opened, m per s then]
// drives a truck along the road through the field to the village, returns the closest it came
private _fnc_drive = {
    params ["_cls", "_done"];
    private _start = [_road getPos [260, _pos getDir _road], 150] call AIC_fnc_roadPos;
    ([_cls, _start] call AIC_T_veh) params ["_v", "_g"];
    _v setDir (_v getDir _road);
    _g setBehaviour "CARELESS";
    private _w1 = _g addWaypoint [_road, 0]; _w1 setWaypointCompletionRadius 15;
    private _w2 = _g addWaypoint [_pos, 0];
    private _min = 1e9;
    private _t = time;
    _beside = _spots apply { "-" };
    waitUntil { sleep 0.5; { private _m = _v worldToModel _x; if (abs (_m select 1) < 6) then { _beside set [_forEachIndex, (_m select 0) toFixed 1] } } forEach _spots; if (_openAt isEqualTo [] && { _field get "open" }) then { _openAt = [round (_v distance2D (_field get "pos")), round (vectorMagnitude velocity _v)] }; _min = _min min (_v distance2D _road); time - _t > 180 || { [_v, _g, _min] call _done } };
    [_v, _g, _min, round (time - _t)]
};
(["B_Truck_01_transport_F", { params ["_v", "", "_min"]; !alive _v || { _min < 20 && { (_v distance2D _road) > AIC_MINE_OPEN + 40 } } }] call _fnc_drive) params ["_truck", "_truckG", "_min", "_s"];
sleep 3;
diag_log text format ["AIC_TEST|%1|INFO|the field opened with our truck %2 m away ([m, m per s], looked at twice a second)", _id, _openAt];
_mines = (_field get "mines") apply { _x select 1 };
[_id, canMove _truck && { damage _truck < 0.05 } && { _min < 20 } && { (_truck distance2D _road) > AIC_MINE_OPEN }, format ["our own truck drives through unharmed (%1 m from the middle, %2 s)", round _min, _s]] call AIC_T_check;
[_id, !(_field get "open") && { ({ mineActive _x } count _mines) == AIC_MINES } && { (_entry get "state") == "WAIT" }, "the mines lie there again behind it, the team did not move"] call AIC_T_check;
{ deleteVehicleCrew _x; deleteVehicle _x } forEach [_truck];

(["O_Truck_03_transport_F", { params ["_v", "_g"]; !canMove _v || { (_entry get "state") == "FIRE" && { ({ alive _x } count units _g) == 0 } } }] call _fnc_drive) params ["_enemy", "_enemyG", "_min2", "_s2"];
sleep 8;
private _past = (_road distance2D _pos) - (_enemy distance2D _pos); // (how far beyond the ambush it got)
diag_log text format ["AIC_TEST|%1|INFO|the enemy's truck passed the mines %2 m beside its middle, %3 m from the middle of the field at the nearest, road %4 m wide; driver alive %5, damage %6", _id, _beside, _min2 toFixed 1, (getRoadInfo (roadAt _road)) param [1, -1], alive (driver _enemy), (damage _enemy) toFixed 2];
[_id, (_entry get "state") == "FIRE" && { !canMove _enemy || { ({ alive _x } count units _enemyG) == 0 } || { !alive (driver _enemy) && { _past < 100 } } }, format ["the enemy's truck does not get through (%6 m past the ambush, moves %1, %2 men left, %3 s, mines left %4, ambush %5)",
    canMove _enemy, { alive _x } count units _enemyG, _s2, count (_field get "mines"), _entry get "state", round _past]] call AIC_T_check;

// --- home -----------------------------------------------------------------------------------------------
_t0 = time;
waitUntil { sleep 2; time - _t0 > AIC_AMBUSH_FIGHT + 60 || { ((_team call _fnc_rec) getOrDefault ["task", ""]) != "AMBUSH" } };
[_id, ((_team call _fnc_rec) getOrDefault ["task", ""]) == "DEFEND" && { !(_objId in (_c get "ambushes")) } && { combatMode _team == "YELLOW" }, format ["after the fight the team goes home (%1 s)", round (time - _t0)]] call AIC_T_check;
[_c] call AIC_fnc_ambushCycle;
sleep 1;
[_id, count (_c get "ambushes") == 0, "the place rests before the next one"] call AIC_T_check;
_c set ["minefields", []];
{ deleteVehicle _x } forEach allMines;

// --- no enemy place on the list: he goes by where the enemy was seen -------------------------------------
_theirs set ["owner", sideUnknown];
_obj deleteAt "ambushAt";
_c set ["knownEnemies", []];
[_c] call AIC_fnc_ambushCycle;
private _none = count (_c get "ambushes");
_c set ["knownEnemies", [createHashMapFromArray [["pos", _from], ["lastSeen", time - 60], ["type", "MOTOR"], ["strength", 5], ["airborne", false], ["group", grpNull]]]];
[_c] call AIC_fnc_ambushCycle;
sleep 1;
[_id, _none == 0 && { _objId in (_c get "ambushes") }, format ["without a list of enemy places a sighting 3 km away sends a team out (before it %1)", _none]] call AIC_T_check;

// --- men on foot who walk in across the field, not along the road ----------------------------------------
private _entry2 = (_c get "ambushes") getOrDefault [_objId, createHashMap];
private _team2 = _entry2 getOrDefault ["group", grpNull];
if (isNull _team2) exitWith {};
private _road2 = _entry2 get "road";
private _watch = _entry2 get "spot";
{ _x setPosATL (_watch getPos [2 + 2 * _forEachIndex, 40 * _forEachIndex]) } forEach units _team2;
_t1 = time;
waitUntil { sleep 2; (_entry2 get "state") != "GO" || { time - _t1 > 240 } };
_t1 = time;
waitUntil { sleep 2; ((units _team2) findIf { alive _x && { stance _x != "PRONE" } }) < 0 || { time - _t1 > 45 } };
private _l = leader _team2;
// (they cross the road 78 m further out, from the side the team looks at, on a line that passes 70 m from the point
// on the road and nearer to the team. Careless men took the road instead and came to 20 m from that point: now a
// waypoint every 30 m, and nothing they see changes their way)
private _outDir = _pos getDir _road2;
private _side = _outDir + ([90, -90] select (sin ((_road2 getDir _watch) - _outDir) < 0));
private _cross = _road2 getPos [78, _outDir];
private _line = _cross getDir ((_road2 getPos [48, _outDir]) getPos [60, _side]);
private _walkers = [east, _cross getPos [130, _line + 180], 4] call AIC_T_squad;
_walkers setBehaviour "AWARE";
_walkers setCombatMode "BLUE";
_walkers setSpeedMode "LIMITED";
_walkers setFormation "COLUMN";
{ _x disableAI "AUTOCOMBAT"; _x disableAI "AUTOTARGET" } forEach units _walkers;
private _first = [];
for "_m" from -100 to 200 step 30 do {
    private _w = _walkers addWaypoint [_cross getPos [abs _m, _line + ([0, 180] select (_m < 0))], 0];
    _w setWaypointCompletionRadius 5;
    if (_first isEqualTo []) then { _first = _w };
};
_walkers setCurrentWaypoint _first;
_t1 = time;
private _near = 1e9;
private _nearRoad = 1e9;
private _said = -10;
private _within = false;
private _fnc_say = {
    params ["_what"];
    private _all = units _walkers select { alive _x };
    diag_log text format ["AIC_TEST|%1|TRACE|walkers %2, %3 s: %4 to the road point, %5 to the leader, he knows %6 of them (counts above 0.4), waypoint %7, %8 %9 km/h, first man at %10, ambush %11", _id, _what, round (time - _t1),
        _all apply { round (_x distance2D _road2) }, _all apply { round (_x distance2D _l) }, _all apply { (_l knowsAbout _x) toFixed 1 }, currentWaypoint _walkers, behaviour (leader _walkers), round (speed (leader _walkers)),
        (getPosATL (leader _walkers)) apply { round _x }, _entry2 get "state"];
};
waitUntil {
    sleep 1;
    { _near = _near min (_x distance2D _l); _nearRoad = _nearRoad min (_x distance2D _road2) } forEach (units _walkers select { alive _x });
    if (!_within && { _near < AIC_AMBUSH_FOOT }) then { _within = true; ["within reach of the ambush for the first time"] call _fnc_say };
    if (time - _t1 >= _said + 10) then { _said = time - _t1; ["on their way"] call _fnc_say };
    (_entry2 get "state") != "WAIT" || { time - _t1 > 200 }
};
["at the end"] call _fnc_say;
[_id, (_entry2 get "state") == "FIRE" && { _nearRoad > AIC_AMBUSH_ZONE }, format ["men who walk in across the field are fired on too (%1 after %2 s, %3 m from the leader, %4 m from the road point)", _entry2 get "state", round (time - _t1), round _near, round _nearRoad]] call AIC_T_check;
