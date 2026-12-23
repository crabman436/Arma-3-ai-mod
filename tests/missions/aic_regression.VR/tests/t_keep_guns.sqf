// the guns of a place under attack stay manned (setting "keepGunsManned", AIC_fnc_manGuns / AIC_fnc_manGun):
// two squads hold a town with two machine guns, the first one mans both. A third gun gets a man of the
// other squad. When the first squad is ordered away the other one takes its guns over; a gunner who is shot is
// replaced. Not when it is quiet, and not with the setting off.
#include "\z\aic\addons\main\script_component.hpp"

private _id = "GUNMEN";
private _c = [west, [
    ["keepGunsManned", true], ["useArtillery", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false], ["jevEnabled", false],
    ["useMorale", false], ["orderDelay", 0], ["useRecon", false], ["cacheDistance", 0], ["manageDynSim", false], ["replanOnContact", false], ["dynamicSquads", false],
    ["fortifyObjectives", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _pos = [0, -2000] call AIC_T_at;
private _obj = [_c, _pos, "GmTown", 100, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", west], ["urban", false]];
private _oid = _obj get "id";
private _guns = [0, 180] apply { createVehicle ["B_HMG_01_high_F", _pos getPos [30, _x], [], 0, "CAN_COLLIDE"] };
private _first = [west, _pos getPos [15, 90], 8] call AIC_T_squad;
sleep 2;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_go = { [_c, _this, "DEFEND", _pos, _oid, true] call AIC_fnc_issueOrder; (_this call _fnc_rec) set ["home", _oid] };
private _fnc_settle = {
    private _t0 = time;
    waitUntil { sleep 4; [_c] call AIC_fnc_monitorOrders; (_this findIf { !((_x call _fnc_rec) getOrDefault ["garrisonDone", false]) }) < 0 || { time - _t0 > 150 } };
};
_first call _fnc_go;
[_first] call _fnc_settle;
private _fnc_by = { { alive gunner _x && { (group gunner _x) isEqualTo _this } } count _guns };
[_id, (_first call _fnc_by) == 2, format ["the squad mans both guns (%1)", _first call _fnc_by]] call AIC_T_check;
// (without them every wait below would last to its end, about 8 minutes, and say nothing new)
if ((_first call _fnc_by) != 2) exitWith { { deleteVehicle _x } forEach _guns };
private _second = [west, _pos getPos [15, 270], 8] call AIC_T_squad;
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
_second call _fnc_go;
[_second] call _fnc_settle;

// cycles until all guns are manned by living men, s at most -> s it took, -1 = not
private _fnc_wait = {
    params ["_max"];
    private _t0 = time;
    private _next = 0;
    private _fnc_all = { (_guns findIf { !alive gunner _x }) < 0 };
    waitUntil {
        sleep 1;
        if (time >= _next) then { _next = time + 5; [_c] call AIC_fnc_manGuns; [_c] call AIC_fnc_monitorOrders };
        call _fnc_all || { time - _t0 > _max }
    };
    if (call _fnc_all) then { round (time - _t0) } else { -1 }
};

// --- a new gun: the squad that has nobody at a gun ----------------------------------------------------------
_guns pushBack createVehicle ["B_HMG_01_high_F", _pos getPos [30, 90], [], 0, "CAN_COLLIDE"];
private _man = [_c, _obj, _guns select 2] call AIC_fnc_manGun;
[_id, (group _man) isEqualTo _second, "the man for a third gun comes from the squad that has none at the guns"] call AIC_T_check;
private _s = [100] call _fnc_wait;
[_id, _s >= 0 && { (gunner (_guns select 2)) isEqualTo _man }, format ["and mans it (%1 s)", _s]] call AIC_T_check;

// --- the first squad goes -----------------------------------------------------------------------------------
[_c, _first, "RETREAT", _pos getPos [900, 180], "", true] call AIC_fnc_issueOrder;
sleep 6;
[_id, (_first call _fnc_by) == 0, "the first squad leaves its guns"] call AIC_T_check;
_s = [40] call _fnc_wait;
[_id, _s < 0, "quiet: nobody is sent to them"] call AIC_T_check;
_obj set ["alertTime", time];
_s = [130] call _fnc_wait;
[_id, _s >= 0 && { (_second call _fnc_by) == 3 }, format ["in an alarm the other squad takes them over (%1 s, %2 of 3)", _s, _second call _fnc_by]] call AIC_T_check;
[_id, ({ alive (_x getVariable ["AIC_gunnerOf", objNull]) } count units _second) <= 4, "with no more than half of its men"] call AIC_T_check;

// --- a gunner falls ----------------------------------------------------------------------------------------
_obj set ["alertTime", time];
(gunner (_guns select 0)) setDamage 1;
private _t = time;
_s = [130] call _fnc_wait;
[_id, _s >= AIC_GUN_WAIT, format ["a gunner is shot: the next one is there after %1 s, not before %2 s", round (time - _t), AIC_GUN_WAIT]] call AIC_T_check;
_set set ["keepGunsManned", false];
_obj set ["alertTime", time];
(gunner (_guns select 0)) setDamage 1;
_s = [60] call _fnc_wait;
[_id, _s < 0, "setting off: the gun stays empty"] call AIC_T_check;
{ deleteVehicle _x } forEach _guns;
