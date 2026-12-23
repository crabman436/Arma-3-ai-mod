// requests for air and smoke that compete (AIC_fnc_supportCycle / tasksAir):
// one enemy aircraft on the move is intercepted by one jet, not by a further
// one every cycle; the only jet goes for a gunship near our own before it bombs;
// a jet sent at a low target is not left at 150 m; the smoke
// for a broken squad neither goes before an assault's screen nor uses up its
// cooldown. The jets stand on the ground and the helicopters hang in the air
// without simulation, so nothing depends on how they fly.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AIRREQ";

private _jets = [];
private _jetGroups = [];
for "_i" from 0 to 2 do {
    (["B_Plane_CAS_01_dynamicLoadout_F", [-2000 + _i * 80, -2000] call AIC_T_at] call AIC_T_veh) params ["_v", "_g"];
    _v allowDamage false;
    _jets pushBack _v;
    _jetGroups pushBack _g;
};
private _helis = [];
private _contacts = [];
{
    _x params ["_at", "_alt"];
    (["O_Heli_Light_02_unarmed_F", _at] call AIC_T_veh) params ["_v", "_g"];
    _v allowDamage false;
    _v enableSimulationGlobal false;
    _v setPosATL [_at select 0, _at select 1, _alt];
    _helis pushBack _v;
    _contacts pushBack (createHashMapFromArray [
        ["group", _g], ["pos", _at], ["err", 5], ["known", [_v]], ["type", "HELI"],
        ["power", 3], ["aaLevel", 0], ["airborne", true], ["lastSeen", time]
    ]);
} forEach [[[2000, 0] call AIC_T_at, 40], [[2000, -2500] call AIC_T_at, 600]];
(["B_Mortar_01_F", [-1500, 1500] call AIC_T_at] call AIC_T_veh) params ["_mortar", "_mortarG"];
sleep 1;

private _c = [west, [
    ["useAir", true], ["airCooldown", 180], ["useTransport", false], ["jevEnabled", false],
    ["useArtillery", true], ["useSmoke", true], ["useIllumination", false]
]] call AIC_T_cmd;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
_c set ["threats", []];

// ---------------------------------------------------------------- one jet per target
private _states = _jetGroups apply {
    private _r = _gd getOrDefault [hashValue _x, createHashMap];
    [_r getOrDefault ["type", ""], _r getOrDefault ["task", ""]]
};
[_id, _states isEqualTo [["PLANE", "IDLE"], ["PLANE", "IDLE"], ["PLANE", "IDLE"]] && { [false] call AIC_fnc_flyingWeather },
    format ["setup: three idle jets in flying weather (%1)", _states]] call AIC_T_check;
private _aaArmed = {
    ((magazinesAllTurrets _x) findIf {
        private _ammo = getText (configFile >> "CfgMagazines" >> (_x select 0) >> "ammo");
        (_x select 2) > 0 && { _ammo isNotEqualTo "" } && { getNumber (configFile >> "CfgAmmo" >> _ammo >> "airLock") >= 2 }
    }) >= 0
} count _jets;
[_id, _aaArmed == 3, format ["setup: they carry air-to-air missiles (%1 of 3)", _aaArmed]] call AIC_T_check;
private _alts = _helis apply { round ((getPosATL _x) select 2) };
[_id, _alts isEqualTo [40, 600], format ["setup: the enemy helicopters hang at 40 m and 600 m (%1)", _alts]] call AIC_T_check;

// what the jets are told to fly at (the command table is where AIC_fnc_do ends)
AIC_T_airHeights = [];
private _cmds = AIC_ns get "cmds";
private _flyOrig = _cmds get "flyInHeight";
_cmds set ["flyInHeight", {
    params ["_v", "_h"];
    AIC_T_airHeights pushBack [_v, _h];
    _v flyInHeight _h;
}];

private _fnc_up = { _jetGroups select { ((_gd get hashValue _x) getOrDefault ["task", ""]) isEqualTo "SUPPORT" } };
// a cycle with these contacts just seen and the 30 s between intercepts over;
// returns the jets sent up by it
private _fnc_cycle = {
    params ["_known"];
    private _before = call _fnc_up;
    { _x set ["lastSeen", time]; } forEach _known;
    _c set ["knownEnemies", _known];
    _c set ["lastCapTime", time - 60];
    AIC_T_airHeights = [];
    [_c] call AIC_fnc_supportCycle;
    (call _fnc_up) - _before
};
_contacts params ["_low", "_high"];
private _taskPos = { (_gd getOrDefault [hashValue _this, createHashMap]) getOrDefault ["taskPos", []] };

private _sent = [[_low]] call _fnc_cycle;
private _first = _sent param [0, grpNull];
[_id, count _sent == 1 && { ((_first call _taskPos) distance2D (_low get "pos")) < 1 }, format ["one jet is sent at the first helicopter (%1)", count _sent]] call AIC_T_check;
private _heights = AIC_T_airHeights apply { _x select 1 };
[_id, _heights isNotEqualTo [] && { (selectMin _heights) >= 300 }, format ["and is not left at tree-top height by a target at 40 m (told %1 m)", _heights]] call AIC_T_check;

// a cycle later the helicopter is 1.6 km further on: still the same target
private _next = [2000, 1600] call AIC_T_at;
(_helis select 0) setPosATL [_next select 0, _next select 1, 40];
_low set ["pos", _next];
_sent = [[_low]] call _fnc_cycle;
[_id, _sent isEqualTo [] && { count (call _fnc_up) == 1 }, format ["no second jet for it when it has flown on 1600 m (%1 more sent)", count _sent]] call AIC_T_check;

// (the jets left behind could have gone: another helicopter gets one)
_sent = [[_low, _high]] call _fnc_cycle;
private _second = _sent param [0, grpNull];
[_id, count _sent == 1 && { ((_second call _taskPos) distance2D (_high get "pos")) < 1 }, format ["another helicopter gets a jet of its own (%1)", count _sent]] call AIC_T_check;
_heights = AIC_T_airHeights apply { _x select 1 };
[_id, _heights isNotEqualTo [] && { abs ((selectMin _heights) - 600) <= 1 } && { abs ((selectMax _heights) - 600) <= 1 }, format ["at its height, 600 m (told %1 m)", _heights]] call AIC_T_check;

// the first jet is given a ground target 500 m from it: its helicopter is open to the last one
private _cas = if (isNull _first) then { false } else { [_c, _first, _next getPos [500, 0], "CAS"] call AIC_fnc_tasksAir };
_sent = [[_low, _high]] call _fnc_cycle;
[_id, _cas && { count _sent == 1 } && { (((_sent param [0, grpNull]) call _taskPos) distance2D _next) < 1 },
    format ["a target whose jet was sent elsewhere gets another (%1)", count _sent]] call AIC_T_check;

// ---------------------------------------------------------------- one jet, a squad and a helicopter
// a gunship near our own goes before a squad on the ground, any other aircraft after it
private _single = _sent param [0, grpNull];
private _sRec = _gd getOrDefault [hashValue _single, createHashMap];
private _squad = [east, [1500, 3500] call AIC_T_at, 6] call AIC_T_squad;
(["O_Heli_Attack_02_dynamicLoadout_F", [3500, 3900] call AIC_T_at] call AIC_T_veh) params ["_gunship", "_gunshipG"];
_gunship allowDamage false;
_gunship enableSimulationGlobal false;
private _air = createHashMapFromArray [
    ["group", _gunshipG], ["pos", getPosATL _gunship], ["err", 5], ["known", [_gunship]], ["type", "HELI"],
    ["power", 12], ["aaLevel", 0], ["airborne", true], ["lastSeen", time]
];
private _foot = createHashMapFromArray [
    ["group", _squad], ["pos", getPosATL leader _squad], ["err", 5], ["known", units _squad], ["type", "INF"],
    ["power", 6], ["airborne", false], ["lastSeen", time]
];
// the jet idle, both targets just seen, every cooldown over; returns what it is sent at
private _fnc_sentAt = {
    params ["_contact", "_heli", "_at"];
    _heli setPosATL [_at select 0, _at select 1, 300];
    _contact set ["pos", [_at select 0, _at select 1, 0]];
    { _x set ["lastSeen", time]; } forEach [_contact, _foot];
    { _sRec set _x; } forEach [["task", "IDLE"], ["taskPos", []], ["capGroup", grpNull]];
    _c set ["knownEnemies", [_contact, _foot]];
    _c set ["threats", [createHashMapFromArray [["pos", _foot get "pos"], ["power", 6], ["units", 6], ["time", time], ["contacts", [_foot]]]]];
    { _c set [_x, time - 1000]; } forEach ["lastAirTime", "lastCapTime"];
    [_c] call AIC_fnc_supportCycle;
    private _to = _sRec getOrDefault ["taskPos", []];
    if (_to isEqualTo []) exitWith { "nothing" };
    if ((_to distance2D (_contact get "pos")) < 50) exitWith { "helicopter" };
    ["?", "squad"] select ((_to distance2D (_foot get "pos")) < 100)
};
(_c get "settings") set ["useArtillery", false]; // (the mortar is needed for the smoke)
private _nearOwn = (getPosATL _mortar) getPos [2000, 0];
private _got = [_air, _gunship, _nearOwn] call _fnc_sentAt;
[_id, _got isEqualTo "helicopter", format ["the only free jet goes for a gunship 2 km from our mortar, not for a squad (%1)", _got]] call AIC_T_check;
_got = [_low, _helis select 0, _nearOwn] call _fnc_sentAt;
[_id, _got isEqualTo "squad", format ["for the squad while the helicopter there is unarmed (%1)", _got]] call AIC_T_check;
_got = [_air, _gunship, [3500, 3900] call AIC_T_at] call _fnc_sentAt;
[_id, _got isEqualTo "squad", format ["and while the gunship is 5 km from everything of ours (%1)", _got]] call AIC_T_check;
_c set ["threats", []];
(_c get "settings") set ["useArtillery", true];
{ deleteVehicle _x; } forEach units _squad;

_cmds set ["flyInHeight", _flyOrig];
AIC_T_airHeights = nil;
_c set ["knownEnemies", []];

// ---------------------------------------------------------------- smoke: the assault's screen first
private _defP = [-1500, 2700] call AIC_T_at;
private _assP = [-700, 2600] call AIC_T_at;
private _reach = { ([_mortarG, true, "SMOKE", _x] call AIC_fnc_artyGuns) isNotEqualTo [] } count [_defP, _assP];
private _mRec = _gd getOrDefault [hashValue _mortarG, createHashMap];
[_id, (_mRec getOrDefault ["type", ""]) isEqualTo "ARTY" && { _reach == 2 }, format ["setup: a mortar with smoke reaches both points (%1, %2 of 2)", _mRec getOrDefault ["type", ""], _reach]] call AIC_T_check;
_c set ["assaults", createHashMapFromArray [["T", createHashMapFromArray [
    ["id", "T"], ["pos", _assP getPos [130, 0]], ["state", "GO"], ["goTime", time], ["dir", 180], ["roles", createHashMap]
]]]];
private _fnc_defReq = { [[+_defP], time, "_defSmoke_T"] };
private _fnc_assReq = { [[+_assP], time, "T"] };
// a cycle with these requests and the gun free again; returns which one it
// fired for (the wind shifts the aim by 60 m at most)
private _fnc_fired = {
    params ["_reqs"];
    _c set ["smokeRequests", _reqs];
    _mortar setVariable ["AIC_gunBusy", -1];
    _mRec set ["taskPos", []];
    [_c] call AIC_fnc_supportCycle;
    private _aim = _mRec getOrDefault ["taskPos", []];
    if (_aim isEqualTo []) exitWith { "none" };
    if ((_aim distance2D _assP) < 100) exitWith { "assault" };
    ["?", "squad"] select ((_aim distance2D _defP) < 100)
};

// asked for in the same cycle, the broken squad's first (as updateGroups runs first)
_got = [[call _fnc_defReq, call _fnc_assReq]] call _fnc_fired;
[_id, _got isEqualTo "assault", format ["asked in one cycle, the assault's screen is laid first (%1)", _got]] call AIC_T_check;
_got = [_c getOrDefault ["smokeRequests", []]] call _fnc_fired;
[_id, _got isEqualTo "squad", format ["the broken squad's in the next, on its own cooldown (%1)", _got]] call AIC_T_check;
_got = [[call _fnc_defReq]] call _fnc_fired;
[_id, _got isEqualTo "none", format ["which holds back the next broken squad's (%1)", _got]] call AIC_T_check;

// the broken squad's screen in the cycle before the assault goes in
_c set ["lastSmokeTime", time - AIC_SMOKE_COOLDOWN - 10];
_c set ["lastDefSmokeTime", time - AIC_SMOKE_COOLDOWN - 10];
_got = [[call _fnc_defReq]] call _fnc_fired;
[_id, _got isEqualTo "squad", format ["setup: a broken squad's screen is laid (%1)", _got]] call AIC_T_check;
_got = [[call _fnc_assReq]] call _fnc_fired;
[_id, _got isEqualTo "assault", format ["the assault that goes in right after it still gets its own at once (%1)", _got]] call AIC_T_check;
_got = [[call _fnc_assReq]] call _fnc_fired;
[_id, _got isEqualTo "none", format ["a second assault's waits for the assaults' cooldown (%1)", _got]] call AIC_T_check;
