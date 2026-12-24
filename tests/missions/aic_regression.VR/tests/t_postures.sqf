// the postures of the front (AIC_fnc_frontPostures): a village that cannot be held is given up
// under smoke, a base never is, a pressed garrison holds, a weak enemy place is attacked although
// the army defends
#include "\z\aic\addons\main\script_component.hpp"

private _id = "POSTURES";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 4], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 0], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_owner", ["_isBase", false]];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    if (_isBase) then { _o set ["isBase", true]; };
    _o
};
private _village = ["PoVillage", [1500, 0], west] call _fnc_obj;
private _rear = ["PoRear", [-1500, 0], west] call _fnc_obj; // (the HQ, in the middle, lies away from the enemy too)
private _side = ["PoSide", [2100, 700], west] call _fnc_obj; // nearer, but towards the enemy
private _base = ["PoBase", [0, 3000], west, true] call _fnc_obj;
private _weak = ["PoWeak", [-1500, -2000], east] call _fnc_obj;
private _strong = ["PoStrong", [3500, 3500], east] call _fnc_obj;
private _fnc_squads = { params ["_at", "_n"]; private _p = _at call AIC_T_at; private _r = []; for "_i" from 1 to _n do { _r pushBack ([west, _p getPos [40, _i * 70], 8] call AIC_T_squad) }; _r };
private _inVillage = [[1500, 0], 2] call _fnc_squads;
private _inRear = [[-1500, 0], 5] call _fnc_squads;
private _inBase = [[0, 3000], 1] call _fnc_squads;
private _inSide = [[2100, 700], 1] call _fnc_squads;
private _rider = [west, [-600, 500] call AIC_T_at, 4] call AIC_T_squad;
private _flier = [west, [-600, 900] call AIC_T_at, 4] call AIC_T_squad;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    _x params ["_groups", "_o"];
    {
        private _r = _x call _fnc_rec;
        _r set ["task", "DEFEND"]; _r set ["objective", _o get "id"]; _r set ["taskPos", _o get "pos"]; _r set ["home", _o get "id"]; _r set ["taskTime", time - 1000];
    } forEach _groups;
} forEach [[_inVillage, _village], [_inRear, _rear], [_inBase, _base], [_inSide, _side]];
private _power = 0;
{ _power = _power + ((_x call _fnc_rec) getOrDefault ["power", 0]); } forEach _inVillage;
// what the enemies near the village are thought to be, seen this moment
private _fnc_enemies = {
    params ["_list"];
    _c set ["knownEnemies", _list apply { _x params ["_at", "_p"]; createHashMapFromArray [["pos", _at call AIC_T_at], ["power", _p], ["lastSeen", time], ["type", "INF"]] }];
};
private _fnc_posture = { _this getOrDefault ["posture", ""] };

// --- stronger, but not hopeless: hold, and nobody leaves -------------------------------
[[[[1700, 0], _power * 1.5]]] call _fnc_enemies;
{ (_x call _fnc_rec) set ["lastHit", time] } forEach _inVillage;
[_c] call AIC_fnc_frontPostures;
[_c] call AIC_fnc_garrisonStatus;
[_id, (_village call _fnc_posture) == "HOLD" && { !([_c, _inVillage select 0] call AIC_fnc_canLeaveGarrison) }, format ["1.5 to 1 against the village: %1, nobody leaves it", _village call _fnc_posture]] call AIC_T_check;
[_id, (_rear call _fnc_posture) == "", "a quiet place has no special posture"] call AIC_T_check;

// --- hopeless: not at once, then under smoke to the rear ---------------------------------
private _fnc_hopeless = { [[[[1700, 0], _power * 4], [[0, 3200], 200]]] call _fnc_enemies; { (_x call _fnc_rec) set ["lastHit", time] } forEach (_inVillage + _inBase); };
call _fnc_hopeless;
[_c] call AIC_fnc_frontPostures;
[_id, (_village call _fnc_posture) == "HOLD", format ["4 to 1: not given up at the first sight (%1)", _village call _fnc_posture]] call AIC_T_check;
// (two more are on a ride to the village, one of them in the air)
private _rRec = _rider call _fnc_rec;
private _fRec = _flier call _fnc_rec;
{
    private _r = _x;
    { _r set _x; } forEach [
        ["task", "TRANSPORTED"], ["objective", _village get "id"], ["taskPos", _village get "pos"], ["home", _village get "id"],
        ["final", createHashMapFromArray [["task", "DEFEND"], ["pos", _village get "pos"], ["objective", _village get "id"]]]
    ];
} forEach [_rRec, _fRec];
// (whoever is on his way there counts among its defenders: still 4 to 1)
{ _power = _power + (_x getOrDefault ["power", 0]) } forEach [_rRec, _fRec];
private _bird = createVehicle ["B_Heli_Transport_01_F", [-600, 900] call AIC_T_at, [], 0, "FLY"];
private _birdG = createVehicleCrew _bird;
{ _x moveInCargo _bird } forEach units _flier;
_village set ["giveSince", time - 200];
_base set ["giveSince", time - 200];
call _fnc_hopeless;
// (one of the two is just counter-attacking in the village, AIC_fnc_townDefence: it comes along)
private _fighter = (_inVillage select 1) call _fnc_rec;
{ _fighter set _x } forEach [["task", "ATTACK"], ["objective", ""], ["townJob", ["PoBlock", _village get "id", time + 400]]];
private _n = [_c] call AIC_fnc_frontPostures;
sleep 1;
private _to = _inVillage apply { (_x call _fnc_rec) getOrDefault ["objective", ""] };
[_id, _n == 2 && { (_village call _fnc_posture) == "GIVE" } && { (_to findIf { !(_x in [_rear get "id", AIC_BASE_ID]) }) < 0 }, format ["4 to 1 for a while: %1 squads pull back to %2", _n, _to]] call AIC_T_check;
[_id, (_fighter get "task") == "DEFEND" && { !("townJob" in _fighter) }, "also the squad that was counter-attacking there"] call AIC_T_check;
[_id, ((_inBase select 0) call _fnc_rec getOrDefault ["objective", ""]) == (_base get "id") && { (_base call _fnc_posture) == "HOLD" }, "the base is never given up"] call AIC_T_check;
private _smoke = 0;
private _t = time;
waitUntil { sleep 0.5; _smoke = count ((_village get "pos") nearObjects ["SmokeShell", 250]); _smoke > 0 || { time - _t > 15 } };
[_id, _smoke > 0, format ["they pull back under smoke (%1)", _smoke]] call AIC_T_check;

private _goes = (_fRec getOrDefault ["final", createHashMap]) getOrDefault ["objective", ""];
[_id, (_fRec get "task") isEqualTo "TRANSPORTED" && { _goes isNotEqualTo "" } && { _goes isNotEqualTo (_village get "id") } && { (_fRec get "home") isEqualTo _goes }, format ["who is on the way there in the air goes on to '%1' after the ride", _goes]] call AIC_T_check;
_goes = _rRec getOrDefault ["objective", ""];
[_id, (_rRec get "task") isEqualTo "DEFEND" && { _goes isNotEqualTo "" } && { _goes isNotEqualTo (_village get "id") } && { (_rRec get "home") isEqualTo _goes }, format ["who still waits for his ride there goes to '%1' instead", _goes]] call AIC_T_check;
{ deleteVehicle _x; } forEach (units _rider + units _flier + units _birdG + [_bird]);
sleep 0.5;
[_c] call AIC_fnc_updateGroups;

// --- nobody is sent back there for now ----------------------------------------------------
[_c] call AIC_fnc_garrisonCycle;
private _status = _c getOrDefault ["garrisons", createHashMap];
_c set ["stance", "DEFENSIVE"];
[_c] call AIC_fnc_clusterThreats;
[_c] call AIC_fnc_scoreObjectives;
private _plan = [_c] call AIC_fnc_allocateForces;
private _back = _plan select { (_x get "objective") == (_village get "id") };
[_id, !((_village get "id") in _status) && { _back isEqualTo [] } && { (_inVillage findIf { ((_x call _fnc_rec) getOrDefault ["home", ""]) == (_village get "id") }) < 0 }, format ["no garrison and no order for it (%1)", count _back]] call AIC_T_check;

// one whose counter-attack in the village ends only now does not go back into it either
private _late = (_inRear select 0) call _fnc_rec;
{ _late set _x } forEach [["task", "ATTACK"], ["objective", ""], ["townJob", ["PoBlock", _village get "id", time - 1]]];
[_c] call AIC_fnc_townDefence;
[_id, !("townJob" in _late) && { (_late get "task") == "IDLE" }, format ["a counter-attack that ends after the village was given up: %1 '%2'", _late get "task", _late get "objective"]] call AIC_T_check;
{ _late set _x } forEach [["task", "DEFEND"], ["objective", _rear get "id"], ["taskPos", _rear get "pos"]];

// --- given up before the enemy is there: no refuge either ----------------------------------------
[[]] call _fnc_enemies;
[_c] call AIC_fnc_clusterThreats;
private _worn = _inVillage select 0;
private _wRec = _worn call _fnc_rec;
private _strength = _wRec getOrDefault ["strength", 1];
_wRec set ["strength", 0.2];
{ _x setPosATL ((_village get "pos") getPos [10 + 3 * _forEachIndex, 90]) } forEach units _worn;
sleep 0.5;
_plan = [_c] call AIC_fnc_allocateForces;
private _his = _plan select { (_x get "group") isEqualTo _worn };
[_id, (_village getOrDefault ["givenUntil", -1]) > time && { (_his findIf { (_x get "objective") isEqualTo (_village get "id") || { ((_x get "pos") distance2D (_village get "pos")) < 300 } }) < 0 }, format ["a worn squad still in it is not told to stay there (%1)", _his apply { [_x get "task", _x get "objective"] }]] call AIC_T_check;
{ _x setPosATL ((_village get "pos") getPos [600 + 3 * _forEachIndex, 180]) } forEach units _worn;
sleep 0.5;
private _rally = [_c, _worn] call AIC_fnc_rallyPoint;
[_id, count _rally >= 2 && { (_rally distance2D (_village get "pos")) > 500 }, format ["one that breaks 600 m away does not fall back to it (but to a place %1 m from it)", round (_rally distance2D (_village get "pos"))]] call AIC_T_check;
_wRec set ["strength", _strength];

// --- the army defends, but here it is strong ------------------------------------------------
{ _x set ["ownerTime", time]; _x set ["reconTime", time]; } forEach [_weak, _strong];
_weak set ["estPower", 8];
_strong set ["estPower", 60];
_c set ["stance", "DEFENSIVE"];
// (nobody near it but anti-air crews, which the planner sends to no attack)
{ _x set ["antiAir", true] } forEach (values _gd);
[_c] call AIC_fnc_frontPostures;
private _onlyAa = _weak call _fnc_posture;
{ _x set ["antiAir", false] } forEach (values _gd);
[_id, _onlyAa == "", format ["weak place with nothing but anti-air crews near it: '%1'", _onlyAa]] call AIC_T_check;
[_c] call AIC_fnc_frontPostures;
[_id, (_weak call _fnc_posture) == "ATTACK" && { (_strong call _fnc_posture) == "" }, format ["weak place near the reserves: '%1', strong one far away: '%2'", _weak call _fnc_posture, _strong call _fnc_posture]] call AIC_T_check;
[_c] call AIC_fnc_clusterThreats;
[_c] call AIC_fnc_scoreObjectives;
[_c] call AIC_fnc_garrisonStatus;
_plan = [_c] call AIC_fnc_allocateForces;
private _att = _plan select { (_x get "task") == "ATTACK" };
[_id, count _att > 0 && { (_att findIf { (_x get "objective") != (_weak get "id") }) < 0 }, format ["%1 squads attack it although the army defends", count _att]] call AIC_T_check;
// (he leaves it: that is over, and an army that defends takes no empty places)
_weak set ["owner", sideUnknown];
[_c] call AIC_fnc_frontPostures;
[_id, (_weak call _fnc_posture) == "", format ["nobody holds it any more: '%1'", _weak call _fnc_posture]] call AIC_T_check;
_weak set ["owner", east];

// --- off --------------------------------------------------------------------------------------
(_c get "settings") set ["frontPostures", false];
[_c] call AIC_fnc_frontPostures;
[_id, !("posture" in _weak) && { !("givenUntil" in _village) }, "setting off: no postures"] call AIC_T_check;
