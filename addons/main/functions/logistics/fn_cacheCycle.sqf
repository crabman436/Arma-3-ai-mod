/*
    Function: AIC_fnc_cacheCycle

    Description:
        Unit caching, commander cycle step after AIC_fnc_dynSimCycle. With
        setting "cacheDistance" > 0 (m, default 2500):

        Cache (AIC_fnc_cacheGroup) a group that
          - is parked (AIC_fnc_dynSimCycle), INF, all men on foot, no player,
            at least 2 alive, no group variable "AIC_noCache" / "AIC_noDynSim";
          - has no man but its leader with a variable name (Eden): he would be
            another man afterwards, and a mission that asks "alive officer1"
            would take him for dead;
          - is IDLE, or on DEFEND with its garrison in place ("garrisonDone");
          - has not been engaged for AIC_CACHE_CALM s;
          - has no scout drone in the air (AIC_fnc_droneCycle);
          - has no player, no hostile unit and no known enemy (contacts,
            threat clusters) within "cacheDistance" of its leader;
          - has been such a candidate for AIC_CACHE_AFTER s (record
            "cacheSeen").
        A candidate on a headless client is first taken back to the server
        (setGroupOwner 2, record "cacheWanted": AIC_fnc_hcBalance leaves it
        alone; march/held pathfinding released and capped at AIC_HC_MOVES per
        cycle), caching runs there.

        Bring back (AIC_fnc_uncacheGroup) a cached group as soon as a player,
        a hostile unit or a known enemy is within AIC_CACHE_BACK x
        "cacheDistance"; anything that wakes the group brings it back first
        (AIC_fnc_setGroupSim). Between the cycles a watcher (commander key
        "cacheWatch", every AIC_CACHE_WATCH s) checks players and hostile
        aircraft, which cover a cycle's distance in seconds.

        Commander keys "cachedRecs" (HashMap of cached group records) and
        "cacheStats" = [groups cached, men stored]. Server only.

    Parameters:
        0: HASHMAP - commander

    Returns:
        ARRAY - [groups cached now, groups brought back now]

    Example:
        [_cmd] call AIC_fnc_cacheCycle;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { count _cmd == 0 }) exitWith { [0, 0] };
private _dist = [_cmd, "cacheDistance"] call AIC_fnc_getSetting;
private _gd = _cmd getOrDefault ["groupData", createHashMap];
private _records = (values _gd) select { _x isEqualType createHashMap && { !isNull (_x getOrDefault ["group", grpNull]) } };

private _cachedRecs = _cmd get "cachedRecs";
if (isNil "_cachedRecs" || { !(_cachedRecs isEqualType createHashMap) }) then {
    _cachedRecs = createHashMap;
    _cmd set ["cachedRecs", _cachedRecs];
};

// caching off: bring every cached group back and release HC holds
if (_dist <= 0) exitWith {
    private _back = 0;
    private _left = 0;
    private _leftMen = 0;
    {
        _x deleteAt "cacheSeen";
        _x set ["cacheWanted", false];
        private _c = _x getOrDefault ["cache", []];
        if (_c isNotEqualTo []) then {
            private _g = _x get "group";
            if (!local _g) then { _g setGroupOwner 2; };
            if (([_cmd, _g] call AIC_fnc_uncacheGroup) > 0) then { _back = _back + 1; };
            private _rem = _x getOrDefault ["cache", []];
            if (_rem isNotEqualTo []) then {
                _left = _left + 1;
                _leftMen = _leftMen + count _rem;
            };
        };
    } forEach _records;
    {
        private _rec = _cachedRecs getOrDefault [_x, createHashMap];
        if (!(_x in _gd) || { isNull (_rec getOrDefault ["group", grpNull]) } || { (_rec getOrDefault ["cache", []]) isEqualTo [] }) then {
            _cachedRecs deleteAt _x;
        };
    } forEach (keys _cachedRecs);
    _cmd set ["cacheStats", [_left, _leftMen]];
    [0, _back]
};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _backDist = _dist * AIC_CACHE_BACK;

// what nobody may come near: players, hostile units, known enemies, in
// cells one cacheDistance wide (a leader tests the 3 x 3 around him)
private _cells = createHashMap;
private _fnc_add = {
    params ["_p"];
    private _k = [floor ((_p select 0) / _dist), floor ((_p select 1) / _dist)];
    private _c = _cells getOrDefault [_k, []];
    if (_c isEqualTo []) then { _cells set [_k, _c]; };
    _c pushBack _p;
};
if (allPlayers isNotEqualTo []) then {
    { [getPosATL _x] call _fnc_add; } forEach (((allPlayers - entities "HeadlessClient_F") + (call AIC_fnc_zeusMen)) select { alive _x });
};
{
    if (_x in [west, east, independent, civilian] && { _x isNotEqualTo _side } && { (_side getFriend _x) < AIC_HOSTILE_FRIEND }) then {
        { { [_x] call _fnc_add; } forEach _x; } forEach _y;
    };
} forEach ([_cmd] call AIC_fnc_unitPicture);
{
    private _p = _x getOrDefault ["pos", []];
    if (_p isEqualType [] && { count _p >= 2 }) then { [_p] call _fnc_add; };
} forEach ((_cmd getOrDefault ["knownEnemies", []]) + (_cmd getOrDefault ["threats", []]));
private _fnc_near = {
    params ["_p", "_r"];
    private _cx = floor ((_p select 0) / _dist);
    private _cy = floor ((_p select 1) / _dist);
    private _found = false;
    for "_i" from -1 to 1 do {
        for "_j" from -1 to 1 do {
            if (((_cells getOrDefault [[_cx + _i, _cy + _j], []]) findIf { (_x distance2D _p) < _r }) > -1) exitWith { _found = true; };
        };
        if (_found) exitWith {};
    };
    _found
};

private _cached = 0;
private _back = 0;
private _men = 0;
private _pulls = 0;
// (the men sent into the running operation are counted one by one, AIC_fnc_operationCycle: stored ones would pass for dead)
private _opN = (_cmd getOrDefault ["operation", createHashMap]) getOrDefault ["n", -2];
private _flying = (values (_cmd getOrDefault ["drones", createHashMap])) apply { _x getOrDefault ["squad", grpNull] };
{
    private _rec = _x;
    private _grp = _rec get "group";
    private _key = hashValue _grp;
    private _leader = leader _grp;
    // (a cached group whose leader is gone: its men come back at once)
    if (!alive _leader) then {
        _rec deleteAt "cacheSeen";
        _rec set ["cacheWanted", false];
        private _deadCache = _rec getOrDefault ["cache", []];
        if (_deadCache isNotEqualTo []) then {
            if (!local _grp) then { _grp setGroupOwner 2; };
            if (([_cmd, _grp] call AIC_fnc_uncacheGroup) > 0) then { _back = _back + 1; };
            private _rem = _rec getOrDefault ["cache", []];
            if (_rem isNotEqualTo []) then {
                _cached = _cached + 1;
                _men = _men + count _rem;
                _cachedRecs set [_key, _rec];
            } else {
                _cachedRecs deleteAt _key;
            };
        } else {
            _cachedRecs deleteAt _key;
        };
        continue
    };
    private _lpos = getPosATL _leader;

    // ------------------------------------------------ cached: back when anything comes near
    private _cache = _rec getOrDefault ["cache", []];
    if (_cache isNotEqualTo []) then {
        if ([_lpos, _backDist] call _fnc_near) then {
            if (!local _grp) then { _grp setGroupOwner 2; };
            if (([_cmd, _grp] call AIC_fnc_uncacheGroup) > 0) then { _back = _back + 1; };
            private _rem = _rec getOrDefault ["cache", []];
            if (_rem isNotEqualTo []) then {
                _cached = _cached + 1;
                _men = _men + count _rem;
                _cachedRecs set [_key, _rec];
            } else {
                _cachedRecs deleteAt _key;
            };
        } else {
            _cached = _cached + 1;
            _men = _men + count _cache;
            _cachedRecs set [_key, _rec];
        };
        continue;
    };

    // ------------------------------------------------ a candidate?
    private _task = _rec getOrDefault ["task", ""];
    private _alive = (units _grp) select { alive _x };
    private _ok = (_rec getOrDefault ["parked", false]) isEqualTo true
        && { dynamicSimulationEnabled _grp }
        && { (_rec getOrDefault ["type", ""]) isEqualTo "INF" }
        && { count _alive >= 2 }
        && { !(_grp getVariable ["AIC_noCache", false]) && { !(_grp getVariable ["AIC_noDynSim", false]) } }
        && { _task isEqualTo "IDLE" || { _task isEqualTo "DEFEND" && { (_rec getOrDefault ["garrisonDone", false]) isEqualTo true } } }
        // (nor one with a man who looks after a wounded one: AIC_fnc_treatMan)
        && { (_alive findIf { _x getVariable ["AIC_helping", false] }) < 0 }
        // (men off duty have left their posts for a while: AIC_fnc_garrisonLife)
        && { isNull (_grp getVariable ["AIC_life", scriptNull]) }
        && { (time - (_rec getOrDefault ["lastEngaged", -1e6])) > AIC_CACHE_CALM }
        // (its ride home is chosen for the men who are there: AIC_fnc_recoverCycle)
        && { count (_rec getOrDefault ["recover", createHashMap]) == 0 }
        // (so is the one to an attack: AIC_fnc_waitForRide)
        && { (time - ((_rec getOrDefault ["rideWait", []]) param [1, -1e6])) > (3 * AIC_WAVE_RETRY + 30) }
        && { !(_grp in _flying) }
        // (a mission may ask for him by his name)
        && { (_alive findIf { _x isNotEqualTo _leader && { (vehicleVarName _x) isNotEqualTo "" } }) < 0 }
        && { (_alive findIf { isPlayer _x || { !isNull objectParent _x } || { (_x getVariable ["AIC_operation", -1]) == _opN } }) < 0 }
        && { !([_lpos, _dist] call _fnc_near) };
    if (!_ok) then {
        _rec deleteAt "cacheSeen";
        // no longer wanted on the server: a headless client may have it again
        _rec set ["cacheWanted", false];
        continue;
    };
    _rec set ["cacheWanted", true];
    // on a headless client: home to the server first (hcBalance leaves it);
    // release march/path holds and cap pull-backs at AIC_HC_MOVES per cycle
    // to avoid rapid setGroupOwner bursts (BI Wiki loadout-loss caveat)
    if (!local _grp) then {
        if (_pulls < AIC_HC_MOVES) then {
            if (_grp getVariable ["AIC_marching", false]) then { [_grp, false] call AIC_fnc_setMarch; };
            [_grp, true] call AIC_fnc_garrisonPath;
            if (_grp setGroupOwner 2) then {
                _grp setVariable ["AIC_hc", nil, true];
                _pulls = _pulls + 1;
            };
        };
        continue;
    };
    if !("cacheSeen" in _rec) then { _rec set ["cacheSeen", time]; continue };
    private _seen = _rec get "cacheSeen";
    if ((time - _seen) < AIC_CACHE_AFTER) then { continue };
    private _n = [_cmd, _grp] call AIC_fnc_cacheGroup;
    if (_n > 0) then {
        _rec deleteAt "cacheSeen";
        _rec set ["cacheWanted", false];
        _cached = _cached + 1;
        _men = _men + _n;
        _cachedRecs set [_key, _rec];
    };
} forEach _records;
{
    private _rec = _cachedRecs getOrDefault [_x, createHashMap];
    if (!(_x in _gd) || { isNull (_rec getOrDefault ["group", grpNull]) } || { (_rec getOrDefault ["cache", []]) isEqualTo [] }) then {
        _cachedRecs deleteAt _x;
    };
} forEach (keys _cachedRecs);
_cmd set ["cacheStats", [_cached, _men]];

// between the cycles: players and hostile aircraft move fast
if (_cached > 0 && { scriptDone (_cmd getOrDefault ["cacheWatch", scriptNull]) }) then {
    _cmd set ["cacheWatch", [_cmd] spawn {
        params ["_cmd"];
        while { (_cmd getOrDefault ["enabled", false]) isEqualTo true } do {
            sleep AIC_CACHE_WATCH;
            private _cachedRecs = _cmd getOrDefault ["cachedRecs", createHashMap];
            if (!(_cachedRecs isEqualType createHashMap) || { count _cachedRecs == 0 }) exitWith {};
            private _dist = ([_cmd, "cacheDistance"] call AIC_fnc_getSetting) * AIC_CACHE_BACK;
            if (_dist <= 0) exitWith {};
            private _side = _cmd getOrDefault ["side", sideUnknown];
            private _players = if (allPlayers isEqualTo []) then { [] } else { ((allPlayers - entities "HeadlessClient_F") + (call AIC_fnc_zeusMen)) select { alive _x } };
            private _stillKeys = [];
            {
                private _k = _x;
                private _rec = _cachedRecs getOrDefault [_k, createHashMap];
                if (count _rec == 0 || { (_rec getOrDefault ["cache", []]) isEqualTo [] }) then {
                    _cachedRecs deleteAt _k;
                } else {
                    private _grp = _rec getOrDefault ["group", grpNull];
                    private _l = leader _grp;
                    if (!isNull _l && { _players isNotEqualTo [] } && { (_players findIf { (_x distance2D _l) < _dist }) > -1 }) then {
                        if (!local _grp) then { _grp setGroupOwner 2; };
                        [_cmd, _grp] call AIC_fnc_uncacheGroup;
                        if ((_rec getOrDefault ["cache", []]) isEqualTo []) then {
                            _cachedRecs deleteAt _k;
                        };
                    } else {
                        _stillKeys pushBack _k;
                    };
                };
            } forEach (keys _cachedRecs);
            if (_stillKeys isNotEqualTo []) then {
                private _air = (entities [["Air"], [], false, true]) select {
                    alive _x && {
                        private _s = side group (effectiveCommander _x);
                        _s in [west, east, independent, civilian] && { _s isNotEqualTo _side } && { (_side getFriend _s) < AIC_HOSTILE_FRIEND }
                    }
                };
                if (_air isNotEqualTo []) then {
                    {
                        private _k = _x;
                        private _rec = _cachedRecs getOrDefault [_k, createHashMap];
                        if (count _rec > 0 && { (_rec getOrDefault ["cache", []]) isNotEqualTo [] }) then {
                            private _grp = _rec getOrDefault ["group", grpNull];
                            private _l = leader _grp;
                            if (!isNull _l && { (_air findIf { (_x distance2D _l) < _dist }) > -1 }) then {
                                if (!local _grp) then { _grp setGroupOwner 2; };
                                [_cmd, _grp] call AIC_fnc_uncacheGroup;
                                if ((_rec getOrDefault ["cache", []]) isEqualTo []) then {
                                    _cachedRecs deleteAt _k;
                                };
                            };
                        };
                    } forEach _stillKeys;
                };
            };
            if (count _cachedRecs == 0) exitWith {};
        };
    }];
};
[_cached, _back]
