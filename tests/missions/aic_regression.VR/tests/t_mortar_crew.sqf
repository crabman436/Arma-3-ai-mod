// a mortar whose crew is dead gets another one (AIC_fnc_manMortars): two men of the squad near by, then the one
// of them who is left. In a battle the only mortar of a side stood empty for its second half
#include "\z\aic\addons\main\script_component.hpp"

private _id = "MORTARCREW";
private _pos = [0, -1000] call AIC_T_at;
(["B_Mortar_01_F", _pos] call AIC_T_veh) params ["_gun", "_battery"];
private _squad = [west, _pos getPos [120, 90], 8] call AIC_T_squad;
private _c = [west, [
    ["keepGunsManned", true], ["useArtillery", true], ["dynamicSquads", true], ["gunsMove", false], ["useAir", false], ["useTransport", false], ["useHeadlessClients", false],
    ["jevEnabled", false], ["useMorale", false], ["orderDelay", 0], ["cacheDistance", 0], ["manageDynSim", false], ["fortifyObjectives", false], ["useSupplyTrucks", false]
]] call AIC_T_cmd;
private _set = _c get "settings";
private _gd = _c get "groupData";
private _obj = [_c, _pos getPos [120, 90], "McTown", 100, 1, "MARKER"] call AIC_fnc_addObjective;
{ _obj set _x } forEach [["owner", west], ["prevOwner", west], ["urban", false]];
sleep 1;
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
private _fnc_cycle = { [_c] call AIC_fnc_registerGroups; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_manMortars };
// (as if it had stood empty for as long as it has to)
private _fnc_long = { { _x set [2, time - AIC_MORTAR_EMPTY - 1] } forEach (_c getOrDefault ["mortars", []]) };
private _fnc_wait = {
    params ["_max"];
    private _t = time;
    waitUntil { sleep 2; [_c] call AIC_fnc_updateGroups; alive gunner _gun || { time - _t > _max } };
    if (alive gunner _gun) then { round (time - _t) } else { -1 }
};
call _fnc_cycle;
[_c, _squad, "DEFEND", _obj get "pos", _obj get "id", true] call AIC_fnc_issueOrder;
[_id, count (_c getOrDefault ["mortars", []]) == 1 && { ((_battery call _fnc_rec) getOrDefault ["type", ""]) isEqualTo "ARTY" }, "setup: a mortar with a crew is known"] call AIC_T_check;

{ _x setDamage 1 } forEach (units _battery);
sleep 1;
private _new = [call _fnc_cycle, call _fnc_cycle];
[_id, (_new findIf { !isNull _x }) < 0, "its crew is dead: nobody goes there at once"] call AIC_T_check;
call _fnc_long;
_set set ["keepGunsManned", false];
private _off = call _fnc_cycle;
_set set ["keepGunsManned", true];
// (carried by its crew, or about to be)
_gun setVariable ["AIC_gunBusy", time + 60];
private _busy = call _fnc_cycle;
_gun setVariable ["AIC_gunBusy", -1];
[_id, isNull _off && { isNull _busy }, "nor with the setting off, nor while the gun is busy"] call AIC_T_check;
call _fnc_cycle;
call _fnc_long;
private _crew = call _fnc_cycle;
[_id, count units _crew == 2 && { count units _squad == 6 } && { ((_crew call _fnc_rec) getOrDefault ["type", ""]) isEqualTo "ARTY" }, format ["then two men of the squad go (%1, %2 stay)", count units _crew, count units _squad]] call AIC_T_check;
if (isNull _crew) exitWith {};
private _s = [200] call _fnc_wait;
sleep 6;
[_c] call AIC_fnc_updateGroups;
[_id, _s >= 0 && { (group gunner _gun) isEqualTo _crew } && { ([_crew, true, "HE"] call AIC_fnc_artyGuns) isNotEqualTo [] } && { ((_crew call _fnc_rec) getOrDefault ["type", ""]) isEqualTo "ARTY" },
    format ["and it is a battery again (manned after %1 s, %2)", _s, (_crew call _fnc_rec) getOrDefault ["type", ""]]] call AIC_T_check;

// --- only the man at the gun is hit: the other one takes his place -------------------------------------------------
if (_s < 0) exitWith {};
call _fnc_cycle;
(gunner _gun) setDamage 1;
sleep 2;
call _fnc_cycle;
call _fnc_long;
private _again = call _fnc_cycle;
_s = [200] call _fnc_wait;
[_id, _again isEqualTo _crew && { _s >= 0 } && { count units _squad == 6 }, format ["the man who is left takes the gun over himself (%1 s)", _s]] call AIC_T_check;
{ deleteVehicle _x } forEach (units _crew + units _squad + [_gun]);
