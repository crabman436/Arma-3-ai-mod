/*
    Function: AIC_fnc_rearmVehicle

    Description:
        Refills a vehicle's magazines and mounted pylons (server only; routes
        mutations through AIC_fnc_do so remote/HC-owned vehicles update on
        their owner). Note (BI Wiki): setVehicleAmmo and setVehicleAmmoDef
        refill only turrets local to the executing machine (turretLocal);
        routing solely to the vehicle owner assumes undivided turret locality.

        - Stock non-pylon loadouts (no pylon slots returned by
          getPylonMagazines and live real turret weapons matching config
          defaults): calls setVehicleAmmoDef 1 if any live-weapon-compatible
          default real magazine is missing, else setVehicleAmmo 1 if any
          magazine is below full capacity.
        - Custom weapon loadouts or pylon-equipped aircraft (including
          aircraft with all pylon slots emptied or combat-pylon-only aircraft
          with no armed turrets): subtracts live pylon magazine counts from
          magazinesAllTurrets per turret in two passes (exact slot-turret
          matches from Components >> TransportPylonsComponent >> Pylons first,
          then remaining unmatched pylons from any armed turret), subtracts
          default pylon attachment counts from config default turret magazines
          so replaced/stripped pylons are not re-added as turret magazines,
          restores only missing fixed non-pylon turret magazines via
          addMagazineTurret (never calling addMagazineTurret on a class
          present in live pylons), and finishes with setVehicleAmmo 1 if any
          magazine was added or any turret magazine / pylon (via ammoOnPylon)
          is below full capacity.

        Smoke, flare, chaff and laserbatteries magazines are excluded from
        missing-magazine restoration (matching AIC_fnc_supplyCycle), while
        existing partial magazines of any kind still trigger setVehicleAmmo 1.
        A mortar (static weapon of the artillery kind) gets its smoke and
        flare shells back too: they are what it fires, not its own protection.

    Parameters:
        0: OBJECT - vehicle to rearm

    Returns:
        BOOL - false if null, destroyed, or unarmed; true otherwise

    Example:
        [_veh] call AIC_fnc_rearmVehicle;
*/

params [["_veh", objNull, [objNull]]];

if (!isServer || { isNull _veh } || { !alive _veh }) exitWith { false };

private _armedTurrets = [_veh, false, true] call AIC_fnc_vehicleWeapons;
private _rawPylons = getPylonMagazines _veh;
private _hasCombatPylon = (_rawPylons findIf { _x isNotEqualTo "" && { [_x] call AIC_fnc_isCombatMag } }) >= 0;
if (_armedTurrets isEqualTo [] && { !_hasCombatPylon }) exitWith { false };

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _compatCache = AIC_ns getOrDefault ["compatMagsClasses", createHashMap];
AIC_ns set ["compatMagsClasses", _compatCache];
private _defMagsCache = AIC_ns getOrDefault ["turretDefMagsClasses", createHashMap];
AIC_ns set ["turretDefMagsClasses", _defMagsCache];

private _vType = typeOf _veh;
private _vCfg = configOf _veh;
private _magCfg = configFile >> "CfgMagazines";
private _armedPaths = _armedTurrets apply { _x select 0 };

private _fnc_turretCfg = {
    params ["_cfg", "_path"];
    if (_path isEqualTo [-1]) exitWith { _cfg };
    {
        private _sub = ("true" configClasses (_cfg >> "Turrets")) param [_x, configNull];
        if (isNull _sub) exitWith { _cfg = configNull; };
        _cfg = _sub;
    } forEach _path;
    _cfg
};

private _fnc_realMag = {
    params ["_mag"];
    private _m = toLowerANSI _mag;
    (["smoke", "flare", "chaff", "laserbatteries"] findIf { (_m find _x) >= 0 }) < 0
};

private _fnc_liveDefMags = {
    params ["_path", "_weps"];
    private _defKey = [_vType, _path];
    if !(_defKey in _defMagsCache) then {
        private _dm = (getArray (([_vCfg, _path] call _fnc_turretCfg) >> "magazines")) select { [_x] call _fnc_realMag };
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

private _fnc_isStockWeapons = {
    // non-empty slot array (even all "") means pylon-capable aircraft; never
    // run setVehicleAmmoDef 1 or stripped pylons would respawn
    if (_rawPylons isNotEqualTo []) exitWith { false };
    private _pathCache = AIC_ns getOrDefault ["turretPathsClasses", createHashMap];
    if !(_vType in _pathCache) then {
        _pathCache set [_vType, [[-1]] + (allTurrets [_veh, false])];
        AIC_ns set ["turretPathsClasses", _pathCache];
    };
    private _paths = _pathCache get _vType;
    (_paths findIf {
        private _path = _x;
        private _defWeps = ((getArray (([_vCfg, _path] call _fnc_turretCfg) >> "weapons")) select { [_x] call AIC_fnc_isRealWeapon }) apply { toLowerANSI _x };
        private _liveWeps = ((_veh weaponsTurret _path) select { [_x] call AIC_fnc_isRealWeapon }) apply { toLowerANSI _x };
        _defWeps sort true;
        _liveWeps sort true;
        _defWeps isNotEqualTo _liveWeps
    }) < 0
};

private _allMags = magazinesAllTurrets _veh;
private _hasPartial = (_allMags findIf {
    private _cap = getNumber (_magCfg >> (_x select 0) >> "count");
    _cap > 0 && { (_x select 2) < _cap }
}) >= 0;
if (!_hasPartial && { _rawPylons isNotEqualTo [] }) then {
    {
        if (_x isEqualTo "") then { continue };
        private _cap = getNumber (_magCfg >> _x >> "count");
        // ammoOnPylon uses 1-based slot indices and returns Number or false
        // on failure/empty slot (BI Wiki); skip "" and guard isEqualType 0
        private _cur = _veh ammoOnPylon (_forEachIndex + 1);
        if (_cap > 0 && { _cur isEqualType 0 } && { _cur >= 0 } && { _cur < _cap }) exitWith {
            _hasPartial = true;
        };
    } forEach _rawPylons;
};
private _mags = _allMags select {
    private _p = _x select 1;
    if (_p isEqualTo []) then { _p = [-1]; };
    _p in _armedPaths && { [_x select 0] call _fnc_realMag }
};

private _hasPylons = (_rawPylons findIf { _x isNotEqualTo "" }) >= 0;
private _pylonCounts = createHashMap;
{
    if (_x isNotEqualTo "") then {
        private _mk = toLowerANSI _x;
        _pylonCounts set [_mk, (_pylonCounts getOrDefault [_mk, 0]) + 1];
    };
} forEach _rawPylons;

if (_armedTurrets isNotEqualTo [] && { !_hasPylons } && { call _fnc_isStockWeapons }) exitWith {
    private _hasMissing = false;
    {
        _x params ["_path", "_weps"];
        private _defMags = [_path, _weps] call _fnc_liveDefMags;
        if (_defMags isEqualTo []) then { continue };
        private _curCounts = createHashMap;
        {
            private _p = _x select 1;
            if (_p isEqualTo []) then { _p = [-1]; };
            if (_p isEqualTo _path) then {
                private _mk = toLowerANSI (_x select 0);
                _curCounts set [_mk, (_curCounts getOrDefault [_mk, 0]) + 1];
            };
        } forEach _mags;
        if ((_defMags findIf {
            private _mk = toLowerANSI _x;
            private _c = _curCounts getOrDefault [_mk, 0];
            if (_c > 0) then {
                _curCounts set [_mk, _c - 1];
                false
            } else {
                true
            }
        }) >= 0) exitWith { _hasMissing = true; };
    } forEach _armedTurrets;
    if (!_hasMissing && { _veh isKindOf "StaticWeapon" } && { getNumber (_vCfg >> "artilleryScanner") == 1 }) then {
        private _has = _allMags apply { toLowerANSI (_x select 0) };
        {
            { if !((toLowerANSI _x) in _has) then { _hasMissing = true } } forEach (getArray (([_vCfg, _x select 0] call _fnc_turretCfg) >> "magazines"));
        } forEach _armedTurrets;
    };
    if (_hasMissing) then {
        [_veh, "setVehicleAmmoDef", 1] call AIC_fnc_do;
    } else {
        if (_hasPartial) then {
            [_veh, "setVehicleAmmo", 1] call AIC_fnc_do;
        };
    };
    true
};

private _added = false;
if (_armedTurrets isNotEqualTo []) then {
    // Map configured pylon slots to normalized turret paths and default attachments
    private _pylonsCfg = _vCfg >> "Components" >> "TransportPylonsComponent" >> "Pylons";
    private _slotTurrets = [];
    private _defPylonByTurret = createHashMap;
    if (isClass _pylonsCfg) then {
        {
            private _tPath = getArray (_x >> "turret");
            if (_tPath isEqualTo []) then { _tPath = [-1]; };
            _slotTurrets pushBack _tPath;
            private _att = getText (_x >> "attachment");
            if (_att isNotEqualTo "") then {
                private _attK = toLowerANSI _att;
                private _dmMap = _defPylonByTurret getOrDefault [_tPath, createHashMap];
                _dmMap set [_attK, (_dmMap getOrDefault [_attK, 0]) + 1];
                _defPylonByTurret set [_tPath, _dmMap];
            };
        } forEach (configProperties [_pylonsCfg, "isClass _x"]);
    };

    private _liveByTurret = createHashMap;
    {
        private _p = _x select 1;
        if (_p isEqualTo []) then { _p = [-1]; };
        private _mk = toLowerANSI (_x select 0);
        private _tmMap = _liveByTurret getOrDefault [_p, createHashMap];
        _tmMap set [_mk, (_tmMap getOrDefault [_mk, 0]) + 1];
        _liveByTurret set [_p, _tmMap];
    } forEach _mags;

    // Subtract live pylon occurrences in two passes so exact slot-turret matches
    // always claim their own turret before unmatched pylons fall back across turrets
    private _useSlots = (count _rawPylons) isEqualTo (count _slotTurrets);
    private _unmatchedPylons = [];
    {
        if (_x isEqualTo "") then { continue };
        private _mk = toLowerANSI _x;
        private _subDone = false;
        if (_useSlots) then {
            private _sp = _slotTurrets select _forEachIndex;
            private _sm = _liveByTurret getOrDefault [_sp, createHashMap];
            private _sc = _sm getOrDefault [_mk, 0];
            if (_sc > 0) then {
                _sm set [_mk, _sc - 1];
                _subDone = true;
            };
        };
        if (!_subDone) then {
            _unmatchedPylons pushBack _mk;
        };
    } forEach _rawPylons;
    {
        private _mk = _x;
        {
            private _tmMap = _liveByTurret getOrDefault [_x, createHashMap];
            private _tc = _tmMap getOrDefault [_mk, 0];
            if (_tc > 0) exitWith {
                _tmMap set [_mk, _tc - 1];
            };
        } forEach _armedPaths;
    } forEach _unmatchedPylons;

    {
        _x params ["_path", "_weps"];
        private _defMags = [_path, _weps] call _fnc_liveDefMags;
        if (_defMags isEqualTo []) then { continue };
        private _defPylons = +(_defPylonByTurret getOrDefault [_path, createHashMap]);
        private _curMap = _liveByTurret getOrDefault [_path, createHashMap];
        {
            private _mk = toLowerANSI _x;
            private _dp = _defPylons getOrDefault [_mk, 0];
            if (_dp > 0) then {
                _defPylons set [_mk, _dp - 1];
                continue;
            };
            private _c = _curMap getOrDefault [_mk, 0];
            if (_c > 0) then {
                _curMap set [_mk, _c - 1];
                continue;
            };
            // pylons are refilled by setVehicleAmmo 1, never addMagazineTurret
            if !(_mk in _pylonCounts) then {
                [_veh, "addMagazineTurret", [_x, _path]] call AIC_fnc_do;
                _added = true;
            };
        } forEach _defMags;
    } forEach _armedTurrets;
};

if (_added || { _hasPartial }) then {
    [_veh, "setVehicleAmmo", 1] call AIC_fnc_do;
};

true
