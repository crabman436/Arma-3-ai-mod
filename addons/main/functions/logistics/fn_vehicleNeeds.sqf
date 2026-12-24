/*
 * Name: AIC_fnc_vehicleNeeds
 * Description:
 *   What a vehicle needs from the supply trucks and points: "repair" with
 *   damage above AIC_REPAIR_NEED or unable to move, "fuel" below 0.25, "ammo" when an
 *   armed turret is empty or the weighted share of its magazines (or of its
 *   combat pylons) is below AIC_SUPPLY_AMMO_LOW. Only the magazines of the
 *   turrets with real weapons count (AIC_fnc_vehicleWeapons; smoke, flares
 *   and chaff left out), the first armed turret twice. With "top up" (an
 *   aircraft on the ground at a base, a vehicle at a supply point) anything
 *   that is not nearly full is a need, except what it got in the last
 *   AIC_TOPUP_PAUSE s (vehicle variable "AIC_topUp", AIC_fnc_serviceVehicle).
 *
 * Parameters:
 *   0: OBJECT - vehicle
 *   1: BOOL   - (optional) top up, default false
 *
 * Returns:
 *   ARRAY - any of "repair", "fuel", "ammo"
 *
 * Example:
 *   private _needs = [_veh] call AIC_fnc_vehicleNeeds;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_v", objNull, [objNull]], ["_topUp", false, [false]]];

if (isNull _v || {!alive _v}) exitWith {[]};
private _got = if (_topUp) then {_v getVariable ["AIC_topUp", createHashMap]} else {createHashMap};
private _fnc_top = {_topUp && {(time - (_got getOrDefault [_this, -1e6])) > AIC_TOPUP_PAUSE}};
private _ammoLow = [AIC_SUPPLY_AMMO_LOW, 0.9] select ("ammo" call _fnc_top);
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _compatCache = AIC_ns getOrDefault ["compatMagsClasses", createHashMap];
AIC_ns set ["compatMagsClasses", _compatCache];
private _defMagsCache = AIC_ns getOrDefault ["turretDefMagsClasses", createHashMap];
AIC_ns set ["turretDefMagsClasses", _defMagsCache];

private _fnc_turretCfg = {
    params ["_cfg", "_path"];
    if (_path isEqualTo [-1]) exitWith {_cfg};
    {
        private _sub = ("true" configClasses (_cfg >> "Turrets")) param [_x, configNull];
        if (isNull _sub) exitWith {_cfg = configNull};
        _cfg = _sub;
    } forEach _path;
    _cfg
};
private _fnc_realMag = {
    params ["_mag"];
    private _m = toLowerANSI _mag;
    (["smoke", "flare", "chaff", "laserbatteries"] findIf {(_m find _x) >= 0}) < 0
};
private _fnc_liveDefMags = {
    params ["_vType", "_vCfg", "_path", "_weps"];
    private _defKey = [_vType, _path];
    if !(_defKey in _defMagsCache) then {
        private _dm = (getArray (([_vCfg, _path] call _fnc_turretCfg) >> "magazines")) select {[_x] call _fnc_realMag};
        _defMagsCache set [_defKey, _dm];
    };
    private _liveCompat = createHashMap;
    {
        if !(_x in _compatCache) then {
            _compatCache set [_x, compatibleMagazines _x];
        };
        { _liveCompat set [toLowerANSI _x, true]; } forEach (_compatCache get _x);
    } forEach _weps;
    (_defMagsCache get _defKey) select { (toLowerANSI _x) in _liveCompat }
};
private _needs = [];
if ((damage _v) > ([AIC_REPAIR_NEED, 0.05] select ("repair" call _fnc_top)) || {!canMove _v}) then {_needs pushBack "repair";};
if ((fuel _v) < ([0.25, 0.9] select ("fuel" call _fnc_top))) then {_needs pushBack "fuel";};
// live per-vehicle turrets with real weapons (I05: reflects loadout/pylon changes)
private _armedTurrets = [_v, false, true] call AIC_fnc_vehicleWeapons;
private _magCfg = configFile >> "CfgMagazines";
if (_armedTurrets isNotEqualTo []) then {
    private _armedPaths = _armedTurrets apply {_x select 0};
    private _mags = (magazinesAllTurrets _v) select {
        private _p = _x select 1;
        if (_p isEqualTo []) then {_p = [-1];};
        _p in _armedPaths && {[_x select 0] call _fnc_realMag}
    };
    private _vType = typeOf _v;
    private _vCfg = configOf _v;
    // exclude default pylon attachments from config turret defaults so a
    // stripped pylon never keeps requesting ammo that rearmVehicle won't respawn
    private _pylonsCfg = _vCfg >> "Components" >> "TransportPylonsComponent" >> "Pylons";
    private _defPylonByTurret = createHashMap;
    if (isClass _pylonsCfg) then {
        {
            private _tPath = getArray (_x >> "turret");
            if (_tPath isEqualTo []) then { _tPath = [-1]; };
            private _att = getText (_x >> "attachment");
            if (_att isNotEqualTo "") then {
                private _attK = toLowerANSI _att;
                private _dmMap = _defPylonByTurret getOrDefault [_tPath, createHashMap];
                _dmMap set [_attK, (_dmMap getOrDefault [_attK, 0]) + 1];
                _defPylonByTurret set [_tPath, _dmMap];
            };
        } forEach (configProperties [_pylonsCfg, "isClass _x"]);
    };
    private _sum = 0;
    private _weights = 0;
    private _empty = false;
    {
        _x params ["_path", "_weps"];
        private _tm = _mags select {
            private _p = _x select 1;
            if (_p isEqualTo []) then {_p = [-1];};
            _p isEqualTo _path
        };
        private _defMags = [_vType, _vCfg, _path, _weps] call _fnc_liveDefMags;
        private _defPylons = _defPylonByTurret getOrDefault [_path, createHashMap];
        if (count _defPylons > 0) then {
            private _rem = +_defPylons;
            _defMags = _defMags select {
                private _mk = toLowerANSI _x;
                private _dp = _rem getOrDefault [_mk, 0];
                if (_dp > 0) then {
                    _rem set [_mk, _dp - 1];
                    false
                } else {
                    true
                }
            };
        };
        if (_tm isEqualTo [] && {_defMags isNotEqualTo []}) then {
            _empty = true;
        } else {
            // a weapon on a shared turret whose mags all disappeared when emptied
            if (_defMags isNotEqualTo [] && {
                (_weps findIf {
                    if !(_x in _compatCache) then {
                        _compatCache set [_x, compatibleMagazines _x];
                    };
                    private _compatLower = (_compatCache get _x) apply { toLowerANSI _x };
                    (_defMags findIf { (toLowerANSI _x) in _compatLower }) >= 0
                    && { (_tm findIf { (_x select 2) > 0 && { (toLowerANSI (_x select 0)) in _compatLower } }) < 0 }
                }) >= 0
            }) then {
                _empty = true;
            };
            private _rounds = 0;
            private _curCap = 0;
            {
                _rounds = _rounds + (_x select 2);
                _curCap = _curCap + ((getNumber (_magCfg >> (_x select 0) >> "count")) max 1);
            } forEach _tm;
            private _defCap = 0;
            {_defCap = _defCap + ((getNumber (_magCfg >> _x >> "count")) max 1);} forEach _defMags;
            private _cap = _defCap max _curCap;
            if (_cap > 0) then {
                private _share = (_rounds / _cap) min 1;
                if (_share <= 0) then {_empty = true;};
                // the first armed turret is the main gun
                private _w = [1, 2] select (_forEachIndex == 0);
                _sum = _sum + _share * _w;
                _weights = _weights + _w;
            };
        };
        if (_empty) exitWith {};
    } forEach _armedTurrets;
    if (_empty || {_weights > 0 && {(_sum / _weights) < _ammoLow}}) then {_needs pushBack "ammo";};
};
if !("ammo" in _needs) then {
    private _rawPylons = getPylonMagazines _v;
    if (_rawPylons isNotEqualTo []) then {
        private _pRounds = 0;
        private _pCapSum = 0;
        {
            if (_x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag }) then {
                private _cur = _v ammoOnPylon (_forEachIndex + 1);
                if (_cur isEqualType 0 && { _cur >= 0 }) then {
                    _pRounds = _pRounds + _cur;
                    _pCapSum = _pCapSum + ((getNumber (_magCfg >> _x >> "count")) max 1);
                };
            };
        } forEach _rawPylons;
        if (_pCapSum > 0 && { _pRounds <= 0 || { (_pRounds / _pCapSum) < _ammoLow } }) then {
            _needs pushBack "ammo";
        };
    };
};
_needs
