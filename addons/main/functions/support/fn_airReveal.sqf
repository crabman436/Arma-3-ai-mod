/*
    Function: AIC_fnc_airReveal

    Description:
        Shows an air group its targets again on the way in (server only,
        started by AIC_fnc_tasksAir). The engine drops a revealed target at
        once when it is further off than the view distance (1600 m on a
        dedicated server that sets nothing else), so a crew sent from further
        away arrives without knowing what it is to attack, and infantry is
        then hardly ever found.
        Once a second, while the sortie lasts and its attack waypoint is not
        done, the "known" objects (AIC_fnc_gatherIntel: never members nobody
        saw) of the contacts at the target that are within the view distance
        and not known to the crew are revealed, and the crew targets the
        most valuable one. The contacts are read anew each time and have to be
        as fresh as for the tasking (120 s, "CAP" 45 s). The same time after
        the first of these reveals it ends: from then on the crew relies on its
        own eyes, so a sighting cannot keep itself alive through the aircraft.
        During "CAS" the known vehicles there that stand with a cold engine are
        marked for the pilots every 10 s: AI pilots use guided missiles only on
        a vehicle that shows up warm (setVehicleTIPars; it cools down again by
        itself), on a cold one they have nothing but guns, rockets and bombs.
        Plane crews also fire at nothing further off than the object view
        distance, 800 m on a dedicated server that sets nothing else: too near
        for a plane to do anything. On a dedicated server it is raised to
        almost the view distance while a plane is within AIC_CAS_VIEW_RANGE m
        of its target, and set back AIC_CAS_VIEW_KEEP s after the last one
        (AIC_ns "airViewUntil"; not when the mission changed it meanwhile). A
        player who hosts keeps his own.

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - air group, already tasked (record task "SUPPORT")
        2: ARRAY   - target position
        3: STRING  - sortie mode: "CAS" or "CAP"
        4: NUMBER  - index of the attack waypoint
        5: NUMBER  - (optional) "CAS": m round the target, default 400

    Returns:
        SCRIPT - handle of the watch, scriptNull if there is nothing to do

    Example:
        [_cmd, _heliGroup, _threatPos, "CAS", _wpBp select 1] call AIC_fnc_airReveal;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_target", [], [[]]],
    ["_mode", "CAS", [""]],
    ["_attackWp", -1, [0]],
    ["_around", 400, [0]]
];

if (!isServer) exitWith { scriptNull };
if (count _cmd == 0 || { isNull _group } || { count _target < 2 }) exitWith { scriptNull };

[_cmd, _group, _target, _mode, _attackWp, _around] spawn {
    params ["_cmd", "_group", "_target", "_mode", "_attackWp", "_around"];
    private _isCap = _mode isEqualTo "CAP";
    private _maxAge = [120, 45] select _isCap;
    private _key = hashValue _group;
    private _since = ((_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [_key, createHashMap]) getOrDefault ["taskTime", -1];
    private _until = -1;
    while { true } do {
        sleep 1;
        if (isNull _group) exitWith {};
        private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [_key, createHashMap];
        // called off, sent elsewhere, the attack over, or given up on (AIC_fnc_supportCycle)
        if (
            (_rec getOrDefault ["task", ""]) isNotEqualTo "SUPPORT"
            || { (_rec getOrDefault ["taskTime", -1]) isNotEqualTo _since }
            || { currentWaypoint _group > _attackWp }
            || { (time - _since) > 600 }
            || { _until >= 0 && { time > _until } }
        ) exitWith {};
        private _veh = objectParent ([_group] call AIC_fnc_groupLeader);
        if (isNull _veh || { !alive _veh }) then { continue };

        private _capGroup = _rec getOrDefault ["capGroup", grpNull];
        private _range = viewDistance * 0.95;
        if (isDedicated && { !_isCap } && { _veh isKindOf "Plane" } && { (_veh distance2D _target) < AIC_CAS_VIEW_RANGE }) then {
            AIC_ns set ["airViewUntil", time + AIC_CAS_VIEW_KEEP];
            private _was = getObjectViewDistance;
            private _want = round _range;
            if ((_was select 0) < _want && { !(AIC_ns getOrDefault ["airViewOn", false]) }) then {
                AIC_ns set ["airViewOn", true];
                setObjectViewDistance [_want, _was select 1];
                [_was, _want] spawn {
                    params ["_was", "_want"];
                    waitUntil { sleep 2; time > (AIC_ns getOrDefault ["airViewUntil", 0]) };
                    if ((round (getObjectViewDistance select 0)) == _want) then { setObjectViewDistance _was; };
                    AIC_ns deleteAt "airViewOn";
                };
            };
        };
        private _show = [];
        private _prey = objNull;
        private _preyPower = -1;
        {
            private _cPos = _x getOrDefault ["pos", []];
            if !(_cPos isEqualType [] && { count _cPos >= 2 }) then { continue };
            private _seen = _x getOrDefault ["lastSeen", -1e6];
            if !(_seen isEqualType 0 && { (time - _seen) <= _maxAge }) then { continue };
            // an aircraft has long left the spot its interceptor was sent to
            private _wanted = if (_isCap) then {
                !isNull _capGroup && { (_x getOrDefault ["group", grpNull]) isEqualTo _capGroup }
            } else {
                (_x getOrDefault ["airborne", false]) isNotEqualTo true && { (_cPos distance2D _target) < _around }
            };
            if (!_wanted) then { continue };
            if (!_isCap) then {
                {
                    if (alive _x && { _x isKindOf "LandVehicle" } && { !isEngineOn _x } && { (time - (_x getVariable ["AIC_markedAt", -1e6])) > 10 }) then {
                        _x setVariable ["AIC_markedAt", time];
                        _x setVehicleTIPars [1, 1, 1];
                    };
                } forEach (_x getOrDefault ["known", []]);
            };
            private _new = (_x getOrDefault ["known", []]) select {
                alive _x && { (_veh distance _x) < _range } && { (_group knowsAbout _x) < 1.5 }
            };
            if (_new isEqualTo []) then { continue };
            _show append _new;
            // a known vehicle first, else a known man
            private _power = _x getOrDefault ["power", 0];
            if (_power isEqualType 0 && { _power > _preyPower }) then {
                _preyPower = _power;
                _prey = _new select ((_new findIf { !(_x isKindOf "CAManBase") }) max 0);
            };
        } forEach (_cmd getOrDefault ["knownEnemies", []]);
        if (_show isEqualTo []) then { continue };

        if (_until < 0) then {
            _until = time + _maxAge;
            ["airReveal: %1 is shown %2 target(s) at %3 again, %4 m away", [groupId _group, count _show, mapGridPosition _target, round (_veh distance2D _target)]] call AIC_fnc_log;
        };
        { [_group, "reveal", [_x, 4]] call AIC_fnc_do; } forEach _show;
        {
            if (alive _x && { !isNull objectParent _x }) then { [_x, "doTarget", _prey] call AIC_fnc_do; };
        } forEach (units _group);
    };
}
