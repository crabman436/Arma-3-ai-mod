// a feint shows itself and stays where it is (AIC_fnc_feintCycle): a car with a machine gun and a squad fire at the place
// from their distance, at an enemy who fires back, and neither goes for him. A car that has come too near all the same is
// sent back to its place. (In a battle the car drove from its place to the edge of the town and was lost there.) Nobody
// takes damage here, so that losses do not end it. And they notice it at that distance: a feint nobody sees draws nobody away
#include "\z\aic\addons\main\script_component.hpp"

private _id = "FEINTSTAYS";
private _c = [west, [
    ["manageGarrisons", true], ["garrisonPerPriority", 1], ["useAir", false], ["useTransport", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["feints", true]
]] call AIC_T_cmd;
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 2, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _main = ["FsMain", [2500, 1500], east] call _fnc_obj;
private _other = ["FsOther", [2500, -1500], east] call _fnc_obj;
private _village = ["FsVillage", [1500, -1500], west] call _fnc_obj;
private _pos = _other get "pos";
private _squads = [];
for "_i" from 0 to 3 do { _squads pushBack ([west, [1500, -1560 + _i * 30] call AIC_T_at, 8] call AIC_T_realSquad) };
(["B_MRAP_01_hmg_F", [1540, -1500] call AIC_T_at] call AIC_T_veh) params ["_car", "_carG"];
_car setDir 90;
private _attack = [west, [1500, 1500] call AIC_T_at, 8] call AIC_T_squad;
private _theirs = [];
for "_i" from 0 to 2 do { _theirs pushBack ([east, _pos getPos [170, 240 + 30 * _i], 6] call AIC_T_realSquad) };
{ { _x allowDamage false; _x disableAI "PATH" } forEach units _x } forEach _theirs;
{ { _x allowDamage false } forEach units _x } forEach (_squads + [_carG]);
_car allowDamage false;
sleep 0.5;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c, true] call AIC_fnc_garrisonCycle;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
{
    private _r = _x call _fnc_rec;
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _village get "id"], ["taskPos", _village get "pos"], ["home", _village get "id"], ["taskTime", time - 1000]];
} forEach (_squads + [_carG]);
{ (_attack call _fnc_rec) set _x } forEach [["task", "ATTACK"], ["objective", _main get "id"], ["taskPos", _main get "pos"], ["taskTime", time]];
[_c] call AIC_fnc_garrisonStatus;
_c set ["operation", createHashMapFromArray [
    ["n", 1], ["main", _main get "id"], ["supports", []], ["place", _village get "id"], ["start", time],
    ["men", createHashMapFromArray [[_main get "id", units _attack]]], ["lossShare", 0], ["reserveTo", ""], ["reserveWhy", ""]
]];
private _f = [_c] call AIC_fnc_feintCycle;
private _groups = _f getOrDefault ["groups", []];
[_id, _carG in _groups && { count _groups == 2 } && { (_f getOrDefault ["target", ""]) isEqualTo (_other get "id") }, format ["a gun car and a squad feint (%1)", _groups apply { [groupId _x, (_x call _fnc_rec) getOrDefault ["type", ""]] }]] call AIC_T_check;
if !(_carG in _groups) exitWith {};
AIC_T_fsShots = [0, 0];
_car addEventHandler ["Fired", { AIC_T_fsShots set [0, (AIC_T_fsShots select 0) + 1] }];
{ { _x addEventHandler ["Fired", { AIC_T_fsShots set [1, (AIC_T_fsShots select 1) + 1] }] } forEach units _x } forEach (_groups - [_carG]);

// --- two minutes under his eyes -----------------------------------------------------------------------------
private _spot = (_carG call _fnc_rec) get "taskPos";
private _t0 = time;
private _shown = -1;
private _carNear = 1e9;
private _footNear = 1e9;
private _next = time;
private _noticed = [-1, -1]; // when one of them first knew the car, the squad (s after it was in its place)
waitUntil {
    sleep 1;
    if (time >= _next) then {
        _next = time + 15;
        [_c] call AIC_fnc_updateGroups;
        // (what the men know the commander knows: the loop of this one is stopped)
        [_c] call AIC_fnc_gatherIntel;
        _f = [_c] call AIC_fnc_feintCycle;
        diag_log text format ["AIC_TEST|%1|TRACE|%2 s: %3, car %4 m from the middle, %5 km/h, %6 %7, knows %8 enemies, shots %9", _id, round (time - _t0), _f getOrDefault ["state", "over"], round (_car distance2D _pos), round speed _car, combatMode _carG, behaviour (driver _car),
            { (_carG knowsAbout _x) > 1.5 } count (_theirs apply { leader _x }), AIC_T_fsShots];
    };
    if (_shown < 0 && { (_car distance2D _spot) < 50 }) then { _shown = time };
    if (_shown >= 0) then { _carNear = _carNear min (_car distance2D _pos); { { _footNear = _footNear min (_x distance2D _pos) } forEach units _x } forEach (_groups - [_carG]) };
    if (_shown >= 0) then {
        {
            private _who = _x;
            if ((_noticed select _forEachIndex) < 0 && { (_theirs findIf { private _g = _x; (_who findIf { (_g knowsAbout _x) > 1.5 }) >= 0 }) >= 0 }) then { _noticed set [_forEachIndex, round (time - _shown)] };
        } forEach [[_car], flatten ((_groups - [_carG]) apply { units _x })];
    };
    time - _t0 > 600 || { count _f == 0 } || { _shown >= 0 && { time - _shown > 120 } }
};
[_id, _shown >= 0 && { count _f > 0 }, format ["the car is at its place after %1 s, %2 m from the middle, and the feint goes on", round (_shown - _t0), round (_spot distance2D _pos)]] call AIC_T_check;
[_id, (AIC_T_fsShots select 0) > 20, format ["it fires at them (%1 shots, the squad %2)", AIC_T_fsShots select 0, AIC_T_fsShots select 1]] call AIC_T_check;
[_id, _carNear > (_spot distance2D _pos) - AIC_FEINT_CLOSER && { _footNear > 450 }, format ["for two minutes it does not go for them: nearest %1 m from the middle, the squad %2 m", round _carNear, round _footNear]] call AIC_T_check;
[_id, selectMax _noticed >= 0, format ["they notice it there: the car after %1 s, the squad after %2 s (-1: never)", _noticed select 0, _noticed select 1]] call AIC_T_check;

// --- too near all the same ----------------------------------------------------------------------------------
if (count _f == 0) exitWith {};
private _in = _pos getPos [(_spot distance2D _pos) - AIC_FEINT_CLOSER - 80, _pos getDir _spot];
_car setPosATL [_in select 0, _in select 1, 0.2];
sleep 1;
private _was = _car distance2D _spot;
[_c] call AIC_fnc_feintCycle;
_t0 = time;
waitUntil { sleep 1; time - _t0 > 60 || { (_car distance2D _spot) < 60 } };
[_id, (_car distance2D _spot) < 60, format ["180 m too near it drives back to its place (%1 m from it, now %2 m, %3 s)", round _was, round (_car distance2D _spot), round (time - _t0)]] call AIC_T_check;
AIC_T_fsShots = nil;
