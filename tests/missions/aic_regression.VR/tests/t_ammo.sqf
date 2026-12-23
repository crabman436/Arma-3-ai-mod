// ammunition of squads (AIC_fnc_squadAmmo, AIC_fnc_squadAmmoCycle): a squad that has fired most of
// it counts for less, is not sent to attack without any, and gets it from the base or by truck
#include "\z\aic\addons\main\script_component.hpp"

private _id = "AMMO";
private _c = [west, [
    ["squadAmmo", true], ["limitedSupplies", true], ["jevEnabled", false], ["useHeadlessClients", false], ["useAir", false], ["useTransport", false], ["supplyPoints", false]
]] call AIC_T_cmd;
private _hq = [_c, AIC_BASE_ID] call AIC_fnc_getObjective;
private _hqPos = _hq get "pos";
private _far = [west, [1000, 0] call AIC_T_at, 6] call AIC_T_squad;
private _home = [west, _hqPos vectorAdd [40, 0, 0], 6] call AIC_T_squad;
(["B_Truck_01_ammo_F", _hqPos vectorAdd [30, 30, 0]] call AIC_T_veh) params ["_truck", "_tg"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
private _gd = _c get "groupData";
private _fnc_rec = { _gd getOrDefault [hashValue _this, createHashMap] };
// fires (nearly) everything: _keep magazines left, none in the rifle if it is 0
private _fnc_spend = {
    params ["_g", "_keep"];
    {
        private _u = _x;
        private _own = (compatibleMagazines [primaryWeapon _u, "this"]) apply { toLowerANSI _x };
        private _mags = (magazines _u) select { (toLowerANSI _x) in _own };
        { _u removeMagazine _x } forEach (_mags select [_keep]);
        if (_keep == 0) then { _u setAmmo [primaryWeapon _u, 0] };
    } forEach (units _g);
    (_g call _fnc_rec) deleteAt "ammoAt";
};
[_c] call AIC_fnc_squadAmmoCycle;
[_id, ((_far call _fnc_rec) get "ammo") == 1 && { ((_home call _fnc_rec) get "ammo") == 1 }, "fresh squads have all of it"] call AIC_T_check;
private _power = (_far call _fnc_rec) get "power";

// --- at the base -----------------------------------------------------------------------------------------
[_home, 1] call _fnc_spend;
private _left = [_home] call AIC_fnc_squadAmmo;
private _store = [_c, _hq, "ammo", 0] call AIC_fnc_baseStock;
private _n = [_c] call AIC_fnc_squadAmmoCycle;
sleep 0.5;
[_id, _left < 0.5 && { _n == 1 } && { ([_home] call AIC_fnc_squadAmmo) > 0.95 } && { ([_c, _hq, "ammo", 0] call AIC_fnc_baseStock) < _store },
    format ["at the base: from %1 back to %2, out of the store", _left toFixed 2, ([_home] call AIC_fnc_squadAmmo) toFixed 2]] call AIC_T_check;

// --- a squad in one group with its tank (a tank crew alone is not looked at) --------------------------------
(["B_MBT_01_cannon_F", _hqPos vectorAdd [-60, 0, 0]] call AIC_T_veh) params ["_tank", "_crew"];
sleep 1;
[_c] call AIC_fnc_registerGroups;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_squadAmmoCycle;
private _alone = [(_crew call _fnc_rec) getOrDefault ["type", ""], "ammo" in (_crew call _fnc_rec)];
units ([west, _hqPos vectorAdd [-60, 20, 0], 6] call AIC_T_squad) joinSilent _crew;
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_squadAmmoCycle;
[_id, _alone isEqualTo ["ARMOR", false] && { count units _crew == 6 + count crew _tank } && { ((_crew call _fnc_rec) get "type") isEqualTo "ARMOR" }, format ["setup: a tank crew alone %1, then with six men on foot (%2 in all, %3)", _alone, count units _crew, (_crew call _fnc_rec) get "type"]] call AIC_T_check;
[_crew, 1] call _fnc_spend;
_left = [_crew] call AIC_fnc_squadAmmo;
_n = [_c] call AIC_fnc_squadAmmoCycle;
sleep 0.5;
[_id, _left < 0.5 && { _n == 1 } && { ([_crew] call AIC_fnc_squadAmmo) > 0.95 }, format ["the squad with the tank is filled up as well: from %1 to %2", _left toFixed 2, ([_crew] call AIC_fnc_squadAmmo) toFixed 2]] call AIC_T_check;
// (its squad dies with empty rifles: that must not keep the tank out of attacks for good)
(_crew call _fnc_rec) set ["ammo", 0.1];
{ deleteVehicle _x } forEach ((units _crew) select { isNull objectParent _x });
sleep 1;
[_c] call AIC_fnc_updateGroups;
[_c] call AIC_fnc_squadAmmoCycle;
[_id, count units _crew == count crew _tank && { count crew _tank > 0 } && { !("ammo" in (_crew call _fnc_rec)) }, format ["without the squad nobody asks for its ammunition any more (%1 men left)", count units _crew]] call AIC_T_check;

// --- out there -------------------------------------------------------------------------------------------
[_far, 0] call _fnc_spend;
[_c] call AIC_fnc_squadAmmoCycle;
[_c] call AIC_fnc_updateGroups;
[_id, ((_far call _fnc_rec) get "ammo") < 0.05 && { ((_far call _fnc_rec) get "power") < 0.7 * _power }, format ["empty rifles: power %1 instead of %2", ((_far call _fnc_rec) get "power") toFixed 1, _power toFixed 1]] call AIC_T_check;
private _avail = [_c, ["INF"]] call AIC_fnc_availableGroups;
[_id, !(_far in _avail) && { _home in _avail }, "it is not sent into an attack, the other one could be"] call AIC_T_check;
[_id, ((_tg call _fnc_rec) getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""] isEqualTo "AMMO", "the ammunition truck sets out"] call AIC_T_check;
private _t = time;
waitUntil { sleep 4; [_c] call AIC_fnc_updateGroups; [_c] call AIC_fnc_supplyCycle; [_c] call AIC_fnc_squadAmmoCycle; ((_far call _fnc_rec) get "ammo") == 1 || { time - _t > 300 } };
sleep 0.5;
[_id, ([_far] call AIC_fnc_squadAmmo) > 0.9 && { (getAmmoCargo _truck) < 0.9 }, format ["the squad has %1 again after %2 s, the truck %3", ([_far] call AIC_fnc_squadAmmo) toFixed 2, round (time - _t), (getAmmoCargo _truck) toFixed 2]] call AIC_T_check;
[_id, ((_tg call _fnc_rec) getOrDefault ["task", ""]) == "RTB", format ["the truck drives home (%1)", (_tg call _fnc_rec) getOrDefault ["task", ""]]] call AIC_T_check;
sleep 10;
private _loaded = { (_x ammo primaryWeapon _x) > 0 } count units _far;
[_id, _loaded == count units _far, format ["%1 of %2 rifles are loaded again", _loaded, count units _far]] call AIC_T_check;

// --- off --------------------------------------------------------------------------------------------------
(_c get "settings") set ["squadAmmo", false];
[_far, 0] call _fnc_spend;
[_c] call AIC_fnc_squadAmmoCycle;
[_c] call AIC_fnc_updateGroups;
[_id, !("ammo" in (_far call _fnc_rec)) && { ((_far call _fnc_rec) get "power") > 0.9 * _power }, "setting off: as before"] call AIC_T_check;
