/*
 * Name: AIC_fnc_truckCargo
 * Description:
 *   What a supply truck has left of each thing it carries, 0 (nothing) to 1
 *   (full), and the one place where that is changed (server). Normally it is
 *   the game's own cargo (getRepairCargo, getFuelCargo, getAmmoCargo).
 *
 *   ACE3 takes that cargo out of every truck when it is made (ace_repair,
 *   ace_refuel, ace_rearm), because its players repair, refuel and rearm in
 *   ACE's own way: each truck would count as empty for good. For the things
 *   whose ACE part is loaded the commanders keep their own count on the truck
 *   (variable "AIC_truckCargo", server only), full at first and filled up at a
 *   base like the other. What players take out by ACE is ACE's own count and
 *   does not touch this one. One line in the log says so.
 *
 * Parameters:
 *   0: OBJECT - truck
 *   1: STRING - (optional) "repair", "fuel" or "ammo": change this ...
 *   2: NUMBER - (optional) ... to this much
 *
 * Returns:
 *   ARRAY - [repair, fuel, ammo] ([0, 0, 0] for objNull; after a change the
 *           new amount, also when the truck belongs to another machine and has
 *           not answered yet)
 *
 * Example:
 *   private _fuel = ([_truck] call AIC_fnc_truckCargo) select 1;
 *   [_truck, "fuel", _fuel - 0.25] call AIC_fnc_truckCargo;
 */

params [["_truck", objNull, [objNull]], ["_what", "", [""]], ["_amount", 0, [0]]];

if (isNull _truck) exitWith {[0, 0, 0]};
if (isNil "AIC_ns") then {call AIC_fnc_preInit};

// which of the three ACE has taken over (the setting of ace_rearm is there once CBA has read them)
private _parts = AIC_ns get "aceCargoParts";
if (isNil "_parts") then {
    _parts = ["ace_repair", "ace_refuel", "ace_rearm"] apply {isClass (configFile >> "CfgPatches" >> _x)};
    AIC_ns set ["aceCargoParts", _parts];
    if (true in _parts) then {
        ["ACE takes the cargo out of supply trucks (repair %1, fuel %2, ammunition %3): the commanders keep their own count", _parts] call AIC_fnc_log;
    };
};
private _own = [_parts select 0, _parts select 1, (_parts select 2) && {missionNamespace getVariable ["ace_rearm_enabled", true]}];

private _cargo = [getRepairCargo _truck, getFuelCargo _truck, getAmmoCargo _truck];
private _kept = [];
if (true in _own) then {
    _kept = _truck getVariable ["AIC_truckCargo", []];
    if (_kept isEqualTo []) then {
        private _roles = [_truck] call AIC_fnc_supplyRoles;
        _kept = ["repair", "fuel", "ammo"] apply {parseNumber (_x in _roles)};
        _truck setVariable ["AIC_truckCargo", _kept];
    };
    {if (_x) then {_cargo set [_forEachIndex, _kept select _forEachIndex]}} forEach _own;
};

private _i = ["repair", "fuel", "ammo"] find _what;
if (_i >= 0) then {
    _amount = (_amount max 0) min 1;
    if (_own select _i) then {
        _kept set [_i, _amount];
    } else {
        [_truck, ["setRepairCargo", "setFuelCargo", "setAmmoCargo"] select _i, _amount] call AIC_fnc_do;
    };
    _cargo set [_i, _amount];
};

_cargo
