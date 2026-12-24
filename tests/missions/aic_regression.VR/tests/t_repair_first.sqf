// a damaged vehicle before the next attack (setting "repairBeforeAttack", AIC_fnc_repairFirst): an APC in a place we hold,
// half broken, with a service point at the base: the plan leaves it out and the squads go without it, and it is no ride
// for one of them; then it drives to the service point (AIC_fnc_resupplyCycle). It goes along when nobody can repair it,
// when its place is attacked or the enemy is near, after ten minutes, when it is whole, and with the setting off
#include "\z\aic\addons\main\script_component.hpp"

private _id = "REPAIRFIRST";
private _c = [west, [
    ["repairBeforeAttack", true], ["supplyPoints", true], ["useSupplyTrucks", true], ["manageGarrisons", false], ["useAir", false], ["useQRF", false], ["useMorale", false],
    ["useRecon", false], ["jevEnabled", false], ["aggression", 1], ["orderDelay", 0], ["useHeadlessClients", false], ["useArtillery", false], ["blockAssaults", false],
    ["nightAssaults", false], ["cacheDistance", 0], ["fortifyObjectives", false], ["manageDynSim", false], ["ridesForAttack", false], ["walkFirst", false]
]] call AIC_T_cmd;
// ("reserveRatio" is 0 from the first check on: without "manageGarrisons" the general keeps a share of everybody back,
// the cheapest first, and here that is the APC and one squad, whole or not. The log line before it shows that)
private _set = _c get "settings";
private _fnc_obj = {
    params ["_name", "_at", "_owner"];
    private _o = [_c, _at call AIC_T_at, _name, 200, 1, "MARKER"] call AIC_fnc_addObjective;
    { _o set _x } forEach [["owner", _owner], ["urban", false], ["ownerTime", time], ["reconTime", time], ["reconContacts", 0]];
    _o
};
private _base = ["RfBase", [-1500, 0], west] call _fnc_obj;
_base set ["isBase", true];
private _bay = [-1500, 60] call AIC_T_at;
private _fort = createHashMapFromArray [["service", _bay], ["serviceHas", ["REPAIR"]]];
_base set ["fort", _fort];
private _front = ["RfFront", [600, 0], west] call _fnc_obj;
private _town = ["RfTown", [2800, 0], east] call _fnc_obj;
_town set ["estPower", 5];
private _tid = _town get "id";

([("B_APC_Wheeled_01_cannon_F"), [600, 40] call AIC_T_at] call AIC_T_veh) params ["_apc", "_apcG"];
private _squads = [];
for "_i" from 0 to 5 do { _squads pushBack ([west, [540 + 40 * (_i % 3), -40 - 40 * floor (_i / 3)] call AIC_T_at, 6] call AIC_T_squad) };
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _rec = _gd getOrDefault [hashValue _apcG, createHashMap];
{
    private _r = _gd get (hashValue _x);
    { _r set _x } forEach [["task", "DEFEND"], ["objective", _front get "id"], ["taskPos", _front get "pos"], ["taskTime", time]];
} forEach ([_apcG] + _squads);
_c set ["stance", "OFFENSIVE"];
[_id, (_rec getOrDefault ["type", ""]) in ["MECH", "ARMOR", "MOTOR"] && { (_rec getOrDefault ["home", ""]) isNotEqualTo "-" } && { canMove _apc }, format ["an APC (%1) and six squads hold a place 2 km from the base", _rec getOrDefault ["type", ""]]] call AIC_T_check;

private _fnc_waits = { _rec deleteAt "repairLook"; [_c, _rec] call AIC_fnc_repairFirst };
private _fnc_new = { { _rec deleteAt _x } forEach ["repairWait", "repairLook"] };
private _fnc_plan = { // -> [the APC attacks, squads that do, what the APC gets]
    { _c deleteAt _x } forEach ["operation", "operationPause"];
    _c set ["assaults", createHashMap];
    _rec deleteAt "repairLook";
    { (_gd getOrDefault [hashValue _x, createHashMap]) deleteAt "opReserve" } forEach ([_apcG] + _squads);
    [_c] call AIC_fnc_scoreObjectives;
    [_c] call AIC_fnc_operationCycle;
    private _all = [_c] call AIC_fnc_allocateForces;
    private _go = _all select { (_x get "task") == "ATTACK" && { (_x get "objective") == _tid } };
    private _its = (_all select { (_x get "group") isEqualTo _apcG }) apply { format ["%1 %2", _x get "task", _x get "objective"] };
    [(_go findIf { (_x get "group") isEqualTo _apcG }) >= 0, { (_x get "group") in _squads } count _go, _its joinString ", "]
};
private _fnc_ride = { // is it found as a ride for the first squad
    { _rec deleteAt _x } forEach ["repairLook", "rideFailTime"];
    _c deleteAt "transportPool";
    ([_c, _squads select 0, _town get "pos"] call AIC_fnc_findTransport) isEqualTo _apcG
};

// --- whole, then damaged ------------------------------------------------------------------------
private _plan = call _fnc_plan;
diag_log text format ["AIC_TEST|%1|INFO|whole, with the usual reserve (%2): %3", _id, _set get "reserveRatio", _plan];
_set set ["reserveRatio", 0];
_plan = call _fnc_plan;
[_id, (_plan select 0) && { (_plan select 1) >= 2 } && { call _fnc_ride } && { !("repairWait" in _rec) }, format ["whole it joins the attack (%1) and is a ride for a squad", _plan]] call AIC_T_check;
_apc setDamage 0.5;
sleep 1;
_plan = call _fnc_plan;
private _ride = call _fnc_ride;
[_id, !(_plan select 0) && { (_plan select 1) >= 2 } && { !_ride } && { "repairWait" in _rec }, format ["half broken, with a service point at the base: the squads go without it (%1), and it is no ride (%2)", _plan, _ride]] call AIC_T_check;
_set set ["repairBeforeAttack", false];
_plan = call _fnc_plan;
_ride = call _fnc_ride;
[_id, (_plan select 0) && { _ride }, format ["off: it goes along as it is (%1, a ride %2)", _plan, _ride]] call AIC_T_check;
_set set ["repairBeforeAttack", true];

// --- when it does not wait ----------------------------------------------------------------------
call _fnc_new;
private _yes = call _fnc_waits;
_rec set ["repairWait", time - AIC_REPAIR_HOLD - 1];
private _late = call _fnc_waits;
_rec set ["repairWait", time - AIC_REPAIR_AGAIN - 1];
private _again = call _fnc_waits;
[_id, [_yes, _late, _again] isEqualTo [true, false, true], format ["it waits %1 s at most, and again after %2 s (%3)", AIC_REPAIR_HOLD, AIC_REPAIR_AGAIN, [_yes, _late, _again]]] call AIC_T_check;

call _fnc_new;
{ _front set _x } forEach [["owner", sideUnknown], ["prevOwner", west]];
private _attacked = call _fnc_waits;
{ _front set _x } forEach [["owner", west], ["prevOwner", west]];
_c set ["knownEnemies", [createHashMapFromArray [["pos", (getPosATL _apc) getPos [300, 90]], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
private _near = call _fnc_waits;
_c set ["knownEnemies", [createHashMapFromArray [["pos", _bay getPos [200, 270]], ["lastSeen", time], ["type", "INF"], ["power", 4], ["group", grpNull]]]];
private _atPoint = call _fnc_waits;
_c set ["knownEnemies", []];
private _calm = call _fnc_waits;
[_id, [_attacked, _near, _atPoint, _calm] isEqualTo [false, false, false, true], format ["not when its place is attacked, with the enemy near it or near the service point (%1), only when all is calm (%2)", [_attacked, _near, _atPoint], _calm]] call AIC_T_check;

// --- who repairs it -------------------------------------------------------------------------------
call _fnc_new;
_fort set ["serviceHas", ["AMMO"]];
private _nobody = call _fnc_waits;
([("B_Truck_01_Repair_F"), [-900, 0] call AIC_T_at] call AIC_T_veh) params ["_truck", "_truckG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _tRec = _gd getOrDefault [hashValue _truckG, createHashMap];
private _truckThere = call _fnc_waits;
call _fnc_new;
_tRec set ["task", "TOW"];
private _busy = call _fnc_waits;
_tRec set ["task", "SUPPLY"];
_tRec set ["supplyTarget", _apc];
private _coming = call _fnc_waits;
[_id, [_nobody, _truckThere, _busy, _coming] isEqualTo [false, true, false, true], format ["nobody can repair it: it does not wait (%1); a repair truck 1.5 km away (%2, damage %5), one with another job (%3), one on its way to it (%4)", _nobody, _truckThere, _busy, _coming, damage _apc]] call AIC_T_check;
_tRec set ["task", "IDLE"];
deleteVehicle _truck;
{ deleteVehicle _x } forEach units _truckG;

// (an armed one that carries supplies itself is not sent to a service point, and no truck comes to it there)
_fort set ["serviceHas", ["REPAIR"]];
([("B_APC_Tracked_01_CRV_F"), [660, 40] call AIC_T_at] call AIC_T_veh) params ["_crv", "_crvG"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _cRec = _gd getOrDefault [hashValue _crvG, createHashMap];
{ _cRec set _x } forEach [["task", "DEFEND"], ["objective", _front get "id"], ["taskPos", _front get "pos"], ["taskTime", time], ["lastEngaged", time - 200]];
_crv setDamage 0.5;
sleep 1;
private _own = [_c, _cRec] call AIC_fnc_repairFirst;
private _hold = _rec getOrDefault ["resupplyTry", -1e6];
_rec set ["resupplyTry", time];
[_c] call AIC_fnc_resupplyCycle;
_rec set ["resupplyTry", _hold];
[_id, count _cRec > 0 && { ([_crv] call AIC_fnc_supplyRoles) isNotEqualTo [] } && { !_own } && { (_cRec getOrDefault ["task", ""]) isEqualTo "DEFEND" }, format ["a recovery vehicle (%1, only transport %2) does not wait for a service point it is not sent to (%3, %4)", [_crv] call AIC_fnc_supplyRoles, _cRec getOrDefault ["transportOnly", false], _own, _cRec getOrDefault ["task", ""]]] call AIC_T_check;
deleteVehicle _crv;
{ deleteVehicle _x } forEach units _crvG;

// --- and it really is sent there, and whole again it is free ------------------------------------------
call _fnc_new;
private _w = call _fnc_waits;
_rec set ["lastEngaged", time - 200];
[_c] call AIC_fnc_resupplyCycle;
[_id, _w && { (_rec getOrDefault ["task", ""]) isEqualTo "RESUPPLY" }, format ["while it waits it is sent to the service point (%1, %2)", _w, _rec getOrDefault ["task", ""]]] call AIC_T_check;
_rec deleteAt "resupply";
_rec set ["task", "DEFEND"];
_apc setDamage 0;
sleep 1;
_plan = call _fnc_plan;
[_id, (_plan select 0) && { !("repairWait" in _rec) }, format ["repaired it joins the attack (%1)", _plan]] call AIC_T_check;
