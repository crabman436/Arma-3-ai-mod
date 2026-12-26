// squads that change to a headless client while something else happens to them (runner HC=1):
// 1. a squad with a truck behind it (setting "walkFirst") and a car whose way round the enemy is still looked for
//    stay on the server until that is over
// 2. a squad is not cut in halves while it changes, and two halves (setting "wholeSquads") are not put together then,
//    but when they are there
// 3. an order right after the hand-over: the way round a held place (setting "walkRound") is asked about when the
//    squad is there, and the client has the point as its waypoint
// 4. a squad on the client that marches gets into the truck that came after it, all of them
// 4 minutes at most
// needs: HC=1
#include "\z\aic\addons\main\script_component.hpp"

private _id = "HCTHIRD";
if ((missionNamespace getVariable ["AIC_T_HC", 0]) < 1) exitWith { [_id, "no headless client in this run (HC=0)"] call AIC_T_skip; };
private _n = [] call AIC_T_waitHC;
[_id, _n >= 1, format ["%1 headless client(s) connected", _n]] call AIC_T_check;
if (_n < 1) exitWith {};
{ (_x select 0) setFriend [_x select 1, 0] } forEach [[west, east], [east, west]];

private _c = [west, [
    ["orderDelay", 0], ["wholeSquads", true], ["dynamicSquads", true], ["walkRound", true], ["walkFirst", true], ["arriveTogether", false], ["safeRoads", false],
    ["manageGarrisons", false], ["fortifyObjectives", false], ["useQRF", false], ["manageDynSim", false], ["cacheDistance", 0], ["useMorale", false], ["operations", false],
    ["useAir", false], ["useParadrop", false], ["useAirlift", false], ["stagedAssaults", false], ["transportMinDistance", 1200], ["jevEnabled", false]
]] call AIC_T_cmd;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_know = { sleep 1; [_c] call AIC_fnc_registerGroups; [_c] call AIC_fnc_updateGroups };
private _fnc_there = { // on the client and settled there
    params ["_groups"];
    private _t = time;
    private _fnc_all = { (_groups findIf { local _x || { _x getVariable ["AIC_resettle", false] } }) < 0 };
    waitUntil { sleep 0.5; call _fnc_all || { time - _t > 40 } };
    call _fnc_all
};
private _fnc_place = {
    params ["_at", "_name", "_r", "_owner"];
    private _o = [_c, _at, _name, _r, 1, "MARKER"] call AIC_fnc_addObjective;
    _o set ["owner", _owner];
    _o
};
private _fnc_gone = { { { deleteVehicle _x } forEach (units _x) } forEach _this; sleep 0.5 };

// --- 1. who stays ------------------------------------------------------------------------------------------
private _walks = [west, [0, 0] call AIC_T_at, 6] call AIC_T_squad;
(["B_MRAP_01_hmg_F", [60, 0] call AIC_T_at] call AIC_T_veh) params ["_car", "_carG"];
call _fnc_know;
(_walks call _fnc_rec) set ["rideMeet", [grpNull, time, "ATTACK", [0, 0, 0], ""]];
_c set ["roadsAsked", [createHashMapFromArray [["group", _carG]]]];
private _moved = [_c] call AIC_fnc_hcBalance;
[_id, _moved == 0 && { local _walks } && { local _carG }, format ["a squad with a truck behind it and a car that waits for its way stay on the server (moved %1)", _moved]] call AIC_T_check;
(_walks call _fnc_rec) deleteAt "rideMeet";
_c set ["roadsAsked", []];
_moved = [_c] call AIC_fnc_hcBalance;
private _ok = [[_walks, _carG]] call _fnc_there;
[_id, _moved == 2 && { _ok }, format ["and go to the client when that is over (moved %1)", _moved]] call AIC_T_check;
[_walks, _carG] call _fnc_gone;
deleteVehicle _car;

// --- 2. the halves of a squad ------------------------------------------------------------------------------
private _pos = [-2500, 0] call AIC_T_at;
private _town = [_pos, "HcTown", 200, west] call _fnc_place;
private _tid = _town get "id";
private _eight = [west, _pos getPos [150, 0], 8] call AIC_T_squad;
call _fnc_know;
private _cut = [grpNull];
isNil {
    _moved = [_c] call AIC_fnc_hcBalance;
    _cut = [_c, _eight, 2] call AIC_fnc_splitGroup;
};
_ok = [[_eight]] call _fnc_there;
[_id, _moved == 1 && { _cut isEqualTo [] } && { _ok } && { count (units _eight) == 8 } && { ((units _eight) findIf { owner _x != groupOwner _eight }) < 0 },
    format ["a squad that is handed over is not cut in halves (moved %1, new teams %2, owners %3)", _moved, _cut, (units _eight) apply { owner _x }]] call AIC_T_check;
[_eight] call _fnc_gone;
private _a = [west, _pos, 8] call AIC_T_squad;
call _fnc_know;
private _b = ([_c, _a, 2, (units _a) select [4, 4], true] call AIC_fnc_splitGroup) param [0, grpNull];
[_id, !isNull _b && { count (units _b) == 4 }, "setup: a squad in two halves"] call AIC_T_check;
if (isNull _b) exitWith {};
private _men = (units _a) + (units _b);
private _fnc_ready = { // a minute after the capture
    _town set ["takenTime", time - 60];
    {
        private _r = _x call _fnc_rec;
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _tid], ["taskPos", +_pos], ["taskTime", time - 100], ["lastEngaged", -1e6], ["teamTime", time - 60], ["staged", false]];
    } forEach ([_a, _b] select { !isNull _x });
};
private _merged = -1;
isNil {
    call _fnc_ready;
    _moved = [_c] call AIC_fnc_hcBalance;
    _merged = [_c] call AIC_fnc_teamCycle;
};
[_id, _moved == 2 && { _merged == 0 }, format ["both halves are handed over (%1), nobody puts them together in that moment (%2 merges)", _moved, _merged]] call AIC_T_check;
_ok = [[_a, _b]] call _fnc_there;
private _hc = groupOwner _a;
[_id, _ok && { count (units _a) == 4 } && { count (units _b) == 4 } && { (_men findIf { owner _x != _hc }) < 0 }, format ["all eight are on the client in their two halves (owners %1)", _men apply { owner _x }]] call AIC_T_check;
isNil {
    call _fnc_ready;
    _merged = [_c] call AIC_fnc_teamCycle;
};
sleep 4;
private _whole = [_a, _b] select { !isNull _x && { ({ alive _x } count (units _x)) == 8 } };
[_id, _merged == 1 && { count _whole == 1 } && { (_men findIf { !alive _x || { owner _x != _hc } }) < 0 }, format ["there they are one squad again (%1 merge, owners %2)", _merged, _men apply { owner _x }]] call AIC_T_check;
[_a, _b] call _fnc_gone;

// --- 3. the way round a held place --------------------------------------------------------------------------
private _from = [2500, -2500] call AIC_T_at;
private _held = [_from vectorAdd [60, 650, 0], "HcHeld", 100, east] call _fnc_place;
private _goal = [_from vectorAdd [0, 1300, 0], "HcGoal", 100, west] call _fnc_place;
private _g = [west, _from, 6] call AIC_T_squad;
{ _x allowDamage false } forEach (units _g);
call _fnc_know;
private _fnc_via = { ((_g call _fnc_rec) getOrDefault ["walkRound", []]) param [2, []] };
private _early = [];
isNil {
    _moved = [_c] call AIC_fnc_hcBalance;
    [_c, _g, "DEFEND", _goal get "pos", _goal get "id", true] call AIC_fnc_issueOrder;
    [_c] call AIC_fnc_monitorOrders;
    _early = call _fnc_via;
};
[_id, _moved == 1 && { _early isEqualTo [] }, format ["an order in the moment of the hand-over (moved %1): nobody asks for a way round yet (%2)", _moved, _early]] call AIC_T_check;
_ok = [[_g]] call _fnc_there;
[_c] call AIC_fnc_monitorOrders;
private _via = call _fnc_via;
[_id, _ok && { _via isNotEqualTo [] }, format ["on the client it gets its way round (%1)", _via]] call AIC_T_check;
sleep 3;
AIC_T_hcWp = nil;
[[_g], {
    params ["_grp"];
    AIC_T_hcWp = [local _grp, waypointPosition [_grp, currentWaypoint _grp]];
    publicVariableServer "AIC_T_hcWp";
}] remoteExec ["call", groupOwner _g];
private _t = time;
waitUntil { sleep 0.5; !isNil "AIC_T_hcWp" || { time - _t > 20 } };
private _wp = if (isNil "AIC_T_hcWp") then { [false, [0, 0, 0]] } else { AIC_T_hcWp };
[_id, (_wp select 0) && { _via isNotEqualTo [] } && { ((_wp select 1) distance2D _via) < 5 }, format ["and the client walks to that point ([local, waypoint]: %1)", _wp]] call AIC_T_check;
AIC_T_hcWp = nil;
if (_via isNotEqualTo []) then {
    private _d = (leader _g) distance2D _via;
    _t = time;
    waitUntil { sleep 1; ((leader _g) distance2D _via) < _d - 60 || { time - _t > 60 } };
    [_id, ((leader _g) distance2D _via) < _d - 60, format ["it has come %1 m nearer to it after %2 s", round (_d - ((leader _g) distance2D _via)), round (time - _t)]] call AIC_T_check;
};
[_g] call _fnc_gone;
{ _x set ["owner", sideUnknown] } forEach [_held, _goal];

// --- 4. into the truck that came after it ---------------------------------------------------------------------
private _aim = [0, 3400] call AIC_T_at;
private _obj = [_aim, "HcAim", 150, east] call _fnc_place;
private _s = [west, [0, -600] call AIC_T_at, 6] call AIC_T_squad;
call _fnc_know;
_moved = [_c] call AIC_fnc_hcBalance;
_ok = [[_s]] call _fnc_there;
(["B_Truck_01_transport_F", [0, -3400] call AIC_T_at] call AIC_T_veh) params ["_v", "_tG"];
call _fnc_know;
(_tG call _fnc_rec) set ["task", "IDLE"];
[_c, _s, "ATTACK", _aim, _obj get "id"] call AIC_fnc_issueOrder;
[_id, _ok && { "rideMeet" in (_s call _fnc_rec) } && { !local _s }, format ["setup: a squad of the client marches (moved %1), a truck drives after it (task %2)", _moved, (_s call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
_v setPosATL ((getPosATL leader _s) getPos [150, 180]);
[_c] call AIC_fnc_meetCycle;
[_id, ((_s call _fnc_rec) getOrDefault ["task", ""]) isEqualTo "TRANSPORTED", format ["it halts for the truck (task %1)", (_s call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
_t = time;
private _next = 0;
waitUntil {
    sleep 0.5;
    if (time >= _next) then {
        _next = time + 5;
        [_c] call AIC_fnc_registerGroups;
        [_c] call AIC_fnc_updateGroups;
        [_c] call AIC_fnc_transportCycle;
    };
    ((units _s) findIf { alive _x && { objectParent _x isNotEqualTo _v } }) < 0 || { time - _t > 120 }
};
[_id, ((units _s) findIf { objectParent _x isNotEqualTo _v }) < 0 && { count (units _s) == 6 }, format ["all six are aboard after %1 s (%2 of %3)", round (time - _t), { objectParent _x isEqualTo _v } count (units _s), count (units _s)]] call AIC_T_check;
[_s, _tG] call _fnc_gone;
deleteVehicle _v;
