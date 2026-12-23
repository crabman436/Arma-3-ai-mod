/*
    Function: AIC_fnc_tasksAir

    Description:
        Tasks an air group (helicopters or planes) with close air support
        on a position (server only):
          0. wakes the group (AIC_fnc_setGroupSim false) - a landed
             helicopter may be parked by the dynamic-simulation system,
          1. raises the crew's skill to setting "casSkill" where it is lower
             (once per unit, unit variable "AIC_skilled"; -1 leaves it),
          2. clears the group's waypoints (AIC_fnc_clearWaypoints),
          3. reveals each nearby contact's "known" objects (within 400 m
             of the target, AIC_fnc_gatherIntel) to the air group with full
             knowledge, and has the crew target a known vehicle (else man)
             from the highest-"power" such contact (doTarget). What the
             engine forgets again because it is beyond the view distance is
             shown to the crew on the way in (AIC_fnc_airReveal),
          4. an attack run (mode "CAS", default):
             - planes fly at 450 m, sample 3 IP bearings (direct, +-40 deg)
               away from known AA contacts, run in from AIC_CAS_IP_PLANE,
               SAD over the target, break 105 deg toward the safer flank,
               and route back to loiter via AIC_fnc_flightPath,
             - helicopters fly at 60 m to a standoff battle position
               AIC_CAS_IP_HELI short of the target (also AA-avoiding across 3 bearings),
               engage from standoff SAD, break laterally 100 deg toward
               the safer flank, and return to loiter via AIC_fnc_flightPath.
               With setting "gunshipsKeepAway" position and break come from
               AIC_fnc_gunshipPosition (away from the enemy's other places
               and vehicles, not twice running from the same side: group
               variable "AIC_lastRunIn"), and the way there and back leads round the
               places he holds,
           or an air intercept (mode "CAP"): matches target altitude
           (150..800 m, planes 300..800 m: the height also holds for the way
           back and the loiter), reveals nearby airborne contacts, intercepts
           with SAD, and returns to high loiter,
        5. LOITER waypoint near the commander's HQ (AWARE / YELLOW) to
           return to and hold after the sortie.
        The group record gets task "SUPPORT"; the index of the loiter
        waypoint is stored on the group as "AIC_airLoiterWp" so the support
        cycle knows when the aircraft is back and available again. Record
        "capGroup" is the enemy group a "CAP" sortie is after (the airborne
        contact nearest the target position; grpNull for "CAS"), so the
        support cycle still knows it once it has flown on.
        Sets "lastAirTime" ("lastCapTime" for "CAP") on the commander and
        reports to players. Cooldowns and target choice are the caller's
        (AIC_fnc_supportCycle).

    Parameters:
        0: HASHMAP - commander
        1: GROUP   - air group (type HELI or PLANE)
        2: ARRAY   - target position
        3: STRING  - (optional) sortie mode: "CAS" (default) or "CAP"
        4: NUMBER  - (optional) "CAS": the crew is shown the enemies within so many m
                     of the target, default 400

    Returns:
        BOOL - true if the group was tasked

    Example:
        [_cmd, _heliGroup, _threatPos] call AIC_fnc_tasksAir;
        [_cmd, _planeGroup, _airPos, "CAP"] call AIC_fnc_tasksAir;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_mode", "CAS", [""]],
    ["_around", 400, [0]]
];

if (!isServer) exitWith { false };
if (count _cmd == 0 || { isNull _group } || { count _pos < 2 }) exitWith { false };
if (({ alive _x } count units _group) == 0) exitWith { false };

_mode = toUpperANSI _mode;
if (_mode isNotEqualTo "CAP") then { _mode = "CAS"; };

private _side = _cmd getOrDefault ["side", side _group];
private _target = [_pos select 0, _pos select 1, 0];
private _leader = [_group] call AIC_fnc_groupLeader;
private _veh = vehicle _leader;
private _isPlane = _veh isKindOf "Plane";
private _now = time;

private _hq = _cmd getOrDefault ["hq", []];
if !(_hq isEqualType [] && { count _hq >= 2 }) then { _hq = getPosATL _leader; };
_hq = [_hq select 0, _hq select 1, 0];

// a landed helicopter may be parked (dynamic simulation): wake it first
[_cmd, _group, false] call AIC_fnc_setGroupSim;

// ---------------------------------------------------------------- crew skill
private _skill = [_cmd, "casSkill"] call AIC_fnc_getSetting;
if (_skill isEqualType 0 && { _skill >= 0 }) then {
    _skill = _skill min 1;
    {
        private _unit = _x;
        if (alive _unit && { !isPlayer _unit } && { !(_unit getVariable ["AIC_skilled", false]) }) then {
            _unit setVariable ["AIC_skilled", true];
            {
                [_unit, "setSkill", [_x, (_skill max (_unit skill _x))]] call AIC_fnc_do;
            } forEach ["aimingAccuracy", "aimingShake", "aimingSpeed", "spotDistance", "spotTime", "courage", "reloadSpeed", "commanding", "general"];
        };
    } forEach (units _group);
};

private _vehList = [];
{
    if (alive _x) then {
        private _v = objectParent _x;
        if (!isNull _v && { alive _v } && { _v isKindOf "Air" }) then {
            _vehList pushBackUnique _v;
        };
    };
} forEach (units _group);
if (_vehList isEqualTo [] && { !isNull _veh } && { alive _veh } && { _veh isKindOf "Air" }) then { _vehList pushBack _veh; };

// a helicopter or VTOL back from a job still has its order to land: drop it,
// or the pilot lands at the target instead of attacking it; landed with the
// engine off: the crew does not start it for the sortie by itself
{
    if ((_x isKindOf "Helicopter") || { getNumber (configOf _x >> "VTOL") > 0 }) then { [_x, "land", "NONE"] call AIC_fnc_do; };
    if (!isEngineOn _x) then { [_x, "engineOn", true] call AIC_fnc_do; };
} forEach _vehList;

// ---------------------------------------------------------------- waypoints
[_group] call AIC_fnc_clearWaypoints;
[_group, "setCombatMode", "RED"] call AIC_fnc_do;

// hand the crew what the ground forces know around the target (the contact's
// "known" objects, AIC_fnc_gatherIntel: never members nobody saw), and
// point it at the most valuable of them
private _prey = objNull;
private _preyPower = -1;
private _aaContacts = [_cmd] call AIC_fnc_airDefences;
private _capAlt = [200, 400] select _isPlane;
private _revealRange = [_around, 800] select (_mode isEqualTo "CAP");
private _capGroup = grpNull;
private _capGroupDist = 1e9;
{
    private _cPos = _x getOrDefault ["pos", []];
    if !(_cPos isEqualType [] && { count _cPos >= 2 }) then { continue };
    private _seen = _x getOrDefault ["lastSeen", -1e6];
    if ((_cPos distance2D _target) < _revealRange) then {
        private _maxAge = [120, 45] select (_mode isEqualTo "CAP");
        if !(_seen isEqualType 0 && { (_now - _seen) <= _maxAge }) then { continue };
        private _airContact = (_x getOrDefault ["airborne", false]) isEqualTo true;
        if (_mode isEqualTo "CAP" && { !_airContact }) then { continue };
        if (_mode isEqualTo "CAS" && { _airContact }) then { continue };
        if (_mode isEqualTo "CAP" && { (_cPos distance2D _target) < _capGroupDist }) then {
            _capGroupDist = _cPos distance2D _target;
            _capGroup = _x getOrDefault ["group", grpNull];
        };
        private _known = (_x getOrDefault ["known", []]) select { alive _x };
        { [_group, "reveal", [_x, 4]] call AIC_fnc_do; } forEach _known;
        // a known vehicle first, else a known man
        private _pick = _known param [(_known findIf { !(_x isKindOf "CAManBase") }) max 0, objNull];
        private _power = _x getOrDefault ["power", 0];
        if (!isNull _pick && { _power isEqualType 0 } && { _power > _preyPower }) then {
            _preyPower = _power;
            _prey = _pick;
            if (_mode isEqualTo "CAP" && { _pick isKindOf "Air" }) then {
                private _pAsl = getPosASL _pick;
                private _h = if (surfaceIsWater _pAsl) then { _pAsl select 2 } else { (getPosATL _pick) select 2 };
                // (nothing raises a plane again before its next sortie)
                _capAlt = ((round _h) max ([150, 300] select _isPlane)) min 800;
            };
        };
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (alive _prey) then {
    {
        { if (alive _x) then { [_x, "doTarget", _prey] call AIC_fnc_do; }; } forEach (crew _x);
    } forEach _vehList;
};

private _flyHeight = if (_mode isEqualTo "CAP") then { _capAlt } else { [60, 450] select _isPlane };
{ [_x, "flyInHeight", _flyHeight] call AIC_fnc_do; } forEach _vehList;

private _fnc_wp = {
    params ["_p", "_wpType", "_beh", "_mode", "_speed", "_done"];
    private _wp = _group addWaypoint [_p, 0];
    _wp setWaypointType _wpType;
    _wp setWaypointBehaviour _beh;
    _wp setWaypointCombatMode _mode;
    _wp setWaypointSpeed _speed;
    _wp setWaypointCompletionRadius _done;
    _wp
};

// danger score along a candidate point / midpoint from known AA sites
private _fnc_aaScore = {
    params ["_p"];
    private _s = 0;
    {
        _x params ["_ap", "_lvl"];
        private _rad = [1100, 2200] select (_lvl >= 2);
        if ((_p distance2D _ap) < _rad) then { _s = _s + _lvl; };
    } forEach _aaContacts;
    _s
};

// loiter point offset from HQ toward the target so aircraft stay useful
private _loiterRadius = [500, 1200] select _isPlane;
private _dirToTarget = _hq getDir _target;
private _loiterPos = _hq getPos [(_loiterRadius * 0.5) min ((_hq distance2D _target) * 0.3), _dirToTarget];
_loiterPos set [2, 0];

private _vPos = getPosATL _veh;
private _runIn = _target getDir _vPos;
private _first = [];
private _attackWp = -1;
if (_mode isEqualTo "CAP") then {
    if ((_vPos distance2D _target) > 1000) then {
        private _via = [_cmd, [_vPos select 0, _vPos select 1, 0], _target, _isPlane] call AIC_fnc_flightPath;
        if (_via isNotEqualTo []) then {
            _first = [_via, "MOVE", "AWARE", "YELLOW", "FULL", 350] call _fnc_wp;
        };
    };
    private _wpCap = [_target, "SAD", "COMBAT", "RED", "FULL", 800] call _fnc_wp;
    if (_first isEqualTo []) then { _first = _wpCap; };
    _attackWp = _wpCap select 1;
} else {
    private _ipDist = [AIC_CAS_IP_HELI, AIC_CAS_IP_PLANE] select _isPlane;
    // pick the safest IP / battle-position bearing across direct and +-40 deg
    private _bestRunIn = _runIn;
    private _bestScore = 1e9;
    {
        private _b = _runIn + _x;
        private _cand = _target getPos [_ipDist, _b];
        private _mid = _target getPos [_ipDist * 0.5, _b];
        private _sc = ([_cand] call _fnc_aaScore) + ([_mid] call _fnc_aaScore);
        if (_sc < _bestScore) then {
            _bestScore = _sc;
            _bestRunIn = _b;
        };
    } forEach [0, 40, -40];
    _runIn = _bestRunIn;
    private _keepAway = !_isPlane && { ([_cmd, "gunshipsKeepAway"] call AIC_fnc_getSetting) isEqualTo true };
    private _away = [];
    if (_keepAway) then {
        (_group getVariable ["AIC_lastRunIn", [[0, 0, 0], -1, -1e6]]) params ["_lastAt", "_lastDir", "_lastTime"];
        private _last = if ((_lastAt distance2D _target) < 600 && { (_now - _lastTime) < 900 }) then { _lastDir } else { -1 };
        ([_cmd, _target, _vPos, _last] call AIC_fnc_gunshipPosition) params ["_bearing", "", "_out"];
        _runIn = _bearing;
        _away = _out;
        _group setVariable ["AIC_lastRunIn", [_target, _bearing, _now]];
    };
    private _ip = _target getPos [_ipDist, _runIn];
    _ip = [_ip select 0, _ip select 1, 0];
    if ((_vPos distance2D _ip) > 500) then {
        private _via = [_cmd, [_vPos select 0, _vPos select 1, 0], _ip, _isPlane, _keepAway] call AIC_fnc_flightPath;
        if (_via isNotEqualTo []) then {
            _first = [_via, "MOVE", "AWARE", "YELLOW", "FULL", 300] call _fnc_wp;
        };
        private _wpIp = [_ip, "MOVE", "AWARE", "RED", "FULL", 250] call _fnc_wp;
        if (_first isEqualTo []) then { _first = _wpIp; };
    };

    if (_isPlane) then {
        private _wpStrike = [_target, "SAD", "COMBAT", "RED", "FULL", 600] call _fnc_wp;
        if (_first isEqualTo []) then { _first = _wpStrike; };
        _attackWp = _wpStrike select 1;
    } else {
        // gunships fight from the standoff battle position instead of overflying
        private _wpBp = [_ip, "SAD", "COMBAT", "RED", "FULL", 350] call _fnc_wp;
        if (_first isEqualTo []) then { _first = _wpBp; };
        _attackWp = _wpBp select 1;
    };

    // flank break toward the safer side, then detour back to loiter
    private _breakAngle = [100, 105] select _isPlane;
    private _egressL = _target getPos [_ipDist, _runIn - _breakAngle];
    private _egressR = _target getPos [_ipDist, _runIn + _breakAngle];
    private _egress = if (([_egressL] call _fnc_aaScore) <= ([_egressR] call _fnc_aaScore)) then { _egressL } else { _egressR };
    if (_keepAway) then { _egress = _away; };
    _egress = [_egress select 0, _egress select 1, 0];
    [_egress, "MOVE", "AWARE", "YELLOW", "FULL", 300] call _fnc_wp;

    private _retVia = [_cmd, _egress, _loiterPos, _isPlane, _keepAway] call AIC_fnc_flightPath;
    if (_retVia isNotEqualTo []) then {
        [_retVia, "MOVE", "AWARE", "YELLOW", "NORMAL", 300] call _fnc_wp;
    };
};

private _wpLoiter = _group addWaypoint [_loiterPos, 0];
_wpLoiter setWaypointType "LOITER";
_wpLoiter setWaypointLoiterType "CIRCLE_L";
_wpLoiter setWaypointLoiterRadius _loiterRadius;
_wpLoiter setWaypointBehaviour "AWARE";
_wpLoiter setWaypointCombatMode "YELLOW";
_wpLoiter setWaypointSpeed "NORMAL";
_wpLoiter setWaypointCompletionRadius 100;

[_group, "setCurrentWaypoint", _first] call AIC_fnc_do;
_group setVariable ["AIC_airLoiterWp", _wpLoiter select 1];

// ---------------------------------------------------------------- bookkeeping
_cmd set [["lastAirTime", "lastCapTime"] select (_mode isEqualTo "CAP"), time];

private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _record = _groupData getOrDefault [hashValue _group, createHashMap];
if (count _record > 0) then {
    _record set ["task", "SUPPORT"];
    _record set ["taskPos", _target];
    _record set ["taskTime", time];
    _record set ["objective", ""];
    _record set ["capGroup", _capGroup];
    // keep orders' stuck-detection keys in sync with every task change,
    // otherwise monitorOrders sees a stale lastMoveTime and re-issues
    _record set ["lastPos", getPosATL _leader];
    _record set ["lastMoveTime", time];
    [_cmd, _group, _target, _mode, _attackWp, _around] call AIC_fnc_airReveal;
};

["tasksAir (%1): %2 (%3) tasked with %7 at %4, run-in from %5 degrees%6", [
    _side, groupId _group, typeOf _veh, mapGridPosition _target, round _runIn,
    if (isNull _prey) then { "" } else { format [", target %1", typeOf _prey] },
    _mode
]] call AIC_fnc_log;

if (([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true) then {
    private _name = getText (configOf _veh >> "displayName");
    if (_name isEqualTo "") then { _name = "Air support"; };
    private _mission = ["close air support", "air intercept"] select (_mode isEqualTo "CAP");
    [_side, format ["%1 (%2) inbound for %3 on grid %4.", groupId _group, _name, _mission, mapGridPosition _target]] call AIC_fnc_sideMessage;
};

true
