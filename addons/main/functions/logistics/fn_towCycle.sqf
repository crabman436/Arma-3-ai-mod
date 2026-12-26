/*
 * Name: AIC_fnc_towCycle
 * Description:
 *   Brings disabled ground vehicles home once it is safe and puts them back
 *   into service (server only, setting "vehicleRecovery"). Every vehicle a
 *   commanded group ever crewed is remembered (commander key "motorPool":
 *   vehicle hash -> [vehicle, last time it had a crew]). Disabled is one that
 *   is not burnt out and cannot move, or whose crew is dead. Once per
 *   commander cycle:
 *     1. Tows under way (tower group: task "TOW", record key "tow", HashMap
 *        "veh", "tower", "base", "dest", "dir", "phase", "since", "start", "tries",
 *        "way", "route", "roped"; vehicle variable "AIC_towBy": the tower's group). The crew
 *        rides along: its group has the task "TOW" too, and a crew that is
 *        part of a bigger group gets a group of its own (group variables
 *        "AIC_towCrew" and "AIC_exclude" until the vehicle is repaired):
 *          GO     the tower drives to the vehicle; there within AIC_TOW_NEAR.
 *          HITCH  bailed-out crew climbs back in (waited for AIC_TOW_BOARD s
 *                 at most), after AIC_TOW_HITCH_TIME s
 *                 the tower faces its way home (calculatePath, job key
 *                 "route": [m by road, first heading]; the road may begin
 *                 away from the base) and the vehicle is put behind it on
 *                 two ropes (ropeCreate, setTowParent), its weight on them at
 *                 most AIC_TOW_LOAD x the tower's (setMass; its own again
 *                 off the ropes, vehicle variable "AIC_towMass"). Without
 *                 room to put the two in line the tower drives on a little
 *                 and tries again, 4 times. With a player near all that
 *                 waits up to 3 minutes.
 *          HOME   to a free parking place at the base, slowly. After a rope
 *                 that broke or a tower that hangs it is hitched again, 4
 *                 times (counted anew from the first time on the ropes).
 *        Contact at the tower or the vehicle lets the vehicle go where it is;
 *        on the way HOME only enemies ahead of the tower, or shots at it.
 *     2. The workshop (commander key "workshop"): a vehicle that is home, or
 *        was disabled at a base where no repair truck can come, is repaired,
 *        refuelled and rearmed after AIC_TOW_WORKSHOP s. One without a crew
 *        gets a crew that has lost its vehicle (record "crewLost",
 *        AIC_fnc_updateGroups) and waits at that base: its own first, then
 *        one of the right size, pilots only for an aircraft or an unarmed
 *        vehicle. One that is on its way there is waited for,
 *        AIC_TOW_CREW_WAIT s at most. Without any the largest squad at that
 *        base that can spare the men gives them (keeping at least
 *        AIC_TOW_SQUAD_KEEP), but none for an aircraft.
 *        An empty vehicle of the pool that stands at a base goes through the
 *        workshop as well, an aircraft only if pilots wait there and no
 *        player is near it. Vehicles the mission maker placed empty are not
 *        in the pool and stay as they are. One that a player drove last,
 *        or had driven by a man of their own squad (vehicle variable
 *        "AIC_playerUsed": the player, until a crew of ours has it again),
 *        is kept for them while they live and play: it is only fetched when
 *        it cannot move.
 *     3. New tows, at most AIC_TOW_JOBS at once: the vehicle has had no
 *        contact for AIC_TOW_CALM s (its crew has been gone as long), no
 *        enemies have been known near it for as long (vehicle variable
 *        "AIC_towDanger": when they last were, or when a tow to it was
 *        broken off for them; AIC_fnc_supplyCycle sends no truck there
 *        either), it does not lie at or in view of a place the
 *        enemy holds (AIC_ROAD_OFF m from the edge, AIC_fnc_placeSees), and no
 *        assault of ours is going in within AIC_TOW_FIGHT m of it. A
 *        vehicle above AIC_TOW_HEAVY kg needs a tower above AIC_TOW_TRACTOR
 *        (tracked recovery vehicle). Recovery vehicles go first, then repair
 *        trucks, then other trucks, fuel and ammunition trucks last.
 *   Without a tower that can do it the repair truck comes to the vehicle
 *   (AIC_fnc_supplyCycle), as for one that only has no fuel left.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - vehicles put back into service
 *
 * Example:
 *   [_cmd] call AIC_fnc_towCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
if !(_groupData isEqualType createHashMap) exitWith {0};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _on = ([_cmd, "vehicleRecovery"] call AIC_fnc_getSetting) isEqualTo true;
private _records = (values _groupData) select {
    _x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}
};
private _now = time;
// the jobs under way, vehicle hash -> job (the same as the tower's record key
// "tow"): it is known here also when the tower and its record are gone
private _tows = _cmd getOrDefault ["tows", createHashMap, true];

private _fnc_player = {
    params ["_p", "_r"];
    ((allPlayers - entities "HeadlessClient_F") findIf {(_x distance2D _p) < _r}) >= 0
};
private _fnc_unhitch = {
    params ["_tower", "_v"];
    if (!isNull _v) then {
        _v setTowParent objNull;
        private _mass = _v getVariable ["AIC_towMass", 0];
        if (_mass > 0) then {_v setMass _mass; _v setVariable ["AIC_towMass", nil]};
    };
    if (!isNull _tower) then {{ropeDestroy _x} forEach (ropes _tower)};
};
// the crew of a towed vehicle is under command again
private _fnc_freeCrew = {
    params ["_v", ["_more", []]];
    private _gs = [];
    {if (alive _x) then {_gs pushBackUnique (group _x); if (local _x) then {_x enableAI "PATH"}}} forEach ((crew _v) + _more);
    {
        if (_x getVariable ["AIC_towCrew", false]) then {
            _x setVariable ["AIC_towCrew", nil];
            _x setVariable ["AIC_exclude", nil];
        };
        private _cr = _groupData getOrDefault [hashValue _x, createHashMap];
        if (count _cr > 0 && {!("tow" in _cr)} && {(_cr getOrDefault ["task", ""]) isEqualTo "TOW"}) then {[_cr, true] call AIC_fnc_setIdle};
    } forEach _gs;
};
// the ropes come off, the crew is free, aboard or not (`_home`: those aboard wait for the repair)
private _fnc_letGo = {
    params ["_job", ["_home", false]];
    private _v = _job get "veh";
    private _tower = _job getOrDefault ["tower", objNull];
    [_tower, _v] call _fnc_unhitch;
    // (the limit of the way home stays on the vehicle, whatever its order is now and whoever drives it
    // next. Another script that slows it has sent its own since, and marked it)
    if (alive _tower && {(["AIC_marchSpeed", "AIC_vehSlow"] findIf {_tower getVariable [_x, false]}) < 0}
        && {(["AIC_columnSpeed", "AIC_followSpeed"] findIf {!isNil {_tower getVariable _x}}) < 0}) then {[_tower, "limitSpeed", 1000] call AIC_fnc_do};
    if (!isNull _v) then {_v setVariable ["AIC_towBy", nil]};
    _tows deleteAt (_job get "key");
    private _men = _job get "men";
    if (_home) then {
        private _aboard = ((crew _v) select {alive _x}) apply {group _x};
        [objNull, _men select {!((group _x) in _aboard)}] call _fnc_freeCrew;
    } else {
        [_v, _men] call _fnc_freeCrew;
    };
};
// The ropes belong to the original truck. A replacement must qualify for a new job.
private _changedTrucks = [];
private _fnc_tower = {
    params ["_g", "_job"];
    private _t = _job getOrDefault ["tower", objNull];
    if (isNull _t || {objectParent ([_g, false] call AIC_fnc_groupLeader) isNotEqualTo _t}
        || {!alive (driver _t)} || {(group (driver _t)) isNotEqualTo _g}) exitWith {objNull};
    _t
};
private _fnc_end = {
    params ["_rec", "_why", ["_home", false]];
    private _job = _rec get "tow";
    private _g = _rec get "group";
    [_job, _home] call _fnc_letGo;
    // (not the same one again at once)
    if (_why in ["the ropes do not hold", "it does not get on", "it takes too long"]) then {_rec set ["towFailed", [_job get "veh", _now]]};
    // (nor any other tower before it is quiet there)
    if (_why in ["enemies near the tower", "enemies near the vehicle"] && {!isNull (_job get "veh")}) then {(_job get "veh") setVariable ["AIC_towDanger", _now]};
    _rec deleteAt "tow";
    ["%1: %2 stops towing: %3", [_side, groupId _g, _why]] call AIC_fnc_log;
    if ((_rec getOrDefault ["task", ""]) isEqualTo "TOW") then {
        private _tower = [_g, _job] call _fnc_tower;
        if (isNull _tower) then {_changedTrucks pushBack _g};
        private _base = [_cmd, _job get "base"] call AIC_fnc_getObjective;
        private _bp = _base getOrDefault ["pos", []];
        if (!isNull _tower && {count _bp >= 2} && {(_base getOrDefault ["owner", sideUnknown]) isEqualTo _side} && {(_tower distance2D _bp) > 1.5 * (_base getOrDefault ["radius", 300])}
            && {[_cmd, _g, "RTB", _bp, _job get "base", true] call AIC_fnc_issueOrder}) exitWith {};
        [_rec, true] call AIC_fnc_setIdle;
        // (it drove CARELESS and held its fire, and no order changes that while it waits)
        [_g, "setBehaviour", "AWARE"] call AIC_fnc_do;
        [_g, "setCombatMode", "YELLOW"] call AIC_fnc_do;
    };
};
private _fnc_drive = {
    params ["_g", "_p", "_speed", "_radius"];
    [_g] call AIC_fnc_clearWaypoints;
    [_g, "setBehaviour", "CARELESS"] call AIC_fnc_do;
    [_g, "setCombatMode", "GREEN"] call AIC_fnc_do;
    [_g, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    private _wp = _g addWaypoint [_p, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointCompletionRadius _radius;
    [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    [vehicle (leader _g), "limitSpeed", _speed] call AIC_fnc_do;
};
// asks the engine for the tower's way home: job key "route" [length in m, first
// heading], some frames later (the event may come twice, the second time with the
// two ends only)
private _fnc_route = {
    params ["_tower", "_job"];
    _job deleteAt "route";
    private _from = getPosATL _tower;
    private _a = calculatePath [["car", "wheeled_APC"] select (_tower isKindOf "Tank"), "safe", _from, _job get "dest"];
    if (isNull _a) exitWith {};
    _a setVariable ["AIC_towJob", [_job, _from]];
    _a addEventHandler ["PathCalculated", {
        params ["_agent", "_path"];
        (_agent getVariable ["AIC_towJob", [createHashMap, []]]) params ["_job", "_from"];
        if (_from isEqualTo [] || {count _path < 4}) exitWith {};
        private _len = 0;
        for "_i" from 1 to (count _path) - 1 do {_len = _len + ((_path select _i) distance2D (_path select (_i - 1)))};
        if (_len <= ((_job getOrDefault ["route", []]) param [0, 0])) exitWith {};
        private _i = _path findIf {(_x distance2D _from) > 30};
        if (_i >= 0) then {_job set ["route", [_len, _from getDir (_path select _i)]]};
    }];
};
// puts the two in line and ropes them: "" = done, else why not. Call it in one
// go (isNil): this script is spread over many frames, and between two of them the
// turned tower stood in the vehicle, which blew up both with their crews
private _fnc_hitch = {
    params ["_tower", "_v", "_dest", ["_route", []]];
    (boundingBoxReal [_tower, "Geometry"]) params ["_tLo"];
    (boundingBoxReal [_v, "Geometry"]) params ["", "_vHi"];
    private _rear = _tLo select 1;
    private _front = _vHi select 1;
    private _tp = getPosATL _tower;
    private _dir = getDir _tower;
    // turning round with a vehicle on the ropes takes room and time: it faces the
    // way it will take first (`_fnc_route`; the road home may well begin away
    // from the base), with free ground before and behind it. Under the eyes of a
    // player it is not turned
    private _turn = !([_tp, AIC_FORT_PLAYER_NEAR] call _fnc_player);
    private _dirs = [_dir];
    if (_turn) then {
        private _home = _route param [1, _tower getDir _dest];
        _dirs = [0, 25, -25, 50, -50, 75, -75, 180, 155, 205, 130, 230] apply {_home + _x};
        private _road = (_tower nearRoads 15) param [0, objNull];
        if (!isNull _road) then {
            (getRoadInfo _road) params ["", "", "", "", "", "", "_from", "_to"];
            private _rd = _from getDir _to;
            if ((abs ((_rd - _home + 540) % 360 - 180)) > 90) then {_rd = _rd + 180};
            _dirs insert [0, [_rd]];
        };
    };
    // (also what stands there that is not on the map: a wreck, a wall somebody put up)
    private _fnc_clear = {
        (_this apply {(AGLToASL [_x select 0, _x select 1, 0]) vectorAdd [0, 0, 0.9]}) params ["_a", "_b"];
        ((lineIntersectsSurfaces [_a, _b, _tower, _v, true, 4, "GEOM", "FIRE"]) findIf {
            private _o = _x select 2;
            !isNull _o && {!(_o isKindOf "CAManBase")} && {!((attachedTo _o) in [_tower, _v])}
        }) < 0
    };
    private _back = (-_rear) + 5 + _front;
    private _long = _back + _front + 1.5;
    private _fnc_side = {
        params ["_kinds"];
        _dirs findIf {
            private _d = _x;
            ([_back, -9] findIf {
                private _q = _tp getPos [_x, _d + 180];
                (nearestTerrainObjects [_q, ["TREE", "SMALL TREE", "BUILDING", "HOUSE", "WALL", "FENCE", "ROCK", "ROCKS", "POWER LINES"], 5, false]) isNotEqualTo []
                || {((_q nearEntities [_kinds, 5]) - [_tower, _v]) isNotEqualTo []}
            }) < 0
            && {
                private _l = _tp getPos [2, _d + 90];
                private _r = _tp getPos [2, _d - 90];
                private _lb = _l getPos [_long, _d + 180];
                private _rb = _r getPos [_long, _d + 180];
                ([[_l, _lb], [_r, _rb], [_l, _rb], [_r, _lb], [_lb, _rb]] findIf {!(_x call _fnc_clear)}) < 0
            }
        }
    };
    // (rather where nobody stands: the vehicle is put down there)
    private _i = [["LandVehicle", "Air", "CAManBase"]] call _fnc_side;
    if (_i < 0) then {_i = [["LandVehicle", "Air"]] call _fnc_side};
    if (_i < 0) exitWith {"no room"};
    if (_turn) then {
        _dir = _dirs select _i;
        _tower setDir _dir;
        _tower setPosATL [_tp select 0, _tp select 1, 0.2];
        _tower setVectorUp (surfaceNormal _tp);
    };
    private _p = _tp getPos [_back, _dir + 180];
    _tower setVelocity [0, 0, 0];
    _v setDir _dir;
    _v setPosATL [_p select 0, _p select 1, 0.2];
    _v setVectorUp (surfaceNormal _p);
    _v setVelocity [0, 0, 0];
    private _ropes = [-0.8, 0.8] apply {
        ropeCreate [
            _tower, [_x, _rear + 0.3, ((_tower worldToModel [(getPosATL _tower) select 0, (getPosATL _tower) select 1, 0]) select 2) + 1],
            _v, [_x, _front - 0.3, ((_v worldToModel [_p select 0, _p select 1, 0]) select 2) + 1], 5.5
        ]
    };
    _v setTowParent _tower;
    // (with its full weight on the ropes a tank comes home at walking pace)
    if ((getMass _v) > AIC_TOW_LOAD * (getMass _tower)) then {
        _v setVariable ["AIC_towMass", getMass _v];
        _v setMass (AIC_TOW_LOAD * (getMass _tower));
    };
    ["the ropes do not hold", ""] select (({!isNull _x} count _ropes) > 0 && {(getTowParent _v) isEqualTo _tower})
};
private _fnc_men = {
    // living men of a vehicle: aboard, or bailed out near by
    params ["_v"];
    private _in = (crew _v) select {alive _x};
    private _out = ((getPosATL _v) nearEntities ["CAManBase", 250]) select {
        isNull objectParent _x && {(assignedVehicle _x) isEqualTo _v || {(_x getVariable ["AIC_ownVehicle", objNull]) isEqualTo _v}} && {!isPlayer _x} && {(side group _x) isEqualTo _side}
    };
    [_in, _out]
};

// --- the motor pool ---------------------------------------------------------------------------
private _pool = _cmd getOrDefault ["motorPool", createHashMap];
_cmd set ["motorPool", _pool];
private _owned = createHashMap; // vehicles with a living crewman, wherever he is now
private _pilots = false; // do any wait for an aircraft
{
    private _rec = _x;
    // (a crew that went home without its vehicle does not come back for it)
    private _left = (_now - (_rec getOrDefault ["crewLost", _now])) > 180;
    if (_left && {_rec getOrDefault ["crewAir", false]}) then {_pilots = true};
    {
        private _v = objectParent _x;
        private _own = _x getVariable ["AIC_ownVehicle", objNull];
        if (alive _x && {!isNull _own} && {!_left || {(_x distance2D _own) < 300}}) then {_owned set [hashValue _own, true]};
        if (alive _x && {!isNull _v} && {alive _v} && {!(_v isKindOf "StaticWeapon")} && {(_v getCargoIndex _x) < 0}) then {
            private _air = _v isKindOf "Air";
            if (!_air && {!(_v isKindOf "LandVehicle")}) then {continue};
            // (no drones, no parachutes, nobody who shoots from a seat in the cabin)
            if (_air && {unitIsUAV _v || {_v isKindOf "ParachuteBase"} || {(_v unitTurret _x) isNotEqualTo [-1] && {(((fullCrew [_v, "", false]) select {!([_v, _x] call AIC_fnc_crewSeat)}) apply {_x select 0}) find _x >= 0}}}) then {continue};
            _pool set [hashValue _v, [_v, _now]];
            if (((crew _v) findIf {isPlayer _x}) < 0) then {_v setVariable ["AIC_playerUsed", nil]};
            _x setVariable ["AIC_ownVehicle", _v];
            if (_rec getOrDefault ["crewMen", false]) then {_rec set ["crewAir", _air]};
        };
    } forEach (units (_x get "group"));
    // (the men of a stored squad, AIC_fnc_cacheGroup, still have theirs)
    {
        {
            _x params ["_var", "_own"];
            if (_var isEqualTo "AIC_ownVehicle" && {!isNull _own}) then {_owned set [hashValue _own, true]};
        } forEach (_x select 8);
    } forEach (_x getOrDefault ["cache", []]);
} forEach _records;
{if (!alive ((_pool get _x) select 0)) then {_pool deleteAt _x}} forEach (keys _pool);
// (whoever leaves a vehicle to fight on foot wants to find it there again)
{
    private _v = objectParent _x;
    if (!isNull _v && {(hashValue _v) in _pool} && {isNull (driver _v) || {isPlayer (driver _v)} || {(group (driver _v)) isEqualTo (group _x)}}) then {_v setVariable ["AIC_playerUsed", _x]};
} forEach (allPlayers - entities "HeadlessClient_F");

private _towers = _records select {"tow" in _x};
// a tower whose crew is dead has no record any more
{
    private _job = _tows get _x;
    private _key = _x;
    if ((_towers findIf {((_x get "tow") get "key") isEqualTo _key}) < 0) then {
        ["%1: the tower of %2 is lost", [_side, typeOf (_job get "veh")]] call AIC_fnc_log;
        [_job] call _fnc_letGo;
    };
} forEach (keys _tows);
if (!_on) exitWith {
    {[_x, "vehicle recovery is off"] call _fnc_end} forEach _towers;
    {[_x get "veh", (_x getOrDefault ["men", []]) + (_x getOrDefault ["kept", []])] call _fnc_freeCrew} forEach (_cmd getOrDefault ["workshop", []]);
    _cmd set ["workshop", []];
    0
};

private _workshop = _cmd getOrDefault ["workshop", []];
_cmd set ["workshop", _workshop];
private _fnc_toWorkshop = {
    params ["_v", "_base", ["_kept", []]];
    if ((_workshop findIf {(_x get "veh") isEqualTo _v}) < 0) then {
        _workshop pushBack (createHashMapFromArray [["veh", _v], ["base", _base], ["since", _now], ["repaired", false], ["asked", -1e6], ["kept", _kept]]);
    };
};

// --- 1. tows under way --------------------------------------------------------------------------
{
    private _rec = _x;
    private _job = _rec get "tow";
    private _g = _rec get "group";
    private _tower = [_g, _job] call _fnc_tower;
    private _v = _job get "veh";
    private _base = [_cmd, _job get "base"] call AIC_fnc_getObjective;
    // (on its way home it drives away from those behind it: only who is nearer to the base stops it, or shots)
    private _fnc_danger = {
        private _p = [_cmd, getPosATL _tower, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat;
        _p isNotEqualTo [] && {(_job get "phase") isNotEqualTo "HOME" || {(_now - (_rec getOrDefault ["lastHit", -1e6])) < 30}
            || {(_p distance2D (_job get "dest")) < (_tower distance2D (_job get "dest"))}}
    };
    private _why = switch (true) do {
        case ((_rec getOrDefault ["task", ""]) isNotEqualTo "TOW"): {"another order"};
        case (isNull _tower || {!alive _tower} || {!canMove _tower}): {"the tower is lost"};
        case (isNull _v || {!alive _v}): {"the vehicle is lost"};
        case ((_base getOrDefault ["owner", sideUnknown]) isNotEqualTo _side): {"the base is lost"};
        case (((crew _v) findIf {isPlayer _x}) >= 0): {"a player is in the vehicle"};
        case ((_now - (_job get "start")) > (AIC_TOW_TIMEOUT + ((_job get "way") max (0.5 * (((_job getOrDefault ["route", []]) param [0, 0])))))): {"it takes too long"};
        case (call _fnc_danger): {"enemies near the tower"};
        case ((_job get "phase") isNotEqualTo "HOME" && {([_cmd, getPosATL _v, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []}): {"enemies near the vehicle"};
        default {""};
    };
    if (_why isNotEqualTo "") then {[_rec, _why] call _fnc_end; continue};
    private _age = _now - (_job get "since");
    private _fnc_stuck = {
        // (it waits for mines to be cleared: AIC_fnc_mineHold)
        if (!isNil {_tower getVariable "AIC_mineHeld"}) exitWith {_job deleteAt "look"; false};
        // hangs: hardly moved since the last look 60 s ago
        private _last = _job getOrDefault ["look", [_now, getPosATL _tower]];
        if (!("look" in _job)) then {_job set ["look", _last]};
        if ((_now - (_last select 0)) < 60) exitWith {false};
        _job set ["look", [_now, getPosATL _tower]];
        (_tower distance2D (_last select 1)) < 8
    };
    switch (_job get "phase") do {
        case "GO": {
            if ((_tower distance2D _v) < AIC_TOW_NEAR && {(abs (speed _tower)) < 3}) exitWith {
                _job set ["phase", "HITCH"];
                _job set ["since", _now];
                [_tower, _job] call _fnc_route;
                [_v] call _fnc_men params ["", "_out"];
                if (_out isNotEqualTo []) then {
                    _v allowCrewInImmobile true;
                    {
                        private _seat = ["assignAsDriver", "assignAsGunner", "assignAsCommander"] param [_forEachIndex, "assignAsCargo"];
                        if (_seat isNotEqualTo "assignAsCommander") then {[_x, _seat, _v] call AIC_fnc_do};
                    } forEach _out;
                    [_out, "orderGetIn", true] call AIC_fnc_do;
                };
            };
            if (call _fnc_stuck) then {
                _job set ["tries", (_job get "tries") + 1];
                if ((_job get "tries") > 4) exitWith {
                    // (another one, or this one later)
                    _rec set ["towFailed", [_v, _now]];
                    [_rec, format ["the tower does not get there, it stands at %1, %2 m from it", mapGridPosition _tower, round (_tower distance2D _v)]] call _fnc_end;
                };
                // wedged in where it stands: out on the road, unless somebody would see it
                if ((_job get "tries") >= 2 && {!([getPosATL _tower, AIC_FORT_PLAYER_NEAR] call _fnc_player)}) then {
                    private _road = [getPosATL _tower, 150] call AIC_fnc_roadPos;
                    private _free = _road findEmptyPosition [0, 40, typeOf _tower];
                    if (_free isNotEqualTo [] && {!surfaceIsWater _free}) then {
                        ["%1: %2 (%3) is stuck at %4, back on the road %5 m away", [_side, groupId _g, typeOf _tower, mapGridPosition _tower, round (_free distance2D _tower)]] call AIC_fnc_log;
                        // (in one go: turned where it is wedged in, it would stand in what is beside it)
                        isNil {
                            _tower setDir (_free getDir _v);
                            _tower setVehiclePosition [_free, [], 0, "NONE"];
                        };
                        _job deleteAt "look";
                    };
                };
                [_g, _v getPos [8, random 360], 1000, 10] call _fnc_drive;
                [_cmd, _g, getPosATL _v] call AIC_fnc_safeRoads;
            };
        };
        case "HITCH": {
            if (_age < AIC_TOW_HITCH_TIME || {_age < 180 && {[getPosATL _v, AIC_FORT_PLAYER_NEAR] call _fnc_player}}) exitWith {};
            // (a wreck of the fight in the way, or men behind the tower: a little further on)
            private _men = ((getPosATL _tower) getPos [12, (getDir _tower) + 180]) nearEntities [["CAManBase", "LandVehicle", "Air"], 7];
            if ((_men - [_v, _tower]) isNotEqualTo [] && {_age < 240}) exitWith {};
            [_v] call _fnc_men params ["_in", "_out"];
            // (who is told to get in may still be running)
            if (_age < AIC_TOW_BOARD && {(_out findIf {(lifeState _x) isNotEqualTo "INCAPACITATED"}) >= 0}) exitWith {};
            {_x disableAI "PATH"} forEach (_in select {local _x});
            _v allowCrewInImmobile true;
            if (dynamicSimulationEnabled _v) then {_v enableDynamicSimulation false};
            private _wrong = "";
            isNil {_wrong = [_tower, _v, _job get "dest", _job getOrDefault ["route", []]] call _fnc_hitch};
            if (_wrong isEqualTo "no room") exitWith {
                private _tries = (_job get "tries") + 1;
                _job set ["tries", _tries];
                if (_tries > 4) exitWith {
                    _rec set ["towFailed", [_v, _now]];
                    [_rec, "no room to take it on the ropes"] call _fnc_end;
                };
                // round to another side of it, then once more
                _job set ["since", _now - AIC_TOW_HITCH_TIME + 15];
                [_g, _v getPos [16, (_v getDir _tower) + 90], 1000, 5] call _fnc_drive;
            };
            if (_wrong isNotEqualTo "") exitWith {[_rec, _wrong] call _fnc_end};
            _job set ["phase", "HOME"];
            _job set ["since", _now];
            _job deleteAt "look";
            // (the way there is not held against the way home)
            if !("roped" in _job) then {_job set ["roped", true]; _job set ["tries", 0]};
            [_g, _job get "dest", AIC_TOW_SPEED, 15] call _fnc_drive;
            [_cmd, _g, _job get "dest"] call AIC_fnc_safeRoads;
            ["%1: %2 (%3) tows %4 to '%5', %6 m, %7 m by road", [
                _side, groupId _g, typeOf _tower, typeOf _v, _base getOrDefault ["name", ""], round (_tower distance2D (_job get "dest")), round ((_job getOrDefault ["route", []]) param [0, 0])
            ]] call AIC_fnc_log;
        };
        case "HOME": {
            private _dest = _job get "dest";
            if ((_tower distance2D _dest) < 40) exitWith {
                [_tower, _v] call _fnc_unhitch;
                // straight into its place, unless somebody would see it jump
                // (in one go, as `_fnc_hitch`: the tower goes out of its way towards where the vehicle still is)
                if (!([_dest, AIC_FORT_PLAYER_NEAR] call _fnc_player)) then {isNil {
                    private _to = _job get "dir";
                    if (!([_v, _dest, _to, [_tower]] call AIC_fnc_hullRoom)) exitWith {};
                    private _off = _tower distance2D _dest;
                    private _aside = (getPosATL _tower) getPos [16 - _off, _dest getDir _tower];
                    if (_off < 14 && {[_tower, _aside, getDir _tower, [_v]] call AIC_fnc_hullRoom}) then {_tower setPosATL _aside};
                    if (!([_v, _dest, _to] call AIC_fnc_hullRoom)) exitWith {};
                    _v setDir _to;
                    _v setPosATL [_dest select 0, _dest select 1, 0.2];
                    _v setVectorUp (surfaceNormal _dest);
                }};
                ["%1: %2 is back at '%3', towed %4 m in %5 s", [_side, typeOf _v, _base getOrDefault ["name", ""], round (_job get "way"), round (_now - (_job get "start"))]] call AIC_fnc_log;
                // (its crew waits aboard until it is repaired. By name, "kept": should the vehicle or the base be
                // lost while they are outside, they are under command again all the same. Not "men", those told
                // to get in: whoever is far away by then is not put aboard)
                private _aboard = ((crew _v) select {alive _x}) apply {group _x};
                [_v, _job get "base", (_job getOrDefault ["men", []]) select {alive _x && {(group _x) in _aboard}}] call _fnc_toWorkshop;
                {
                    private _cr = _groupData getOrDefault [hashValue (group _x), createHashMap];
                    if (count _cr > 0) then {_cr set ["home", _job get "base"]};
                } forEach (crew _v);
                [_rec, "done", true] call _fnc_end;
            };
            private _off = (_tower distance _v) > 30 || {(getTowParent _v) isNotEqualTo _tower} || {({!isNull _x} count (ropes _tower)) == 0};
            // (no look at the distance to the base: the road home may lead a long way round)
            if (!_off && {!(call _fnc_stuck)}) exitWith {};
            _job set ["tries", (_job get "tries") + 1];
            if ((_job get "tries") > 4) exitWith {[_rec, "it does not get on"] call _fnc_end};
            [_tower, _v] call _fnc_unhitch;
            _job deleteAt "look";
            if ((_tower distance2D _v) > AIC_TOW_NEAR) then {
                _job set ["phase", "GO"];
                [_g, _v getPos [8, random 360], 1000, 10] call _fnc_drive;
                [_cmd, _g, getPosATL _v] call AIC_fnc_safeRoads;
            } else {
                // a few metres on by itself, then the ropes again
                _job set ["phase", "HITCH"];
                [_tower, _job] call _fnc_route;
                _job set ["since", _now - AIC_TOW_HITCH_TIME + 15];
                [_g, _tower getPos [25, _tower getDir _dest], 1000, 5] call _fnc_drive;
            };
        };
    };
} forEach _towers;

// --- 2. the workshop ------------------------------------------------------------------------------
// the crew without a vehicle that takes this one over: [record, does it wait here already], [] if none
// (`_wait`: also one that is on its way here)
private _promised = []; // crews on their way that another vehicle waits for
private _fnc_crewFor = {
    params ["_v", "_baseId", "_base", "_seats", "_wait"];
    private _air = _v isKindOf "Air";
    private _armed = ([_v] call AIC_fnc_vehicleArmament) > 0;
    private _least = [1, 2 min (count _seats)] select _armed;
    private _most = (count _seats) + (_v emptyPositions "cargo");
    private _found = [];
    private _foundV = 1e9;
    {
        if ((_now - (_x getOrDefault ["crewLost", _now])) <= AIC_CREW_LOST) then {continue};
        private _own = _v in (_x getOrDefault ["crewVehicles", []]);
        private _pilot = _x getOrDefault ["crewAir", false];
        // (a tank for tank crews, an aircraft for pilots; a truck can be driven by anybody)
        if (!_own && {_pilot isNotEqualTo _air} && {_air || {_armed}}) then {continue};
        private _g = _x get "group";
        private _n = [_x] call AIC_fnc_squadSize;
        if (_g in _promised) then {continue};
        if (_n < _least || {_n > _most} || {((units _g) findIf {isPlayer _x || {alive _x && {!isNull objectParent _x}}}) >= 0}) then {continue};
        private _l = [_g, false] call AIC_fnc_groupLeader;
        if (isNull _l) then {continue};
        private _way = _x getOrDefault ["recover", createHashMap];
        private _here = count _way == 0 && {(_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]}
            && {(_l distance2D (_base get "pos")) <= 1.5 * (_base getOrDefault ["radius", 300]) + 100};
        if (!_here && {!_wait || {(_way getOrDefault ["base", ""]) isNotEqualTo _baseId}}) then {continue};
        private _value = ([1000, 0] select _own) + ([200, 0] select _here) + ([400, 0] select (_pilot isEqualTo _air)) + 50 * abs (_n - count _seats);
        if (_value < _foundV) then {_foundV = _value; _found = [_x, _here]};
    } forEach _records;
    _found
};
private _fnc_seat = {
    params ["_men", "_v", "_seats"];
    {
        _x setVariable ["AIC_garrisonSpot", nil];
        _x setVariable ["AIC_ownVehicle", _v];
        [_x, "setUnitPos", "AUTO"] call AIC_fnc_do;
        private _seat = _seats param [_forEachIndex, ["", "cargo"]];
        switch (_seat select 1) do {
            case "driver": {_x assignAsDriver _v};
            case "gunner": {_x assignAsGunner _v};
            case "commander": {_x assignAsCommander _v};
            case "cargo": {_x assignAsCargo _v};
            default {_x assignAsTurret [_v, _seat select 3]};
        };
    } forEach _men;
    _men allowGetIn true;
    _men orderGetIn true;
};
private _back = 0;
{
    private _w = _x;
    private _v = _w get "veh";
    if (isNull _v || {!alive _v} || {!isNull (getTowParent _v)}) then {_w set ["gone", true]; continue};
    private _baseId = _w get "base";
    private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
    if ((_base getOrDefault ["owner", sideUnknown]) isNotEqualTo _side || {((crew _v) findIf {isPlayer _x}) >= 0}) then {_w set ["gone", true]; continue};
    if !(_w get "repaired") then {
        if ((_now - (_w get "since")) < AIC_TOW_WORKSHOP) then {continue};
        [_v, ["repair", "fuel", "ammo"]] call AIC_fnc_serviceVehicle;
        _w set ["repaired", true];
        _back = _back + 1;
        ["%1: %2 repaired, refuelled and rearmed at '%3'", [_side, typeOf _v, _base getOrDefault ["name", ""]]] call AIC_fnc_log;
    };
    // its own crew
    [_v] call _fnc_men params ["_in", "_out"];
    // (whoever is somewhere else by now is under command again, and may come back as a crew without a vehicle:
    // no squad is asked in the meantime)
    private _near = (_in + _out) apply {group _x};
    private _gone = ((_w getOrDefault ["kept", []]) - (_w getOrDefault ["men", []])) select {alive _x && {!((group _x) in _near)}};
    if (_gone isNotEqualTo []) then {
        [objNull, _gone] call _fnc_freeCrew;
        _w set ["kept", (_w get "kept") - _gone];
        if (_in isEqualTo [] && {_out isEqualTo []}) then {_w set ["asked", (_w get "asked") max (_now - 60)]};
    };
    if (_in isNotEqualTo []) then {
        if (!isNull (driver _v) && {alive (driver _v)}) exitWith {_w set ["gone", true]};
        // (its driver is still on his way to it: nobody else gets his seat)
        if ((_now - (_w get "asked")) < 120 && {((_w getOrDefault ["men", []]) findIf {alive _x && {isNull objectParent _x} && {(assignedDriver _v) isEqualTo _x}}) >= 0}) exitWith {};
        if (local (_in select 0)) then {(_in select 0) enableAI "PATH"};
        [_in select 0, "assignAsDriver", _v] call AIC_fnc_do;
        [[_in select 0], "orderGetIn", true] call AIC_fnc_do;
        _w set ["gone", (_now - (_w get "since")) > 600];
    };
    if (_w getOrDefault ["gone", false]) then {continue};
    if (_in isNotEqualTo [] || {(_now - (_w get "asked")) < 120}) then {continue};
    // men who were told to get in, but did not make it: aboard with them
    private _sent = (_w getOrDefault ["men", []]) select {alive _x};
    if (_sent isEqualTo [] && {_out isNotEqualTo []}) then {_sent = _out};
    private _all = (fullCrew [_v, "", true]) select {[_v, _x] call AIC_fnc_crewSeat};
    private _seats = [];
    {private _role = _x; _seats append (_all select {(_x select 1) isEqualTo _role})} forEach ["driver", "gunner", "commander", "turret"];
    _seats = _seats select [0, 3];
    private _crew = if (_sent isEqualTo []) then {
        [_v, _baseId, _base, _seats, (_now - (_w get "since")) < AIC_TOW_WORKSHOP + AIC_TOW_CREW_WAIT] call _fnc_crewFor
    } else {[]};
    if (_crew isNotEqualTo []) then {
        _crew params ["_cr", "_here"];
        // (not here yet: another look in half a minute)
        if (!_here) then {_promised pushBack (_cr get "group"); _w set ["asked", _now - 90]; continue};
        if !([_cr, 180] call AIC_fnc_callHome) then {continue};
        private _g = _cr get "group";
        [_cmd, _g] call AIC_fnc_uncacheGroup;
        [_cmd, _g, false] call AIC_fnc_setGroupSim;
        [_g, true] call AIC_fnc_garrisonPath;
        [_g] call AIC_fnc_clearWaypoints;
        // (the task of a crew whose vehicle is in the workshop, `_fnc_freeCrew` ends it once they drive)
        {_cr set _x} forEach [["task", "TOW"], ["taskPos", getPosATL _v], ["taskTime", _now], ["objective", ""], ["vehPosts", false], ["inPark", false]];
        private _men = (units _g) select {alive _x};
        // (the leader last: he does not drive if somebody else can)
        reverse _men;
        [_men, _v, _seats] call _fnc_seat;
        _w set ["men", _men];
        _w set ["asked", _now];
        ["%1: %2 (%3 men), without a vehicle, takes over %4 at '%5'", [_side, groupId _g, count _men, typeOf _v, _base getOrDefault ["name", ""]]] call AIC_fnc_log;
        continue;
    };
    if (_sent isEqualTo []) then {
        // (no riflemen for an aircraft)
        if (_v isKindOf "Air") then {_w set ["asked", _now]; continue};
        private _best = grpNull;
        private _bestN = (count _seats) + AIC_TOW_SQUAD_KEEP - 1;
        {
            private _g = _x get "group";
            if ((_x getOrDefault ["type", ""]) isNotEqualTo "INF" || {!((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"])} || {!([_g] call AIC_fnc_mayTake)}) then {continue};
            private _alive = (units _g) select {alive _x && {isNull objectParent _x}};
            private _n = count _alive + count (_x getOrDefault ["cache", []]);
            if (_n <= _bestN || {(_alive findIf {isPlayer _x}) >= 0}) then {continue};
            if (((leader _g) distance2D (_base get "pos")) > 1.5 * (_base getOrDefault ["radius", 300]) + 100) then {continue};
            _bestN = _n;
            _best = _g;
        } forEach _records;
        _w set ["asked", _now];
        if (isNull _best) then {continue};
        // (a squad on a headless client: next cycle)
        if !([_groupData get (hashValue _best), 180] call AIC_fnc_callHome) then {_w set ["asked", -1e6]; continue};
        [_cmd, _best] call AIC_fnc_uncacheGroup;
        private _men = ((units _best) select {alive _x && {isNull objectParent _x} && {_x isNotEqualTo (leader _best)}});
        reverse _men;
        _men = _men select [0, count _seats];
        [_best, true, _men] call AIC_fnc_garrisonPath;
        private _ng = createGroup [_side, true];
        _ng setVariable ["AIC_towCrew", true];
        _ng setVariable ["AIC_exclude", true];
        _men joinSilent _ng;
        _w set ["men", _men];
        _w set ["asked", _now];
        [_men, _v, _seats] call _fnc_seat;
        ["%1: %2 men of %3 take over %4 at '%5'", [_side, count _men, groupId _best, typeOf _v, _base getOrDefault ["name", ""]]] call AIC_fnc_log;
    } else {
        // (they had two minutes to walk)
        {
            private _seat = _seats param [_forEachIndex, []];
            if (_seat isEqualTo []) then {continue};
            switch (_seat select 1) do {
                case "driver": {_x moveInDriver _v};
                case "gunner": {_x moveInGunner _v};
                case "commander": {_x moveInCommander _v};
                default {_x moveInTurret [_v, _seat select 3]};
            };
        } forEach (_sent select {local _x});
        _w set ["asked", _now];
    };
} forEach _workshop;
for "_i" from (count _workshop) - 1 to 0 step -1 do {
    private _w = _workshop select _i;
    if (_w getOrDefault ["gone", false]) then {
        [_w get "veh", (_w getOrDefault ["men", []]) + (_w getOrDefault ["kept", []])] call _fnc_freeCrew;
        _workshop deleteAt _i;
    };
};

// --- 3. new tows ------------------------------------------------------------------------------------
private _jobs = {"tow" in _x} count _records;
// (the fight there would send the tower back half way)
private _fights = [];
{
    if ((_y getOrDefault ["state", ""]) isEqualTo "GO") then {
        private _fp = ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["pos", []];
        if (count _fp >= 2) then {_fights pushBack _fp};
    };
} forEach (_cmd getOrDefault ["assaults", createHashMap]);
// (whoever fetches a vehicle from the edge of a place the enemy holds comes home without it)
private _held = [_cmd, AIC_ROAD_OFF] call AIC_fnc_enemyPlaces;
private _candidates = [];
{
    _y params ["_v", "_seen"];
    if (!isNull (_v getVariable ["AIC_towBy", grpNull]) || {(_workshop findIf {(_x get "veh") isEqualTo _v}) >= 0} || {((crew _v) findIf {isPlayer _x}) >= 0} || {surfaceIsWater (getPosATL _v)}) then {continue};
    // (it drives and has a crew: nobody needs to look for men around it)
    if (canMove _v && {(_now - _seen) <= 180 || {_x in _owned} || {((crew _v) findIf {alive _x}) >= 0}}) then {continue};
    private _p = getPosATL _v;
    [_v] call _fnc_men params ["_in", "_out"];
    private _nobody = _in isEqualTo [] && {_out isEqualTo []};
    // (whose player has left the game, his body may go on under our command)
    private _his = _v getVariable ["AIC_playerUsed", objNull];
    if (_nobody && {canMove _v} && {alive _his} && {isPlayer _his || {!((hashValue (group _his)) in _groupData)}}) then {continue};
    // (an aircraft is not towed: only one that stands empty at a base, for pilots who wait)
    if (_v isKindOf "Air" && {!_nobody || {!_pilots} || {(_now - _seen) <= 180} || {_x in _owned} || {!([_v] call AIC_fnc_isLanded)} || {[_p, 50] call _fnc_player}}) then {continue};
    // (a squad that left its truck behind to fight on foot comes back for it)
    if (canMove _v && {!(_nobody && {(_now - _seen) > 180} && {!(_x in _owned)})}) then {continue};
    // only out of fuel: the fuel truck
    if ((fuel _v) < 0.02 && {(damage _v) < 0.3} && {!_nobody} && {[_cmd, _p, ["fuel"]] call AIC_fnc_supplyTruckNear}) then {continue};
    private _crewG = if (_in isNotEqualTo []) then {group (_in select 0)} else {if (_out isEqualTo []) then {grpNull} else {group (_out select 0)}};
    private _crewRec = if (isNull _crewG) then {createHashMap} else {_groupData getOrDefault [hashValue _crewG, createHashMap]};
    private _danger = ([_cmd, _p, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo [];
    if (_danger) then {_v setVariable ["AIC_towDanger", _now]};
    if ((_now - (_crewRec getOrDefault ["lastEngaged", -1e6])) < AIC_TOW_CALM) then {continue};
    if (_danger || {(_fights findIf {(_x distance2D _p) < AIC_TOW_FIGHT}) >= 0}) then {continue};
    private _baseId = [_cmd, _p] call AIC_fnc_nearestBase;
    if (_baseId isEqualTo "") then {continue};
    private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
    if ((_v distance2D (_base get "pos")) < 1.2 * (_base getOrDefault ["radius", 300])) then {
        // home already: the repair truck, else the workshop
        if (_nobody || {!([_cmd, _p, ["repair"]] call AIC_fnc_supplyTruckNear)}) then {[_v, _baseId] call _fnc_toWorkshop};
        continue;
    };
    if (_v isKindOf "Air") then {continue};
    // (a crew that is dead tells nobody when it was hit: from when it was last seen aboard)
    if ((_now - (_v getVariable ["AIC_towDanger", -1e6])) < AIC_TOW_CALM || {_nobody && {(_now - _seen) < AIC_TOW_CALM}}) then {continue};
    if ((_held findIf {(_p distance2D (_x select 0)) < (_x select 1)}) >= 0 || {[_cmd, _p] call AIC_fnc_placeSees}) then {_v setVariable ["AIC_towDanger", _now]; continue};
    _candidates pushBack [_v, _crewG, _baseId, _in + _out];
} forEach _pool;
if (_candidates isEqualTo []) exitWith {_back};
// the nearest to its base first
private _nearest = _candidates apply {(_x select 0) distance2D (([_cmd, _x select 2] call AIC_fnc_getObjective) get "pos")};
private _order = [];
{_order pushBack [_x, _forEachIndex]} forEach _nearest;
_order sort true;
_candidates = _order apply {_candidates select (_x select 1)};

// (while an attack needs the trucks only a repair truck tows, after a while one of the others at a time)
private _spare = [_cmd] call AIC_fnc_spareTruck;
private _free = [];
{
    if !((_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND"] && {!("resupply" in _x)}) then {continue};
    private _g = _x get "group";
    // Wait for the next group update before relying on transportOnly for a different vehicle.
    if (_g in _changedTrucks || {!([_g] call AIC_fnc_mayTake)}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _t = objectParent _l;
    if (isNull _t || {!(_t isKindOf "LandVehicle")} || {!local _t} || {!canMove _t} || {(fuel _t) < 0.2} || {!alive (driver _t)} || {(group (driver _t)) isNotEqualTo _g}) then {continue};
    private _roles = [_t] call AIC_fnc_supplyRoles;
    private _transport = (_x getOrDefault ["transportOnly", false]) isEqualTo true;
    if (!_transport && {!("repair" in _roles)} || {_transport && {!_spare} && {_roles isEqualTo []}}) then {continue};
    // (it would be called back at once, step 1)
    if (([_cmd, getPosATL _t, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};
    if (((crew _t) findIf {isPlayer _x || {(group _x) isNotEqualTo _g}}) >= 0) then {continue};
    private _rank = switch (true) do {
        case (_t isKindOf "Tank"): {0};
        case (_roles isEqualTo []): {600 + ([0, AIC_FRONT_FAR] select ("frontHome" in _x))};
        case ("repair" in _roles): {300};
        default {1500};
    };
    _free pushBack [_x, _t, getMass _t, _rank, _transport && {_roles isEqualTo []}];
} forEach _records;

// weights of the towers under way
private _away = (_records select {"tow" in _x}) apply {getMass (objectParent ([_x get "group", false] call AIC_fnc_groupLeader))};
{
    _x params ["_v", "_crewG", "_baseId", "_aboard"];
    private _heavy = (getMass _v) > AIC_TOW_HEAVY;
    private _best = -1;
    private _bestV = 1e9;
    {
        _x params ["_tr", "_t", "_mass", "_rank"];
        // (it could not get to this one a while ago)
        (_tr getOrDefault ["towFailed", [objNull, -1e6]]) params ["_fv", "_ft"];
        if (_fv isEqualTo _v && {(_now - _ft) < AIC_TOW_RETRY}) then {continue};
        if ((_t distance2D _v) > AIC_TOW_RADIUS || {[_cmd, _tr, getPosATL _v] call AIC_fnc_roadClosed} || {_heavy && {_mass < AIC_TOW_TRACTOR}} || {(getMass _v) > 7 * _mass}) then {continue};
        private _c = (_t distance2D _v) + _rank + ([0, 1500] select (!_heavy && {_mass > AIC_TOW_TRACTOR} && {(getMass _v) < 12000}));
        if (_c < _bestV) then {_bestV = _c; _best = _forEachIndex};
    } forEach _free;
    // (while it waits for its tower no repair truck is sent: AIC_fnc_supplyCycle. Not for one that is under way
    // and could not take it)
    if (_best >= 0 || {(_away findIf {_x >= ([0, AIC_TOW_TRACTOR] select _heavy) && {(getMass _v) <= 7 * _x}}) >= 0}) then {_v setVariable ["AIC_towWanted", _now]};
    if (_best < 0 || {_jobs >= AIC_TOW_JOBS}) then {continue};
    if (!isNull _crewG && {!local _crewG}) then {
        private _cr = _groupData getOrDefault [hashValue _crewG, createHashMap];
        if (count _cr > 0) then {[_cr, 180] call AIC_fnc_callHome} else {_crewG setGroupOwner 2};
        continue;
    };
    // (left behind by a crew of a headless client, it still belongs to that machine)
    if (isNull _crewG && {!local _v}) then {_v setOwner 2; continue};
    (_free deleteAt _best) params ["_rec", "_t", "", "", "_plain"];
    private _g = _rec get "group";
    private _base = [_cmd, _baseId] call AIC_fnc_getObjective;
    // a free place at the base, the nearest to its repair truck
    private _places = ([_base] call AIC_fnc_parkPlaces) select {(_x select 4) isNotEqualTo "SUPPLY"};
    private _claimed = (keys (_base getOrDefault ["parkClaims", createHashMap])) apply {((_base get "parkPlaces") select _x) select 0};
    {if ("tow" in _x) then {_claimed pushBack ((_x get "tow") get "dest")}} forEach _records;
    private _spot = ((_base getOrDefault ["parkPlaces", []]) select {(_x select 2) isEqualTo "repair"}) param [0, []];
    private _near = if (_spot isEqualTo []) then {_base get "pos"} else {_spot select 0};
    private _dest = [];
    private _dir = 0;
    private _destV = 1e9;
    {
        private _p = _x select 0;
        private _d = (_p distance2D _near) + ([60, 0] select ((_x select 4) isEqualTo "ROW"));
        if (_d >= _destV || {(_claimed findIf {(_x distance2D _p) < 5}) >= 0} || {(_p nearEntities [["LandVehicle", "Air"], 6]) isNotEqualTo []}) then {continue};
        _destV = _d; _dest = _p; _dir = _x select 1;
    } forEach _places;
    if (_dest isEqualTo []) then {
        private _r = [_base get "pos", 150] call AIC_fnc_roadPos;
        _dest = _r findEmptyPosition [5, 50, typeOf _v];
        if (_dest isEqualTo []) then {_dest = _r};
    };
    [_cmd, _g, false] call AIC_fnc_setGroupSim;
    [_g, _v getPos [8, _v getDir _t], 1000, 10] call _fnc_drive;
    private _way = _v distance2D _dest;
    private _job = createHashMapFromArray [
        ["veh", _v], ["key", hashValue _v], ["tower", _t], ["men", _aboard], ["base", _baseId], ["dest", [_dest select 0, _dest select 1, 0]], ["dir", _dir],
        ["phase", "GO"], ["since", _now], ["start", _now], ["tries", 0], ["way", _way]
    ];
    _rec set ["tow", _job];
    _tows set [hashValue _v, _job];
    {_rec set _x} forEach [
        ["task", "TOW"], ["taskPos", getPosATL _v], ["taskTime", _now], ["objective", ""], ["lastPos", getPosATL _t], ["lastMoveTime", _now],
        ["garrisonToken", -1], ["garrisonDone", false], ["defendPost", []], ["defendPostR", 0], ["vehPosts", false], ["inPark", false]
    ];
    _rec deleteAt "parkTry";
    if (_plain && {!([_cmd] call AIC_fnc_spareTruck)}) then {_free = _free select {!(_x select 4)}};
    _v setVariable ["AIC_towBy", _g];
    // (round the places the enemy holds)
    [_cmd, _g, getPosATL _v] call AIC_fnc_safeRoads;
    if (!isNull _crewG) then {
        [_cmd, _crewG, false] call AIC_fnc_setGroupSim;
        // (a stored crew, AIC_fnc_cacheGroup, is only back now)
        private _mine = (units _crewG) select {_x in _aboard || {alive _x && {(_x getVariable ["AIC_ownVehicle", objNull]) isEqualTo _v}}};
        private _cr = _groupData getOrDefault [hashValue _crewG, createHashMap];
        if (({alive _x} count (units _crewG)) > count _mine) then {
            private _ng = createGroup [_side, true];
            _ng setVariable ["AIC_towCrew", true];
            _ng setVariable ["AIC_exclude", true];
            _mine joinSilent _ng;
        } else {
            [_crewG] call AIC_fnc_clearWaypoints;
            if (count _cr > 0) then {
                {_cr set _x} forEach [["task", "TOW"], ["taskPos", getPosATL _v], ["taskTime", _now], ["objective", ""], ["vehPosts", false], ["inPark", false]];
            };
        };
    };
    _jobs = _jobs + 1;
    _away pushBack (getMass _t);
    ["%1: %2 (%3) goes for %4 (%5), %6 m away, to bring it to '%7'", [
        _side, groupId _g, typeOf _t, typeOf _v, if (isNull _crewG) then {"no crew"} else {format ["crew of %1", count _aboard]}, round (_t distance2D _v), _base getOrDefault ["name", ""]
    ]] call AIC_fnc_log;
} forEach _candidates;

_back
