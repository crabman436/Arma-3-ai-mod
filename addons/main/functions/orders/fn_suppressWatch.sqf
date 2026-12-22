/*
 * Name: AIC_fnc_suppressWatch
 * Description:
 *   Keeps a group's suppressive fire going (spawned once per group by
 *   AIC_fnc_suppressFor, flag "AIC_suppressWatch"). A doSuppressiveFire is
 *   a burst, not a standing order, and the commander cycle is too slow to
 *   repeat it, so this watcher re-issues the jobs in the group variable
 *   "AIC_suppress" = [[[unit, positionASL], ...], untilTime] every
 *   AIC_SUPPRESS_PERIOD s (through AIC_fnc_do: the units may run on a
 *   headless client). Note: doSuppressiveFire triggers a random-length
 *   burst that the engine cannot cancel mid-burst, so aborting fire near
 *   advancing friendlies stops re-issues and vehicle shots rather than
 *   cutting off an in-progress burst. It ends when the time is up, the
 *   variable is cleared (a new order, AIC_fnc_clearWaypoints), or the
 *   group is gone; on its way out it clears the variable and the flag.
 *
 *   Vehicles (measured on the dedicated server): a vehicle given
 *   doSuppressiveFire has its gunner on "Suppress" at once but fires
 *   nothing for about 75 s of repeated orders, then fires freely; a single
 *   order is dropped after 10 s. So besides the order the watcher works the
 *   turret itself until the AI takes over: the gunner and the vehicle watch
 *   the point, and once the barrel is within AIC_SUPPRESS_AIM degrees of it
 *   (up to 4 s) the gunner fires a burst with forceWeaponFire,
 *   AIC_SUPPRESS_VEH_SHOTS_MG rounds from a machine gun of the turret if it
 *   has one (selected with selectWeaponTurret), else
 *   AIC_SUPPRESS_VEH_SHOTS rounds of the current weapon. Nothing is fired
 *   with the barrel off the point or the weapon empty.
 *
 *   Safety (matching AIC_fnc_suppressFor, except the target-radius check
 *   here also excludes the shooter and, for vehicles, its own crew): holds
 *   fire when terrain blocks the shot, when a friendly man, land vehicle,
 *   or low-flying aircraft (< 35 m AGL, or ASL over water; own side or an
 *   allied one, players included) is within AIC_SUPPRESS_SAFE m of the
 *   target, or when one stands within AIC_SUPPRESS_LINE m of the line of
 *   fire (for foot shooters, friendlies of its own group within 30 m of
 *   the shooter do not count).
 *
 * Parameters:
 *   0: GROUP - the group on overwatch
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_group] spawn AIC_fnc_suppressWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]]];

if (!isServer || {isNull _group}) exitWith {};

private _side = side _group;
private _fnc_friendlySide = {
    params ["_s"];
    (_side getFriend _s) >= AIC_HOSTILE_FRIEND && {_s != sideLogic} && {_s != civilian || {_side == civilian}}
};

private _fnc_fireSafe = {
    params ["_v", "_p", "_friendlyData"];
    if (terrainIntersectASL [(getPosASL _v) vectorAdd [0, 0, 2], _p]) exitWith {false};
    private _s = getPosATL _v;
    private _t = ASLToAGL _p;
    private _sx = _s select 0;
    private _sy = _s select 1;
    private _tx = _t select 0;
    private _ty = _t select 1;
    private _vx = _tx - _sx;
    private _vy = _ty - _sy;
    private _len2 = _vx * _vx + _vy * _vy;
    private _safe2 = AIC_SUPPRESS_SAFE * AIC_SUPPRESS_SAFE;
    private _line2 = AIC_SUPPRESS_LINE * AIC_SUPPRESS_LINE;
    private _near2 = AIC_SUPPRESS_NEAR * AIC_SUPPRESS_NEAR;
    private _nearLine2 = AIC_SUPPRESS_NEAR_LINE * AIC_SUPPRESS_NEAR_LINE;
    private _isMan = _v isKindOf "CAManBase";
    private _shooterGrp = if (_isMan) then { group _v } else { grpNull };
    private _vCrew = if (_isMan) then { [] } else { crew _v };
    (_friendlyData findIf {
        _x params ["_fp", "_fo"];
        _fo isNotEqualTo _v
        && { _isMan || { !(_fo in _vCrew) } }
        && {
            private _fx = _fp select 0;
            private _fy = _fp select 1;
            private _dtx = _fx - _tx;
            private _dty = _fy - _ty;
            (_dtx * _dtx + _dty * _dty) < _safe2
            || {
                private _wx = _fx - _sx;
                private _wy = _fy - _sy;
                private _isNear = (_wx * _wx + _wy * _wy) < _near2;
                private _dot = _wx * _vx + _wy * _vy;
                // close to the shooter: only somebody in front of it counts
                // (the same rule as AIC_fnc_suppressFor)
                (!_isNear || { _dot > 0 && { !_isMan || { !(_fo isKindOf "CAManBase") } || { !((group _fo) isEqualTo _shooterGrp) } } })
                && { _len2 >= 1 } && {
                    private _k = (_dot / _len2) max 0 min 1;
                    private _cx = (_sx + _k * _vx) - _fx;
                    private _cy = (_sy + _k * _vy) - _fy;
                    (_cx * _cx + _cy * _cy) < ([_line2, _nearLine2] select _isNear)
                }
            }
        }
    }) < 0
};

// a machine gun of the turret, else "" (the current weapon stays)
private _fnc_mgOf = {
    params ["_v", "_turret"];
    private _mg = "";
    {
        private _w = toLowerANSI _x;
        if ((["mg", "gatling", "minigun"] findIf { (_w find _x) >= 0 }) >= 0 && { (_w find "smoke") < 0 } && { (_w find "gmg") < 0 }) exitWith { _mg = _x; };
    } forEach (_v weaponsTurret _turret);
    _mg
};

// reject guided missiles / launchers before forceWeaponFire
private _fnc_isSuppressSafeWep = {
    params ["_w"];
    if (_w isEqualTo "") exitWith {false};
    private _wl = toLowerANSI _w;
    if ((["missile", "launcher", "atgm", "sam"] findIf { (_wl find _x) >= 0 }) >= 0) exitWith {false};
    private _cfg = configFile >> "CfgWeapons" >> _w;
    if (getNumber (_cfg >> "airLock") >= 2 || {getNumber (_cfg >> "missileLockCone") > 0}) exitWith {false};
    private _mags = getArray (_cfg >> "magazines");
    if (_mags isEqualTo []) exitWith {true};
    (_mags findIf {
        private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
        _ammo isNotEqualTo "" && { (toLowerANSI (getText (configFile >> "CfgAmmo" >> _ammo >> "simulation"))) isEqualTo "shotmissile" }
    }) < 0
};

private _fnc_clearWatched = {
    params ["_st"];
    private _watched = _st getOrDefault ["watched", []];
    private _alive = _watched select { _x isEqualType objNull && {!isNull _x} && {alive _x} && {!isPlayer _x} };
    if (_alive isNotEqualTo []) then {
        [_alive, "doWatch", objNull] call AIC_fnc_do;
    };
    _st set ["watched", []];
};

// weapon ammo check supporting dual-muzzle autocannons (e.g. 30mm/40mm CTWS)
private _fnc_hasAmmo = {
    params ["_v", "_turret", "_wpn"];
    if (_wpn isEqualTo "") exitWith { false };
    if ((_v ammo _wpn) > 0) exitWith { true };
    private _ws = weaponState [_v, _turret];
    _ws isEqualType [] && { count _ws >= 5 } && { (_ws select 0) isEqualTo _wpn } && { (_ws select 4) > 0 }
};

private _orderToken = if (!isNull _group) then { _group getVariable ["AIC_orderToken", 0] } else { -1 };
private _running = true;
private _nextInfFire = 0;
private _vehStates = createHashMap;
while {_running} do {
    private _job = [];
    // check and exit cleanup are atomic so suppressFor cannot race a new job in
    isNil {
        if (
            isNull _group
            || {!alive leader _group}
            || {
                _job = _group getVariable ["AIC_suppress", []];
                !(_job isEqualType [] && {count _job >= 2} && {time <= (_job select 1)})
            }
        ) then {
            if (!isNull _group) then {
                _group setVariable ["AIC_suppress", nil];
                _group setVariable ["AIC_suppressWatch", nil];
            };
            _running = false;
        };
    };
    if (!_running) exitWith {
        if (isNull _group || { (_group getVariable ["AIC_orderToken", 0]) isEqualTo _orderToken }) then {
            { [_y] call _fnc_clearWatched; } forEach _vehStates;
        };
    };

    private _entries = _job select 0;
    private _now = time;

    // 1. Collect active vehicle jobs (and infantry jobs when due) before building friendly scan
    private _vehJobs = [];
    private _activeVehKeys = createHashMap;
    private _infJobs = [];
    private _infDue = _now >= _nextInfFire;
    {
        _x params ["_u", "_p"];
        if (!isNull _u && {alive _u}) then {
            if (_u isKindOf "CAManBase") then {
                if (_infDue && {!isPlayer _u} && {(group _u) isEqualTo _group}) then {
                    _infJobs pushBack [_u, _p];
                };
            } else {
                private _uCrew = crew _u;
                if ((_uCrew findIf {alive _x && {(group _x) isEqualTo _group}}) >= 0 && {(_uCrew findIf {isPlayer _x}) < 0}) then {
                    _vehJobs pushBack [_u, _p];
                    _activeVehKeys set [hashValue _u, true];
                };
            };
        };
    } forEach _entries;

    // prune stale state for vehicles that left the job list
    {
        if !(_x in _activeVehKeys) then {
            [_vehStates get _x] call _fnc_clearWatched;
            _vehStates deleteAt _x;
        };
    } forEach (keys _vehStates);

    // Friendly entities near active infantry/vehicle jobs, queried at most once per tick when needed
    private _friendlyBuilt = false;
    private _friendlyData = [];
    private _fnc_getFriendlyData = {
        if (_friendlyBuilt) exitWith {_friendlyData};
        _friendlyBuilt = true;
        if (_vehJobs isEqualTo [] && {_infJobs isEqualTo []}) exitWith {_friendlyData};
        private _minX = 1e9;
        private _maxX = -1e9;
        private _minY = 1e9;
        private _maxY = -1e9;
        {
            _x params ["_sObj", "_p"];
            private _vp = getPosATL _sObj;
            private _tp = ASLToAGL _p;
            _minX = _minX min (_vp select 0) min (_tp select 0);
            _maxX = _maxX max (_vp select 0) max (_tp select 0);
            _minY = _minY min (_vp select 1) min (_tp select 1);
            _maxY = _maxY max (_vp select 1) max (_tp select 1);
        } forEach (_vehJobs + _infJobs);
        private _scanCenter = [(_minX + _maxX) * 0.5, (_minY + _maxY) * 0.5, 0];
        private _scanR = (_scanCenter distance2D [_maxX, _maxY, 0]) + AIC_SUPPRESS_SAFE;
        {
            if (alive _x && {
                if (_x isKindOf "CAManBase") then {
                    [side group _x] call _fnc_friendlySide
                } else {
                    private _isLow = true;
                    if (_x isKindOf "Air") then {
                        private _p = getPosASL _x;
                        _isLow = if (surfaceIsWater _p) then { (_p select 2) < 35 } else { ((getPosATL _x) select 2) < 35 };
                    };
                    _isLow && { ((crew _x) findIf { alive _x && { [side group _x] call _fnc_friendlySide } }) >= 0 }
                }
            }) then {
                _friendlyData pushBack [getPosATL _x, _x];
            };
        } forEach (_scanCenter nearEntities [["CAManBase", "LandVehicle", "Air"], _scanR]);
        _friendlyData
    };

    // 2. Infantry doSuppressiveFire batched per target every AIC_SUPPRESS_PERIOD s (fire-safe only)
    if (_infDue) then {
        private _infByTarget = createHashMap;
        {
            _x params ["_u", "_p"];
            if ([_u, _p, call _fnc_getFriendlyData] call _fnc_fireSafe) then {
                private _tKey = format ["%1_%2_%3", round (_p select 0), round (_p select 1), round (_p select 2)];
                private _bucket = _infByTarget get _tKey;
                if (isNil "_bucket") then {
                    _infByTarget set [_tKey, [_p, [_u]]];
                } else {
                    (_bucket select 1) pushBack _u;
                };
            };
        } forEach _infJobs;
        {
            _y params ["_tgtPos", "_units"];
            if ((count _units) == 1) then {
                [_units select 0, "doSuppressiveFire", _tgtPos] call AIC_fnc_do;
            } else {
                [_units, "batch", [["doSuppressiveFire", _tgtPos]]] call AIC_fnc_do;
            };
        } forEach _infByTarget;
        _nextInfFire = _now + AIC_SUPPRESS_PERIOD;
    };

    // 3. Advance non-blocking per-vehicle burst state machine
    private _wakeAt = _nextInfFire;
    {
        _x params ["_v", "_p"];
        private _vKey = hashValue _v;
        private _st = _vehStates get _vKey;
        if (isNil "_st") then {
            _st = createHashMapFromArray [
                ["phase", "IDLE"],
                ["target", +_p],
                ["nextBurst", 0],
                ["nextStep", 0],
                ["aimStart", 0],
                ["turret", []],
                ["mg", ""],
                ["wpn", ""],
                ["muzzle", ""],
                ["mode", ""],
                ["shotsLeft", 0],
                ["watched", []]
            ];
            _vehStates set [_vKey, _st];
        } else {
            private _oldTarget = _st getOrDefault ["target", []];
            if (count _oldTarget < 3 || {(_oldTarget distance _p) > 5}) then {
                [_st] call _fnc_clearWatched;
                _st set ["target", +_p];
                _st set ["phase", "IDLE"];
                _st set ["nextBurst", 0];
                _st set ["nextStep", 0];
                _st set ["aimStart", 0];
                _st set ["shotsLeft", 0];
            };
        };

        private _phase = _st get "phase";
        if (_phase isEqualTo "IDLE" && {_now >= (_st get "nextBurst")}) then {
            _st set ["nextBurst", _now + AIC_SUPPRESS_PERIOD];
            if ([_v, _p, call _fnc_getFriendlyData] call _fnc_fireSafe) then {
                [_v, "doSuppressiveFire", _p] call AIC_fnc_do;
                private _g = gunner _v;
                if (!isNull _g && {alive _g} && {!isPlayer _g}) then {
                    private _turret = _v unitTurret _g;
                    if (_turret isEqualType [] && {_turret isNotEqualTo []}) then {
                        private _mg = [_v, _turret] call _fnc_mgOf;
                        private _ws = weaponState [_v, _turret];
                        if (_ws isEqualType [] && {count _ws >= 3}) then {
                            _st set ["turret", _turret];
                            _st set ["mg", _mg];
                            if (_mg isNotEqualTo "" && {(_ws select 0) isNotEqualTo _mg} && {(_v ammo _mg) > 0}) then {
                                [_v, "selectWeaponTurret", [_mg, _turret]] call AIC_fnc_do;
                                _st set ["phase", "SELECT_WAIT"];
                                _st set ["nextStep", _now + 0.5];
                            } else {
                                _ws params ["_wpn", "_muzzle", "_mode"];
                                if (_wpn isNotEqualTo "" && {_muzzle isNotEqualTo ""} && {_mode isNotEqualTo ""} && {[_v, _turret, _wpn] call _fnc_hasAmmo} && {[_wpn] call _fnc_isSuppressSafeWep}) then {
                                    [[_g, _v], "doWatch", ASLToAGL _p] call AIC_fnc_do;
                                    _st set ["watched", [_g, _v]];
                                    _st set ["wpn", _wpn];
                                    _st set ["muzzle", _muzzle];
                                    _st set ["mode", _mode];
                                    _st set ["aimStart", _now];
                                    _st set ["phase", "AIM_WAIT"];
                                    _st set ["nextStep", _now + 0.5];
                                };
                            };
                        };
                    };
                };
            };
            _phase = _st get "phase";
        };

        if (_phase isEqualTo "SELECT_WAIT" && {_now >= (_st get "nextStep")}) then {
            private _g = gunner _v;
            private _ws = weaponState [_v, _st get "turret"];
            if (!isNull _g && {alive _g} && {!isPlayer _g} && {_ws isEqualType []} && {count _ws >= 3}) then {
                _ws params ["_wpn", "_muzzle", "_mode"];
                if (_wpn isNotEqualTo "" && {_muzzle isNotEqualTo ""} && {_mode isNotEqualTo ""} && {[_v, _st get "turret", _wpn] call _fnc_hasAmmo} && {[_wpn] call _fnc_isSuppressSafeWep}) then {
                    [[_g, _v], "doWatch", ASLToAGL _p] call AIC_fnc_do;
                    _st set ["watched", [_g, _v]];
                    _st set ["wpn", _wpn];
                    _st set ["muzzle", _muzzle];
                    _st set ["mode", _mode];
                    _st set ["aimStart", _now];
                    _st set ["phase", "AIM_WAIT"];
                    _st set ["nextStep", _now + 0.5];
                } else {
                    _st set ["phase", "IDLE"];
                };
            } else {
                _st set ["phase", "IDLE"];
            };
            _phase = _st get "phase";
        };

        if (_phase isEqualTo "AIM_WAIT" && {_now >= (_st get "nextStep")}) then {
            private _g = gunner _v;
            private _wpn = _st get "wpn";
            if (isNull _g || {!alive _g} || {isPlayer _g} || {!([_v, _st get "turret", _wpn] call _fnc_hasAmmo)}) then {
                _st set ["phase", "IDLE"];
            } else {
                private _dir = _v weaponDirection _wpn;
                private _want = vectorNormalized (_p vectorDiff (getPosASL _v));
                private _wl = toLowerANSI _wpn;
                private _isGl = (_wl find "gmg") >= 0 || {(_wl find "gl") >= 0} || {(_wl find "mortar") >= 0};
                private _onTarget = if (_isGl) then {
                    private _d2 = vectorNormalized [_dir select 0, _dir select 1, 0];
                    private _w2 = vectorNormalized [_want select 0, _want select 1, 0];
                    (acos (((_d2 vectorCos _w2) max -1) min 1)) < AIC_SUPPRESS_AIM
                } else {
                    (acos (((_dir vectorCos _want) max -1) min 1)) < AIC_SUPPRESS_AIM
                };
                if (_onTarget) then {
                    if ([_v, _p, call _fnc_getFriendlyData] call _fnc_fireSafe) then {
                        private _shots = [AIC_SUPPRESS_VEH_SHOTS, AIC_SUPPRESS_VEH_SHOTS_MG] select (_wpn isEqualTo (_st get "mg"));
                        _st set ["shotsLeft", _shots];
                        _st set ["phase", "FIRING"];
                        _st set ["nextStep", _now];
                    } else {
                        _st set ["phase", "IDLE"];
                    };
                } else {
                    if ((_now - (_st get "aimStart")) > 4) then {
                        _st set ["phase", "IDLE"];
                    } else {
                        _st set ["nextStep", _now + 0.5];
                    };
                };
            };
            _phase = _st get "phase";
        };

        if (_phase isEqualTo "FIRING" && {_now >= (_st get "nextStep")}) then {
            private _g = gunner _v;
            private _wpn = _st get "wpn";
            private _shotsLeft = _st get "shotsLeft";
            if (_shotsLeft <= 0 || {isNull _g} || {!alive _g} || {isPlayer _g} || {!([_v, _st get "turret", _wpn] call _fnc_hasAmmo)} || {!([_v, _p, call _fnc_getFriendlyData] call _fnc_fireSafe)}) then {
                _st set ["phase", "IDLE"];
            } else {
                [_g, "forceWeaponFire", [_st get "muzzle", _st get "mode"]] call AIC_fnc_do;
                _shotsLeft = _shotsLeft - 1;
                _st set ["shotsLeft", _shotsLeft];
                if (_shotsLeft <= 0) then {
                    _st set ["phase", "IDLE"];
                } else {
                    _st set ["nextStep", _now + 0.3];
                };
            };
            _phase = _st get "phase";
        };

        if (_phase isEqualTo "IDLE") then {
            _wakeAt = _wakeAt min (_st get "nextBurst");
        } else {
            _wakeAt = _wakeAt min (_st get "nextStep");
        };
    } forEach _vehJobs;

    sleep (((_wakeAt - time) max 0.1) min AIC_SUPPRESS_PERIOD);
};
