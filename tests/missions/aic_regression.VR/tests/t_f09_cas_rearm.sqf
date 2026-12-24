// F09: CAS maintenance reservation vs preemption
#include "\z\aic\addons\main\script_component.hpp"

private _id = "F09";

// AIC_fnc_isCombatMag direct checks (run even if the CAS plane class is absent)
[_id, !([""] call AIC_fnc_isCombatMag)
    && { !(["SmokeShell"] call AIC_fnc_isCombatMag) }
    && { !(["CMFlare_Chaff_Magazine"] call AIC_fnc_isCombatMag) },
    "isCombatMag rejects empty, SmokeShell, and CMFlare_Chaff_Magazine"] call AIC_T_check;
private _combatMagCandidates = ["30Rnd_65x39_caseless_mag", "30Rnd_556x45_Stanag", "HandGrenade"];
private _liveMagIdx = _combatMagCandidates findIf { isClass (configFile >> "CfgMagazines" >> _x) };
if (_liveMagIdx >= 0) then {
    private _liveMag = _combatMagCandidates select _liveMagIdx;
    [_id, [_liveMag] call AIC_fnc_isCombatMag,
        format ["isCombatMag accepts vanilla combat magazine '%1'", _liveMag]] call AIC_T_check;
} else {
    [_id, "no vanilla combat magazine candidate found in CfgMagazines"] call AIC_T_skip;
};
private _aaMagCandidates = ["PylonMissile_1Rnd_Missile_AA_04_F", "2Rnd_Missile_AA_04_F", "4Rnd_AAA_missiles"];
private _aaMagIdx = _aaMagCandidates findIf { isClass (configFile >> "CfgMagazines" >> _x) };
if (_aaMagIdx >= 0) then {
    private _aaMag = _aaMagCandidates select _aaMagIdx;
    [_id, ([_aaMag] call AIC_fnc_isCombatMag) && { !([_aaMag, true] call AIC_fnc_isCombatMag) },
        format ["isCombatMag rejects AA magazine '%1' when groundOnly=true", _aaMag]] call AIC_T_check;
} else {
    [_id, "no vanilla AA missile magazine candidate found in CfgMagazines"] call AIC_T_skip;
};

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
// (put down out of the air with its gear up: it would blow up on the spot. The blow goes through to the pilot, who
// is not covered by the plane: dead in his seat, and nothing after this can work)
{ _x allowDamage false } forEach ([_plane] + crew _plane);
_plane setPosATL _afPos;
_plane setVelocity [0, 0, 0];
private _fnc_down = {
    private _tDown = time;
    waitUntil {
        sleep 0.1;
        [_plane, "engineOn", false] call AIC_fnc_do;
        _plane setVelocity [0, 0, 0];
        (isTouchingGround _plane && { (abs (speed _plane)) < 2 }) || { time - _tDown > 10 }
    };
};
call _fnc_down;
[_id, alive _plane && { isTouchingGround _plane } && { alive (driver _plane) }, format ["setup: the plane is down in one piece with its pilot (alive %1, pilot %2, touching %3, speed %4)", alive _plane, alive (driver _plane), isTouchingGround _plane, round (speed _plane)]] call AIC_T_check;
// (a negative "turnaround" means none under way: not before the mission is that old)
waitUntil { sleep 0.5; time > AIC_TURNAROUND_TIME + 6 };
// (its crew may have rolled it off meanwhile)
if ((_plane distance2D _afPos) > 30) then { _plane setPosATL _afPos; };
call _fnc_down;
_rec set ["turnaround", time - AIC_TURNAROUND_TIME - 5];
private _rearm2 = [_c] call AIC_fnc_rearmCycle;
[_id, _rearm2 == 1 && { (fuel _plane) > 0.95 } && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" } && { (_rec getOrDefault ["airfield", -1]) < 0 },
    format ["serviced plane turns around to IDLE with full fuel (%1)", (fuel _plane) toFixed 2]] call AIC_T_check;

// (the wait above made the sighting stale: seen again now)
((((_c get "threats") select 0) get "contacts") select 0) set ["lastSeen", time];
private _sup3 = [_c] call AIC_fnc_supportCycle;
[_id, (_sup3 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "SUPPORT" },
    format ["serviced plane is tasked for CAS again (task %1)", _rec getOrDefault ["task", ""]]] call AIC_T_check;

// a sortie under way is flown to its end, also by a plane that needs the
// workshop by now; after its run it goes there, not to the next target
_plane setFuel 0.28;
_pg setCurrentWaypoint [_pg, 0];
private _rearmMid = [_c] call AIC_fnc_rearmCycle;
[_id, _rearmMid == 0 && { (_rec getOrDefault ["task", ""]) isEqualTo "SUPPORT" }, format ["low on fuel in its attack run: not called off (task %1)", _rec getOrDefault ["task", ""]]] call AIC_T_check;
_pg setCurrentWaypoint [_pg, _pg getVariable ["AIC_airLoiterWp", 0]];
private _supEnd = [_c] call AIC_fnc_supportCycle;
[_id, !(_supEnd select 1), "after the run it is not sent on to the next target"] call AIC_T_check;
private _rearmEnd = [_c] call AIC_fnc_rearmCycle;
[_id, _rearmEnd == 1 && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" }, format ["but to the airfield (task %1)", _rec getOrDefault ["task", ""]]] call AIC_T_check;
// damage counts as fuel does
[_pg] call AIC_fnc_clearWaypoints;
_pg setVariable ["AIC_airLoiterWp", -1];
_rec set ["task", "IDLE"];
_rec set ["airfield", -1];
_plane setFuel 1;
_plane allowDamage true;
_plane setDamage 0.4;
_plane allowDamage false;
[_c] call AIC_fnc_updateGroups;
private _supDmg = [_c] call AIC_fnc_supportCycle;
private _dmgWas = damage _plane;
private _rearmDmg = [_c] call AIC_fnc_rearmCycle;
[_id, _dmgWas > 0.3 && { !(_supDmg select 1) } && { _rearmDmg == 1 } && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" },
    format ["damaged (%1) with full tanks: kept from CAS and sent to the airfield (task %2)", _dmgWas toFixed 2, _rec getOrDefault ["task", ""]]] call AIC_T_check;
_rec set ["airfield", -1];

// R01: plane with full fuel, 0 damage, and only countermeasures left (no combat ammo)
[_pg] call AIC_fnc_clearWaypoints;
_rec set ["task", "IDLE"];
_rec set ["taskPos", []];
_pg setVariable ["AIC_airLoiterWp", -1];
_plane setFuel 1;
_plane setDamage 0;
private _origPylons = +(getPylonMagazines _plane);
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

[_id, (someAmmo _plane) && { !([_plane] call AIC_fnc_hasCombatAmmo) } && { !([_plane, true] call AIC_fnc_hasCombatAmmo) },
    format ["R01: plane with only countermeasures has someAmmo=%1, hasCombatAmmo=%2", someAmmo _plane, [_plane] call AIC_fnc_hasCombatAmmo]] call AIC_T_check;

private _sup4 = [_c] call AIC_fnc_supportCycle;
[_id, !(_sup4 select 1) && { (_rec getOrDefault ["task", ""]) isEqualTo "IDLE" },
    format ["R01: supportCycle does not dispatch CAS with only countermeasures (airTasked %1, task %2)", _sup4 select 1, _rec getOrDefault ["task", ""]]] call AIC_T_check;

private _rearm3 = [_c] call AIC_fnc_rearmCycle;
[_id, _rearm3 == 1 && { (_rec getOrDefault ["task", ""]) isEqualTo "RTB" } && { (_rec getOrDefault ["airfield", -1]) == 0 },
    format ["R01: rearmCycle sends countermeasures-only plane RTB to airfield 0 (changes %1, task %2, airfield %3)", _rearm3, _rec getOrDefault ["task", ""], _rec getOrDefault ["airfield", -1]]] call AIC_T_check;

// positive pylon-ordnance check: live combat pylon with no armed turret weapons left
private _pylonIdx = _origPylons findIf { [_x] call AIC_fnc_isCombatMag };
if (_pylonIdx >= 0) then {
    private _pylonMag = _origPylons select _pylonIdx;
    _plane setPylonLoadOut [_pylonIdx + 1, _pylonMag, true];
    _plane setAmmoOnPylon [_pylonIdx + 1, 1];
    {
        _x params ["_path", "_weps"];
        { _plane removeWeaponTurret [_x, _path]; } forEach _weps;
    } forEach ([_plane, false, true] call AIC_fnc_vehicleWeapons);
    private _leftTurrets = [_plane, false, true] call AIC_fnc_vehicleWeapons;
    private _livePylon = (magazinesAllTurrets _plane) select { (toLowerANSI (_x select 0)) isEqualTo (toLowerANSI _pylonMag) && { (_x select 2) > 0 } };
    if (_leftTurrets isEqualTo [] && { _livePylon isNotEqualTo [] }) then {
        [_id, [_plane] call AIC_fnc_hasCombatAmmo,
            format ["hasCombatAmmo accepts live pylon '%1' with empty armedTurrets (mags %2)", _pylonMag, _livePylon]] call AIC_T_check;
    } else {
        [_id, format ["engine did not leave live pylon '%1' with empty armedTurrets (turrets %2, live %3)", _pylonMag, _leftTurrets, _livePylon]] call AIC_T_skip;
    };
} else {
    [_id, format ["%1 has no combat pylon magazines to test", _cls]] call AIC_T_skip;
};

AIC_ns set ["airfields", _prevAF];
AIC_ns set ["airfieldsRead", _prevAFR];
