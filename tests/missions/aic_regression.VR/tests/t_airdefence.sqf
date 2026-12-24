// air defences first (AIC_fnc_airDefenceCycle, AIC_fnc_airDefences): the commander remembers an
// anti-air vehicle and men with launchers; the gunship is kept away and the mortar fires on them,
// the vehicle first; past the men it may fly while they keep their heads down; what no gun
// reaches is attacked on the ground
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AIRDEF";
private _aaPos = [0, 1500] call AIC_T_at;
private _menPos = [1800, 0] call AIC_T_at;
(["O_APC_Tracked_02_AA_F", _aaPos] call AIC_T_veh) params ["_aa", "_aaG"];
private _men = [east, _menPos, 3] call AIC_T_squad;
private _shooter = (units _men) select 1;
_shooter addWeapon "launch_O_Titan_F";
{ { _x disableAI "TARGET"; _x disableAI "AUTOTARGET"; _x disableAI "PATH" } forEach units _x; _x setCombatMode "BLUE" } forEach [_aaG, _men];
(["B_Mortar_01_F", [0, -900] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
(["B_Heli_Attack_01_dynamicLoadout_F", [300, -1200] call AIC_T_at] call AIC_T_veh) params ["_heli", "_heliG"];
private _tanks = [];
for "_i" from 0 to 2 do { _tanks pushBack ((["B_MBT_01_cannon_F", [-200 - 40 * _i, -900] call AIC_T_at] call AIC_T_veh) select 1) };
private _squad = [west, [-100, -800] call AIC_T_at, 8] call AIC_T_squad;
{ { _x disableAI "TARGET"; _x disableAI "AUTOTARGET" } forEach units _x } forEach (_tanks + [_heliG, _squad]);
sleep 1;

private _c = [west, [
    ["airDefenceFirst", true], ["useAir", true], ["airCooldown", 0], ["useTransport", false], ["useArtillery", true], ["artyCooldown", 1e6],
    ["useSmoke", false], ["useIllumination", false], ["jevEnabled", false], ["manageGarrisons", false], ["reserveRatio", 0], ["useRecon", false], ["useHeadlessClients", false]
]] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
_c set ["lastArtyTime", time];

private _fnc_contact = {
    params ["_g", "_known", "_pos", "_type", "_power", "_level"];
    createHashMapFromArray [
        ["group", _g], ["pos", _pos], ["err", 5], ["known", _known], ["type", _type], ["power", _power],
        ["aaLevel", _level], ["airborne", false], ["lastSeen", time], ["vel", [0, 0, 0]]
    ]
};
private _contacts = [
    [_aaG, [_aa] + units _aaG, _aaPos, "ARMOR", 8, [_aaG, [_aa]] call AIC_fnc_airDefence] call _fnc_contact,
    [_men, units _men, _menPos, "INF", 3, [_men, units _men] call AIC_fnc_airDefence] call _fnc_contact
];
private _fnc_look = {
    { _x set ["lastSeen", time] } forEach _contacts;
    _c set ["knownEnemies", +_contacts];
    [_c] call AIC_fnc_clusterThreats;
    [_c] call AIC_fnc_airDefenceCycle
};
private _fnc_heliTask = { (_gd getOrDefault [hashValue _heliG, createHashMap]) getOrDefault ["task", ""] };

// --- remembered, and in the way ----------------------------------------------------------------
private _sites = call _fnc_look;
private _aaSite = _sites getOrDefault [hashValue _aaG, createHashMap];
private _menSite = _sites getOrDefault [hashValue _men, createHashMap];
[_id, (_aaSite getOrDefault ["level", 0]) == 2 && { (_aaSite get "weapons") isEqualTo [_aa] } && { (_menSite getOrDefault ["level", 0]) == 1 } && { (_menSite get "weapons") isEqualTo [_shooter] },
    format ["two sites: a vehicle and a man with a launcher (%1, %2)", _aaSite getOrDefault ["weapons", []], _menSite getOrDefault ["weapons", []]]] call AIC_T_check;
[_id, (_aaSite get "strikes") == 0 && { (_menSite get "strikes") == 0 }, "nobody wants to fly there yet: the guns stay silent"] call AIC_T_check;
[_c] call AIC_fnc_supportCycle;
[_id, (call _fnc_heliTask) isEqualTo "IDLE" && { ([_aaSite, _menSite] findIf { (time - (_x get "wanted")) > 5 }) < 0 }, format ["the gunship stays where it is (%1), both are in its way (%2 s ago)", call _fnc_heliTask, [_aaSite, _menSite] apply { round (time - (_x get "wanted")) }]] call AIC_T_check;

// --- the guns ------------------------------------------------------------------------------------
call _fnc_look;
private _at = (_gd get hashValue _mortarG) getOrDefault ["taskPos", [0, 0, 0]];
[_id, (_aaSite get "strikes") == 1 && { (_menSite get "strikes") == 0 } && { (_at distance2D _aaPos) < 50 }, format ["the mortar fires on the vehicle first (%1 m off)", round (_at distance2D _aaPos)]] call AIC_T_check;
[_id, count ([_c] call AIC_fnc_airDefences) == 2, "aircraft still keep away from both"] call AIC_T_check;
// (one mission a minute on air defences, also when the mortar has done with the first)
_mortar setVariable ["AIC_gunBusy", -1];
call _fnc_look;
[_id, (_aaSite get "strikes") == 1 && { (_menSite get "strikes") == 0 }, format ["no second mission within the minute (%1, %2)", _aaSite get "strikes", _menSite get "strikes"]] call AIC_T_check;
_c set ["lastAirDefenceFire", time - 60];
call _fnc_look;
private _zones = [_c] call AIC_fnc_airDefences;
[_id, (_menSite get "strikes") == 1 && { count _zones == 1 } && { ((_zones select 0) select 0) distance2D _aaPos < 1 },
    format ["then on the men: they keep their heads down for %1 s, the vehicle is still in the way", round ((_menSite get "quietUntil") - time)]] call AIC_T_check;
_c set ["lastAirTime", -1e6];
[_c] call AIC_fnc_supportCycle;
private _to = (_gd get hashValue _heliG) getOrDefault ["taskPos", [0, 0, 0]];
[_id, (call _fnc_heliTask) isEqualTo "SUPPORT" && { (_to distance2D _menPos) < 100 }, format ["the gunship goes in there (%1, %2 m off)", call _fnc_heliTask, round (_to distance2D _menPos)]] call AIC_T_check;

// --- what no gun can do ----------------------------------------------------------------------------
_aaSite set ["strikes", AIC_AA_STRIKES];
call _fnc_look;
_c set ["stance", "BALANCED"];
private _plan = [_c] call AIC_fnc_allocateForces;
private _hunters = _plan select { (_x get "task") == "ATTACK" && { ((_x get "pos") distance2D _aaPos) < 250 } };
[_id, (_aaSite get "hunt") && { _hunters isNotEqualTo [] }, format ["still there after %1 missions: the ground forces attack it (%2 groups)", AIC_AA_STRIKES, count _hunters]] call AIC_T_check;

// --- memory ----------------------------------------------------------------------------------------
_c set ["knownEnemies", []];
_c set ["threats", []];
{ _x set ["seen", time - 600] } forEach [_aaSite, _menSite];
[_c] call AIC_fnc_airDefenceCycle;
_zones = [_c] call AIC_fnc_airDefences;
[_id, count _zones == 1 && { (hashValue _aaG) in _sites } && { !((hashValue _men) in _sites) }, "not seen for 10 minutes: the vehicle is still on the map, the men are not"] call AIC_T_check;
_aa setDamage 1;
sleep 1;
[_c] call AIC_fnc_airDefenceCycle;
[_id, count _sites == 0 && { ([_c] call AIC_fnc_airDefences) isEqualTo [] }, "it is destroyed: nothing is in the way any more"] call AIC_T_check;

// --- off -------------------------------------------------------------------------------------------
(_c get "settings") set ["airDefenceFirst", false];
_c set ["knownEnemies", [_contacts select 1]];
(_contacts select 1) set ["lastSeen", time];
[_c] call AIC_fnc_airDefenceCycle;
private _fresh = count ([_c] call AIC_fnc_airDefences);
(_contacts select 1) set ["lastSeen", time - 130];
[_id, !("airDefences" in _c) && { _fresh == 1 } && { ([_c] call AIC_fnc_airDefences) isEqualTo [] }, "setting off: only what was seen in the last two minutes counts"] call AIC_T_check;
