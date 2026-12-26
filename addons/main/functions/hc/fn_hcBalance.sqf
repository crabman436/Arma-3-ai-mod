/*
    Function: AIC_fnc_hcBalance

    Description:
        Hands commanded ground groups to the connected headless clients, so
        their AI (pathfinding, combat, driving) runs on other CPU cores. The
        commander keeps planning on the server and reaches them through
        AIC_fnc_do; the headless client reports what they see and their
        events back (AIC_fnc_hcLoop).

        A group moves when it is local to the server, of type INF, MOTOR,
        MECH or ARMOR, not "transportOnly", has no ride arranged (record
        "transport" null) and no truck that drives after it (record
        "rideMeet"), waits for no answer of AIC_fnc_safeRoads, its task is none of TRANSPORT, TRANSPORTED,
        SUPPORT, SUPPLY, RTB, RECON, it does not drive in a column
        (AIC_fnc_columnWatch) or wait at mines (AIC_fnc_mineHold), and it
        has no "AIC_noHC" group variable. Air,
        artillery, statics, boats and the logistics roles stay on the server
        (few groups, long scripted sequences). It goes to the headless client
        with the fewest units (all sides counted), at most AIC_HC_MOVES groups
        per call. Groups of a headless client that disconnects return to the
        server on their own (engine) and are handed out again here. A group
        handed over on the march (AIC_fnc_setMarch) is taken off it for the
        change of owner and put back on it when the client has it, as a
        garrison is settled at its posts again (AIC_fnc_hcSettle).

        Setting "useHeadlessClients" (default true) turns it on. Called by
        AIC_fnc_commanderCycle right after AIC_fnc_registerGroups. Server only.

    Parameters:
        0: HASHMAP - commander

    Returns:
        NUMBER - groups handed over by this call

    Example:
        [_cmd] call AIC_fnc_hcBalance;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || { count _cmd == 0 }) exitWith { 0 };
// groups handed over last time that are not settled there yet: back on the
// march, back at their posts (before the exits below: the client may be gone
// again; not one still on its way, after a cycle asked for early)
{
    if (!isNull _x && { _x getVariable ["AIC_resettle", false] }
        && { !local _x || { scriptDone (_x getVariable ["AIC_hcSettle", scriptNull]) } }) then { [_cmd, _x] call AIC_fnc_hcSettle; };
} forEach (_cmd getOrDefault ["groups", []]);
if !(([_cmd, "useHeadlessClients"] call AIC_fnc_getSetting) isEqualTo true) exitWith { 0 };
// the opening plan: nearly every group gets an order in this very frame, and
// what is switched off for the march would be lost with the change of owner.
// They are handed over from the next cycle on, on the march
if ((_cmd getOrDefault ["opening", false]) isEqualTo true) exitWith { 0 };
private _hcs = [] call AIC_fnc_hcOwners;
if (_hcs isEqualTo []) exitWith { 0 };

private _gd = _cmd get "groupData";
if (isNil "_gd" || { !(typeName _gd isEqualTo "HASHMAP") }) exitWith { 0 };
private _queued = [_cmd] call AIC_fnc_queuedGroups;
if !(_queued isEqualType createHashMap) then { _queued = createHashMap; };
// vehicles whose way round the enemy is still being looked for (AIC_fnc_safeRoads)
private _asked = (_cmd getOrDefault ["roadsAsked", []]) apply { _x get "group" };
private _candidates = (_cmd getOrDefault ["groups", []]) select {
    private _rec = _gd get (hashValue _x);
    local _x
    && { !isNil "_rec" }
    && { typeName _rec isEqualTo "HASHMAP" }
    && { count _rec > 0 }
    && { !(_x getVariable ["AIC_noHC", false]) }
    // (on its way to one already)
    && { !(_x getVariable ["AIC_resettle", false]) }
    && { (_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"] }
    && { !((_rec getOrDefault ["transportOnly", false]) isEqualTo true) }
    // a recovery or supply vehicle: AIC_fnc_towCycle works on the server only
    && { private _own = objectParent (leader _x); isNull _own || { ([_own] call AIC_fnc_supplyRoles) isEqualTo [] } }
    && {
        // fallback when called standalone before updateGroups has populated ownVehicles
        if ("ownVehicles" in _rec) then { true } else {
            private _g = _x;
            private _aliveU = (units _g) select { alive _x };
            private _drvVehs = [];
            {
                private _v = objectParent _x;
                if (isNull _v) then { _v = assignedVehicle _x; };
                if (!isNull _v && { alive _v } && { !(_v isKindOf "StaticWeapon") }
                    && { (group (driver _v)) isEqualTo _g || { (group (assignedDriver _v)) isEqualTo _g } }) then {
                    _drvVehs pushBackUnique _v;
                };
            } forEach _aliveU;
            if (_drvVehs isEqualTo []) then { true } else {
                private _realCrewMap = createHashMap;
                {
                    private _dv = _x;
                    private _rc = [];
                    {
                        if (!isNull (_x select 0) && { [_dv, _x] call AIC_fnc_crewSeat }) then { _rc pushBack (_x select 0); };
                    } forEach (fullCrew [_dv, "", false]);
                    _realCrewMap set [hashValue _x, _rc];
                } forEach _drvVehs;
                private _riders = {
                    private _v = objectParent _x;
                    if (isNull _v) then {
                        !((assignedVehicle _x) in _drvVehs)
                    } else {
                        !(_v in _drvVehs) || { !(_x in (_realCrewMap getOrDefault [hashValue _v, []])) }
                    }
                } count _aliveU;
                !(_riders <= AIC_TRANSPORT_MAX_RIDERS && { (_drvVehs findIf { ([_x] call AIC_fnc_vehicleArmament) > 0 }) < 0 })
            }
        }
    }
    && { isNull (_rec getOrDefault ["transport", grpNull]) }
    // a truck drives after it (AIC_fnc_sendAfter): it is to get in any moment. A vehicle that waits for its way round
    // the enemy would be told while it changes its machine
    && { !("rideMeet" in _rec) }
    && { !(_x in _asked) }
    && { !((_rec getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED", "SUPPORT", "SUPPLY", "RESUPPLY", "TOW", "RTB", "RECON", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"]) }
    && {
        private _qe = _queued getOrDefault [hashValue _x, []];
        !(_qe isEqualType [] && { count _qe >= 3 } && { (_qe select 2) in ["TRANSPORT", "TRANSPORTED", "SUPPORT", "SUPPLY", "RTB", "RECON"] })
    }
    && { private _eng = _rec getOrDefault ["lastEngaged", -1e6]; !(_eng isEqualType 0) || { (time - _eng) >= 30 } }
    // cached, or called home to be cached (AIC_fnc_cacheCycle)
    && { (_rec getOrDefault ["cache", []]) isEqualTo [] && { !((_rec getOrDefault ["cacheWanted", false]) isEqualTo true) } }
    // called home (AIC_fnc_callHome)
    && { (_rec getOrDefault ["serverUntil", -1e6]) <= time }
    // men off duty, armour behind a squad, covering fire, vehicles in a column or waiting at mines: their scripts note what
    // they have switched off, and that is lost with the owner (and it counts again once the group is back on the server,
    // whatever was given to the client meanwhile: a car would stand for good)
    && { isNull (_x getVariable ["AIC_life", scriptNull]) }
    && { (_x getVariable ["AIC_follow", []]) isEqualTo [] }
    && { !(_x getVariable ["AIC_suppressWatch", false]) }
    && { ((units _x) findIf {
        private _cv = objectParent _x;
        !isNull _cv && { (_cv getVariable ["AIC_columnHeld", false]) || { !isNil { _cv getVariable "AIC_columnSpeed" } } || { !isNil { _cv getVariable "AIC_mineHeld" } } }
    }) < 0 }
    // Treatment and launcher watches temporarily disable local AI features.
    && { ((units _x) findIf {
        isPlayer _x || { _x getVariable ["AIC_helping", false] }
        || { !isNull (_x getVariable ["AIC_tankPost", objNull]) } || { !isNil { _x getVariable "AIC_tubeHold" } }
    }) < 0 }
};
if (_candidates isEqualTo []) exitWith { 0 };

// units each headless client runs now (all commanders' groupData + hcStats)
private _load = createHashMap;
private _hcFps = createHashMap;
private _teamOwner = createHashMap;
{ _load set [_x, 0]; _hcFps set [_x, 50]; } forEach _hcs;
private _allCmds = if (isNil "AIC_ns") then { createHashMap } else { AIC_ns getOrDefault ["commanders", createHashMap] };
if !(typeName _allCmds isEqualTo "HASHMAP") then { _allCmds = createHashMap; };
private _cmdSide = _cmd getOrDefault ["side", sideUnknown];
private _cmdList = [_cmd];
{
    if (_x isNotEqualTo _cmdSide && { typeName _y isEqualTo "HASHMAP" }) then {
        _cmdList pushBack _y;
    };
} forEach _allCmds;
{
    private _isOwnCmd = _x isEqualTo _cmd;
    private _cgd = _x get "groupData";
    if (!isNil "_cgd" && { typeName _cgd isEqualTo "HASHMAP" }) then {
        {
            private _rec = _y;
            if (typeName _rec isEqualTo "HASHMAP") then {
                private _g = _rec getOrDefault ["group", grpNull];
                if (!isNull _g && { !(local _g) }) then {
                    private _o = groupOwner _g;
                    if (_o in _load) then {
                        _load set [_o, (_load get _o) + ({ alive _x } count units _g)];
                        if (_isOwnCmd) then {
                            private _tid = _rec getOrDefault ["teamId", -1];
                            if (_tid isEqualType 0 && { _tid > 0 } && { !(_tid in _teamOwner) }) then {
                                _teamOwner set [_tid, _o];
                            };
                        };
                    };
                };
            };
        } forEach _cgd;
    };
} forEach _cmdList;
private _stats = if (isNil "AIC_ns") then { nil } else { AIC_ns get "hcStats" };
if (!isNil "_stats" && { typeName _stats isEqualTo "HASHMAP" }) then {
    {
        private _st = _stats get _x;
        if (!isNil "_st" && { _st isEqualType [] } && { count _st >= 4 } && { (time - (_st select 0)) <= AIC_HC_STALE }) then {
            _load set [_x, (_load get _x) max (_st select 3)];
            private _fps = _st select 1;
            if (_fps isEqualType 0 && { _fps > 0 }) then { _hcFps set [_x, _fps]; };
        };
    } forEach _hcs;
};
// weight effective load by reported HC FPS (steer new groups away from overloaded HCs)
{
    private _fps = ((_hcFps getOrDefault [_x, 50]) max 10) min 50;
    _load set [_x, (_load get _x) * (50 / _fps)];
} forEach _hcs;

private _moved = 0;
{
    // BI Wiki setGroupOwner caveats: rapid back-to-back transfers can strip AI
    // loadouts and dismount leaders of stationary vehicles; AIC_HC_MOVES bounds
    // handovers per call while setMarch/garrisonPath clear local state first.
    if (_moved >= AIC_HC_MOVES) then { break };
    private _grp = _x;
    private _rec = _gd get (hashValue _grp);
    private _to = -1;
    private _min = 1e9;
    private _tid = _rec getOrDefault ["teamId", -1];
    if (_tid isEqualType 0 && { _tid > 0 } && { _tid in _teamOwner }) then {
        private _sibOwner = _teamOwner get _tid;
        if (_sibOwner in _hcs && { (_hcFps getOrDefault [_sibOwner, 50]) >= 15 }) then {
            _to = _sibOwner;
            _min = _load get _to;
        };
    };
    if (_to < 0) then {
        { if (_y < _min) then { _min = _y; _to = _x; }; } forEach _load;
    };
    // marks the group as commanded for the headless client's loop, with the
    // record key the server knows it by (its events may arrive after the
    // engine deleted an emptied group)
    _grp setVariable ["AIC_hc", [hashValue _grp, side _grp], true];
    // end any march before changing owner so AIC_marchAutoCombat is restored
    // on the server instead of orphaned locally; cannot run after setGroupOwner
    // once ownership moves. The order stays the same, so nothing else would
    // put the group back on the march: AIC_fnc_hcSettle does
    // ("AIC_marchResume"), or at once if the handover fails
    private _wasMarching = (_grp getVariable ["AIC_marching", false]) isEqualTo true;
    private _heldAt = _grp getVariable ["AIC_marchHeld", -1];
    [_grp, false] call AIC_fnc_setMarch;
    // one that stopped for contact stays stopped: AIC_fnc_monitorOrders lets it march on, with the pace of its
    // order, but not before the new owner has it (what is ordered on the way is lost)
    if (_heldAt >= 0) then { _grp setVariable ["AIC_marchHeld", _heldAt max (time + AIC_HC_ARRIVE - AIC_MARCH_HALT)]; };
    // disabled AI features may not survive the change of owner: held
    // garrison men walk again, AIC_fnc_monitorGarrison holds them anew there
    [_grp, true] call AIC_fnc_garrisonPath;
    // (their automatic combat mode would stay off for good; AIC_fnc_postWatch lets them run again there)
    {[_x, false] call AIC_fnc_postRun} forEach (units _grp);
    // (their lights would be off again once they are back here, also by day)
    [units _grp] call AIC_fnc_lightsBack;
    // replicate AIC_noDynSim once on handover so hcLoop sees it
    if (_grp getVariable ["AIC_noDynSim", false]) then {
        _grp setVariable ["AIC_noDynSim", true, true];
    };
    if (_grp setGroupOwner _to) then {
        private _toFps = ((_hcFps getOrDefault [_to, 50]) max 10) min 50;
        _load set [_to, _min + ({ alive _x } count units _grp) * (50 / _toFps)];
        if (_tid isEqualType 0 && { _tid > 0 } && { !(_tid in _teamOwner) }) then {
            _teamOwner set [_tid, _to];
        };
        _moved = _moved + 1;
        if (_wasMarching) then { _grp setVariable ["AIC_marchResume", true]; };
        // what is given again on the client, as soon as it has the group
        _grp setVariable ["AIC_resettle", true];
        _grp setVariable ["AIC_hcSettle", [_cmd, _grp, _to] spawn AIC_fnc_hcSettle];
    } else {
        _grp setVariable ["AIC_hc", nil, true];
        if (_wasMarching) then { [_grp, true] call AIC_fnc_setMarch; };
    };
} forEach _candidates;

if (_moved > 0 && { !isNil "AIC_ns" } && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["hcBalance: %1 handed %2 groups to headless clients (units per client %3)", [_cmd getOrDefault ["side", sideUnknown], _moved, values _load]] call AIC_fnc_log;
};
_moved
