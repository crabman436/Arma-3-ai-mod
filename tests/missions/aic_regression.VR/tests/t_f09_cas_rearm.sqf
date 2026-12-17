// F09: CAS maintenance reservation vs preemption
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F09";
private _cls = ["B_Plane_CAS_01_dynamicLoadout_F", "B_Plane_CAS_01_F"] select !(isClass (configFile >> "CfgVehicles" >> "B_Plane_CAS_01_dynamicLoadout_F"));
if !(isClass (configFile >> "CfgVehicles" >> _cls)) exitWith { [_id, format ["no %1 class", _cls]] call AIC_T_skip; };

private _afPos = [0, 0] call AIC_T_at;
private _tgtPos = [0, 2000] call AIC_T_at;

private _prevAF = +(AIC_ns getOrDefault ["airfields", []]);
private _prevAFR = AIC_ns getOrDefault ["airfieldsRead", false];
AIC_ns set ["airfields", [[0, _afPos]]];
AIC_ns set ["airfieldsRead", true];

private _c = [west, [
    ["useAir", true], ["useArtillery", false], ["airCooldown", 0],
    ["retreatThreshold", 0.3], ["useTransport", false], ["jevEnabled", false]
]] call AIC_T_cmd;
private _base = [_c, _afPos, "Airbase", 300, 1, "BASE", true, 0] call AIC_fnc_addObjective;
_base set ["owner", west];

private _plane = createVehicle [_cls, _afPos vectorAdd [0, -1000, 300], [], 0, "FLY"];
_plane setPosATL (_afPos vectorAdd [0, -1000, 300]);
_plane setVelocityModelSpace [0, 120, 0];
private _pg = createVehicleCrew _plane;
private _eg = [east, _tgtPos, 4] call AIC_T_squad;
sleep 0.5;

[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;

_c set ["threats", [createHashMapFromArray [
    ["pos", _tgtPos], ["power", 4], ["count", 1],
    ["contacts", [createHashMapFromArray [
        ["pos", _tgtPos], ["group", _eg], ["type", "INF"],
        ["power", 4], ["lastSeen", time], ["known", units _eg]
    ]]]
]]];

// fuel between 0.25 (CAS min) and 0.3 (AIC_PLANE_RTB_FUEL) with held airfield -> reserved for rearmCycle
_plane setFuel 0.28;
[_c] call AIC_fnc_updateGroups;
private _rec = (_c get "groupData") get (hashValue _pg);

private _sup1 = [_c] call AIC_fnc_supportCycle;
[_id, !(_sup1 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" },
    format ["plane below RTB fuel (0.28) not preempted by CAS (airTasked %1, task %2)", _sup1 select 1, _rec getOrDefault ["task", ""]]] call AIC_T_check;

private _rearm1 = [_c] call AIC_fnc_rearmCycle;
[_id, _rearm1 == 1 && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" } && { (_rec getOrDefault ["airfield", -1]) == 0 },
    format ["rearmCycle reserves plane to airfield 0 (changes %1, task %2, airfield %3)", _rearm1, _rec getOrDefault ["task", ""], _rec getOrDefault ["airfield", -1]]] call AIC_T_check;

private _sup2 = [_c] call AIC_fnc_supportCycle;
[_id, !(_sup2 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" },
    "CAS does not preempt plane already RTB for maintenance"] call AIC_T_check;

// turnaround completes -> plane becomes IDLE and is available for CAS again
[_plane, "land", "NONE"] call AIC_fnc_do;
[_plane, "engineOn", false] call AIC_fnc_do;
_plane setPosATL _afPos;
_plane setVelocity [0, 0, 0];
sleep 0.5;
[_plane, "engineOn", false] call AIC_fnc_do;
_plane setVelocity [0, 0, 0];
_rec set ["turnaround", time - AIC_TURNAROUND_TIME - 5];
private _rearm2 = [_c] call AIC_fnc_rearmCycle;
[_id, _rearm2 == 1 && { (fuel _plane) > 0.95 } && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" } && { (_rec getOrDefault ["airfield", -1]) < 0 },
    format ["serviced plane turns around to IDLE with full fuel (%1)", (fuel _plane) toFixed 2]] call AIC_T_check;

private _sup3 = [_c] call AIC_fnc_supportCycle;
[_id, (_sup3 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "SUPPORT" },
    format ["serviced plane is tasked for CAS again (task %1)", _rec getOrDefault ["task", ""]]] call AIC_T_check;

// R01: plane with full fuel, 0 damage, and only countermeasures left (no combat ammo)
[_pg] call AIC_fnc_clearWaypoints;
_rec set ["task", "IDLE"];
_rec set ["taskPos", []];
_pg setVariable ["AIC_airLoiterWp", -1];
_plane setFuel 1;
_plane setDamage 0;
{
    _x params ["_mag", "_path"];
    private _low = toLowerANSI _mag;
    if ((["smoke", "flare", "chaff", "laserbatteries"] findIf { (_low find _x) >= 0 }) < 0) then {
        _plane removeMagazinesTurret [_mag, [_path, [-1]] select (_path isEqualTo [])];
    };
} forEach (magazinesAllTurrets _plane);
{
    private _low = toLowerANSI _x;
    if (_x isNotEqualTo "" && { (["smoke", "flare", "chaff", "laserbatteries"] findIf { (_low find _x) >= 0 }) < 0 }) then {
        _plane setAmmoOnPylon [_forEachIndex + 1, 0];
    };
} forEach (getPylonMagazines _plane);

[_id, (someAmmo _plane) && { !([_plane] call AIC_fnc_hasCombatAmmo) },
    format ["R01: plane with only countermeasures has someAmmo=%1, hasCombatAmmo=%2", someAmmo _plane, [_plane] call AIC_fnc_hasCombatAmmo]] call AIC_T_check;

private _sup4 = [_c] call AIC_fnc_supportCycle;
[_id, !(_sup4 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" },
    format ["R01: supportCycle does not dispatch CAS with only countermeasures (airTasked %1, task %2)", _sup4 select 1, _rec getOrDefault ["task", ""]]] call AIC_T_check;

private _rearm3 = [_c] call AIC_fnc_rearmCycle;
[_id, _rearm3 == 1 && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" } && { (_rec getOrDefault ["airfield", -1]) == 0 },
    format ["R01: rearmCycle sends countermeasures-only plane RTB to airfield 0 (changes %1, task %2, airfield %3)", _rearm3, _rec getOrDefault ["task", ""], _rec getOrDefault ["airfield", -1]]] call AIC_T_check;

AIC_ns set ["airfields", _prevAF];
AIC_ns set ["airfieldsRead", _prevAFR];
