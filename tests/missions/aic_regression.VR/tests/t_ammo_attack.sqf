// a squad with little ammunition before an attack (setting "ammoBeforeAttack"): a truck comes to the
// assembly area and the assault waits for it, but never longer than for its last squads, not in a joint
// start, not once the guns fire or it is shot at; without a truck it goes, that squad in the reserve if two
// others go in. In a place just taken a truck comes already below 70 %, if it gets there in time
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AMMOATTACK";
private _c = [west, [
    ["squadAmmo", true], ["ammoBeforeAttack", true], ["useAir", false], ["useTransport", false], ["useArtillery", false], ["useMorale", false], ["useRecon", false],
    ["jevEnabled", false], ["orderDelay", 0], ["useHeadlessClients", false], ["nightAssaults", false], ["blockAssaults", false], ["operations", false],
    ["cacheDistance", 0], ["supplyPoints", false], ["safeRoads", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _base = [_c, [-1500, 0] call AIC_T_at, "AaBase", 300, 1, "MARKER"] call AIC_fnc_addObjective;
_base set ["owner", west];
private _town = [_c, [1500, 0] call AIC_T_at, "AaTown", 200, 1, "MARKER"] call AIC_fnc_addObjective;
{ _town set _x } forEach [["owner", east], ["urban", false], ["attackNeed", 5], ["attackAsk", 14], ["attackFull", 400]];
private _tid = _town get "id";
private _tPos = _town get "pos";

// two men each stand for a squad: how strong it is and what it has left comes from its record
// (they stay where they are put: the way of an attack begins with a point halfway, and they would go back to it)
private _groups = [];
for "_i" from 0 to 3 do { _groups pushBack ([west, [-1500, _i * 30 - 60] call AIC_T_at, 2] call AIC_T_squad) };
{ { _x disableAI "MOVE"; _x allowDamage false } forEach units _x } forEach _groups;
(["B_Truck_01_ammo_F", [-1200, 100] call AIC_T_at] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_squadAmmoCycle;
private _gd = _c get "groupData";
private _recs = _groups apply { _gd getOrDefault [hashValue _x, createHashMap] };
private _tr = _gd getOrDefault [hashValue _tg, createHashMap];
if ((_recs findIf { count _x == 0 }) >= 0 || { count _tr == 0 }) exitWith { [_id, false, "setup: four squads and the truck under command"] call AIC_T_check };
private _truckAt = getPosATL _truck;
waitUntil { sleep 1; time > 60 };

private _a = createHashMap;
private _errand = { (_tr getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] };
private _fnc_truckHome = {
    if (count (_tr getOrDefault ["errand", createHashMap]) > 0) then { [_c, _tr] call AIC_fnc_errandEnd };
    [_tr] call AIC_fnc_setIdle;
    _tr set ["task", "IDLE"];
    _truck setPosATL _truckAt;
    _truck setFuel 1;
    _truck setAmmoCargo 1;
};
// _count squads in place at the assembly area, the first of them with _left of its ammunition
private _fnc_case = {
    params ["_count", "_left", ["_since", 20]];
    call _fnc_truckHome;
    _c set ["assaults", createHashMap];
    _town deleteAt "failedUntil";
    {
        private _r = _x;
        { _r deleteAt _x } forEach ["stageWay", "final", "airAssault", "transportPhase", "phaseTime", "ammoDue", "consolidateUntil", "assaultRole"];
        { _r set _x } forEach [["task", "DEFEND"], ["objective", _base get "id"], ["taskPos", _base get "pos"], ["staged", false], ["lastHit", -1e6], ["lastEngaged", -1e6], ["type", "INF"], ["power", 8], ["ammo", 1], ["ammoAt", time]];
    } forEach _recs;
    { private _g = _x; { _x setPosATL (([-1500, _forEachIndex * 4 - 60] call AIC_T_at) vectorAdd [(_groups find _g) * 20, 0, 0]) } forEach units _g } forEach _groups;
    for "_i" from 0 to (_count - 1) do { [_c, _groups select _i, "ATTACK", _tPos, _tid, true] call AIC_fnc_issueOrder };
    _a = (_c get "assaults") getOrDefault [_tid, createHashMap];
    for "_i" from 0 to (_count - 1) do {
        private _at = (_recs select _i) getOrDefault ["stagePos", _tPos];
        { _x setPosATL [(_at select 0) + random 4, (_at select 1) + random 4, 0] } forEach units (_groups select _i);
    };
    (_recs select 0) set ["ammo", _left];
    _a set ["firstArrive", (time - _since) max 0];
};
private _fnc_look = {
    [_c] call AIC_fnc_squadAmmoCycle;
    [_c] call AIC_fnc_assaultCycle;
    _a getOrDefault ["state", "-"]
};
private _fnc_role = { (_a getOrDefault ["roles", createHashMap]) getOrDefault [hashValue (_groups select _this), ""] };
private _fnc_why = { format ["%1, '%2', truck '%3'", _a getOrDefault ["state", "-"], _a getOrDefault ["stagingReason", ""], call _errand] };

// --- setting off, and enough left ------------------------------------------------------------------------
_set set ["ammoBeforeAttack", false];
[2, 0.3] call _fnc_case;
private _now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (call _errand) isEqualTo "" } && { (0 call _fnc_role) isEqualTo "ASSAULT" }, format ["setting off: they go in, no truck (%1)", call _fnc_why]] call AIC_T_check;
_set set ["ammoBeforeAttack", true];
[2, 0.5] call _fnc_case;
_now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (call _errand) isEqualTo "" }, format ["half of it left: they go in at once (%1)", call _fnc_why]] call AIC_T_check;

// --- who does not wait --------------------------------------------------------------------------------------
[2, 0.3] call _fnc_case;
(_recs select 1) set ["lastHit", time];
_now = call _fnc_look;
[_id, _now isEqualTo "GO", format ["shot at in the assembly area: nobody waits for the truck (%1)", call _fnc_why]] call AIC_T_check;
[2, 0.3] call _fnc_case;
_a set ["prepTime", time];
_now = call _fnc_look;
[_id, _now isEqualTo "GO", format ["the guns have begun: nor then (%1)", call _fnc_why]] call AIC_T_check;
[2, 0.3] call _fnc_case;
_a set ["hHour", time];
_now = call _fnc_look;
[_id, _now isEqualTo "GO", format ["its hour is set: nor then (%1)", call _fnc_why]] call AIC_T_check;

// --- no truck ------------------------------------------------------------------------------------------------
[2, 0.3] call _fnc_case;
_truck setFuel 0;
_now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (0 call _fnc_role) isEqualTo "ASSAULT" } && { (1 call _fnc_role) isEqualTo "ASSAULT" }, format ["no truck can come: they go in, both, no squad by itself (%1; %2, %3)", call _fnc_why, 0 call _fnc_role, 1 call _fnc_role]] call AIC_T_check;
[4, 0.3] call _fnc_case;
_truck setFuel 0;
_now = call _fnc_look;
private _all = [0, 1, 2, 3] apply { _x call _fnc_role };
[_id, _now isEqualTo "GO" && { (_all select 0) isEqualTo "RESERVE" } && { ({ _x isEqualTo "ASSAULT" } count _all) == 2 }, format ["four squads: the one with little is the reserve (%1)", _all]] call AIC_T_check;
[2, 0.3] call _fnc_case;
(_recs select 1) set ["ammo", 0.3];
_truck setFuel 0;
_now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (0 call _fnc_role) isEqualTo "ASSAULT" } && { (1 call _fnc_role) isEqualTo "ASSAULT" }, format ["both have little: both go in (%1, %2)", 0 call _fnc_role, 1 call _fnc_role]] call AIC_T_check;

// --- in a place just taken -------------------------------------------------------------------------------------
[0, 0.6] call _fnc_case;
(_recs select 0) set ["consolidateUntil", time + 40];
[_c] call AIC_fnc_squadAmmoCycle;
private _short = call _errand;
(_recs select 0) set ["consolidateUntil", time + 170];
{ _x setPosATL ((_truckAt getPos [700 + random 4, 90])) } forEach units (_groups select 0);
[_c] call AIC_fnc_squadAmmoCycle;
private _long = call _errand;
call _fnc_truckHome;
(_recs select 0) deleteAt "consolidateUntil";
[_c] call AIC_fnc_squadAmmoCycle;
[_id, _short isEqualTo "" && { _long isEqualTo "AMMO" } && { (call _errand) isEqualTo "" }, format ["60 %1 left in a place just taken: no truck when it would be late ('%2'), one when it gets there in time ('%3'), none for a garrison ('%4')", "%", _short, _long, call _errand]] call AIC_T_check;

// --- the truck comes ----------------------------------------------------------------------------------------------
[2, 0.3] call _fnc_case;
_now = call _fnc_look;
[_id, _now isEqualTo "STAGE" && { (_a getOrDefault ["stagingReason", ""]) isEqualTo "ammunition" } && { (call _errand) isEqualTo "AMMO" }, format ["a truck sets out and they wait for it (%1)", call _fnc_why]] call AIC_T_check;
private _t = time;
private _full = -1;
waitUntil {
    sleep 4;
    _now = call _fnc_look;
    if (_full < 0 && { ((_recs select 0) get "ammo") == 1 }) then { _full = time - _t };
    _now isNotEqualTo "STAGE" || { time - _t > AIC_ASSAULT_MAX_WAIT }
};
[_id, _now isEqualTo "GO" && { _full > 0 } && { (0 call _fnc_role) isEqualTo "ASSAULT" }, format ["filled up after %1 s, they go in after %2 s, that squad as well (%3, %4)", round _full, round (time - _t), _now, 0 call _fnc_role]] call AIC_T_check;

// --- it turns back, or is lost: no other one for ten minutes, and nobody waits (AIC_fnc_errandPause) ------------------
private _fnc_paused = { count (_c getOrDefault ["errandPauses", []]) };
[2, 0.3] call _fnc_case;
_now = call _fnc_look;
private _first = call _fnc_why;
private _went = _now isEqualTo "STAGE" && { (call _errand) isEqualTo "AMMO" };
_tr set ["task", "IDLE"];
[_c] call AIC_fnc_squadAmmoCycle;
[_id, _went && { (call _fnc_paused) == 0 } && { (call _errand) isEqualTo "AMMO" }, format ["it got another order (%1): nothing has happened to it, one is sent again at once ('%2')", _first, call _errand]] call AIC_T_check;
[2, 0.3] call _fnc_case;
_now = call _fnc_look;
_went = _now isEqualTo "STAGE" && { (call _errand) isEqualTo "AMMO" };
if (_went) then { (_tr get "errand") set ["since", time - AIC_CONVOY_TIMEOUT - 1] };
_now = call _fnc_look;
[_id, _went && { _now isEqualTo "GO" } && { (call _errand) isEqualTo "" } && { (call _fnc_paused) == 1 }, format ["it turns back: no other one leaves for them, they go in (%1)", call _fnc_why]] call AIC_T_check;
[2, 0.3] call _fnc_case;
// (each attack gets an assembly area of its own, often farther from the last one than the pause reaches: the pause
// is put where this one gathers. How far it reaches is looked at below)
private _fnc_here = { { _x set [1, getPosATL (leader (_groups select 0))] } forEach (_c getOrDefault ["errandPauses", []]) };
call _fnc_here;
_now = call _fnc_look;
private _still = _now isEqualTo "GO" && { (call _errand) isEqualTo "" };
private _why = call _fnc_why;
{ _x set [2, time - 1] } forEach (_c getOrDefault ["errandPauses", []]);
[2, 0.3] call _fnc_case;
call _fnc_here;
_now = call _fnc_look;
[_id, _still && { _now isEqualTo "STAGE" } && { (call _errand) isEqualTo "AMMO" }, format ["nor for the next attack from there (%1); when the ten minutes are over one goes again (%2)", _why, call _fnc_why]] call AIC_T_check;

// --- not without end --------------------------------------------------------------------------------------------------
waitUntil { sleep 1; time > AIC_ASSAULT_MAX_WAIT + 10 };
[4, 0.3, AIC_ASSAULT_MAX_WAIT - 100] call _fnc_case;
_now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (call _errand) isEqualTo "AMMO" } && { ((_recs select 0) getOrDefault ["ammoDue", 0]) > time + 100 } && { (0 call _fnc_role) isEqualTo "RESERVE" },
    format ["100 s before the end of the wait, the truck needs %1 s: they do not wait for it (%2, %3)", round (((_recs select 0) getOrDefault ["ammoDue", 0]) - time), call _fnc_why, 0 call _fnc_role]] call AIC_T_check;
[4, 0.3, AIC_ASSAULT_MAX_WAIT + 5] call _fnc_case;
_now = call _fnc_look;
[_id, _now isEqualTo "GO" && { (call _errand) isEqualTo "AMMO" } && { (0 call _fnc_role) isEqualTo "RESERVE" }, format ["%1 s after the first arrival they go though the truck is on its way (%2, %3)", AIC_ASSAULT_MAX_WAIT + 5, call _fnc_why, 0 call _fnc_role]] call AIC_T_check;

// --- it dies with its crew, and its group is gone from the list at the next look -------------------------------------------
_c deleteAt "errandPauses";
[2, 0.3] call _fnc_case;
_now = call _fnc_look;
_went = _now isEqualTo "STAGE" && { (call _errand) isEqualTo "AMMO" };
private _to = (_tr getOrDefault ["errand", createHashMap]) getOrDefault ["pos", _tPos];
{ _x setDamage 1 } forEach (crew _truck);
_truck setDamage 1;
_gd deleteAt hashValue _tg;
_now = call _fnc_look;
private _spots = [[0, 0, 0], [200, 0, 0], [400, 0, 0]] apply { [_c, "AMMO", _to vectorAdd _x] call AIC_fnc_errandPause };
[_id, _went && { _now isEqualTo "GO" } && { _spots isEqualTo [true, true, false] } && { !([_c, "EVAC", _to] call AIC_fnc_errandPause) },
    format ["it is lost with its crew: they go in (%1), no other one there and 200 m beside it, but 400 m away (%2)", call _fnc_why, _spots]] call AIC_T_check;
