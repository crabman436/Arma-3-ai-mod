/*
 * Name: AIC_fnc_updateGroups
 * Description:
 *   Refreshes every group record of the commander:
 *     - "power"    via AIC_fnc_groupPower
 *     - "type"     via AIC_fnc_classifyGroup (follows mount/dismount),
 *                  except STATIC / ARTY records, which keep their role
 *                  while they still crew such weapons
 *     - "strength" = (alive units / initialSize) * average health of the
 *                    vehicles the group crews, clamped to 0..1
 *     - "transportOnly" = true when the group drives only unarmed vehicles
 *                    (AIC_fnc_vehicleArmament 0) and has at most
 *                    AIC_TRANSPORT_MAX_RIDERS men besides their crews: a
 *                    truck or transport helicopter crew, which carries
 *                    others and never fights (a few passengers the
 *                    mission maker put aboard do not make it an attack group)
 *     - "crewLost" = since when a crew ("crewMen", AIC_fnc_newGroupRecord:
 *                    the group was the crew of a vehicle and nothing else
 *                    when it came under command) has had none it could
 *                    drive within 300 m ("crewVehicles": what it drove
 *                    last). Not for a crew that rests or works beside its
 *                    vehicle (AIC_fnc_crewOut) or is towed along with it
 *                    (task "TOW", AIC_fnc_towCycle). Pilots and drivers are no
 *                    infantry: with "crewsGoHome" (and "useMorale",
 *                    "recoverBroken") such a group counts as broken from
 *                    AIC_CREW_LOST s on, until it has a vehicle again
 *                    ("crewUntil": the "brokenUntil" set for that). It falls
 *                    back like a broken one, once ("crewSent"), when it has
 *                    something to attack or is neither in a held place nor
 *                    beside its broken-down vehicle; in those the garrison
 *                    system has it
 *     - reorganisation: a group at or below "retreatThreshold" that has
 *                    held a base it owns (task DEFEND there) for
 *                    AIC_REORG_TIME s without being engaged for
 *                    AIC_REORG_CALM s is reorganised: "initialSize" becomes
 *                    its alive count ("reorgTime" = time), so a remnant that
 *                    retreated fights again instead of sitting at the base
 *                    for good. With "useMorale" the bar is
 *                    AIC_MORALE_SHAKY (or "retreatThreshold" if higher) and
 *                    any objective the side holds will do (not only a
 *                    base), so a half-strength squad, whose morale target
 *                    is capped by its strength, can become steady again
 *                    instead of staying shaky for good; a broken group is
 *                    reorganised only once "brokenUntil" has run out
 *     - morale (setting "useMorale"; CONTRACT.md realism part B):
 *                    "morale" (0..1) follows a target of "strength"
 *                    - 0.15 while "leaderLost" (set by the UnitKilled
 *                    handler of AIC_fnc_attachGroupEHs, cleared
 *                    AIC_MORALE_LEADER_RECOVER s after "leaderLostTime")
 *                    - 0.1 per 10 % of "initialSize" killed within
 *                    AIC_LOSS_WINDOW s (commander "lossLog", kind "U")
 *                    + 0.1 x the average unit skill, clamped to 0..1. A
 *                    lower target applies at once; a higher one is
 *                    approached by +0.05 per cycle when not engaged for
 *                    120 s and inside an objective the side holds, +0.02
 *                    when not engaged elsewhere. "moraleTime" = time of the
 *                    update; "leaderUnit" = the current leader (refreshed
 *                    while alive, so a successor's death counts too).
 *                    A ground group (INF / MOTOR / MECH / ARMOR, not a
 *                    transport-only crew, not riding or going home as a
 *                    transport) whose morale falls below AIC_MORALE_BREAK
 *                    is broken (one in the houses of its own place stands
 *                    more and may stay there: AIC_fnc_inHouses,
 *                    AIC_fnc_holdOut): "brokenUntil" = time +
 *                    AIC_MORALE_BROKEN_TIME and, after the loop, a forced
 *                    RETREAT to AIC_fnc_rallyPoint (away from the nearest
 *                    threat, handed to AIC_fnc_orderRetreat through the
 *                    group variable "AIC_retreatFrom"); the rally objective
 *                    becomes its "home" so the garrison system takes it
 *                    over on arrival ("brokenPos" = where it broke).
 *                    allowFleeing, only for the groups that can break
 *                    (the same INF / MOTOR / MECH / ARMOR non-transport
 *                    set; aircraft, guns and the mission maker's own
 *                    settings elsewhere are left alone) and only when the
 *                    value changes or a new order came in (record
 *                    "fleeing" = [value, taskTime]; AIC_fnc_orderRetreat
 *                    resets it to 0): 0.6 while broken on the first leg
 *                    of its retreat (task RETREAT, within
 *                    AIC_RETREAT_FIRST_LEG of "brokenPos"), so it runs
 *                    but still reaches its rally point (once past the
 *                    leg's length its next waypoint is made current, else
 *                    it would walk back to the leg's end); 0.3 while broken
 *                    after that or below AIC_MORALE_SHAKY; else 0. A group
 *                    breaks only when its morale crosses the line (it must
 *                    recover above AIC_MORALE_BREAK before it can break
 *                    again). Men sent out from their squad who may go back
 *                    to it (AIC_fnc_teamGoesHome) do not break: morale stays
 *                    at AIC_MORALE_BREAK, and an ambush or lookout team gets
 *                    DEFEND of the place it came from after the loop.
 *   Records whose group is null or dead are skipped (they are removed by
 *   AIC_fnc_registerGroups). Missing records for groups in "groups" are
 *   created with AIC_fnc_newGroupRecord.
 *   Sums all record powers into "ownPower". Server only.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - (optional) stop at this diag_tickTime and go on in the next
 *                call, default 0: all in one go (AIC_fnc_runSteps)
 *   2: ARRAY   - (optional) where it stopped, filled and emptied by this
 *                function: hand over the same array until it is empty
 *
 * Returns:
 *   NUMBER - total own power ("ownPower"), as far as it got
 *
 * Example:
 *   [_commander] call AIC_fnc_updateGroups;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_commander", createHashMap, [createHashMap]], ["_end", 0, [0]], ["_state", [], [[]]]];

if (!isServer) exitWith {0};
if (count _commander == 0) exitWith {0};

// (where the call before stopped)
_state params [["_from", 0], ["_groups", _commander getOrDefault ["groups", []]], ["_totalPower", 0], ["_recentLosses", createHashMap], ["_ownZones", []],
    ["_friendlyGrid", createHashMap], ["_breaks", []], ["_goHome", []], ["_vehRealCrew", createHashMap],
    ["_useMorale", ([_commander, "useMorale"] call AIC_fnc_getSetting) isEqualTo true]];
_state resize 0;
private _groupData = _commander getOrDefault ["groupData", createHashMap];
if (!(_groupData isEqualType createHashMap)) then {
    _groupData = createHashMap;
    _commander set ["groupData", _groupData];
};

private _retreatThreshold = [_commander, "retreatThreshold"] call AIC_fnc_getSetting;

// --- morale inputs, once per call
// strength at or below which a calm group at a held place is reorganised
private _reorgBar = [_retreatThreshold, _retreatThreshold max AIC_MORALE_SHAKY] select _useMorale;
// _recentLosses: hashValue group -> men killed within AIC_LOSS_WINDOW
// _ownZones: [pos, radius] of the objectives the side holds
// _friendlyGrid: [gx, gy] (400 m) -> [[grpKey, power], ...]
// _breaks: [group, record] that broke this cycle
// _goHome: [group, record] sent back to their squad instead
private _recover = ([_commander, "recoverBroken"] call AIC_fnc_getSetting) isEqualTo true;
private _crewsHome = _recover && {([_commander, "crewsGoHome"] call AIC_fnc_getSetting) isEqualTo true};
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
private _atCache = AIC_ns getOrDefault ["atLauncherClasses", createHashMap];
AIC_ns set ["atLauncherClasses", _atCache];
// allowFleeing only when the value changes or a new order came in (the
// record keeps [value, taskTime]; AIC_fnc_orderRetreat resets it to 0)
private _fnc_setFleeing = {
    params ["_grp", "_record", "_value"];
    private _stamp = [_value, _record getOrDefault ["taskTime", -1]];
    if ((_record getOrDefault ["fleeing", []]) isEqualTo _stamp) exitWith {};
    [_grp, "allowFleeing", _value] call AIC_fnc_do;
    _record set ["fleeing", _stamp];
};
private _fnc_isRealCrew = {
    params ["_u", "_v"];
    if (isNull _v) exitWith { false };
    private _vk = hashValue _v;
    private _crew = _vehRealCrew get _vk;
    if (isNil "_crew") then {
        _crew = [];
        {
            if (!isNull (_x select 0) && { [_v, _x] call AIC_fnc_crewSeat }) then { _crew pushBack (_x select 0); };
        } forEach (fullCrew [_v, "", false]);
        _vehRealCrew set [_vk, _crew];
    };
    _u in _crew
};
if (_useMorale && {_from == 0}) then {
    {
        if (_x isEqualType [] && {count _x >= 3} && {(_x select 1) isEqualTo "U"} && {(time - (_x select 0)) < AIC_LOSS_WINDOW}) then {
            private _h = _x select 2;
            _recentLosses set [_h, (_recentLosses getOrDefault [_h, 0]) + 1];
        };
    } forEach (_commander getOrDefault ["lossLog", []]);
    private _side = _commander getOrDefault ["side", sideUnknown];
    {
        if (_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}) then {
            private _p = _x getOrDefault ["pos", []];
            private _r = _x getOrDefault ["radius", 300];
            if (_p isEqualType [] && {count _p >= 2} && {_r isEqualType 0}) then {_ownZones pushBack [_p, _r]};
        };
    } forEach (_commander getOrDefault ["objectives", []]);
    {
        private _fl = if (!isNull _x) then { [_x, false] call AIC_fnc_groupLeader } else { objNull };
        if (!isNull _fl && { alive _fl }) then {
            private _fk = hashValue _x;
            private _fr = _groupData getOrDefault [_fk, createHashMap];
            if (
                _fr isEqualType createHashMap
                && { (_fr getOrDefault ["type", "INF"]) in ["INF", "MOTOR", "MECH", "ARMOR"] }
                && { !((_fr getOrDefault ["transportOnly", false]) isEqualTo true) }
            ) then {
                private _fp = getPosATL _fl;
                if (_fp isEqualType [] && { count _fp >= 2 }) then {
                    private _fCellKey = [floor ((_fp select 0) / 400), floor ((_fp select 1) / 400)];
                    private _fCell = _friendlyGrid getOrDefault [_fCellKey, []];
                    if (_fCell isEqualTo []) then { _friendlyGrid set [_fCellKey, _fCell]; };
                    private _fpw = _fr getOrDefault ["power", 0];
                    if !(_fpw isEqualType 0) then { _fpw = 0; };
                    _fCell pushBack [_fk, _fpw];
                };
            };
        };
    } forEach _groups;
};

{
    if (_end > 0 && {_forEachIndex > 0} && {diag_tickTime > _end}) then {
        _state append [_from + _forEachIndex, _groups, _totalPower, _recentLosses, _ownZones, _friendlyGrid, _breaks, _goHome, _vehRealCrew, _useMorale];
        break
    };
    private _grp = _x;
    if (!isNull _grp) then {
        private _key = hashValue _grp;
        private _record = _groupData getOrDefault [_key, createHashMap];

        if (count _record == 0) then {
            _record = [_grp, _commander] call AIC_fnc_newGroupRecord;
            _groupData set [_key, _record];
        };
        // cached (AIC_fnc_cacheGroup): only the leader stands there, the
        // record keeps the power, strength and morale of the whole group
        if ((_record getOrDefault ["cache", []]) isNotEqualTo []) then {
            _totalPower = _totalPower + (_record getOrDefault ["power", 0]);
            continue
        };

        private _alive = (units _grp) select {alive _x};
        if (_alive isEqualTo []) then {
            _record set ["power", 0];
            _record set ["strength", 0];
        } else {
            // --- Power ---
            // (most squads are all on foot: their power is their men's health, their type infantry)
            private _onFoot = (_alive findIf {
                !isNull objectParent _x || {!isNull (_x getVariable ["AIC_dismounted", objNull])}
                || {!isNull (_x getVariable ["AIC_rest", objNull])} // (a crew resting beside its vehicle)
            }) < 0;
            private _power = 0;
            if (_onFoot) then {
                {if ((lifeState _x) isNotEqualTo "INCAPACITATED") then {_power = _power + 1 - (damage _x)}} forEach _alive;
            } else {
                _power = [_grp] call AIC_fnc_groupPower;
            };
            // (a squad that is running out of ammunition: AIC_fnc_squadAmmoCycle)
            if ((_record getOrDefault ["ammo", 1]) < AIC_AMMO_LOW && {(_record getOrDefault ["type", "INF"]) isEqualTo "INF"}) then {
                _power = _power * (0.5 + 0.5 * (_record get "ammo") / AIC_AMMO_LOW);
            };
            _record set ["power", _power];
            _totalPower = _totalPower + _power;

            // --- Type ---
            private _newType = if (_onFoot) then {"INF"} else {[_grp] call AIC_fnc_classifyGroup};
            private _oldType = _record getOrDefault ["type", "INF"];
            if (_newType != _oldType) then {
                // Fire-support / static teams keep their role unless they lost their guns entirely
                private _keepOld = (_oldType in ["STATIC", "ARTY"]) && {
                    // (its crew carries it to another place: AIC_fnc_moveGuns)
                    _grp getVariable ["AIC_gunsMoving", false] || {(_alive findIf {
                        private _veh = objectParent _x;
                        !isNull _veh
                        && {alive _veh}
                        && {(_veh isKindOf "StaticWeapon") || {getNumber (configOf _veh >> "artilleryScanner") == 1}}
                    }) >= 0}
                };
                if (!_keepOld) then {
                    _record set ["type", _newType];
                };
            };

            // --- Strength ---
            private _initial = (_record getOrDefault ["initialSize", count _alive]) max 1;
            private _unitRatio = ((count _alive) / _initial) min 1;

            // vehicles the group crews as its own (plus wound/skill totals in one pass):
            // a garrison member manning a town's static gun ("AIC_gunnerOf",
            // AIC_fnc_garrisonBuildings) stays infantry (AIC_fnc_classifyGroup) and
            // is dismounted by AIC_fnc_clearWaypoints on the next order, so that gun
            // neither makes the squad an anti-air crew nor lowers its strength
            private _crewed = [];
            private _driven = [];
            private _woundSum = 0;
            private _skillSum = 0;
            private _atCount = 0;
            {
                private _veh = objectParent _x;
                // (crew that rests or works beside its vehicle: AIC_fnc_crewOut)
                private _own = if (isNull _veh) then {_x getVariable ["AIC_rest", objNull]} else {objNull};
                if (!isNull _own && {alive _own}) then {_veh = _own};
                _woundSum = _woundSum + (damage _x);
                if (_useMorale) then {_skillSum = _skillSum + (skill _x)};
                if (!isNull _veh) then {
                    if ((_veh isEqualTo _own || {[_x, _veh] call _fnc_isRealCrew}) && {(_x getVariable ["AIC_gunnerOf", objNull]) isNotEqualTo _veh}) then {
                        _crewed pushBackUnique _veh;
                    };
                    if (alive _veh && {!(_veh isKindOf "StaticWeapon")}
                        && {(group ([_veh] call AIC_fnc_driverOf)) isEqualTo _grp || {(group (assignedDriver _veh)) isEqualTo _grp}}) then {
                        _driven pushBackUnique _veh;
                    };
                } else {
                    private _sec = secondaryWeapon _x;
                    if (_sec isNotEqualTo "") then {
                        private _validMags = _atCache get _sec;
                        if (isNil "_validMags") then {
                            _validMags = [];
                            private _ammoRoot = configFile >> "CfgAmmo";
                            {
                                private _mag = _x;
                                private _ml = toLowerANSI _mag;
                                if ((_ml find "smoke") < 0 && { (_ml find "flare") < 0 }) then {
                                    private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
                                    if (_ammo isNotEqualTo "") then {
                                        private _aCfg = _ammoRoot >> _ammo;
                                        if (isClass _aCfg && { (getNumber (_aCfg >> "airLock")) < 2 }) then {
                                            private _maxHit = getNumber (_aCfg >> "hit");
                                            private _sub = _aCfg >> "submunitionAmmo";
                                            if (isText _sub) then {
                                                private _s = getText _sub;
                                                if (_s isNotEqualTo "" && { isClass (_ammoRoot >> _s) }) then {
                                                    _maxHit = _maxHit max (getNumber (_ammoRoot >> _s >> "hit"));
                                                };
                                            } else {
                                                if (isArray _sub) then {
                                                    {
                                                        if (_x isEqualType "" && { _x isNotEqualTo "" } && { isClass (_ammoRoot >> _x) }) then {
                                                            _maxHit = _maxHit max (getNumber (_ammoRoot >> _x >> "hit"));
                                                        };
                                                    } forEach (getArray _sub);
                                                };
                                            };
                                            if (_maxHit >= 150) then {
                                                _validMags pushBackUnique _ml;
                                            };
                                        };
                                    };
                                };
                            } forEach (compatibleMagazines _sec);
                            _atCache set [_sec, _validMags];
                        };
                        if (_validMags isNotEqualTo []) then {
                            // (loaded: no need to look through what he carries)
                            if (((secondaryWeaponMagazine _x) findIf { (toLowerANSI _x) in _validMags }) >= 0
                                || { ((magazines _x) findIf { (toLowerANSI _x) in _validMags }) >= 0 }) then {
                                _atCount = _atCount + 1;
                            };
                        };
                    };
                    private _av = assignedVehicle _x;
                    if (!isNull _av && {alive _av} && {!(_av isKindOf "StaticWeapon")}
                        && {(group (driver _av)) isEqualTo _grp || {(group (assignedDriver _av)) isEqualTo _grp}}) then {
                        _driven pushBackUnique _av;
                    };
                };
            } forEach _alive;

            private _engaged = _record getOrDefault ["lastEngaged", -1e6];
            private _calmShort = !(_engaged isEqualType 0) || {(time - _engaged) > 60};

            // nobody aboard or assigned (a crew that bailed out): the trucks
            // it drove last are still its trucks while they stand close by
            // and can still drive (a crew that abandoned an immobilised
            // vehicle, AIC_fnc_monitorOrders, is not put back into it)
            private _grpLdr = [_grp, false] call AIC_fnc_groupLeader;
            private _ordered = [];
            if (_driven isEqualTo []) then {
                private _owns = +(_record getOrDefault ["ownVehicles", []]);
                // (a crew takes its vehicle again if somebody has repaired it since)
                if ("crewLost" in _record) then {{_owns pushBackUnique _x} forEach (_record getOrDefault ["crewVehicles", []])};
                _driven = _owns select {
                    private _ad = assignedDriver _x;
                    alive _x && {isNull (driver _x)}
                    && {isNull _ad || {!alive _ad} || {(group _ad) isEqualTo _grp}}
                    && {!isNull _grpLdr && {(_grpLdr distance2D _x) < 300}}
                    && {canMove _x} && {(fuel _x) >= 0.01} && {(locked _x) != 2}
                };
                if (_driven isNotEqualTo []) then {
                    // track unassigned foot units locally: on an HC AIC_fnc_do
                    // assigns asynchronously, so assignedVehicle stays objNull this tick
                    private _pool = _alive select {isNull objectParent _x && {isNull (assignedVehicle _x)}};
                    {
                        if (_pool isEqualTo []) then {break};
                        private _veh = _x;
                        private _ad = assignedDriver _veh;
                        if (isNull _ad || { !alive _ad }) then {
                            private _assigned = [];
                            private _drv = _pool deleteAt 0;
                            [_drv, "assignAsDriver", _veh] call AIC_fnc_do;
                            _assigned pushBack _drv;
                            if (_pool isNotEqualTo []) then {
                                private _armed = ([_veh] call AIC_fnc_vehicleArmament) > 0;
                                private _ag = assignedGunner _veh;
                                if (_armed && { isNull _ag || { !alive _ag } } && { (_veh emptyPositions "gunner") > 0 }) then {
                                    private _gnr = _pool deleteAt 0;
                                    [_gnr, "assignAsGunner", _veh] call AIC_fnc_do;
                                    _assigned pushBack _gnr;
                                } else {
                                    if ((_veh emptyPositions "cargo") > 0) then {
                                        private _crg = _pool deleteAt 0;
                                        [_crg, "assignAsCargo", _veh] call AIC_fnc_do;
                                        _assigned pushBack _crg;
                                    };
                                };
                            };
                            {
                                _x setVariable ["AIC_dismounted", nil];
                                if (_x getVariable ["AIC_pathOff", false]) then {
                                    _x setVariable ["AIC_pathOff", nil];
                                    [_x, "enableAI", "PATH"] call AIC_fnc_do;
                                };
                            } forEach _assigned;
                            // and in they get once it is calm (an armed vehicle's crew
                            // too: assigned alone they would stand beside it)
                            if (_calmShort) then {
                                [_assigned, "batch", [["allowGetIn", true], ["orderGetIn", true]]] call AIC_fnc_do;
                                _ordered append _assigned;
                            };
                        };
                    } forEach _driven;
                };
            };
            if (_driven isNotEqualTo []) then {_record set ["ownVehicles", _driven]};
            private _transportOnly = _driven isNotEqualTo []
                && {
                    ({
                        private _veh = objectParent _x;
                        if (isNull _veh) then {!((assignedVehicle _x) in _driven)} else {!(_veh in _driven) || {!([_x, _veh] call _fnc_isRealCrew)}}
                    } count _alive) <= AIC_TRANSPORT_MAX_RIDERS
                }
                && {(_driven findIf {([_x] call AIC_fnc_vehicleArmament) > 0}) < 0};
            _record set ["transportOnly", _transportOnly];
            if (_record getOrDefault ["crewMen", false]) then {
                if (_driven isNotEqualTo []) then {_record set ["crewVehicles", +_driven]};
                // (others have joined it: a squad now)
                if ((count _alive) > AIC_CREW_MEN) then {_record set ["crewMen", false]};
                // one it sits in or rests beside, or can get into (a crew that is
                // towed along has the task "TOW"; one that waits for its vehicle does not fight)
                if (!_crewsHome || {!_useMorale} || {_crewed isNotEqualTo []} || {(count _alive) > AIC_CREW_MEN}
                    || {(_record getOrDefault ["task", ""]) isEqualTo "TOW"}
                    || {(_driven findIf {canMove _x && {(fuel _x) >= 0.01} && {!isNull _grpLdr} && {(_grpLdr distance2D _x) < 300}}) >= 0}) then {
                    if ("crewLost" in _record) then {
                        // broken for that alone: no more
                        if ((_record getOrDefault ["brokenUntil", -1]) isEqualTo (_record getOrDefault ["crewUntil", -2])
                            && {(_record getOrDefault ["morale", 1]) >= AIC_MORALE_BREAK}) then {_record set ["brokenUntil", -1]};
                        {_record deleteAt _x} forEach ["crewLost", "crewSent", "crewUntil"];
                    };
                } else {
                    if !("crewLost" in _record) then {_record set ["crewLost", time]};
                };
            };
            // anti-air crews protect what they stand next to: never sent to fight on the ground
            _record set ["antiAir", _crewed isNotEqualTo [] && {(_crewed findIf {!([_x] call AIC_fnc_isAntiAir)}) < 0}];
            {
                if (alive _x && { canFire _x } && { !([_x] call AIC_fnc_isAntiAir) } && { [_x, true] call AIC_fnc_hasCombatAmmo }) then {
                    private _vType = [_x] call AIC_fnc_vehicleType;
                    if (_vType isEqualTo "ARMOR") then {
                        _atCount = _atCount + 2;
                    } else {
                        if (_vType isEqualTo "MECH" || { ([_x] call AIC_fnc_vehicleArmament) >= 2 }) then {
                            _atCount = _atCount + 1;
                        };
                    };
                };
            } forEach _crewed;
            _record set ["antiArmor", _atCount];

            // a crew on foot climbs back into its vehicles once things are calm
            if (_driven isNotEqualTo [] && {_calmShort} && {!isNull _grpLdr} && {alive _grpLdr}) then {
                private _lPosNow = getPosATL _grpLdr;
                private _foot = _alive select {
                    private _av = assignedVehicle _x;
                    isNull objectParent _x
                    && {!(_x in _ordered)}
                    && {_av in _driven}
                    && {!isNull _av}
                    && {alive _av}
                    && {canMove _av}
                    && {(fuel _av) >= 0.01}
                    && {(locked _av) != 2}
                    && {(_lPosNow distance2D _av) < 300}
                    && {isNull (_x getVariable ["AIC_dismounted", objNull])}
                    && {isNull (_x getVariable ["AIC_rest", objNull])}
                    && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
                };
                if (_foot isNotEqualTo []) then {
                    [_foot, "batch", [["allowGetIn", true], ["orderGetIn", true]]] call AIC_fnc_do;
                };
            };

            private _vehHealth = 1;
            if (_crewed isNotEqualTo []) then {
                private _sum = 0;
                {
                    private _h = 1 - (damage _x);
                    if (!(_x isKindOf "StaticWeapon") && {!canMove _x}) then {_h = _h * 0.5};
                    _sum = _sum + _h;
                } forEach _crewed;
                _vehHealth = _sum / (count _crewed);
            };

            // Average infantry wounds also lower effective strength slightly
            private _woundFactor = 1 - 0.5 * (_woundSum / (count _alive));

            private _strength = ((_unitRatio * _vehHealth * _woundFactor) max 0) min 1;

            // a remnant that has held a base in peace for a while is
            // reorganised: what is left of it is the new full strength.
            // With morale on, any weakened squad at any held place: its
            // morale target is capped by its strength, so it would stay
            // shaky (out of every attack) for good otherwise
            private _brokenNow = (_record getOrDefault ["brokenUntil", -1]) isEqualType 0 && {(_record getOrDefault ["brokenUntil", -1]) > time};
            if (_strength <= _reorgBar && {(count _alive) < _initial}
                && {!_useMorale || {!_brokenNow}}
                // (one on its way to new men gets them: AIC_fnc_recoverCycle)
                && {count (_record getOrDefault ["recover", createHashMap]) == 0}
                && {(_record getOrDefault ["task", ""]) isEqualTo "DEFEND"}
                && {(time - (_record getOrDefault ["taskTime", time])) > AIC_REORG_TIME}
                && {!(_engaged isEqualType 0) || {(time - _engaged) > AIC_REORG_CALM}}) then {
                private _base = [_commander, _record getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
                private _bPos = _base getOrDefault ["pos", []];
                if (
                    (_useMorale || {(_base getOrDefault ["isBase", false]) isEqualTo true})
                    && {(_base getOrDefault ["owner", sideUnknown]) isEqualTo (_commander getOrDefault ["side", sideUnknown])}
                    && {count _bPos >= 2}
                    // (a place just taken: AIC_fnc_secureCycle has it relieved)
                    && {!(([_commander, "secureCaptured"] call AIC_fnc_getSetting) isEqualTo true)
                        || {(time - (_base getOrDefault ["takenTime", -1e6])) > AIC_SECURE_TIME}}
                    && {!isNull _grpLdr && {(_grpLdr distance2D _bPos) <= (((_base getOrDefault ["radius", 300]) max 100) * 1.5)}}
                ) then {
                    _record set ["initialSize", count _alive];
                    _record set ["reorgTime", time];
                    _strength = ((_vehHealth * _woundFactor) max 0) min 1;
                    ["updateGroups: %1 group %2 reorganised at '%3' with %4 men", [
                        _commander getOrDefault ["side", sideUnknown], groupId _grp, _base get "id", count _alive
                    ]] call AIC_fnc_log;
                };
            };
            _record set ["strength", _strength];

            // --- Morale ---
            if (_useMorale && {!isNull _grpLdr} && {alive _grpLdr}) then {
                private _leader = _grpLdr;
                _record set ["leaderUnit", _leader];
                private _leaderLost = (_record getOrDefault ["leaderLost", false]) isEqualTo true;
                if (_leaderLost && {(time - (_record getOrDefault ["leaderLostTime", -1e6])) > AIC_MORALE_LEADER_RECOVER}) then {
                    _record set ["leaderLost", false];
                    _leaderLost = false;
                };
                private _prevTime = _record getOrDefault ["moraleTime", time - 30];
                if !(_prevTime isEqualType 0) then { _prevTime = time - 30; };
                private _dt = ((time - _prevTime) max 0) min 120;
                private _skill = _skillSum / (count _alive);
                // the initial size may have been reset by a reorganisation: use what it is now
                private _lossTenths = floor (10 * (_recentLosses getOrDefault [_key, 0]) / ((_record getOrDefault ["initialSize", _initial]) max 1));
                // pinned down (record "lastHit" within 30 s: Hit / FiredNear /
                // UnitKilled) weighs on a group even without a man lost
                private _hitAt = _record getOrDefault ["lastHit", -1e6];
                private _pinned = _hitAt isEqualType 0 && {(time - _hitAt) < 30};
                private _lPos = getPosATL _leader;
                private _cohesion = 0;
                private _nearbyPower = 0;
                private _nearbyGroups = 0;
                private _cx = floor ((_lPos select 0) / 400);
                private _cy = floor ((_lPos select 1) / 400);
                for "_dx" from -1 to 1 do {
                    for "_dy" from -1 to 1 do {
                        {
                            if ((_x select 0) isNotEqualTo _key) then {
                                _nearbyGroups = _nearbyGroups + 1;
                                _nearbyPower = _nearbyPower + (_x select 1);
                            };
                        } forEach (_friendlyGrid getOrDefault [[_cx + _dx, _cy + _dy], []]);
                    };
                };
                if (_nearbyPower >= 4) then {
                    _cohesion = 0.06;
                } else {
                    if (_pinned && { _nearbyGroups == 0 }) then { _cohesion = -0.06; };
                };
                private _consUntil = (_record getOrDefault ["consolidateUntil", -1]) max (_record getOrDefault ["settles", -1]);
                private _consBonus = [0, 0.06] select (_consUntil isEqualType 0 && { _consUntil > time });
                // men in the houses of their own place stand more (AIC_fnc_inHouses)
                private _housed = "holdOut" in _record || {(_pinned || {_lossTenths > 0}) && {[_commander, _grp, _record] call AIC_fnc_inHouses}};
                private _target = _strength - ([0, 0.15] select _leaderLost) - ([0.1, 0.05] select _housed) * _lossTenths + 0.1 * _skill
                    - ([0, 0.1] select (_pinned && {!_housed})) + _cohesion + _consBonus + ([0, AIC_HOLDOUT_MORALE] select _housed);
                _target = (_target max 0) min 1;

                private _prev = _record getOrDefault ["morale", 1];
                if !(_prev isEqualType 0) then {_prev = 1};
                private _calmFire = !(_hitAt isEqualType 0) || {(time - _hitAt) > 120};
                private _calmSight = !(_engaged isEqualType 0) || {(time - _engaged) > 120};
                // bad news hits at once, confidence comes back slowly (fastest at rest in a held place)
                private _morale = if (_target <= _prev) then {_target} else {
                    if (_calmFire) then {
                        private _inOwn = (_ownZones findIf {(_lPos distance2D (_x select 0)) < (_x select 1)}) >= 0;
                        private _rate = ([0.02, 0.05] select _inOwn) * ([0.5, 1] select _calmSight) * (_dt / 30);
                        (_prev + _rate) min _target
                    } else {_prev}
                };

                private _until = _record getOrDefault ["brokenUntil", -1];
                private _broken = _until isEqualType 0 && {_until > time};
                private _justBroke = false;
                // only these groups break, and only their courage is AIC's business
                private _canBreak = (_record getOrDefault ["type", "INF"]) in ["INF", "MOTOR", "MECH", "ARMOR"]
                    && {!_transportOnly};
                private _taskNow = _record getOrDefault ["task", "IDLE"];
                // pilots and drivers without a vehicle do not attack on foot
                if (_canBreak && {"crewLost" in _record} && {(time - (_record get "crewLost")) > AIC_CREW_LOST} && {!(_taskNow in ["TRANSPORT", "TRANSPORTED", "RTB"])}) then {
                    _broken = true;
                    private _noVehicle = time + AIC_MORALE_BROKEN_TIME;
                    _record set ["brokenUntil", _noVehicle];
                    _record set ["crewUntil", _noVehicle];
                    private _stays = !(_taskNow in ["ATTACK", "REINFORCE", "RECON", "PATROL", "PURSUE", "SUPPORT"])
                        && {((_record getOrDefault ["crewVehicles", []]) findIf {alive _x && {(_lPos distance2D _x) < 250}}) >= 0
                            || {(_ownZones findIf {(_lPos distance2D (_x select 0)) < (_x select 1)}) >= 0}};
                    // (once, but again when the place it was in is lost)
                    if (_stays) then {_record deleteAt "crewSent"} else {
                        if (!("crewSent" in _record) && {_taskNow isNotEqualTo "RETREAT"} && {count (_record getOrDefault ["recover", createHashMap]) == 0}) then {
                            _record set ["brokenPos", _lPos];
                            _justBroke = true;
                            _breaks pushBack [_grp, _record];
                        };
                        _record set ["crewSent", time];
                    };
                };
                if (!_broken && {_prev >= AIC_MORALE_BREAK} && {_morale < AIC_MORALE_BREAK} && {_canBreak}) then {
                    private _back = [_commander, _record] call AIC_fnc_teamGoesHome;
                    if (_back || {_taskNow in ["TRANSPORT", "TRANSPORTED", "RTB"]}) then {
                        // defer dropping below AIC_MORALE_BREAK until dismount/arrival
                        // so _prev >= AIC_MORALE_BREAK still triggers the break then
                        // (or until men sent out are one with their squad again)
                        _morale = AIC_MORALE_BREAK;
                        if (_back && {_taskNow in ["AMBUSH", "LOOKOUT"]}) then {_goHome pushBack [_grp, _record]};
                    } else {
                        _record set ["brokenUntil", time + AIC_MORALE_BROKEN_TIME];
                        _record set ["brokenPos", _lPos];
                        _broken = true;
                        _justBroke = true;
                        _breaks pushBack [_grp, _record];
                    };
                };
                // one that holds out in its houses is asked again (after the loop)
                if ("holdOut" in _record && {!_justBroke}) then {_breaks pushBack [_grp, _record]};
                // a just-broken group gets its 0.6 with the retreat order (after the loop)
                if (_canBreak && {!_justBroke}) then {
                    private _brokenPos = _record getOrDefault ["brokenPos", []];
                    private _firstLeg = _broken
                        && {_taskNow isEqualTo "RETREAT"}
                        && {_brokenPos isEqualType []} && {count _brokenPos >= 2}
                        && {(_lPos distance2D _brokenPos) < AIC_RETREAT_FIRST_LEG};
                    private _flee = call {
                        if (_housed) exitWith {0};
                        if (_firstLeg) exitWith {0.6};
                        if (_broken || {_morale < AIC_MORALE_SHAKY}) exitWith {0.3};
                        0
                    };
                    [_grp, _record, _flee] call _fnc_setFleeing;
                    // who flees runs his own way and then turns back to his waypoint: farther off than the first
                    // leg is long he goes on to the rally point from where he is, not back to the end of that leg
                    (_grp getVariable ["AIC_retreatLeg", []]) params [["_leg", -1], ["_legFrom", _lPos]];
                    if (_broken && {_taskNow isEqualTo "RETREAT"} && {(currentWaypoint _grp) == _leg}
                        && {(_lPos distance2D _legFrom) > AIC_RETREAT_FIRST_LEG}) then {
                        [_grp, "setCurrentWaypoint", [_grp, _leg + 1]] call AIC_fnc_do;
                    };
                };
                _record set ["morale", _morale];
                _record set ["moraleTime", time];
            };
        };
    };
} forEach (if (_from > 0) then {_groups select [_from, count _groups]} else {_groups});
if (_state isNotEqualTo []) exitWith {_totalPower};

// --- broken groups fall back to their rally point (after the loop: issueOrder
// may wake groups and change records); with "recoverBroken" infantry falls back
// to a rally spot about a kilometre away, from where AIC_fnc_recoverCycle takes it home
private _together = ([_commander, "fallBackTogether"] call AIC_fnc_getSetting) isEqualTo true;
private _defSmokeOn = (([_commander, "useSmoke"] call AIC_fnc_getSetting) isEqualTo true)
    && { ([_commander, "useArtillery"] call AIC_fnc_getSetting) isEqualTo true };
{
    _x params ["_grp", "_record"];
    if (isNull _grp || {({alive _x} count (units _grp)) == 0}) then {continue};
    private _brLdr = [_grp, false] call AIC_fnc_groupLeader;
    if (isNull _brLdr || {!alive _brLdr}) then {continue};
    private _lPos = getPosATL _brLdr;
    [_commander, _record, _grp] call AIC_fnc_walkInLost;
    // in the houses of its own place: only when the way out is free
    private _held = "holdOut" in _record;
    if ([_commander, _grp, _record] call AIC_fnc_holdOut) then {continue};
    if (_held) then {
        _record set ["brokenUntil", time + AIC_MORALE_BROKEN_TIME];
        _record set ["brokenPos", _lPos];
    };
    private _threat = [_commander, _lPos, AIC_THREAT_RADIUS] call AIC_fnc_nearestThreat;
    private _gType = _record getOrDefault ["type", "INF"];
    if (_defSmokeOn && { _gType isEqualTo "INF" } && { _threat isNotEqualTo [] }) then {
        private _dThr = _lPos distance2D _threat;
        if (_dThr >= 110) then {
            private _sId = format ["_defSmoke_%1", hashValue _grp];
            private _sReqs = _commander getOrDefault ["smokeRequests", []];
            if !(_sReqs isEqualType []) then { _sReqs = []; };
            if ((_sReqs findIf { _x isEqualType [] && { count _x >= 3 } && { (_x select 2) isEqualTo _sId } }) < 0) then {
                private _sp = _lPos getPos [90 min (_dThr * 0.6), _lPos getDir _threat];
                _sReqs pushBack [[[_sp select 0, _sp select 1, 0]], time, _sId];
                _commander set ["smokeRequests", _sReqs];
            };
        };
    };
    // (the neighbours keep the enemy's heads down)
    if (_together) then {[_commander, _grp] call AIC_fnc_coverRetreat};
    if (_recover && { _gType isEqualTo "INF" }) then {
        private _rs = [_commander, _grp, _threat] call AIC_fnc_rallySpot;
        if (_rs isEqualTo []) then {continue};
        _rs params ["_spot", "_base", "_place"];
        // the place it falls back from, and which assault on it (AIC_fnc_backToFight);
        // one that breaks again on its way back keeps the first
        private _left = _record getOrDefault ["objective", ""];
        private _earlier = _record getOrDefault ["recover", createHashMap];
        private _from = +(_earlier getOrDefault ["from", []]);
        if (_left isNotEqualTo "" && {count _earlier == 0}) then {
            _from pushBack [_left, ((_commander getOrDefault ["assaults", createHashMap]) getOrDefault [_left, createHashMap]) getOrDefault ["key", ""]];
        };
        if (_threat isNotEqualTo []) then {_grp setVariable ["AIC_retreatFrom", [_threat, time]]};
        if ([_commander, _grp, "RETREAT", _spot, "", true] call AIC_fnc_issueOrder) then {
            [_grp, _record, 0.6] call _fnc_setFleeing;
            _record set ["recover", createHashMapFromArray [["phase", "RALLY"], ["spot", _spot], ["base", _base], ["place", _place], ["time", time], ["from", _from]]];
            if (_base isNotEqualTo "" && {_base isNotEqualTo (_record getOrDefault ["home", ""])}) then {
                _record set ["home", _base];
                _record set ["homeTime", time];
            };
            ["updateGroups: %1 group %2 %3, falls back to %4 %5 m away%6", [
                _commander getOrDefault ["side", sideUnknown], groupId _grp,
                if ("crewLost" in _record) then {"has lost its vehicle"} else {format ["broke (morale %1)", (round ((_record getOrDefault ["morale", 0]) * 100)) / 100]},
                [mapGridPosition _spot, format ["'%1'", _place]] select (_place isNotEqualTo ""),
                round (_spot distance2D _brLdr),
                ["", format [", home '%1'", _base]] select (_base isNotEqualTo "")
            ]] call AIC_fnc_log;
        };
        _grp setVariable ["AIC_retreatFrom", nil];
        continue;
    };
    private _rally = [_commander, _grp, _threat] call AIC_fnc_rallyPoint;
    if (_rally isEqualTo []) then {continue};
    // the threat for AIC_fnc_orderRetreat's first leg (issueOrder passes three params)
    if (_threat isNotEqualTo []) then {_grp setVariable ["AIC_retreatFrom", [_threat, time]]};
    if ([_commander, _grp, "RETREAT", _rally, "", true] call AIC_fnc_issueOrder) then {
        // orderRetreat calms a retreat (allowFleeing 0): a broken group runs
        // (its first leg, see the morale step)
        [_grp, _record, 0.6] call _fnc_setFleeing;
        // the garrison system takes it over where it rallies
        private _rallyObj = _record getOrDefault ["rallyObj", ""];
        if (_rallyObj isEqualType "" && {_rallyObj isNotEqualTo ""} && {_rallyObj isNotEqualTo (_record getOrDefault ["home", ""])}) then {
            _record set ["home", _rallyObj];
            _record set ["homeTime", time];
        };
        ["updateGroups: %1 group %2 broke (morale %3), falling back to %4", [
            _commander getOrDefault ["side", sideUnknown], groupId _grp,
            (round ((_record getOrDefault ["morale", 0]) * 100)) / 100,
            [_rallyObj, "HQ"] select (_rallyObj isEqualTo "")
        ]] call AIC_fnc_log;
    };
    _grp setVariable ["AIC_retreatFrom", nil];
} forEach _breaks;

// --- men sent out go back to their squad (in one piece: the script that watches over
// them, AIC_fnc_ambushWatch or AIC_fnc_lookoutWatch, may be doing the same just now)
{
    _x params ["_grp", "_record"];
    isNil {
        if (isNull _grp || {!((_record getOrDefault ["task", ""]) in ["AMBUSH", "LOOKOUT"])}) exitWith {};
        private _id = (_record get "sentOut") select 1;
        [_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        if ([_commander, _grp, "DEFEND", ([_commander, _id] call AIC_fnc_getObjective) get "pos", _id, true] call AIC_fnc_issueOrder) then {
            [_grp, "setSpeedMode", "FULL"] call AIC_fnc_do;
            ["updateGroups: %1 team %2 has had enough (%3 men left), goes back to its squad at '%4'", [
                _commander getOrDefault ["side", sideUnknown], groupId _grp, {alive _x} count (units _grp), _id
            ]] call AIC_fnc_log;
        };
    };
} forEach _goHome;

_commander set ["ownPower", _totalPower];

_totalPower
