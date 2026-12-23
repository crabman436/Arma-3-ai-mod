/*
 * Name: AIC_fnc_squadAmmo
 * Description:
 *   How much rifle ammunition a squad has left (server; setting
 *   "squadAmmo"), and filling it up. What a man carries when he comes under
 *   command is his full load (unit variable "AIC_mags": [[magazine,
 *   count], ...], noted here the first time, so a squad is looked at when it
 *   is registered).
 *
 * Parameters:
 *   0: GROUP - the squad
 *   1: BOOL  - (optional) fill it up, default false
 *
 * Returns:
 *   NUMBER - share of the full number of rounds for the primary weapons
 *            before filling up, 0..1 (1 when nobody has one)
 *
 * Example:
 *   private _share = [_group] call AIC_fnc_squadAmmo;
 */

params [["_group", grpNull, [grpNull]], ["_fill", false, [false]]];

if (isNil "AIC_ns") then {call AIC_fnc_preInit};
private _fits = AIC_ns getOrDefault ["primaryMags", createHashMap, true];   // weapon -> its magazines
private _size = AIC_ns getOrDefault ["magSizes", createHashMap, true];     // magazine -> rounds
private _have = 0;
private _full = 0;
{
    if (!alive _x || {isPlayer _x}) then {continue};
    private _u = _x;
    private _weapon = primaryWeapon _u;
    private _held = (magazinesAmmoFull _u) apply {[toLowerANSI (_x select 0), _x select 1]};
    private _load = _u getVariable "AIC_mags";
    if (isNil "_load") then {
        private _counts = createHashMap;
        {_counts set [_x select 0, (_counts getOrDefault [_x select 0, 0]) + 1]} forEach _held;
        _load = _counts toArray false;
        _u setVariable ["AIC_mags", _load];
    };
    private _own = [];
    if (_weapon isNotEqualTo "") then {
        _own = _fits get _weapon;
        if (isNil "_own") then {
            _own = (compatibleMagazines [_weapon, "this"]) apply {toLowerANSI _x};
            _fits set [_weapon, _own];
        };
        {if ((_x select 0) in _own) then {_have = _have + (_x select 1)}} forEach _held;
        {
            _x params ["_mag", "_n"];
            if (_mag in _own) then {
                private _rounds = _size get _mag;
                if (isNil "_rounds") then {
                    _rounds = getNumber (configFile >> "CfgMagazines" >> _mag >> "count");
                    _size set [_mag, _rounds];
                };
                _full = _full + _n * _rounds;
            };
        } forEach _load;
    };
    if (_fill) then {
        {
            _x params ["_mag", "_n"];
            private _missing = _n - ({(_x select 0) isEqualTo _mag && {(_x select 1) > 0}} count _held);
            for "_i" from 1 to _missing do {
                if (_u canAdd _mag) then {[_u, "addMagazine", _mag] call AIC_fnc_do};
            };
        } forEach _load;
        // (an AI man leaves the empty magazine in his rifle until he wants to fire)
        if (_weapon isNotEqualTo "" && {(_u ammo _weapon) == 0}) then {
            private _i = _load findIf {(_x select 0) in _own};
            if (_i >= 0) then {[_u, "addPrimaryWeaponItem", (_load select _i) select 0] call AIC_fnc_do};
        };
    };
} forEach (units _group);

if (_full <= 0) exitWith {1};
(_have / _full) min 1
