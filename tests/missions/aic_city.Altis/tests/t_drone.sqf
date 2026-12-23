// scout drones (setting "scoutDrones", AIC_fnc_droneCycle / droneWatch / droneEnd): nobody has one, nobody
// sends one; a man with a Darter in his backpack looks at the place of the main attack, his squad reports what it
// sees, the enemy's commander takes no notice; called back when the squad boards, it lands and is packed up. One
// over a place that expects an attack is shot down, the next one loses its operator and then its commander.
// Up to 8 minutes, usually about five
#include "\z\aic\addons\main\script_component.hpp"

private _id = "DRONE";
if !(isClass (configFile >> "CfgVehicles" >> "B_UAV_01_backpack_F")) exitWith { [_id, "no Darter backpack in this game"] call AIC_T_skip; };
private _end = time + 470;
// waits for a condition, _most s at most: the seconds it took, -1 when it did not come true
private _fnc_until = {
    params ["_cond", "_most"];
    private _since = time;
    waitUntil { sleep 1; call _cond || { time - _since > _most } || { time > _end } };
    if (call _cond) then { round (time - _since) } else { -1 }
};

// open, flat ground at the airport; the enemy 900 m away on dry land
private _at = [[14600, 16700, 0], 0, 400, 15, 0, 0.15, 0, [], [[14600, 16700, 0], [14600, 16700, 0]]] call BIS_fnc_findSafePos;
private _pos = [_at select 0, _at select 1, 0];
private _dir = [_pos, [300, 600, 800, 900, 1000, 1200], 90, 40] call AIC_T_dryDir;
if (_dir < 0) then { _dir = [_pos, [300, 600, 800, 900, 1000, 1200], 90] call AIC_T_dryDir; };
if (_dir < 0) exitWith { [_id, "sea all round the airport"] call AIC_T_skip; };
private _there = _pos getPos [900, _dir];
// (in the open: under a roof or trees nobody sees them from the air)
_at = [_there, 0, 100, 10, 0, 0.3, 0, [], [_there, _there]] call BIS_fnc_findSafePos;
_there = [_at select 0, _at select 1, 0];
setDate [2035, 6, 21, 12, 0];

private _c = [west, [["scoutDrones", true], ["manageDynSim", false], ["useTransport", false], ["replanOnContact", false], ["jevEnabled", false], ["useHeadlessClients", false]]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _base = [_c, _pos, "Base", 150, 3, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _baseId = _base get "id";
private _target = [_c, _there, "Target", 150, 3, "MARKER"] call AIC_fnc_addObjective;
_target set ["owner", east];
private _targetId = _target get "id";
// (only these two places)
{ if !((_x get "id") in [_baseId, _targetId]) then { _x set ["droneAt", 1e9]; }; } forEach (_c get "objectives");
_c set ["operation", createHashMapFromArray [["n", 1], ["main", _targetId], ["supports", []]]];

private _foe = [east, _there, 6] call AIC_T_squad;
_foe setCombatMode "BLUE";
{ _x disableAI "PATH"; _x allowDamage false; } forEach units _foe;
// two squads of ours that see nothing themselves
private _fnc_squad = {
    params ["_p", "_n"];
    private _g = [west, _p, _n] call AIC_T_squad;
    { _x disableAI "CHECKVISIBLE"; } forEach units _g;
    _g setCombatMode "BLUE";
    _g
};
private _fnc_operator = {
    params ["_g"];
    private _u = _g createUnit ["B_soldier_UAV_F", getPosATL leader _g, [], 5, "FORM"];
    _u disableAI "CHECKVISIBLE";
    if ((backpack _u) isNotEqualTo "B_UAV_01_backpack_F") then { removeBackpack _u; _u addBackpack "B_UAV_01_backpack_F"; };
    _u
};
private _fnc_up = { (_c getOrDefault ["drones", createHashMap]) getOrDefault [_this, createHashMap] };
private _fnc_veh = { (_this call _fnc_up) getOrDefault ["veh", objNull] };
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_known = { [_c] call AIC_fnc_gatherIntel; ((_c get "knownEnemies") findIf { (_x getOrDefault ["group", grpNull]) isEqualTo _foe }) >= 0 };
private _squad = [_pos, 5] call _fnc_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;

// --- nobody has one, then somebody has -----------------------------------------------------------------
private _none = [_c] call AIC_fnc_droneCycle;
private _man = [_squad] call _fnc_operator;
private _bag = backpack _man;
sleep 1;
private _blind = !(call _fnc_known);
(_c get "settings") set ["scoutDrones", false];
private _off = [_c] call AIC_fnc_droneCycle;
(_c get "settings") set ["scoutDrones", true];
private _one = [_c] call AIC_fnc_droneCycle;
[_id, _none == 0 && { _off == 0 } && { _one == 1 } && { count (_targetId call _fnc_up) > 0 }, format ["a squad without a drone sends none (%1), nor does one that may not (%2); with a man who carries one it goes to the place of the main attack (%3)", _none, _off, _one]] call AIC_T_check;
private _took = [{ !isNull (_targetId call _fnc_veh) }, 15] call _fnc_until;
private _veh = _targetId call _fnc_veh;
[_id, !isNull _veh && { (backpack _man) isEqualTo "" } && { (_veh distance2D _man) < 60 }, format ["he takes it out of his backpack after %1 s: %2, %3 m from him, backpack now '%4'", _took, typeOf _veh, round (_veh distance2D _man), backpack _man]] call AIC_T_check;
if (isNull _veh) exitWith {};
[_c] call AIC_fnc_registerGroups;
private _crew = group (driver _veh);
[_id, (side _crew) isEqualTo west && { !(_crew in (_c get "groups")) } && { _squad in (_c get "groups") }, format ["its crew (%1, %2) is not under command, the squad is", side _crew, count units _crew]] call AIC_T_check;

// --- a second one, for a place that expects an attack; not more than two ------------------------------------
private _squad2 = [_pos getPos [60, _dir + 180], 3] call _fnc_squad;
private _man2 = [_squad2] call _fnc_operator;
sleep 1;
[_c] call AIC_fnc_registerGroups;
private _from = _pos getPos [1000, _dir + 40];
_from set [2, 0];
// somebody is on his way to the base
private _fnc_coming = {
    _c set ["knownEnemies", [createHashMapFromArray [["group", grpNull], ["pos", +_from], ["power", 8], ["type", "INF"], ["airborne", false], ["lastSeen", time], ["err", 10]]]];
};
call _fnc_coming;
(_c get "drones") set ["another", createHashMapFromArray [["id", "another"]]];
private _full = [_c] call AIC_fnc_droneCycle;
private _third = count (_baseId call _fnc_up) > 0;
(_c get "drones") deleteAt "another";
private _two = [_c] call AIC_fnc_droneCycle;
private _look = (_baseId call _fnc_up) getOrDefault ["look", [0, 0, 0]];
[_id, _full == 2 && { !_third } && { _two == 2 } && { (_look distance2D _from) < 100 }, format ["two in the air at most (%1, a third one %2); the second one looks at the enemy on his way to the base (%3 in the air, %4 m off him)", _full, _third, _two, round (_look distance2D _from)]] call AIC_T_check;

// --- over the place ---------------------------------------------------------------------------------------
private _fnc_there = { alive _veh && { ((getPosATL _veh) select 2) > 100 } && { (_veh distance2D _there) < AIC_DRONE_CIRCLE + 150 } };
_took = [_fnc_there, 150] call _fnc_until;
[_id, _took >= 0, format ["over the place after %1 s: %2 m up, %3 m from its middle, %4 km/h, fuel %5", _took, round ((getPosATL _veh) select 2), round (_veh distance2D _there), round speed _veh, (fuel _veh) toFixed 3]] call AIC_T_check;
_took = [_fnc_known, 90] call _fnc_until;
private _self = ((leader _squad) targetKnowledge (leader _foe)) select 0;
[_id, _blind && { _took >= 0 } && { !_self }, format ["the commander knows of the enemy there %1 s later (before: %2), the squad has not seen him itself (%3)", _took, !_blind, _self]] call AIC_T_check;

// --- what the enemy makes of it -------------------------------------------------------------------------------
private _l = leader _foe;
_l reveal [_veh, 4];
sleep 1;
private _engine = ((_l targets [false, AIC_INTEL_RANGE, [west, independent, civilian]]) findIf { (vehicle _x) isEqualTo _veh }) >= 0;
private _mod = (([_l, east, AIC_INTEL_RANGE] call AIC_fnc_hostileTargets) findIf { (vehicle (_x select 4)) isEqualTo _veh }) >= 0;
(["B_Heli_Light_01_F", _pos getPos [150, _dir + 180]] call AIC_T_veh) params ["_heli"];
private _others = [_heli] call AIC_fnc_scoutDrone;
deleteVehicleCrew _heli;
deleteVehicle _heli;
[_id, _engine && { !_mod } && { !_others }, format ["the enemy's men know the drone (%1), for their commander it is no contact (%2); a helicopter with a crew is no scout drone (%3)", _engine, _mod, _others]] call AIC_T_check;

// --- his squad comes first: it boards, the drone comes back ---------------------------------------------------------
private _drone = _targetId call _fnc_up;
(_squad call _fnc_rec) set ["task", "TRANSPORTED"];
private _back = [{ _drone getOrDefault ["home", false] }, 12] call _fnc_until;
private _called = time;
[_id, _back >= 0, format ["the squad is to board: the drone is called back after %1 s, %2 m away", _back, round (_veh distance2D _man)]] call AIC_T_check;

// --- meanwhile the other one is shot down -------------------------------------------------------------------------------
_took = [{ private _v = _baseId call _fnc_veh; !isNull _v && { ((getPosATL _v) select 2) > 40 } }, 60] call _fnc_until;
private _veh2 = _baseId call _fnc_veh;
private _crew2 = group (driver _veh2);
_veh2 setDamage 1;
_took = [{ count (_baseId call _fnc_up) == 0 && { isNull _crew2 } }, 20] call _fnc_until;
// (AIC_fnc_droneEnd takes it off the list first and clears up after that)
sleep 1;
[_id, _took >= 0 && { !isNull _veh2 } && { _veh2 in (_c get "deadQueue") } && { (backpack _man2) isEqualTo "" }, format ["shot down: over after %1 s, its crew and group are gone (%2), the wreck waits for the clean-up (%3), its bag is lost ('%4')", _took, isNull _crew2, _veh2 in (_c get "deadQueue"), backpack _man2]] call AIC_T_check;
// he gets a new one, but the place rests for a while
_man2 addBackpack _bag;
(_squad2 call _fnc_rec) set ["droneAt", -1e6];
call _fnc_coming;
[_c] call AIC_fnc_droneCycle;
private _again = count (_baseId call _fnc_up) > 0;
_base set ["droneAt", -1e6];
call _fnc_coming;
[_c] call AIC_fnc_droneCycle;
private _later = count (_baseId call _fnc_up) > 0;
[_id, !_again && { _later }, format ["the next one there goes up after a pause (at once %1, after it %2)", _again, _later]] call AIC_T_check;

// --- the operator falls ------------------------------------------------------------------------------------------------------
private _drone3 = _baseId call _fnc_up;
_took = [{ private _v = _baseId call _fnc_veh; !isNull _v && { ((getPosATL _v) select 2) > 40 } }, 60] call _fnc_until;
private _veh3 = _baseId call _fnc_veh;
private _calledBefore = _drone3 getOrDefault ["home", false];
_man2 setDamage 1;
_took = [{ _drone3 getOrDefault ["home", false] }, 12] call _fnc_until;
[_id, alive _veh3 && { !_calledBefore } && { _took >= 0 }, format ["its operator falls: it comes back after %1 s (called back before that: %2)", _took, _calledBefore]] call AIC_T_check;

// --- the first one is home ----------------------------------------------------------------------------------------------------
_took = [{ count (_targetId call _fnc_up) == 0 }, 180] call _fnc_until;
sleep 1;
[_id, _took >= 0 && { isNull _veh } && { isNull _crew } && { (backpack _man) isEqualTo _bag }, format ["the first one is home %1 s after the call: gone %2, its group too %3, in his backpack again '%4'", round (time - _called), isNull _veh, isNull _crew, backpack _man]] call AIC_T_check;

// --- the commander goes -----------------------------------------------------------------------------------------------------------
// (a drone in the air for it: the last one, or a new one if that is down by now)
if (count (_baseId call _fnc_up) == 0) then {
    (_squad call _fnc_rec) set ["task", "IDLE"];
    { _x set ["droneAt", -1e6]; } forEach [_target, _squad call _fnc_rec];
    _c set ["knownEnemies", []];
    [_c] call AIC_fnc_droneCycle;
    _took = [{ !isNull (_targetId call _fnc_veh) }, 15] call _fnc_until;
};
private _left = (values (_c get "drones")) apply { _x getOrDefault ["veh", objNull] };
private _were = { alive _x } count _left;
[west] call AIC_fnc_removeCommander;
sleep 4;
[_id, _were > 0 && { ({ !isNull _x } count _left) == 0 } && { count (_c get "drones") == 0 }, format ["the commander is removed: of %1 drones in the air %2 are left", _were, { !isNull _x } count _left]] call AIC_T_check;
