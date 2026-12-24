/*
    Function: AIC_fnc_findTransport

    Description:
        Picks a vehicle group of the commander that can carry an infantry
        group to a destination (server only).
        Candidates are own groups (records in "groupData") of type MOTOR,
        MECH, HELI or PLANE where:
          - the task is IDLE, DEFEND or PATROL, and it is not a base's
            quick-reaction force (record "role" "QRF"). With setting
            "ridesForAttack" also a truck on its way home (task RTB,
            transport-only, on the ground) with nobody but its crew aboard,
            and one that waits with the squads (AIC_fnc_ridesAhead);
          - it does not wait for a repair (AIC_fnc_repairFirst; an unarmed
            truck never does);
          - it is not anti-air (record "antiAir"), not excluded
            ("AIC_exclude") nor (ground vehicles) told to stay ("AIC_hold"), and contains no players;
          - with setting "useMorale", the crew is not broken (record
            "brokenUntil" in the future), transport-only crews included;
          - not engaged in the last 60 s, and for anything but a transport-only
            crew: its home garrison is not threatened (no threat cluster near
            it, "threat" of its "garrisons" entry is 0), so a town under attack
            never lends out its vehicles, and its surplus (minus what other
            groups were already released for this cycle, and minus the
            transports of the same home in the exclude list, which a split
            already counts on) covers it. This is only a check: the surplus
            is reserved by AIC_fnc_orderTransport once the ride is really set
            up (AIC_fnc_canLeaveGarrison);
          - the group crews a vehicle (driver / pilot is an alive member of
            the group) that is alive, canMove, not a Ship, not locked, has no
            player aboard, and has fuel >= AIC_RIDE_MIN_FUEL (ground) or
            AIC_RIDE_MIN_FUEL_AIR (aircraft; >= 0.5 for planes);
          - that vehicle has enough free seats for every alive cargo unit:
            empty cargo seats plus empty FFV (person turret) seats, counted
            once each from a single fullCrew enumeration, minus
            the seats the transport group's own dismounted members need to
            get back in. The transport's own crew is never counted as cargo;
          - the vehicle is within "transportSearchRadius" of the cargo leader
            (AIC_TRANSPORT_RANGE_MULT times that for transport-only crews)
            and is no repair, fuel or ammo truck (AIC_fnc_supplyRoles);
          - HELI only if setting "useAir" is true and the weather lets
            helicopters fly (AIC_fnc_flyingWeather: fog, rain, wind; the
            same rule that grounds CAS), and no fresh (<= 120 s) heavy AA
            threat (aaLevel >= 2) lies within 2200 m of pickup or destination;
            fresh MANPADS (aaLevel 1) within 1100 m demotes helicopters to
            tier 1 with a 2.5x distance cost penalty.
          - PLANE (a transport plane or VTOL with cargo seats: the squad
            jumps by parachute, AIC_fnc_paradrop) only with settings
            "useParadrop" and "useAir", flying weather, a trip longer than
            "paradropDistance", no fresh (<= 120 s) heavy AA (aaLevel >= 2)
            within 1400 m of the destination, the plane standing on the ground
            at an airfield the side holds (AIC_fnc_heldAirfield, within
            AIC_AIRFIELD_TURNAROUND_RANGE), not on its way to or in a
            turnaround (record "airfield"), fuel >= 0.5, and within
            AIC_PARA_PICKUP_RANGE of the cargo leader (the squad walks to it);
            ground vehicles only if they are not farther from the cargo than
            the cargo's own trip (2 * trip for transport-only crews, otherwise
            walking is faster);
          - the group has no order waiting in the commander's "orderQueue"
            (AIC_fnc_queuedGroups): a group the planner already took for a
            job is nobody's taxi (but one that waits until it is time to attack the
            same place takes them along: AIC_fnc_setOutLater).
        Preference: aircraft (HELI or PLANE) in tier 0 if the trip is longer
        than "heliTransportDistance" (and "useAir" and flying weather),
        otherwise ground vehicles in tier 0. Within a tier the cost is
        distance * (1 + 0.6 * armament), armament 0 = unarmed, 1 = machine
        guns, 2 = cannons / rockets / missiles or any tracked vehicle (planes
        add +1 to armament so a nearby helicopter goes first), so trucks and
        light cars are taken before IFVs and tanks (weapons as in
        AIC_fnc_vehicleWeapons). Groups at home in a base are preferred: other
        homes add 25 % to the cost. Within a group the leader's vehicle is
        taken first, then the one with most seats.
        Tanks (a "Tank" that the editor lists among the tanks, not the APCs)
        carry nobody with setting "armourPairs" on, unless the caller asks
        for them (parameter 5), when nothing else could be had.

        The pool. One order asks several times: AIC_fnc_issueOrder once for
        the whole group, AIC_fnc_splitForRide once per team of every split it
        tries, then issueOrder again for the group that is left. The
        candidate vehicles (every filter above except the seats and the
        garrison surplus, each vehicle's seats counted once) are found on the
        first call and kept on the commander under "transportPool"
        {"cargo" (hashValue), "dest", "time", "entries"}; the later calls of
        the same order (same cargo group and destination, within a few
        seconds) only pick from that list, skipping vehicles that were taken
        meanwhile (not free any more, dead, immobile).
        The chosen vehicle is remembered on the transport group in the local
        group variable "AIC_transportVehicle" for AIC_fnc_orderTransport.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - cargo (infantry) group
        2: ARRAY   - destination position
        3: NUMBER  - (optional) seats needed, for a team of the group
                     (AIC_fnc_splitForRide). Such a probe only answers: it
                     logs nothing and remembers no vehicle. Default: all
                     alive units of the group
        4: ARRAY   - (optional) transport groups to leave out, default []
        5: BOOL    - (optional) tanks too, default false

    Returns:
        GROUP - the transport group, or grpNull if none fits

    Example:
        private _tGroup = [_cmd, _grp, _objPos] call AIC_fnc_findTransport;
        if (!isNull _tGroup) then { ... };
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_cargo", grpNull, [grpNull]],
    ["_dest", [], [[]]],
    ["_seats", -1, [0]],
    ["_exclude", [], [[]]],
    ["_tanks", false, [false]]
];

if (!isServer) exitWith { grpNull };
if (count _cmd == 0 || { isNull _cargo } || { count _dest < 2 }) exitWith { grpNull };
_dest = [_dest select 0, _dest select 1, 0];

private _cargoUnits = (units _cargo) select { alive _x };
if (_cargoUnits isEqualTo []) exitWith { grpNull };
private _probe = _seats > 0;
private _cargoCount = if (_probe) then { _seats } else { count _cargoUnits };
private _cargoLeader = leader _cargo;
if (isNull _cargoLeader || { !alive _cargoLeader }) then { _cargoLeader = _cargoUnits select 0; };
private _cargoPos = getPosATL _cargoLeader;

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if (!(_groupData isEqualType createHashMap) || { count _groupData == 0 }) exitWith { grpNull };

// garrison state (AIC_fnc_garrisonStatus, fresh from this cycle's planner)
private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
private _useMorale = ([_cmd, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
if !(_garrisons isEqualType createHashMap) then { _garrisons = createHashMap; };

private _trip = _cargoPos distance2D _dest;

// free for a ride. A truck that drives home empty turns round for the next squad
private _turnRound = ([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_free = {
    params ["_r"];
    private _task = _r getOrDefault ["task", "IDLE"];
    _task in ["IDLE", "DEFEND", "PATROL"] || {
        _task isEqualTo "SUPPLY" && { ((_r getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AHEAD" }
    } || {
        _turnRound && { _task isEqualTo "RTB" } && { (_r getOrDefault ["transportOnly", false]) isEqualTo true }
        && { (_r getOrDefault ["type", ""]) in ["MOTOR", "MECH"] } && { !("recover" in _r) } && {
            // (not with wounded or stragglers aboard any of its trucks)
            private _g = _r get "group";
            private _vs = ((units _g) apply { objectParent _x }) - [objNull];
            _vs isNotEqualTo [] && { (_vs findIf { ((crew _x) findIf { (group _x) isNotEqualTo _g }) >= 0 }) < 0 }
        }
    }
};

// groups with an order waiting in the queue (realism D) are spoken for;
// asked only when the pool is built (a cached pool already left them out)
private _queued = createHashMap;

// ---------------------------------------------------------------- the pool
// the candidate list of this order, if the last call built it: same cargo
// group and destination, not older than a few seconds (one issueOrder call)
private _cargoKey = hashValue _cargo;
private _pool = _cmd getOrDefault ["transportPool", createHashMap];
private _fresh = _pool isEqualType createHashMap
    && { (_pool getOrDefault ["cargo", ""]) isEqualTo _cargoKey }
    && { (_pool getOrDefault ["dest", []]) isEqualTo _dest }
    && { (time - (_pool getOrDefault ["time", -1e6])) < 5 }
    && { (_pool getOrDefault ["entries", 0]) isEqualType [] };

private _entries = [];
if (_fresh) then {
    _entries = _pool get "entries";
    // a group queued for another job since the pool was built is no taxi either
    _queued = [_cmd, _dest] call AIC_fnc_queuedGroups;
    if !(_queued isEqualType createHashMap) then { _queued = createHashMap; };
} else {
    private _useAir = ([_cmd, "useAir"] call AIC_fnc_getSetting) isEqualTo true;
    private _heliDist = [_cmd, "heliTransportDistance"] call AIC_fnc_getSetting;
    private _searchR = [_cmd, "transportSearchRadius"] call AIC_fnc_getSetting;
    // helicopters stay down in the weather that grounds CAS
    private _heliWeather = [true] call AIC_fnc_flyingWeather;
    private _preferHeli = _useAir && { _heliWeather } && { _trip > _heliDist };
    // transport planes drop the squad by parachute on long trips
    private _usePara = _useAir && { _heliWeather } && { ([_cmd, "useParadrop"] call AIC_fnc_getSetting) isEqualTo true }
        && { _trip > ([_cmd, "paradropDistance"] call AIC_fnc_getSetting) };
    private _heliBlocked = false;
    private _heliAaWarn = false;
    private _planeBlocked = false;
    if (_useAir && { _heliWeather }) then {
        {
            _x params ["_p", "_aa", "_site"];
            private _dDest = _p distance2D _dest;
            private _near = _dDest min (_p distance2D _cargoPos);
            if (_aa >= 2) then {
                if (_near <= 2200) then { _heliBlocked = true; };
                if (_dDest <= 1400) then { _planeBlocked = true; };
            };
            if (_near <= 1100) then { _heliAaWarn = true; };
            // a ride that would go by air: the guns clear the way for the next one
            if (_preferHeli && { _near <= ([1100, 2200] select (_aa >= 2)) }) then { _site set ["wanted", time]; };
        } forEach ([_cmd] call AIC_fnc_airDefences);
        // (no helicopter comes down in the enemy's sight)
        if (!_heliBlocked) then { _heliBlocked = !([_cmd, _cargoPos] call AIC_fnc_airPickup); };
    };
    _queued = [_cmd, _dest] call AIC_fnc_queuedGroups;
    if !(_queued isEqualType createHashMap) then { _queued = createHashMap; };

    {
        private _rec = _y;
        if !(_rec isEqualType createHashMap) then { continue };
        private _grp = _rec getOrDefault ["group", grpNull];
        if (!(_grp isEqualType grpNull) || { isNull _grp } || { _grp isEqualTo _cargo }) then { continue };

        private _type = _rec getOrDefault ["type", ""];
        if !(_type in ["MOTOR", "MECH", "ARMOR", "HELI", "PLANE"]) then { continue };
        if (_type == "HELI" && { !_useAir || { !_heliWeather } || { _heliBlocked } }) then { continue };
        if (_type == "PLANE" && { !_usePara || { _planeBlocked } || { (_rec getOrDefault ["airfield", -1]) >= 0 } }) then { continue };
        if ((hashValue _grp) in _queued) then { continue };
        if !([_rec] call _fnc_free) then { continue };
        // ("AIC_hold" is for squads, vehicles and guns: an aircraft with it flies)
        if (_grp getVariable ["AIC_exclude", false] || { !(_type in ["HELI", "PLANE"]) && { !([_grp] call AIC_fnc_mayTake) } }) then { continue };
        if ((_rec getOrDefault ["antiAir", false]) isEqualTo true) then { continue };
        // got stuck or never came on its last ride (AIC_fnc_transportCycle)
        if ((time - (_rec getOrDefault ["rideFailTime", -1e6])) < AIC_RIDE_ABORT_COOLDOWN) then { continue };
        // to be repaired first
        if ([_cmd, _rec] call AIC_fnc_repairFirst) then { continue };
        // a base's quick-reaction force (AIC_fnc_garrisonCycle) is no taxi
        if ((_rec getOrDefault ["role", ""]) isEqualTo "QRF") then { continue };
        // a threatened garrison keeps its vehicles, a town being fought over
        // too (contested: ours before, no entry in "garrisons"); trucks and
        // other transport-only crews defend nothing, they stay available
        private _home = _rec getOrDefault ["home", ""];
        if !(_home isEqualType "") then { _home = ""; };
        private _transportOnly = (_rec getOrDefault ["transportOnly", false]) isEqualTo true;
        private _homeObj = [_cmd, _home] call AIC_fnc_getObjective;
        if (!_transportOnly && {
            (((_garrisons getOrDefault [_home, createHashMap]) getOrDefault ["threat", 0]) max 0) > 0
            || {
                (_homeObj getOrDefault ["owner", sideUnknown]) isEqualTo sideUnknown
                && { (_homeObj getOrDefault ["prevOwner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", civilian]) }
            }
        }) then { continue };
        // a vehicle in a fight stays in it
        private _engaged = _rec getOrDefault ["lastEngaged", -1e6];
        if (_engaged isEqualType 0 && { (time - _engaged) < 60 }) then { continue };

        private _units = (units _grp) select { alive _x };
        if (_units isEqualTo []) then { continue };
        if ((units _grp) findIf { isPlayer _x } >= 0) then { continue };

        // vehicles driven by this group
        private _vehicles = [];
        {
            private _veh = objectParent _x;
            if (!isNull _veh) then {
                private _drv = [_veh] call AIC_fnc_driverOf;
                if (!isNull _drv && { alive _drv } && { (group _drv) isEqualTo _grp }) then {
                    _vehicles pushBackUnique _veh;
                };
            };
        } forEach _units;
        // the air gates apply to every vehicle, also a helicopter of a group
        // the trucks around it make MOTOR
        if (!_useAir || { !_heliWeather } || { _heliBlocked }) then { _vehicles = _vehicles select { !(_x isKindOf "Helicopter") }; };
        if (_vehicles isEqualTo []) then { continue };

        // prefer base vehicles over the ones of a town garrison
        private _atBase = (_homeObj getOrDefault ["isBase", false]) isEqualTo true || { "frontHome" in _rec };
        private _leaderVeh = [leader _grp] call AIC_fnc_vehicleOf;
        {
            private _veh = _x;
            // (an aircraft needs fuel for the trip and back: AIC_RIDE_MIN_FUEL_AIR)
            if (!alive _veh || { !canMove _veh } || { fuel _veh < ([AIC_RIDE_MIN_FUEL, AIC_RIDE_MIN_FUEL_AIR] select (_veh isKindOf "Air")) } || { (locked _veh) == 2 }) then { continue };
            if (_veh isKindOf "Ship") then { continue };
            // (in a group of tanks only a tank with seats behind: last choice, see "armourPairs")
            private _tank = _veh isKindOf "Tank" && { "tank" in (toLowerANSI (getText (configOf _veh >> "editorSubcategory"))) };
            if (_type isEqualTo "ARMOR" && { !_tank }) then { continue };
            // nobody drives off with a player aboard
            if (((crew _veh) findIf { isPlayer _x }) >= 0) then { continue };
            private _isPlane = _veh isKindOf "Plane";
            if (_isPlane && {
                !_usePara
                || { _planeBlocked }
                || { !isTouchingGround _veh } || { (abs (speed _veh)) > 2 }
                || { ((getPosATL _veh) distance2D _cargoPos) > AIC_PARA_PICKUP_RANGE }
                || { (fuel _veh) < 0.5 }
                || {
                    private _af = [_cmd, getPosATL _veh] call AIC_fnc_heldAirfield;
                    _af isEqualTo [] || { ((_af select 1) distance2D _veh) > AIC_AIRFIELD_TURNAROUND_RANGE }
                }
            }) then { continue };
            // repair, fuel and ammo trucks have their own job
            if (([_veh] call AIC_fnc_supplyRoles) isNotEqualTo []) then { continue };

            private _isHeli = (_veh isKindOf "Air") && { !_isPlane };
            private _d = (getPosATL _veh) distance2D _cargoPos;
            // transport-only vehicles wait at bases and exist to go and fetch squads
            if (_d > (_searchR * ([1, AIC_TRANSPORT_RANGE_MULT] select _transportOnly))) then { continue };
            // a fighting vehicle from farther away than the walk itself is not
            // worth it; a truck not from more than twice as far (its fetch
            // would take longer than the squad's walk)
            if (!_isHeli && { !_isPlane } && { _d > (_trip * ([1, 2] select _transportOnly)) }) then { continue };

            private _arm = [_veh] call AIC_fnc_vehicleArmament;
            // (a plane is a long-trip ride like a helicopter; a helicopter close by still goes first)
            private _tier = if ((_isHeli || _isPlane) isEqualTo _preferHeli) then { 0 } else { 1 };
            private _aaPenalty = 1;
            if (_isHeli && { _heliAaWarn }) then {
                _tier = 1;
                _aaPenalty = 2.5;
            };
            if (_isPlane) then { _arm = _arm + 1; };
            private _key = _tier * 1e7 + _d * _aaPenalty * (1 + 0.6 * _arm) * ([1.25, 1] select _atBase);
            _entries pushBack [_key, _grp, _veh, [_veh, _grp, _cargo] call AIC_fnc_freeSeats, _veh isEqualTo _leaderVeh, _transportOnly, _tank];
        } forEach _vehicles;
    } forEach _groupData;

    // cheapest first (sorted through an index: groups do not compare)
    private _order = [];
    { _order pushBack [_x select 0, _forEachIndex]; } forEach _entries;
    _order sort true;
    _entries = _order apply { _entries select (_x select 1) };

    _cmd set ["transportPool", createHashMapFromArray [
        ["cargo", _cargoKey],
        ["dest", +_dest],
        ["time", time],
        ["entries", _entries]
    ]];
};

// ---------------------------------------------------------------- the pick
// side-effect-free form of AIC_fnc_canLeaveGarrison's test: the home's
// surplus, minus what was released for other groups this cycle, covers the
// group (a transport-only crew has no power in the garrison, nothing to spare)
private _fnc_mayLeave = {
    params ["_grp", "_rec"];
    private _home = _rec getOrDefault ["home", ""];
    if (!(_home isEqualType "") || { _home isEqualTo "" }) exitWith { true };
    private _entry = _garrisons getOrDefault [_home, createHashMap];
    if (count _entry == 0) exitWith { true };
    private _released = _entry getOrDefault ["released", createHashMap];
    if !(_released isEqualType createHashMap) then { _released = createHashMap; };
    if ((hashValue _grp) in _released) exitWith { true };
    private _spare = _entry getOrDefault ["surplus", 0];
    { _spare = _spare - _y; } forEach _released;
    // the transports a split already counted on (AIC_fnc_splitForRide's
    // "_taken") will each reserve their power too: the teams of one squad
    // either all ride or none, so their rides must fit the surplus together
    {
        private _xRec = _groupData getOrDefault [hashValue _x, createHashMap];
        if (
            (_xRec getOrDefault ["home", ""]) isEqualTo _home
            && { !((hashValue _x) in _released) }
            && { !((_xRec getOrDefault ["transportOnly", false]) isEqualTo true) }
        ) then {
            private _xPower = _xRec getOrDefault ["power", 0];
            if (_xPower isEqualType 0) then { _spare = _spare - _xPower; };
        };
    } forEach _exclude;
    private _power = _rec getOrDefault ["power", 0];
    if !(_power isEqualType 0) then { _power = 0; };
    _spare >= _power
};

// per group the best of its fitting vehicles (leader's first, then most
// seats); the group's cost is that vehicle's
private _byGroup = createHashMap;
if (!_tanks) then { _tanks = !(([_cmd, "armourPairs"] call AIC_fnc_getSetting) isEqualTo true); };
{
    _x params ["_key", "_grp", "_veh", "_free", "_leaderVeh", "_transportOnly", "_tank"];
    if (_tank && { !_tanks }) then { continue };
    if (_free < _cargoCount || { isNull _grp } || { _grp in _exclude } || { (hashValue _grp) in _queued }) then { continue };
    // still free (an earlier pick of this order may have taken it since the pool was built)
    private _rec = _groupData getOrDefault [hashValue _grp, createHashMap];
    if (count _rec == 0 || { !([_rec] call _fnc_free) }) then { continue };
    if (!alive _veh || { !canMove _veh }) then { continue };
    // a broken crew stays where it rallied, transport-only crews too
    // (AIC_fnc_orderTransport enforces AIC_fnc_canLeaveGarrison only for non-transportOnly crews)
    private _brokenUntil = _rec getOrDefault ["brokenUntil", -1];
    if (_useMorale && { _brokenUntil isEqualType 0 } && { _brokenUntil > time }) then { continue };
    if (!_transportOnly && { !([_grp, _rec] call _fnc_mayLeave) }) then { continue };

    private _hv = hashValue _grp;
    private _rank = _free + ([0, 1000] select _leaderVeh);
    private _cur = _byGroup getOrDefault [_hv, []];
    if (_cur isEqualTo [] || { _rank > (_cur select 0) }) then {
        _byGroup set [_hv, [_rank, _grp, _veh, _key]];
    };
} forEach _entries;

private _best = grpNull;
private _bestVeh = objNull;
private _bestKey = 1e12;
{
    _y params ["", "_grp", "_veh", "_key"];
    if (_key < _bestKey) then {
        _bestKey = _key;
        _best = _grp;
        _bestVeh = _veh;
    };
} forEach _byGroup;

if (isNull _best) exitWith {
    if (!_probe && { !isNil "AIC_ns" } && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["%1: no transport for group %2 (%3 units, trip %4 m)", [
            _cmd getOrDefault ["side", sideUnknown], groupId _cargo, _cargoCount, round _trip
        ]] call AIC_fnc_log;
    };
    grpNull
};

if (_probe) exitWith { _best };

_best setVariable ["AIC_transportVehicle", _bestVeh];

["%1: transport for group %2: %3 (%4, %5 m away, trip %6 m)", [
    _cmd getOrDefault ["side", sideUnknown], groupId _cargo, groupId _best,
    typeOf _bestVeh, round ((getPosATL _bestVeh) distance2D _cargoPos), round _trip
]] call AIC_fnc_log;

_best
