/*
 * Name: AIC_fnc_supplyCycle
 * Description:
 *   Sends the commander's repair, fuel and ammo trucks to its vehicles
 *   (server only, setting "useSupplyTrucks"). AI crews rarely use a supply
 *   truck by themselves, so the work is done here.
 *   A vehicle needs service with damage above 0.3 or unable to move (repair),
 *   fuel below 0.25 (fuel), or ammunition (unarmed vehicles never): only the
 *   magazines of the turrets with real weapons (AIC_fnc_vehicleWeapons;
 *   smoke, flare and chaff magazines left out) count, per turret the share
 *   of magazines still holding rounds, the first armed turret (the main
 *   gun) weighted twice; ammo is needed when an armed turret has nothing
 *   left or the weighted share is below AIC_SUPPLY_AMMO_LOW, or when mounted
 *   combat pylon magazines (getPylonMagazines filtered by AIC_fnc_isCombatMag,
 *   checked with 1-based ammoOnPylon) are empty or below AIC_SUPPLY_AMMO_LOW.
 *   Ground vehicles and landed helicopters count, static weapons and player
 *   vehicles do not. Crews that bailed out of an immobile vehicle still count
 *   through their assigned vehicle.
 *   A truck is free with task IDLE or DEFEND, crewed by a transport-only
 *   group, able to move, with fuel, and not at a threatened home. Each cycle up to
 *   AIC_SUPPLY_JOBS_PER_CYCLE free trucks go to the nearest vehicle they can
 *   help within AIC_SUPPLY_RADIUS: task "SUPPLY", record keys "supplyTarget",
 *   "supplyWp", "supplyArrive". Vehicles with an enemy known
 *   within AIC_SUPPLY_DANGER_RADIUS are left until the area is clear.
 *   Within AIC_SUPPLY_REACH of a vehicle, after AIC_SUPPLY_WORK_TIME seconds,
 *   the truck does all it can: setDamage 0, setFuel 1, and ammo refill
 *   (AIC_fnc_rearmVehicle), each using a quarter of that cargo, and the crew is told to
 *   get back in.
 *   A job ends when it is done, or the target is gone, in danger, or not
 *   reached in AIC_SUPPLY_TIMEOUT seconds. After a completed service, if the
 *   truck still has stock and another safe needy vehicle is within 600 m, it
 *   stays IDLE to chain directly to it this cycle. Otherwise, if far from its
 *   nearest base (> 1.5 x base radius), the truck is immediately issued RTB;
 *   else it goes IDLE. Trucks near any held friendly base (nearestBase) are
 *   filled up again. Target selection ranks needy vehicles by urgency
 *   (immobile/low fuel, combat vehicle type, empty combat ammo) weighted
 *   against distance.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - number of vehicles serviced
 *
 * Example:
 *   [_cmd] call AIC_fnc_supplyCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {0};
if (count _cmd == 0) exitWith {0};
if !(([_cmd, "useSupplyTrucks"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _compatCache = AIC_ns getOrDefault ["compatMagsClasses", createHashMap];
AIC_ns set ["compatMagsClasses", _compatCache];
private _defMagsCache = AIC_ns getOrDefault ["turretDefMagsClasses", createHashMap];
AIC_ns set ["turretDefMagsClasses", _defMagsCache];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];

private _records = (values _groupData) select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["group", grpNull]) isEqualType grpNull}
    && {!isNull (_x getOrDefault ["group", grpNull])}
    && {({alive _x} count (units (_x get "group"))) > 0}
};

// what this vehicle needs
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
private _fnc_needs = {
    params ["_v"];
    private _needs = [];
    if ((damage _v) > 0.3 || {!canMove _v}) then {_needs pushBack "repair";};
    if ((fuel _v) < 0.25) then {_needs pushBack "fuel";};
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
        if (_empty || {_weights > 0 && {(_sum / _weights) < AIC_SUPPLY_AMMO_LOW}}) then {_needs pushBack "ammo";};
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
            if (_pCapSum > 0 && { _pRounds <= 0 || { (_pRounds / _pCapSum) < AIC_SUPPLY_AMMO_LOW } }) then {
                _needs pushBack "ammo";
            };
        };
    };
    _needs
};

// what a truck has left of each thing it carries (cached per cycle so async HC AIC_fnc_do writes stay coherent)
private _cargoOverride = createHashMap;
private _fnc_getCargo = {
    params ["_truck", "_idx"];
    private _cv = _cargoOverride get (hashValue _truck);
    if (isNil "_cv") then {
        _cv = [getRepairCargo _truck, getFuelCargo _truck, getAmmoCargo _truck];
        _cargoOverride set [hashValue _truck, _cv];
    };
    _cv select _idx
};
private _fnc_setCargoLocal = {
    params ["_truck", "_idx", "_val"];
    private _cv = _cargoOverride get (hashValue _truck);
    if (isNil "_cv") then {
        _cv = [getRepairCargo _truck, getFuelCargo _truck, getAmmoCargo _truck];
    };
    _cv set [_idx, _val];
    _cargoOverride set [hashValue _truck, _cv];
};
private _fnc_stock = {
    params ["_truck"];
    ([_truck] call AIC_fnc_supplyRoles) select {
        switch (_x) do {
            case "repair": {([_truck, 0] call _fnc_getCargo) > 0};
            case "fuel": {([_truck, 1] call _fnc_getCargo) > 0};
            default {([_truck, 2] call _fnc_getCargo) > 0};
        }
    }
};

// the truck's own vehicle, if its group drives it
private _fnc_truck = {
    params ["_grp"];
    private _ldr = [_grp] call AIC_fnc_groupLeader;
    private _v = if (!isNull _ldr) then { objectParent _ldr } else { objNull };
    if (isNull _v || {!alive _v} || {!canMove _v} || {(fuel _v) < 0.02} || {!alive (driver _v)} || {(group (driver _v)) isNotEqualTo _grp}) exitWith {objNull};
    _v
};

private _fnc_finish = {
    params ["_rec", ["_allowChain", false]];
    private _grp = _rec get "group";
    private _prevTarget = _rec getOrDefault ["supplyTarget", objNull];
    _rec set ["supplyTarget", objNull];
    private _truck = [_grp] call _fnc_truck;
    // multi-stop servicing: stay IDLE to chain straight to another safe needy vehicle within 600 m
    private _chain = false;
    if (_allowChain && { !isNull _truck }) then {
        private _remStock = [_truck] call _fnc_stock;
        if (_remStock isNotEqualTo []) then {
            {
                {
                    private _cv = objectParent _x;
                    if (isNull _cv) then { _cv = assignedVehicle _x; };
                    if (
                        !isNull _cv
                        && { _cv isNotEqualTo _truck }
                        && { _cv isNotEqualTo _prevTarget }
                        && { alive _cv }
                        && { !(_cv in _taken) }
                        && { !(_cv isKindOf "StaticWeapon") }
                        && { _cv isKindOf "LandVehicle" || { _cv isKindOf "Helicopter" && { isTouchingGround _cv } } }
                        && { !isPlayer (effectiveCommander _cv) }
                        && { (_truck distance2D _cv) <= 600 }
                    ) then {
                        private _cNeeds = [_cv] call _fnc_needs;
                        if (
                            (_cNeeds findIf { _x in _remStock }) >= 0
                            && { ([_cmd, getPosATL _cv, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo [] }
                        ) then { _chain = true; };
                    };
                    if (_chain) exitWith {};
                } forEach (units (_x get "group"));
                if (_chain) exitWith {};
            } forEach _records;
        };
    };
    if (_chain) exitWith { [_rec, true] call AIC_fnc_setIdle; };
    private _baseId = if (!isNull _truck) then {[_cmd, getPosATL _truck] call AIC_fnc_nearestBase} else {""};
    private _baseObj = if (_baseId isNotEqualTo "") then {[_cmd, _baseId] call AIC_fnc_getObjective} else {createHashMap};
    private _basePos = _baseObj getOrDefault ["pos", []];
    private _baseR = _baseObj getOrDefault ["radius", 300];
    if !(_baseR isEqualType 0) then {_baseR = 300};
    if (
        !isNull _truck
        && {count _basePos >= 2}
        && {(_truck distance2D _basePos) > (_baseR * 1.5)}
        && {[_cmd, _grp, "RTB", _basePos, _baseId, true] call AIC_fnc_issueOrder}
    ) exitWith {};
    [_rec, true] call AIC_fnc_setIdle;
};

// ------------------------------------------------------------ running jobs
private _served = 0;
private _taken = [];
{
    if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {
        private _st = _x getOrDefault ["supplyTarget", objNull];
        if (_st isEqualType objNull && { !isNull _st } && { alive _st }) then { _taken pushBackUnique _st; };
    };
} forEach _records;
{
    private _rec = _x;
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY") then {continue};
    private _grp = _rec get "group";
    private _truck = [_grp] call _fnc_truck;
    private _target = _rec getOrDefault ["supplyTarget", objNull];
    private _stock = if (isNull _truck) then {[]} else {[_truck] call _fnc_stock};
    private _todo = if (isNull _target || {!alive _target}) then {[]} else {
        ([_target] call _fnc_needs) select {_x in _stock}
    };
    private _reason = switch (true) do {
        case (isNull _truck): {"truck lost"};
        case (_todo isEqualTo []): {"nothing left to do"};
        case ((time - (_rec getOrDefault ["taskTime", time])) > AIC_SUPPLY_TIMEOUT): {"not reached in time"};
        // still a vehicle the truck may serve: a player took it over, or a
        // helicopter left the ground (AIC_fnc_isLanded: a low hover counts)
        case (isPlayer (effectiveCommander _target)): {"a player commands the vehicle"};
        case (_target isKindOf "Air" && {!([_target] call AIC_fnc_isLanded)}): {"the helicopter took off"};
        case (([_cmd, getPosATL _target, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []): {"enemies near the vehicle"};
        default {""};
    };
    if (_reason isNotEqualTo "") then {
        ["%1: supply truck %2 stops: %3", [_side, groupId _grp, _reason]] call AIC_fnc_log;
        if (!isNull _target) then {
            private _ti = _taken find _target;
            if (_ti >= 0) then { _taken deleteAt _ti; };
        };
        [_rec] call _fnc_finish;
        continue;
    };
    _taken pushBackUnique _target;

    if ((_truck distance2D _target) > AIC_SUPPLY_REACH) then {
        _rec set ["supplyArrive", -1];
        // the vehicle moved on: follow it
        private _p = getPosATL _target;
        if ((_p distance2D (_rec getOrDefault ["taskPos", _p])) > (AIC_SUPPLY_REACH * 0.5)) then {
            private _i = _rec getOrDefault ["supplyWp", 0];
            _rec set ["taskPos", [_p select 0, _p select 1, 0]];
            [_grp, _i] setWaypointPosition [_p, 0];
            // also restarts a waypoint the truck had already finished
            [_grp, "setCurrentWaypoint", [_grp, _i]] call AIC_fnc_do;
        };
        continue;
    };

    private _arrive = _rec getOrDefault ["supplyArrive", -1];
    if (_arrive < 0) then {
        _rec set ["supplyArrive", time];
        continue;
    };
    if ((time - _arrive) < AIC_SUPPLY_WORK_TIME) then {continue};

    if ("repair" in _todo) then {
        _target setDamage 0;
        private _nv = (([_truck, 0] call _fnc_getCargo) - 0.25) max 0;
        [_truck, 0, _nv] call _fnc_setCargoLocal;
        [_truck, "setRepairCargo", _nv] call AIC_fnc_do;
    };
    if ("fuel" in _todo) then {
        [_target, "setFuel", 1] call AIC_fnc_do;
        private _nv = (([_truck, 1] call _fnc_getCargo) - 0.25) max 0;
        [_truck, 1, _nv] call _fnc_setCargoLocal;
        [_truck, "setFuelCargo", _nv] call AIC_fnc_do;
    };
    if ("ammo" in _todo) then {
        [_target] call AIC_fnc_rearmVehicle;
        private _nv = (([_truck, 2] call _fnc_getCargo) - 0.25) max 0;
        [_truck, 2, _nv] call _fnc_setCargoLocal;
        [_truck, "setAmmoCargo", _nv] call AIC_fnc_do;
    };
    // a crew that bailed out climbs back in
    {
        private _out = (units (_x get "group")) select {alive _x && {isNull objectParent _x} && {(assignedVehicle _x) isEqualTo _target}};
        if (_out isNotEqualTo []) then {[_out, "orderGetIn", true] call AIC_fnc_do};
    } forEach _records;

    _served = _served + 1;
    ["%1: supply truck %2 (%3) serviced %4: %5", [_side, groupId _grp, typeOf _truck, typeOf _target, _todo]] call AIC_fnc_log;
    [_rec, true] call _fnc_finish;
} forEach _records;

// ------------------------------------------------------------ vehicles in need
// (only looked for when a truck is free)
private _freeTrucks = [];
private _truckVehs = [];
{
    if (
        (_x getOrDefault ["transportOnly", false]) isEqualTo true
        && {(_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND"]}
    ) then {
        private _tv = [_x get "group"] call _fnc_truck;
        if (!isNull _tv && {([_tv] call AIC_fnc_supplyRoles) isNotEqualTo []}) then {
            _freeTrucks pushBack _x;
            _truckVehs pushBack _tv;
        };
    };
} forEach _records;

private _needy = [];
if (_freeTrucks isNotEqualTo []) then {
    private _seen = [];
    {
        {
            private _v = objectParent _x;
            if (isNull _v) then {_v = assignedVehicle _x;};
            if (!isNull _v && {!(_v in _seen)}) then {
                _seen pushBack _v;
                if (
                    alive _v
                    && {!(_v in _taken)}
                    && {!(_v isKindOf "StaticWeapon")}
                    && {_v isKindOf "LandVehicle" || {_v isKindOf "Helicopter" && {isTouchingGround _v}}}
                    && {!isPlayer (effectiveCommander _v)}
                    && {(_truckVehs findIf {_v isNotEqualTo _x && {(_x distance2D _v) < AIC_SUPPLY_RADIUS}}) >= 0}
                ) then {
                    private _needs = [_v] call _fnc_needs;
                    if (_needs isNotEqualTo []) then {_needy pushBack [_v, _needs];};
                };
            };
        } forEach (units (_x get "group"));
    } forEach _records;
};

// ------------------------------------------------------------ new jobs
private _jobs = 0;
// vehicle hash -> no threat near it (filled lazily by the truck loop)
private _safe = createHashMap;
{
    private _rec = _x;
    private _grp = _rec get "group";
    private _truck = [_grp] call _fnc_truck;
    if (isNull _truck) then {continue};

    // filled up again at the nearest held friendly base (falling back to home)
    private _home = _rec getOrDefault ["home", ""];
    private _refillId = [_cmd, getPosATL _truck] call AIC_fnc_nearestBase;
    if (_refillId isEqualTo "") then { _refillId = _home; };
    private _refillObj = [_cmd, _refillId] call AIC_fnc_getObjective;
    private _refillPos = _refillObj getOrDefault ["pos", []];
    private _refillR = _refillObj getOrDefault ["radius", 300];
    if !(_refillR isEqualType 0) then {_refillR = 300};
    if ((_refillObj getOrDefault ["isBase", false]) isEqualTo true
        && {(_refillObj getOrDefault ["owner", sideUnknown]) isEqualTo _side}
        && {count _refillPos >= 2}
        && {(_truck distance2D _refillPos) < (_refillR * 1.5)}) then {
        {
            switch (_x) do {
                case "repair": { [_truck, 0, 1] call _fnc_setCargoLocal; [_truck, "setRepairCargo", 1] call AIC_fnc_do };
                case "fuel": { [_truck, 1, 1] call _fnc_setCargoLocal; [_truck, "setFuelCargo", 1] call AIC_fnc_do };
                default { [_truck, 2, 1] call _fnc_setCargoLocal; [_truck, "setAmmoCargo", 1] call AIC_fnc_do };
            };
        } forEach ([_truck] call AIC_fnc_supplyRoles);
    };

    if (_jobs >= AIC_SUPPLY_JOBS_PER_CYCLE) then {continue};
    if (((_garrisons getOrDefault [_home, createHashMap]) getOrDefault ["threat", 0]) > 0) then {continue};
    private _stock = [_truck] call _fnc_stock;

    private _best = objNull;
    private _bestDist = AIC_SUPPLY_RADIUS;
    private _bestScore = 1e12;
    {
        _x params ["_v", "_needs"];
        private _d = _truck distance2D _v;
        if (
            _d < AIC_SUPPLY_RADIUS
            && {_v isNotEqualTo _truck}
            && {!(_v in _taken)}
            && {(_needs findIf {_x in _stock}) >= 0}
            && {
                // asked once per vehicle and cycle, not once per truck
                private _k = hashValue _v;
                if !(_k in _safe) then { _safe set [_k, ([_cmd, getPosATL _v, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo []]; };
                _safe get _k
            }
        ) then {
            private _urg = 1;
            if (!canMove _v || { fuel _v < 0.1 }) then { _urg = _urg * 0.55; };
            if (([_v] call AIC_fnc_vehicleType) in ["ARMOR", "MECH", "HELI", "ARTY"]) then { _urg = _urg * 0.75; };
            if ("ammo" in _needs && { !([_v] call AIC_fnc_hasCombatAmmo) }) then { _urg = _urg * 0.65; };
            private _score = _d * _urg;
            if (_score < _bestScore) then {
                _bestScore = _score;
                _bestDist = _d;
                _best = _v;
            };
        };
    } forEach _needy;
    if (isNull _best) then {continue};

    [_cmd, _grp, false] call AIC_fnc_setGroupSim;
    [_grp] call AIC_fnc_clearWaypoints;
    if ((leader _grp) isNotEqualTo (driver _truck)) then {[_grp, "selectLeader", (driver _truck)] call AIC_fnc_do};
    [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_grp, "setSpeedMode", "FULL"] call AIC_fnc_do;
    private _p = getPosATL _best;
    private _wp = _grp addWaypoint [_p, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointSpeed "FULL";
    _wp setWaypointCompletionRadius (AIC_SUPPLY_REACH * 0.5);
    [_grp, "setCurrentWaypoint", _wp] call AIC_fnc_do;

    _rec set ["task", "SUPPLY"];
    _rec set ["taskPos", [_p select 0, _p select 1, 0]];
    _rec set ["taskTime", time];
    _rec set ["objective", ""];
    _rec set ["lastPos", getPosATL _truck];
    _rec set ["lastMoveTime", time];
    _rec set ["garrisonToken", -1];
    _rec set ["garrisonDone", false];
    _rec set ["defendPost", []];
    _rec set ["defendPostR", 0];
    _rec set ["vehPosts", false];
    _rec set ["supplyTarget", _best];
    _rec set ["supplyWp", _wp select 1];
    _rec set ["supplyArrive", -1];
    _taken pushBack _best;
    _jobs = _jobs + 1;

    ["%1: supply truck %2 (%3) goes to %4, %5 m away", [_side, groupId _grp, typeOf _truck, typeOf _best, round _bestDist]] call AIC_fnc_log;
} forEach _freeTrucks;

_served
