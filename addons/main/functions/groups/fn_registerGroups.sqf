/*
 * Name: AIC_fnc_registerGroups
 * Description:
 *   Synchronises the commander's "groups" array and "groupData" HashMap
 *   with the groups currently existing on the commander's side.
 *   A group is commanded when it:
 *     - is not null and has at least one alive unit,
 *     - has a non-player leader,
 *     - contains no players at all if setting "excludePlayerGroups" is true,
 *     - has had no such player for "playerSquadWait" s (at least 30 s more
 *       than the mission's respawnDelay, group variable "AIC_playerAt"): a
 *       player who is dead and waits for his respawn finds his squad where
 *       he left it, not split, stored or on its way to an attack,
 *     - is not led by a player with the game's High Command (setting
 *       "leaveHighCommand", AIC_fnc_highCommand), nor was led by one who has
 *       died, for the same time as above (group variable "AIC_hcMan"),
 *     - is not flagged with group variable "AIC_exclude" = true,
 *     - has no order of Zeus to follow (AIC_fnc_zeusOrder, "AIC_zeusUntil"),
 *     - is not the crew of a drone on a player's terminal,
 *     - is local to the server or to a connected headless client (groups
 *       of a player's machine, e.g. made by a Zeus curator, are not
 *       commanded). AIC_fnc_hcBalance hands groups to headless clients;
 *       commands reach them through AIC_fnc_do.
 *   Before the sweep AIC_fnc_splitPassengers moves passengers that share
 *   a group with a transport crew into a group of their own.
 *   New groups get a fresh, complete group record from
 *   AIC_fnc_newGroupRecord (type, power, task "IDLE", logistics keys).
 *   Groups that died, changed side, got a player or were excluded are
 *   dropped together with their record; a dropped group AIC had parked is
 *   woken first (AIC_fnc_setGroupSim false) and its transport helipads
 *   ("lz", "pickupLz") are deleted. Existing records keep their
 *   state (task state survives). Every commanded group gets AIC's engine
 *   event handlers once (AIC_fnc_attachGroupEHs, guarded by the group
 *   variable "AIC_ehAttached"). Its "Empty" handler takes a dead group out
 *   of "groups" at once and marks the record "removed"; the record itself
 *   is dropped by the sweep here (handlers never delete records, because
 *   the scheduled commander cycle may be iterating "groupData"). The
 *   engine gives the hash of a deleted group to new ones: a record that is
 *   not this group's own is replaced, so a fresh group never waits a cycle
 *   for the old record to go. Server only.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - the commander's groups after the update
 *
 * Example:
 *   [_commander] call AIC_fnc_registerGroups;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_commander", createHashMap, [createHashMap]]];

if (!isServer) exitWith {[]};
if (count _commander == 0) exitWith {[]};

private _side = _commander getOrDefault ["side", sideUnknown];
if (_side isEqualTo sideUnknown) exitWith {[]};

private _excludePlayers = [_commander, "excludePlayerGroups"] call AIC_fnc_getSetting;
private _highCommand = ([_commander, "leaveHighCommand"] call AIC_fnc_getSetting) isEqualTo true;

private _groupData = _commander getOrDefault ["groupData", createHashMap];
if (isNil "_groupData" || {!(_groupData isEqualType createHashMap)}) then {
    _groupData = createHashMap;
};

// --- Passengers sharing a group with a transport crew get their own group
// (setting "splitPassengers"), so the sweep below registers both parts
// a drone on a player's terminal is the player's: its crew is an AI group of its
// own, which would be sent home and lose the waypoints it got there. (Not the
// turrets, radars and designators the engine calls drones too: those stay ours.
// Only the crew: a squad that rides on a player's vehicle is still commanded)
private _fnc_playersDrone = {
    params ["_l"];
    private _v = objectParent _l;
    !isNull _v && {unitIsUAV _v} && {!(_v isKindOf "StaticWeapon")} && {_l in [driver _v, gunner _v]}
    && {
        (allPlayers findIf {(getConnectedUAV _x) isEqualTo _v}) >= 0
        || {((UAVControl _v) findIf {_x isEqualType objNull && {isPlayer _x}}) >= 0}
    }
};
// (only groups without a record: a registered group was checked when it came. Not one that follows
// Zeus or a player with High Command: they have none for that time)
private _fnc_ownRecord = {
    params ["_g"];
    private _r = _groupData getOrDefault [hashValue _g, createHashMap];
    if (_r isEqualType createHashMap && {(_r getOrDefault ["group", grpNull]) isEqualTo _g}) then {_r} else {createHashMap}
};
private _wait = [_commander, "playerSquadWait"] call AIC_fnc_getSetting;
if (_wait > 0) then {
    private _respawn = getMissionConfigValue ["respawnDelay", 0];
    if (_respawn isEqualType 0) then {_wait = _wait max ((_respawn + 30) min AIC_PLAYER_WAIT_MAX)};
    {
        // (the dead one is still a player until he is back)
        if (isPlayer (leader _x) || {_excludePlayers && {((units _x) findIf {isPlayer _x}) >= 0}}) then {_x setVariable ["AIC_playerAt", time]};
    } forEach (groups _side);
};
// (a squad he gives back while he lives is free at once: only a man who is dead or gone counts)
if (_highCommand && {_wait > 0}) then {
    {
        if ([_x] call AIC_fnc_highCommand) then {_x setVariable ["AIC_hcMan", [hcLeader _x, time]]} else {
            // (given back while he lives: whatever becomes of him later)
            if (alive ((_x getVariable ["AIC_hcMan", [objNull]]) select 0)) then {_x setVariable ["AIC_hcMan", nil]};
        };
    } forEach (groups _side);
};
private _fnc_waits = {
    params ["_g"];
    (time - (_g getVariable ["AIC_playerAt", -1e6])) < _wait || {
        (_g getVariable ["AIC_hcMan", [objNull, -1e6]]) params ["_man", "_at"];
        _highCommand && {!alive _man} && {(time - _at) < _wait}
    }
};
private _unregistered = (groups _side) select { count ([_x] call _fnc_ownRecord) == 0 && { !([_x] call _fnc_waits) } && {(_x getVariable ["AIC_zeusUntil", 0]) <= time}
    && {!_highCommand || {!([_x] call AIC_fnc_highCommand)}} };
if (_unregistered isNotEqualTo []) then { [_commander, _unregistered] call AIC_fnc_splitPassengers; };

// --- Collect currently eligible groups -----------------------------------
private _hcs = [] call AIC_fnc_hcOwners;
private _people = allPlayers apply {owner _x};
private _eligible = (groups _side) select {
    private _grp = _x;
    !isNull _grp
    && {
        private _alive = (units _grp) select {alive _x};
        _alive isNotEqualTo []
        && {!(_grp getVariable ["AIC_exclude", false])}
        && {(_grp getVariable ["AIC_zeusUntil", 0]) <= time}
        && {!([leader _grp] call _fnc_playersDrone)}
        && {!isPlayer (leader _grp)}
        && {!_highCommand || {!([_grp] call AIC_fnc_highCommand)}}
        && {!_excludePlayers || {(_alive findIf {isPlayer _x}) < 0}}
        && {!([_grp] call _fnc_waits)}
        // the server's or a headless client's (AIC_fnc_do reaches both)
        // (or of one that has just gone: until the engine has given them to the server they are nobody's)
        && {local _grp || {(groupOwner _grp) in _hcs} || {(_grp getVariable ["AIC_hc", []]) isNotEqualTo [] && {!((groupOwner _grp) in _people)}}}
    }
};

// --- Build new record set ---------------------------------------------------
private _newData = createHashMap;
private _registered = [];
{
    private _grp = _x;
    if (isNull _grp) then {continue};
    private _key = hashValue _grp;
    private _record = [_grp] call _fnc_ownRecord;
    if ((_record getOrDefault ["removed", false]) isEqualTo true) then {continue};

    private _isNew = count _record == 0;
    if (_isNew) then {
        // (the helipads of a dead group that had this hash)
        private _old = _groupData getOrDefault [_key, createHashMap];
        if (_old isEqualType createHashMap && {count _old > 0} && {(_old getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED"}) then {
            [_old] call AIC_fnc_deleteHelipads;
        };
        _record = [_grp, _commander] call AIC_fnc_newGroupRecord;
        // (finds its record again after a saved game was loaded: AIC_fnc_afterLoad)
        _grp setVariable ["AIC_key", _key];
        // back from Zeus: its losses are still losses (AIC_fnc_zeusOrder)
        { _record set _x; } forEach (_grp getVariable ["AIC_zeusKept", []]);
        _grp setVariable ["AIC_zeusKept", nil];
        // re-check after potential scheduled suspension inside newGroupRecord
        private _cur = [_grp] call _fnc_ownRecord;
        if (
            isNull _grp
            || {(_record getOrDefault ["removed", false]) isEqualTo true}
            || {(_cur getOrDefault ["removed", false]) isEqualTo true}
            || {({alive _x} count (units _grp)) == 0}
        ) then {continue};
        if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
            ["Commander %1 took control of group %2 (%3)", [_side, groupId _grp, _record get "type"]] call AIC_fnc_log;
        };
    };

    // engine event handlers (EnemyDetected / UnitKilled / Empty / Hit /
    // FiredNear ...); re-enter for newly registered groups so objects gained
    // while uncommanded get per-object handlers despite stale AIC_ehAttached
    if (_isNew || {!(_grp getVariable ["AIC_ehAttached", false])}) then {
        [_commander, _grp] call AIC_fnc_attachGroupEHs;
    };
    // re-check after potential scheduled suspension inside attachGroupEHs
    private _curAfter = [_grp] call _fnc_ownRecord;
    if (
        isNull _grp
        || {(_record getOrDefault ["removed", false]) isEqualTo true}
        || {(_curAfter getOrDefault ["removed", false]) isEqualTo true}
        || {({alive _x} count (units _grp)) == 0}
    ) then {continue};

    // a headless client's group (also one put there by the mission): its
    // client forwards events and reports intel for it (AIC_fnc_hcLoop);
    // clear stale AIC_hc when ownership returns to the server
    if (!local _grp) then {
        if ((_grp getVariable ["AIC_hc", []]) isNotEqualTo [_key, side _grp]) then {
            _grp setVariable ["AIC_hc", [_key, side _grp], true];
        };
    } else {
        // (not one just on its way there, which still counts as local: AIC_fnc_hcSettle)
        if (!isNil { _grp getVariable "AIC_hc" } && {!(_grp getVariable ["AIC_resettle", false])}) then {
            _grp setVariable ["AIC_hc", nil, true];
            // Re-run idempotent per-object EH attach so units/vehicles joined on HC gain server EHs
            [_commander, _grp] call AIC_fnc_attachGroupEHs;
            // what the client had switched off for it may be on again: held men and vehicles are let go
            // and held anew, a march and armour behind a squad start afresh
            [_grp, true] call AIC_fnc_garrisonPath;
            if (_grp getVariable ["AIC_marching", false]) then {
                [_grp, false] call AIC_fnc_setMarch;
                [_grp, true] call AIC_fnc_setMarch;
            } else {
                // (switched off here by an order given while it was on its way to the client)
                [units _grp, "marchAutoCombat", false] call AIC_fnc_do;
            };
            if ((_grp getVariable ["AIC_follow", []]) isNotEqualTo []) then {[_grp, true] call AIC_fnc_followWatch};
            [_commander, _grp] call AIC_fnc_resettle;
        };
    };

    _newData set [_key, _record];
    _registered pushBack _grp;
} forEach _eligible;

// --- Drop records of groups no longer under command (in place) --------------
// Records of dead groups ("Empty" handler marked them "removed" and deleted
// the group), and of groups that left command for other reasons
// (AIC_exclude, a player joined, side change, now local to a player's machine).
// keys snapshot: deleting while iterating the HashMap itself is unsafe.
private _staleKeys = (keys _groupData) select {!(_x in _newData)};
{
    private _oldRec = _groupData get _x;
    private _oldGrp = if (_oldRec isEqualType createHashMap) then {_oldRec getOrDefault ["group", grpNull]} else {grpNull};
    if !(_oldGrp isEqualType grpNull) then {_oldGrp = grpNull};
    if (_oldRec isEqualType createHashMap) then {
        // invisible helipads of a transport ride or VTOL RTB landing: delete
        // unless this is a TRANSPORTED rider whose transport is still active
        // (pads live on the transport record; a dropped TRANSPORT deletes them
        // immediately so they are never leaked, and transportCycle aborts any
        // remaining TRANSPORTED riders)
        private _oldTask = _oldRec getOrDefault ["task", ""];
        if (_oldTask isEqualTo "TRANSPORTED") then {
            private _tGrp = _oldRec getOrDefault ["transport", grpNull];
            private _tRec = if (_tGrp isEqualType grpNull && {!isNull _tGrp}) then {
                _groupData getOrDefault [hashValue _tGrp, createHashMap]
            } else {createHashMap};
            private _tActive = _tRec isEqualType createHashMap
                && {count _tRec > 0}
                && {(_tRec getOrDefault ["task", ""]) isEqualTo "TRANSPORT"}
                && {!((_tRec getOrDefault ["removed", false]) isEqualTo true)};
            if (!_tActive) then {
                [_oldRec] call AIC_fnc_deleteHelipads;
            };
        } else {
            [_oldRec] call AIC_fnc_deleteHelipads;
        };
        // a script of its own that leads it (an ambush, armour behind a squad) ends
        [_oldRec, _oldGrp, true] call AIC_fnc_letGo;
        // all killed at one blow: the dead are still in the group, "Empty" comes too late for the record
        if (!isNull _oldGrp && {(units _oldGrp) isNotEqualTo []} && {((units _oldGrp) findIf {alive _x}) < 0}
            && {!((_oldRec getOrDefault ["removed", false]) isEqualTo true)} && {!((_oldRec getOrDefault ["merged", false]) isEqualTo true)}) then {
            [_side, _oldRec, _oldGrp] call AIC_fnc_groupLost;
        };
    };
    if (!isNull _oldGrp) then {
        // stop headless client polling for released groups
        if (!isNil {_oldGrp getVariable "AIC_hc"}) then {
            _oldGrp setVariable ["AIC_hc", nil, true];
        };
        _oldGrp setVariable ["AIC_suppress", nil];
        _oldGrp setVariable ["AIC_wounds", nil, true]; // (AIC_fnc_woundedCycle sets it again)
        // a released group must never stay frozen by AIC (setGroupSim
        // respects "AIC_noDynSim" itself)
        if ((_oldRec isEqualType createHashMap && {(_oldRec getOrDefault ["parked", false]) isEqualTo true}) || {dynamicSimulationEnabled _oldGrp}) then {
            [_commander, _oldGrp, false] call AIC_fnc_setGroupSim;
        };
        if (_oldRec isEqualType createHashMap && { (_oldRec getOrDefault ["cache", []]) isNotEqualTo [] }) then {
            [_commander, _oldGrp] call AIC_fnc_uncacheGroup;
        };
        // a released group gets its automatic combat and free driving back
        // (no-op unless it marches; sent to its owner through AIC_fnc_do)
        [_oldGrp, false] call AIC_fnc_setMarch;
        // and its garrison its pathfinding (AIC_fnc_garrisonPath)
        [_oldGrp, true] call AIC_fnc_garrisonPath;
        // a player leads it with High Command now: the men leave their posts and follow their leader
        // (with 0 the waypoints stay, one of them may be his)
        if (_highCommand && {[_oldGrp] call AIC_fnc_highCommand}) then {[_oldGrp, 0] call AIC_fnc_clearWaypoints};
    };
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        ["Commander %1 released group %2", [_side, if (isNull _oldGrp) then {"<dead>"} else {groupId _oldGrp}]] call AIC_fnc_log;
    };
    _groupData deleteAt _x;
} forEach _staleKeys;

// Mutate the existing HashMap so references held elsewhere stay valid
_groupData merge [_newData, true];
_registered = _registered select {
    !isNull _x
    && {({alive _x} count (units _x)) > 0}
    && {!(((_groupData getOrDefault [hashValue _x, createHashMap]) getOrDefault ["removed", false]) isEqualTo true)}
};
_commander set ["groupData", _groupData];
_commander set ["groups", _registered];

_registered
