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
 *   vehicles do not, except manned mortars, which get ammunition only (setting
 *   "supplyMortars", AIC_fnc_mortarNeeds). One inside a held base gets it out of
 *   the base's store, without a truck. Crews that bailed out of an immobile vehicle still count
 *   through their assigned vehicle.
 *   With supply points on (setting "supplyPoints", AIC_fnc_supplyPoints) the
 *   trucks stay at their spots for everything that can come to them
 *   (AIC_fnc_resupplyCycle): only vehicles that cannot drive, or have no
 *   point within reach, are visited, and aircraft on the ground: planes at
 *   an airfield the side holds too, topped up, and by several trucks at a
 *   time when these carry different things. The trucks stop beside them. With
 *   setting "carefulTrucks" each has a place of its own there (AIC_fnc_apronStop;
 *   record keys "supplySide", "supplyStop", "supplyExit", "supplyAt"), comes up
 *   slowly (AIC_fnc_apronWatch), works once it stands, and drives clear of the
 *   aircraft before its job ends ("supplyLeave": since when); a truck for which
 *   there is no room yet waits at a distance.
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
 *   The engine itself draws such trucks to a vehicle that has run dry and
 *   keeps them there: a truck that stands still on its way beside a vehicle
 *   it can help serves that one first (record keys "supplyByVehicle": which
 *   vehicle, "supplyBy": since when).
 *   A job ends when it is done, or the target is gone, in danger, or not
 *   reached in AIC_SUPPLY_TIMEOUT seconds. After a completed service, if the
 *   truck still has stock and another safe needy vehicle is within 600 m, it
 *   stays IDLE to chain directly to it this cycle. Otherwise, if far from its
 *   nearest base (> 1.5 x base radius), the truck is immediately issued RTB;
 *   else it goes IDLE. Trucks near any held friendly base (nearestBase) are
 *   filled up again, as far as the base has it in store (AIC_fnc_baseStock). Target selection ranks needy vehicles by urgency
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
if !(([_cmd, "useSupplyTrucks"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    // switched off while a truck was on its way: nobody else would end its job (an errand has its own cycle)
    {
        if (_x isEqualType createHashMap && {(_x getOrDefault ["task", ""]) isEqualTo "SUPPLY"} && {count (_x getOrDefault ["errand", createHashMap]) == 0}) then {[_x, true] call AIC_fnc_setIdle};
    } forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
    0
};

if (isNil "AIC_ns") then { call AIC_fnc_preInit; };

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];

private _points = [_cmd] call AIC_fnc_supplyPoints;
private _pointsOn = ([_cmd, "supplyPoints"] call AIC_fnc_getSetting) isEqualTo true;
// what a truck is sent for: an aircraft on the ground at a base is topped up
private _atBase = createHashMap;
private _mortars = ([_cmd, "supplyMortars"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_wants = {
    params ["_v"];
    if (_v isKindOf "StaticWeapon") exitWith {if (_mortars) then {[_v] call AIC_fnc_mortarNeeds} else {[]}};
    private _top = false;
    if (_pointsOn && {_v isKindOf "Air"}) then {
        private _k = hashValue _v;
        if !(_k in _atBase) then {
            private _b = [_cmd, [_cmd, getPosATL _v] call AIC_fnc_nearestBase] call AIC_fnc_getObjective;
            _atBase set [_k, count _b > 0 && {(_v distance2D (_b getOrDefault ["pos", [0, 0, 0]])) < 1.5 * (_b getOrDefault ["radius", 300])}];
        };
        _top = _atBase get _k;
    };
    [_v, _top] call AIC_fnc_vehicleNeeds
};
// a vehicle that drives to a supply point itself (AIC_fnc_resupplyCycle), not one that was told to stay
private _fnc_comes = {
    params ["_v", "_needs"];
    _pointsOn && {_v isKindOf "LandVehicle"} && {!(_v isKindOf "StaticWeapon")} && {canMove _v} && {(fuel _v) >= 0.04} && {alive ([_v] call AIC_fnc_driverOf)}
    && {[group ([_v] call AIC_fnc_driverOf)] call AIC_fnc_mayTake}
    && {(_points findIf {((_x select 0) distance2D _v) < AIC_RESUPPLY_RADIUS && {((_x select 1) arrayIntersect _needs) isNotEqualTo []}}) >= 0}
};
// a mortar that fires a mission or changes its place gets nothing until it is done
// (AIC_fnc_moveGuns counts its shells to know when it has fired them all)
private _fnc_gunWorks = {
    params ["_v"];
    if !(_v isKindOf "StaticWeapon") exitWith {false};
    if ((_v getVariable ["AIC_gunBusy", -1]) >= time) exitWith {true};
    private _g = group (gunner _v);
    !isNull _g && {_g getVariable ["AIC_gunsMoving", false]}
};
// the base out of whose store the crew of a mortar gets its shells, empty: none, or nothing in it
private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
};
private _fnc_gunStore = {
    params ["_gun"];
    if (!(_gun isKindOf "StaticWeapon")) exitWith {createHashMap};
    private _i = _bases findIf {((_x get "pos") distance2D _gun) < ((_x getOrDefault ["radius", 300]) max 150)};
    if (_i < 0 || {([_cmd, _bases select _i, "ammo", 0] call AIC_fnc_baseStock) < 0.125}) exitWith {createHashMap};
    _bases select _i
};
private _fnc_serviceable = {
    params ["_v"];
    // (it is towed home: AIC_fnc_towCycle)
    if (!isNull (_v getVariable ["AIC_towBy", grpNull]) || {(time - (_v getVariable ["AIC_towWanted", -1e6])) < 120}) exitWith {false};
    // (nor is it safe there for a repair truck when it is not for a tower)
    if ((time - (_v getVariable ["AIC_towDanger", -1e6])) < AIC_TOW_CALM) exitWith {false};
    _v isKindOf "LandVehicle" || {_v isKindOf "Helicopter" && {isTouchingGround _v}}
    || {_pointsOn && {_v isKindOf "Plane"} && {isTouchingGround _v} && {(abs (speed _v)) < 1}}
};
// what trucks already bring to an aircraft: vehicle hash -> roles
private _bringing = createHashMap;

private _records = (values _groupData) select {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["group", grpNull]) isEqualType grpNull}
    && {!isNull (_x getOrDefault ["group", grpNull])}
    && {({alive _x} count (units (_x get "group"))) > 0}
};

// what a truck has left of each thing it carries (cached per cycle so async HC AIC_fnc_do writes stay coherent)
private _cargoOverride = createHashMap;
private _fnc_getCargo = {
    params ["_truck", "_idx"];
    private _cv = _cargoOverride get (hashValue _truck);
    if (isNil "_cv") then {
        _cv = [_truck] call AIC_fnc_truckCargo;
        _cargoOverride set [hashValue _truck, _cv];
    };
    _cv select _idx
};
private _fnc_setCargoLocal = {
    params ["_truck", "_idx", "_val"];
    private _cv = _cargoOverride get (hashValue _truck);
    if (isNil "_cv") then {
        _cv = [_truck] call AIC_fnc_truckCargo;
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
    // (also while he works on a vehicle beside it: AIC_fnc_repairStart)
    private _v = [_ldr] call AIC_fnc_vehicleOf;
    private _drv = [_v] call AIC_fnc_driverOf;
    if (isNull _v || {!alive _v} || {!canMove _v} || {(fuel _v) < 0.02} || {!alive _drv} || {(group _drv) isNotEqualTo _grp}) exitWith {objNull};
    _v
};

// where the truck stops: at the vehicle, short of a mortar and its crew, beside an
// aircraft (clear of its wings)
private _fnc_stop = {
    params ["_v", "_truck"];
    if (_v isKindOf "StaticWeapon") exitWith {
        private _short = _v getPos [12 min (_v distance2D _truck), _v getDir _truck];
        [_short select 0, _short select 1, 0]
    };
    if !(_v isKindOf "Air") exitWith {getPosATL _v};
    (boundingBoxReal [_v, "Geometry"]) params ["_lo", "_hi"];
    private _off = 6 + ((((_hi select 0) - (_lo select 0)) / 2) min 14);
    private _sides = [90, -90] apply {_v getPos [_off, (getDir _v) + _x]};
    _sides select ((_truck distance2D (_sides select 1)) < (_truck distance2D (_sides select 0)))
};

// a truck and an aircraft: its place there, and the way to it (setting "carefulTrucks")
private _careful = ([_cmd, "carefulTrucks"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_apron = {
    params ["_rec", "_truck", "_air"];
    private _used = [];
    {
        if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY" && {(_x getOrDefault ["supplyTarget", objNull]) isEqualTo _air} && {(_x get "group") isNotEqualTo (_rec get "group")}) then {
            _used pushBack (_x getOrDefault ["supplySide", 0]);
        };
    } forEach _records;
    [_truck, _air, _used] call AIC_fnc_apronStop
};
// waypoints for it, behind those the group has; the first one is the one to drive to
private _fnc_lead = {
    params ["_rec", "_air", "_plan"];
    _plan params ["_place", "_stop", "_way", "_exit"];
    private _g = _rec get "group";
    private _first = [];
    {
        private _wp = _g addWaypoint [_x, 0];
        _wp setWaypointType "MOVE";
        // (AIC_fnc_apronWatch slows it down in time)
        _wp setWaypointSpeed (["NORMAL", "FULL"] select (_first isEqualTo []));
        _wp setWaypointCompletionRadius ([10, 5] select (_forEachIndex == count _way));
        if (_first isEqualTo []) then {_first = _wp};
    } forEach (_way + [_stop]);
    [_g, "setCurrentWaypoint", _first] call AIC_fnc_do;
    {_rec set _x} forEach [["supplySide", _place], ["supplyStop", +_stop], ["supplyExit", +_exit], ["supplyAt", getPosATL _air], ["taskPos", +_stop], ["supplyWp", _first select 1]];
    _rec deleteAt "supplyLeave";
};

private _fnc_finish = {
    params ["_rec", ["_allowChain", false]];
    private _grp = _rec get "group";
    {_rec deleteAt _x} forEach ["supplySide", "supplyStop", "supplyExit", "supplyAt", "supplyLeave", "supplyBy", "supplyByVehicle"];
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
                        && { _mortars || { !(_cv isKindOf "StaticWeapon") } }
                        && { [_cv] call _fnc_serviceable }
                        && { !isPlayer (effectiveCommander _cv) }
                        && { (_truck distance2D _cv) <= 600 }
                    ) then {
                        private _cNeeds = [_cv] call _fnc_wants;
                        if (
                            !([_cv, _cNeeds] call _fnc_comes)
                            && { (_cNeeds findIf { _x in _remStock }) >= 0 }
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

// what the truck has to give, a quarter of its load each
private _fnc_serve = {
    params ["_truck", "_target", "_todo"];
    [_target, _todo] call AIC_fnc_serviceVehicle;
    {
        private _i = ["repair", "fuel", "ammo"] find _x;
        if (_i < 0) then {continue};
        private _nv = (([_truck, _i] call _fnc_getCargo) - 0.25) max 0;
        [_truck, _i, _nv] call _fnc_setCargoLocal;
        [_truck, _x, _nv] call AIC_fnc_truckCargo;
    } forEach _todo;
};

// ------------------------------------------------------------ running jobs
private _served = 0;
private _taken = [];
{
    if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {
        private _st = _x getOrDefault ["supplyTarget", objNull];
        if (_st isEqualType objNull && { !isNull _st } && { alive _st }) then {
            _taken pushBackUnique _st;
            private _tv = [_x get "group"] call _fnc_truck;
            private _b = _bringing getOrDefault [hashValue _st, [], true];
            if (!isNull _tv) then {{_b pushBackUnique _x} forEach ([_tv] call AIC_fnc_supplyRoles)};
        };
    };
} forEach _records;
{
    private _rec = _x;
    // (a truck on an errand, such as a convoy, is not this function's: AIC_fnc_errandStart)
    if ((_rec getOrDefault ["task", ""]) isNotEqualTo "SUPPLY" || {count (_rec getOrDefault ["errand", createHashMap]) > 0}) then {continue};
    private _grp = _rec get "group";
    private _truck = [_grp] call _fnc_truck;
    private _target = _rec getOrDefault ["supplyTarget", objNull];
    // done at an aircraft: it drives clear of it first (AIC_fnc_apronWatch)
    if ("supplyLeave" in _rec) then {
        if (isNull _truck || {isNull _target} || {(time - (_rec get "supplyLeave")) > AIC_APRON_LEAVE} || {(_truck distance2D _target) > AIC_APRON_OUT}
            || {([_cmd, getPosATL _truck, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []}) then {[_rec, true] call _fnc_finish};
        continue;
    };
    private _stock = if (isNull _truck) then {[]} else {[_truck] call _fnc_stock};
    private _todo = if (isNull _target || {!alive _target}) then {[]} else {
        ([_target] call _fnc_wants) select {_x in _stock}
    };
    private _reason = switch (true) do {
        case (isNull _truck): {"truck lost"};
        case (_todo isEqualTo []): {"nothing left to do"};
        case (isNil {_truck getVariable "AIC_mineHeld"} && {(time - (_rec getOrDefault ["taskTime", time])) > AIC_SUPPLY_TIMEOUT + (_rec getOrDefault ["supplyExtra", 0])}): {"not reached in time"};
        // still a vehicle the truck may serve: a player took it over, or a
        // helicopter left the ground (AIC_fnc_isLanded: a low hover counts)
        case (isPlayer (effectiveCommander _target)): {"a player commands the vehicle"};
        case (_target isKindOf "Air" && {!([_target] call AIC_fnc_isLanded)}): {"the helicopter took off"};
        // (no truck runs after a plane that taxis; once it stands it is served again)
        case (_careful && {_target isKindOf "Plane"} && {(abs (speed _target)) > 5}): {"the plane rolls"};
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

    // (at an aircraft it works once it stands)
    private _apron = "supplySide" in _rec;
    if ((_truck distance2D _target) > AIC_SUPPLY_REACH || {_apron && {(abs (speed _truck)) >= 1}}) then {
        _rec set ["supplyArrive", -1];
        // the vehicle moved on: follow it
        private _p = if (_apron) then {_rec get "supplyStop"} else {[_target, _truck] call _fnc_stop};
        if (_apron) then {
            private _waits = (_rec get "supplySide") == 0;
            private _moved = (_target distance2D (_rec get "supplyAt")) > AIC_APRON_MOVED;
            if (_waits || _moved) then {
                private _plan = [_rec, _truck, _target] call _fnc_apron;
                if (_moved || {(_plan select 0) != 0}) then {
                    [_rec, _target, _plan] call _fnc_lead;
                    // (still far away: round the enemy as before)
                    [_cmd, _grp, _rec get "supplyStop", [], "supplyWp"] call AIC_fnc_safeRoads;
                };
                // (waiting for its turn is no reason to give up)
                if (_waits && {(_truck distance2D _p) < AIC_SUPPLY_REACH}) then {_rec set ["taskTime", time]};
            };
        };
        if (!_apron && {(_p distance2D (_rec getOrDefault ["taskPos", _p])) > (AIC_SUPPLY_REACH * 0.5)}) then {
            private _i = _rec getOrDefault ["supplyWp", 0];
            _rec set ["taskPos", [_p select 0, _p select 1, 0]];
            [_grp, _i] setWaypointPosition [_p, 0];
            // also restarts a waypoint the truck had already finished (not past the point of a way round the enemy
            // that is still ahead: AIC_fnc_safeRoads)
            [_grp, "setCurrentWaypoint", [_grp, _i min (currentWaypoint _grp)]] call AIC_fnc_do;
        };
        // the engine sends fuel, ammunition and repair trucks by itself to a
        // vehicle that has run out and keeps them there, whatever their
        // waypoint: that one is served first, then the truck drives on
        private _dry = objNull;
        private _by = _rec getOrDefault ["supplyByVehicle", objNull];
        if ((abs (speed _truck)) < 1) then {
            private _near = ((_truck nearEntities [["LandVehicle"], AIC_SUPPLY_REACH]) - [_truck]) select {
                (side (group (effectiveCommander _x))) isEqualTo _side && {!isPlayer (effectiveCommander _x)} && {[_x] call _fnc_serviceable}
                    && {!([_x] call _fnc_gunWorks)} && {(([_x] call _fnc_wants) findIf {_x in _stock}) >= 0}
            };
            // nearEntities has no fixed order. Finish the same vehicle while it is still eligible.
            _dry = if (_by in _near) then {_by} else {_near param [0, objNull]};
        };
        if (isNull _dry) then {
            _rec deleteAt "supplyBy";
            _rec deleteAt "supplyByVehicle";
        } else {
            if (_by isNotEqualTo _dry) then {
                _rec set ["supplyByVehicle", _dry];
                _rec set ["supplyBy", time];
            };
            private _since = _rec getOrDefault ["supplyBy", time, true];
            if ((time - _since) < AIC_SUPPLY_WORK_TIME) then {continue};
            _rec deleteAt "supplyBy";
            _rec deleteAt "supplyByVehicle";
            private _wants = ([_dry] call _fnc_wants) select {_x in _stock};
            [_truck, _dry, _wants] call _fnc_serve;
            _served = _served + 1;
            ["%1: supply truck %2 (%3) serviced %4 on its way: %5", [_side, groupId _grp, typeOf _truck, typeOf _dry, _wants]] call AIC_fnc_log;
            // (to an aircraft it has more than one: the one it was driving to)
            private _i = _rec getOrDefault ["supplyWp", 0];
            _i = if (_apron) then {((currentWaypoint _grp) max _i) min ((count (waypoints _grp)) - 1)} else {_i min (currentWaypoint _grp)};
            [_grp, "setCurrentWaypoint", [_grp, _i]] call AIC_fnc_do;
        };
        continue;
    };

    // Back at the assigned vehicle, any roadside work was interrupted.
    _rec deleteAt "supplyBy";
    _rec deleteAt "supplyByVehicle";
    // (the truck waits beside it, AIC_SUPPLY_TIMEOUT at most)
    if ([_target] call _fnc_gunWorks) then {continue};
    private _arrive = _rec getOrDefault ["supplyArrive", -1];
    if (_arrive < 0) then {
        _rec set ["supplyArrive", time];
        _rec set ["supplyWork", [_cmd, _target, _todo, _truck] call AIC_fnc_repairStart];
        continue;
    };
    if ((time - _arrive) < (_rec getOrDefault ["supplyWork", AIC_SUPPLY_WORK_TIME])) then {continue};

    [_truck, _target, _todo] call _fnc_serve;
    // a crew that bailed out climbs back in
    {
        private _out = (units (_x get "group")) select {alive _x && {isNull objectParent _x} && {(assignedVehicle _x) isEqualTo _target}};
        if (_out isNotEqualTo []) then {[_out, "orderGetIn", true] call AIC_fnc_do};
    } forEach _records;

    _served = _served + 1;
    ["%1: supply truck %2 (%3) serviced %4: %5", [_side, groupId _grp, typeOf _truck, typeOf _target, _todo]] call AIC_fnc_log;
    if (_apron && {(_rec getOrDefault ["supplyExit", []]) isNotEqualTo []}) then {_rec set ["supplyLeave", time]} else {[_rec, true] call _fnc_finish};
} forEach _records;

// ------------------------------------------------------------ mortars inside a base
// their crews fetch the shells from its store themselves (as squads do: AIC_fnc_squadAmmoCycle)
if (_mortars) then {
    // (every group: a squad with one man in a mortar counts as infantry)
    {
        {
            private _gun = objectParent _x;
            if (isNull _gun || {!(_gun isKindOf "StaticWeapon")} || {_x isNotEqualTo (gunner _gun)} || {isPlayer _x}) then {continue};
            if ([_gun] call _fnc_gunWorks || {([_gun] call AIC_fnc_mortarNeeds) isEqualTo []}) then {continue};
            private _base = [_gun] call _fnc_gunStore;
            if (count _base == 0) then {continue};
            [_cmd, _base, "ammo", 0.25] call AIC_fnc_baseStock;
            [_gun, ["ammo"]] call AIC_fnc_serviceVehicle;
            _served = _served + 1;
            ["%1: %2 gets new shells from the store of '%3'", [_side, typeOf _gun, _base get "id"]] call AIC_fnc_log;
        } forEach (units (_x get "group"));
    } forEach _records;
};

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
                    && {!(_v in _taken) || {_pointsOn && {_v isKindOf "Air"}}}
                    && {_mortars || {!(_v isKindOf "StaticWeapon")}}
                    && {[_v] call _fnc_serviceable}
                    && {!isPlayer (effectiveCommander _v)}
                    && {(_truckVehs findIf {_v isNotEqualTo _x && {(_x distance2D _v) < AIC_SUPPLY_RADIUS}}) >= 0}
                ) then {
                    private _needs = ([_v] call _fnc_wants) - (_bringing getOrDefault [hashValue _v, []]);
                    // (no truck to a mortar that only waits for the end of its fire mission to fill up from the store)
                    if (_needs isNotEqualTo [] && {!([_v, _needs] call _fnc_comes)} && {count ([_v] call _fnc_gunStore) == 0}) then {_needy pushBack [_v, _needs];};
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
            // as far as the base has it (AIC_fnc_baseStock)
            private _i = ["repair", "fuel", "ammo"] find _x;
            private _has = [_truck, _i] call _fnc_getCargo;
            if (_has < 0.99) then {
                private _new = _has + ([_cmd, _refillObj, _x, 1 - _has] call AIC_fnc_baseStock);
                [_truck, _i, _new] call _fnc_setCargoLocal;
                [_truck, _x, _new] call AIC_fnc_truckCargo;
            };
        } forEach ([_truck] call AIC_fnc_supplyRoles);
    };

    if (_jobs >= AIC_SUPPLY_JOBS_PER_CYCLE || {!([_grp] call AIC_fnc_mayTake)}) then {continue};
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
            && {!(_v in _taken) || {_pointsOn && {_v isKindOf "Air"}}}
            && {((_needs - (_bringing getOrDefault [hashValue _v, []])) findIf {_x in _stock}) >= 0}
            && {
                // asked once per vehicle and cycle, not once per truck
                private _k = hashValue _v;
                if !(_k in _safe) then { _safe set [_k, ([_cmd, getPosATL _v, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo []]; };
                _safe get _k
            }
            && {!([_cmd, _rec, getPosATL _v] call AIC_fnc_roadClosed)}
        ) then {
            private _urg = 1;
            // (a mortar never drives: that is no reason to hurry)
            if (!(_v isKindOf "StaticWeapon") && { !canMove _v || { fuel _v < 0.1 } }) then { _urg = _urg * 0.55; };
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
    private _drv = [_truck] call AIC_fnc_driverOf;
    if ((leader _grp) isNotEqualTo _drv) then {[_grp, "selectLeader", _drv] call AIC_fnc_do};
    [_grp, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    [_grp, "setSpeedMode", "FULL"] call AIC_fnc_do;
    {_rec deleteAt _x} forEach ["supplySide", "supplyStop", "supplyExit", "supplyAt", "supplyLeave", "supplyBy", "supplyByVehicle"];
    private _apron = _careful && {_best isKindOf "Air"};
    private _p = [];
    private _wpIdx = -1;
    if (_apron) then {
        [_rec, _best, [_rec, _truck, _best] call _fnc_apron] call _fnc_lead;
        _p = _rec get "supplyStop";
        _wpIdx = _rec get "supplyWp";
    } else {
        _p = [_best, _truck] call _fnc_stop;
        private _wp = _grp addWaypoint [_p, 0];
        _wp setWaypointType "MOVE";
        _wp setWaypointSpeed "FULL";
        _wp setWaypointCompletionRadius (AIC_SUPPLY_REACH * 0.5);
        [_grp, "setCurrentWaypoint", _wp] call AIC_fnc_do;
        _wpIdx = _wp select 1;
    };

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
    _rec set ["supplyWp", _wpIdx];
    _rec deleteAt "supplyExtra";
    _rec set ["supplyArrive", -1];
    if (_apron) then {[_rec, _truck, _best] spawn AIC_fnc_apronWatch};
    [_cmd, _grp, _p, [], "supplyWp"] call AIC_fnc_safeRoads;
    _taken pushBackUnique _best;
    private _b = _bringing getOrDefault [hashValue _best, [], true];
    {_b pushBackUnique _x} forEach _stock;
    _rec set ["inPark", false];
    // (back to its spot as soon as it is done: AIC_fnc_resupplyCycle)
    _rec deleteAt "parkTry";
    _jobs = _jobs + 1;

    ["%1: supply truck %2 (%3) goes to %4, %5 m away", [_side, groupId _grp, typeOf _truck, typeOf _best, round _bestDist]] call AIC_fnc_log;
} forEach _freeTrucks;

_served
