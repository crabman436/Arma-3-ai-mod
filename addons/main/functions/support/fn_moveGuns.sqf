/*
 * Name: AIC_fnc_moveGuns
 * Description:
 *   A battery changes position after a fire mission (setting "gunsMove"),
 *   before the enemy's guns answer. Started by AIC_fnc_fireMission, waits
 *   until the last round is away, and for the rest of a smoke screen that has
 *   been begun ("smokeRequests"), AIC_GUN_STAY s at most. With setting
 *   "gunsLeaveAtOnce" off also after the fire before an assault ("prepFired")
 *   for the assault's smoke, until AIC_GUN_SMOKE_WAIT s after the last round
 *   has landed (without smoke rounds on board only until then); on, another battery lays it, or this one from its new
 *   position. It takes no other
 *   mission than smoke then (AIC_fnc_artyGuns). Vehicles drive AIC_GUN_DRIVE m to another
 *   flat spot; a mortar or gun on the ground is taken down, carried
 *   AIC_GUN_WALK m by its crew (hidden meanwhile, the gunner has a pack on
 *   his back) and set up again with the ammunition it had. The new spot is
 *   within AIC_GUN_AREA m of the first position, not nearer to a known
 *   enemy than that one, and no enemy is known within 500 m of it. The guns
 *   are busy (gun variable "AIC_gunBusy") until they stand again. Group
 *   variables "AIC_gunsMoving", "AIC_gunHome" (first position), "AIC_gunsCarried"
 *   (the guns that are taken down: AIC_fnc_assaultCycle waits for them).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the battery
 *   2: ARRAY   - the guns that fire
 *   3: NUMBER  - rounds each of them fires
 *
 * Returns:
 *   Nothing (scheduled)
 *
 * Example:
 *   [_cmd, _group, _guns, 4] spawn AIC_fnc_moveGuns;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_guns", [], [[]]], ["_rounds", 1, [0]]];

if (!isServer || {isNull _group} || {_guns isEqualTo []} || {_group getVariable ["AIC_gunsMoving", false]}) exitWith {};
_group setVariable ["AIC_gunsMoving", true];

private _begun = time;
private _missions = (units _group) apply {private _v = objectParent _x; [_v, if (isNull _v) then {0} else {_v getVariable ["AIC_gunMission", 0]}]};
// the last round of every gun (or as long as the slowest would need)
private _until = time + 20 + 12 * _rounds;
private _start = _guns apply {[_x, [_x] call AIC_fnc_gunRounds]};
waitUntil {
    sleep 1;
    time > _until || {(_start findIf {_x params ["_g", "_n"]; alive _g && {(_n - ([_g] call AIC_fnc_gunRounds)) < _rounds}}) < 0}
};
sleep 1;
// the fire before an assault: the assault goes in when it has landed, and wants
// its smoke then, not when the guns stand again (setting "gunsLeaveAtOnce" off: who
// waits here is what the enemy's guns answer)
private _prep = _cmd getOrDefault ["prepFired", []];
// (rocket launchers have no smoke to lay: they wait for no screen, only until their last round is down)
private _smokes = ([_group, false, "SMOKE"] call AIC_fnc_artyGuns) isNotEqualTo [];
if (!(([_cmd, "gunsLeaveAtOnce"] call AIC_fnc_getSetting) isEqualTo true) && {count _prep >= 3} && {(abs (_begun - (_prep select 1))) < 5} && {([_cmd, "useSmoke"] call AIC_fnc_getSetting) isEqualTo true}) then {
    _prep params ["_prepAt", "_shot", "_lands"];
    private _fnc_smokeDue = {
        private _a = ((values (_cmd getOrDefault ["assaults", createHashMap])) select {((_x getOrDefault ["pos", [0, 0, 0]]) distance2D _prepAt) < 50}) param [0, createHashMap];
        // (just gone in: it asks for the smoke in a moment)
        (_a getOrDefault ["state", ""]) isEqualTo "STAGE" || {(time - (_a getOrDefault ["goTime", -1e6])) < 10} || {
            ((_cmd getOrDefault ["smokeRequests", []]) findIf {(_x param [2, ""]) isEqualTo (_a getOrDefault ["id", "-"]) && {!((_x param [3, false]) isEqualTo true)}}) >= 0
        }
    };
    private _wait = [0, AIC_GUN_SMOKE_WAIT] select _smokes;
    waitUntil {sleep 1; time > (_shot + _lands + _wait) || {!(call _fnc_smokeDue)}};
    waitUntil {sleep 1; !_smokes || {time > (_cmd getOrDefault ["lastSmokeTime", -1]) + 20}};
};
// half a smoke screen hides nobody: the battery lays the rest of it first
private _fnc_screen = {((_cmd getOrDefault ["smokeRequests", []]) findIf {_x isEqualType [] && {(_x param [3, false]) isEqualTo true}}) >= 0};
if (_smokes && {call _fnc_screen}) then {
    private _stay = time + AIC_GUN_STAY;
    waitUntil {sleep 2; time > _stay || {!(call _fnc_screen)}};
    waitUntil {sleep 1; time > (_cmd getOrDefault ["lastSmokeTime", -1]) + 20};
};
// whatever smoke it was given in the meantime is laid to the end
waitUntil {
    sleep 1;
    (_missions findIf {_x params ["_g", "_nr"]; alive _g && {(_g getVariable ["AIC_gunMission", 0]) != _nr} && {(_g getVariable ["AIC_gunBusy", -1]) >= time}}) < 0
};
if (isNull _group) exitWith {};

private _all = [];
{
    private _v = objectParent _x;
    if (!isNull _v && {alive _v} && {getNumber (configOf _v >> "artilleryScanner") == 1}) then {_all pushBackUnique _v};
} forEach (units _group);
private _leader = [_group] call AIC_fnc_groupLeader;
private _drive = _all select {!(_x isKindOf "StaticWeapon") && {canMove _x} && {alive driver _x} && {fuel _x > 0.02}};
private _carry = _all select {_x isKindOf "StaticWeapon" && {alive gunner _x}};
if (isNull _leader || {_drive isEqualTo [] && {_carry isEqualTo []}}) exitWith {_group setVariable ["AIC_gunsMoving", nil]};

private _from = getPosATL _leader;
_from set [2, 0];
private _home = _group getVariable ["AIC_gunHome", []];
private _onWheels = _drive isNotEqualTo [];
([[AIC_GUN_WALK], [AIC_GUN_DRIVE]] select _onWheels) params ["_far"];
// (taken somewhere else by an order or by hand: that is its place now)
if (_home isEqualTo [] || {(_from distance2D _home) > 2 * (AIC_GUN_AREA max (_far * 1.5))}) then {_home = _from; _group setVariable ["AIC_gunHome", _home]};
private _area = AIC_GUN_AREA max (_far * 1.5);
private _threat = [_cmd, _home, 6000] call AIC_fnc_nearestThreat;
private _size = [3, 8] select _onWheels;

private _to = [];
private _dir = if (_threat isEqualTo []) then {random 360} else {(_threat getDir _from) + 90 * selectRandom [-1, 1]};
{
    private _p = _from getPos [_far * (0.8 + random 0.5), _dir + _x];
    _p set [2, 0];
    if (
        !surfaceIsWater _p && {(_p distance2D _home) <= _area}
        && {(_p isFlatEmpty [_size, -1, 0.35, _size, 0, false]) isNotEqualTo []}
        && {_threat isEqualTo [] || {(_p distance2D _threat) >= (_home distance2D _threat) - 50}}
        && {([_cmd, _p, 500] call AIC_fnc_nearestThreat) isEqualTo []}
    ) exitWith {_to = _p};
} forEach [0, 25, -25, 50, -50, 75, -75, 100, -100, 130, -130, 160, -160, 180, 10, -10, 35, -35, 60, -60, 115, -115, 145, -145];
if (_to isEqualTo []) exitWith {_group setVariable ["AIC_gunsMoving", nil]};

private _began = time;
private _limit = _began + 60 + _far * ([1, 0.4] select _onWheels);
{_x setVariable ["AIC_gunBusy", _limit + 60]} forEach _all;
[_cmd, _group, false] call AIC_fnc_setGroupSim;

// ---------------------------------------------------------------- taken down
private _packs = [];
_group setVariable ["AIC_gunsCarried", _carry];
{
    private _gun = _x;
    private _man = gunner _gun;
    private _dirGun = getDir _gun;
    [_man, "batch", [["unassignVehicle"], ["moveOut"]]] call AIC_fnc_do;
    private _pack = (getArray (configOf _gun >> "assembleInfo" >> "dissasembleTo")) param [0, ""];
    if (backpack _man isNotEqualTo "" || {!isClass (configFile >> "CfgVehicles" >> _pack)}) then {_pack = ""};
    _packs pushBack [_gun, _man, _dirGun, _pack];
} forEach _carry;
if (_packs isNotEqualTo []) then {
    sleep 6;
    {
        _x params ["_gun", "_man", "", "_pack"];
        if (!alive _man) then {continue};
        _gun hideObjectGlobal true;
        _gun enableSimulationGlobal false;
        if (_pack isNotEqualTo "") then {_man addBackpackGlobal _pack};
    } forEach _packs;
};

// ---------------------------------------------------------------- on the way
[_group] call AIC_fnc_clearWaypoints;
private _wp = _group addWaypoint [_to, 0];
_wp setWaypointType "MOVE";
_wp setWaypointBehaviour (["SAFE", "AWARE"] select (_carry isNotEqualTo []));
_wp setWaypointSpeed "FULL";
_wp setWaypointCompletionRadius ([10, 30] select _onWheels);
_group setCurrentWaypoint _wp;
private _near = [12, 45] select _onWheels;
waitUntil {
    sleep 2;
    private _l = [_group] call AIC_fnc_groupLeader;
    isNull _l || {time > _limit} || {(_l distance2D _to) < _near && {(vectorMagnitude velocity vehicle _l) < 1}}
};
if (!isNull _group) then {[_group] call AIC_fnc_clearWaypoints};
if (_onWheels) then {
    private _still = time + 25;
    waitUntil {sleep 1; time > _still || {(_drive findIf {alive _x && {(vectorMagnitude velocity _x) > 0.5}}) < 0}};
};

// ---------------------------------------------------------------- set up again
{
    _x params ["_gun", "_man", "_dirGun", "_pack"];
    // (its man is dead: somebody else of the crew, else it lies where he fell)
    private _by = _man;
    if (!alive _by) then {_by = ((units _group) select {alive _x && {isNull objectParent _x}}) param [0, objNull]};
    if (!alive _by || {isObjectHidden _gun}) then {
        private _p = getPosATL ([_by, _man] select (isNull _by));
        if ((_p select 0) != 0) then {
            private _q = _p getPos [2.5, _dirGun];
            _gun setDir _dirGun;
            _gun setVectorUp surfaceNormal _q;
            _gun setPosATL [_q select 0, _q select 1, 0];
        };
    };
    _gun enableSimulationGlobal true;
    _gun hideObjectGlobal false;
    if (_pack isNotEqualTo "" && {backpack _man isEqualTo _pack}) then {
        removeBackpackGlobal _man;
        // (not both in one frame)
        sleep 0.5;
    };
    if (alive _by) then {
        [_by, "batch", [["assignAsGunner", _gun], ["moveInGunner", _gun]]] call AIC_fnc_do;
    };
} forEach _packs;
if (_packs isNotEqualTo []) then {sleep 8};

{_x setVariable ["AIC_gunBusy", -1]} forEach _all;
if (isNull _group) exitWith {};
_group setVariable ["AIC_gunsMoving", nil];
_group setVariable ["AIC_gunsCarried", nil];
private _l = [_group] call AIC_fnc_groupLeader;
["%1: %2 changed position after its fire mission, %3 m in %4 s", [_cmd getOrDefault ["side", sideUnknown], groupId _group, round (_from distance2D _l), round (time - _began)]] call AIC_fnc_log;
