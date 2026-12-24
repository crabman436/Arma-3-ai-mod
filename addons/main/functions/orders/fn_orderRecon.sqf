/*
 * Name: AIC_fnc_orderRecon
 * Description:
 *   Sends a group to watch an objective from outside (task "RECON", given
 *   by AIC_fnc_allocateForces before a new attack on an objective nobody has
 *   looked at for a while). The overwatch point lies AIC_RECON_STANDOFF_MIN
 *   to AIC_RECON_STANDOFF_MAX m from the objective (at least radius + 250 /
 *   radius + 550 m for big objectives), on the side the group comes from or
 *   swung up to 90 degrees around it, on high ground at the edge of the
 *   woods with a terrain line of sight to the objective (AIC_fnc_bestPlace,
 *   the terrain scoring every position search uses; vehicles keep out of
 *   the forest). Without a spot that sees the objective, the best cover in
 *   the band is taken, else the middle of the band.
 *   Waypoints: when the straight line from the leader to the point passes
 *   within the objective radius + AIC_RECON_DETOUR, MOVEs on an arc around
 *   the objective first (AWARE, NORMAL; at most 60 degrees apart, so a
 *   driving scout does not take the road through the town); a long way
 *   then goes on with a MOVE to a point 400 m short (AWARE, NORMAL), then a MOVE to the point in STEALTH at a walk, an UNLOAD there
 *   when the group drives its own vehicles (the infantry it carries
 *   dismounts, the vehicles stay), then HOLD in STEALTH. Combat mode GREEN
 *   throughout: the group defends itself but does not open fire.
 *   The passengers, not the crew, get the unit variable "AIC_dismounted" =
 *   their vehicle: AIC_fnc_clearWaypoints puts them back in as cargo on the
 *   next order (a driver who bailed out keeps his driver's seat).
 *   Writes the record keys "reconPos" (the overwatch point) and
 *   "reconArrive" (-1: not there yet; AIC_fnc_monitorOrders sets the time).
 *
 * Parameters:
 *   0: GROUP   - group
 *   1: ARRAY   - objective position
 *   2: NUMBER  - (optional) objective radius, default 300
 *   3: STRING  - (optional) group type, "" = classify now, default ""
 *   4: HASHMAP - (optional) the group record, default none
 *
 * Returns:
 *   BOOL - true if the waypoints were created
 *
 * Example:
 *   [_group, _obj get "pos", _obj get "radius", "MOTOR", _record] call AIC_fnc_orderRecon;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_radius", 300, [0]],
    ["_type", "", [""]],
    ["_record", createHashMap, [createHashMap]]
];

if (isNull _group || {count _pos < 2}) exitWith {false};
private _leader = [_group, false] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};
if (_type isEqualTo "") then {_type = [_group] call AIC_fnc_classifyGroup};
if (_type in ["STATIC", "ARTY", "NAVAL"]) exitWith {false};

private _target = [_pos select 0, _pos select 1, 0];
private _dMin = AIC_RECON_STANDOFF_MIN max (_radius + 250);
private _dMax = AIC_RECON_STANDOFF_MAX max (_radius + 550);
private _dMid = (_dMin + _dMax) / 2;
private _band = (_dMax - _dMin) / 2;
private _dir = _target getDir _leader;

// does the group drive vehicles of its own (MOTOR: the infantry rides along)?
private _vehicles = [];
{
    private _veh = [_x] call AIC_fnc_vehicleOf;
    if (alive _x && {!isNull _veh} && {_veh isKindOf "LandVehicle"} && {(group ([_veh] call AIC_fnc_driverOf)) isEqualTo _group}) then {
        _vehicles pushBackUnique _veh;
    };
} forEach (units _group);
private _mounted = _vehicles isNotEqualTo [];
private _carries = _mounted && {((units _group) findIf {alive _x && {((assignedVehicleRole _x) param [0, ""]) == "cargo"}}) >= 0};
// high ground at the edge of the woods; vehicles cannot get into the forest
private _expression = ["2*hills + forest + trees - 2*houses - 10*sea", "2*hills + trees - forest - 2*houses - 10*sea"] select _mounted;

// a spot in the band that sees the objective, on the near side first
private _spot = [];
private _cover = [];
private _dryFallback = [];
{
    private _c = _target getPos [_dMid, _dir + _x];
    if (surfaceIsWater _c) then {continue};
    if (_dryFallback isEqualTo []) then {_dryFallback = [_c select 0, _c select 1, 0]};
    private _p = [_c, _band, _expression, 0, _target] call AIC_fnc_bestPlace;
    if (_p isNotEqualTo [] && {(_p distance2D _target) >= (_dMin - 50)} && {(_p distance2D _target) <= (_dMax + 50)}) exitWith {_spot = _p};
    if (_cover isEqualTo []) then {
        _cover = [_c, _band, _expression] call AIC_fnc_bestPlace;
    };
} forEach [0, 30, -30, 60, -60, 90, -90];
if (_spot isEqualTo []) then {_spot = _cover};
if (_spot isEqualTo []) then {_spot = _dryFallback};
if (_spot isEqualTo []) then {
    private _c = _target getPos [_dMid, _dir];
    _spot = [_c select 0, _c select 1, 0];
    // all water around (a coast): watch from where the group stands
    if (surfaceIsWater _spot) then {_spot = getPosATL _leader};
};

[_group] call AIC_fnc_clearWaypoints;
[_group, "allowFleeing", 0] call AIC_fnc_do;
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setCombatMode", "GREEN"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;

private _fnc_wp = {
    params ["_p", "_wpType", "_beh", "_speed", "_done"];
    private _wp = _group addWaypoint [_p, 0];
    _wp setWaypointType _wpType;
    _wp setWaypointBehaviour _beh;
    _wp setWaypointCombatMode "GREEN";
    _wp setWaypointSpeed _speed;
    _wp setWaypointFormation (["STAG COLUMN", "WEDGE"] select _mounted);
    _wp setWaypointCompletionRadius _done;
    _wp
};

// the way there keeps clear of the objective: when the straight line from
// the leader to the spot passes within its radius + AIC_RECON_DETOUR (a spot
// swung round to the side, a road through the town), waypoints on an arc
// around the objective, far enough out that the legs between them stay clear
private _detour = [];
private _clear = _radius + AIC_RECON_DETOUR;
private _lPos = getPosATL _leader;
if ((_lPos distance2D _target) > _clear) then {
    _lPos params ["_ax", "_ay"];
    private _dx = (_spot select 0) - _ax;
    private _dy = (_spot select 1) - _ay;
    private _len2 = (_dx * _dx + _dy * _dy) max 1;
    // the point of the line nearest the objective
    private _t = (((((_target select 0) - _ax) * _dx + ((_target select 1) - _ay) * _dy) / _len2) max 0) min 1;
    if (([_ax + _t * _dx, _ay + _t * _dy, 0] distance2D _target) < _clear) then {
        private _from = _target getDir _lPos;
        private _shortDiff = ((_target getDir _spot) - _from + 540) % 360 - 180;
        private _longDiff = if (_shortDiff >= 0) then {_shortDiff - 360} else {_shortDiff + 360};
        private _r = _clear / (cos 30);
        private _fnc_arc = {
            params ["_d"];
            private _n = (ceil ((abs _d) / 60)) max 1;
            private _pts = [];
            private _allDry = true;
            for "_i" from 1 to _n do {
                private _p = _target getPos [_r, _from + _d * _i / _n];
                if (surfaceIsWater _p) then {
                    _allDry = false;
                } else {
                    _pts pushBack [_p select 0, _p select 1, 0];
                };
            };
            [_allDry, _pts, _n]
        };
        ([_shortDiff] call _fnc_arc) params ["_shortAllDry", "_shortPts", "_shortN"];
        if (_shortAllDry) then {
            _detour = _shortPts;
        } else {
            ([_longDiff] call _fnc_arc) params ["_longAllDry", "_longPts", "_longN"];
            if (_longAllDry) then {
                _detour = _longPts;
            } else {
                private _shortFrac = if (_shortN > 0) then {(count _shortPts) / _shortN} else {0};
                private _longFrac = if (_longN > 0) then {(count _longPts) / _longN} else {0};
                _detour = if (_longFrac > _shortFrac) then {_longPts} else {_shortPts};
            };
        };
    };
};
private _wps = _detour apply {[_x, "MOVE", "AWARE", "NORMAL", 60] call _fnc_wp};

// the last stretch is crept up on, the way there is not
private _from = if (_detour isEqualTo []) then {_lPos} else {_detour select -1};
if ((_from distance2D _spot) > 800) then {
    private _short = _spot getPos [400, _spot getDir _from];
    if (!surfaceIsWater _short) then {
        _wps pushBack ([[_short select 0, _short select 1, 0], "MOVE", "AWARE", "NORMAL", 60] call _fnc_wp);
    };
};
private _firstFinalWp = [];
if (_carries) then {
    // passengers on firing-from-vehicle seats sit in a turret, not in cargo
    private _ffv = [];
    {
        private _v = _x;
        { if !([_v, _x] call AIC_fnc_crewSeat) then {_ffv pushBack (_x select 0)} } forEach (fullCrew [_v, "turret", false]);
    } forEach _vehicles;
    {
        private _rv = objectParent _x;
        if (isNull _rv && {((assignedVehicleRole _x) param [0, ""]) == "cargo"}) then {
            _rv = assignedVehicle _x;
        };
        if (alive _x && {!isNull _rv} && {alive _rv} && {!(_rv isKindOf "StaticWeapon")} && {!isPlayer _x}
            && {if (isNull objectParent _x) then {_rv in _vehicles} else {(_rv getCargoIndex _x) >= 0 || {_x in _ffv}}}) then {
            _x setVariable ["AIC_dismounted", _rv];
        };
    } forEach (units _group);
    private _rawHide = _spot getPos [150, _target getDir _spot];
    private _hideSpot = [_rawHide, 80, "2*trees + forest - 2*houses - 10*sea", 5, [], _target] call AIC_fnc_bestPlace;
    if (_hideSpot isEqualTo []) then {
        _hideSpot = if (!surfaceIsWater _rawHide) then {[_rawHide select 0, _rawHide select 1, 0]} else {_spot};
    };
    _firstFinalWp = [_hideSpot, "MOVE", "STEALTH", "LIMITED", 30] call _fnc_wp;
    [_hideSpot, "UNLOAD", "STEALTH", "LIMITED", 30] call _fnc_wp;
    [_spot, "MOVE", "STEALTH", "LIMITED", 30] call _fnc_wp;
} else {
    _firstFinalWp = [_spot, "MOVE", "STEALTH", "LIMITED", 30] call _fnc_wp;
};
[_spot, "HOLD", "STEALTH", "LIMITED", 30] call _fnc_wp;
[_group, "setCurrentWaypoint", ([_firstFinalWp, _wps select 0] select (_wps isNotEqualTo []))] call AIC_fnc_do;

if (count _record > 0) then {
    _record set ["reconPos", _spot];
    _record set ["reconArrive", -1];
};

if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
    ["orderRecon: group %1 (%2) watches %3 from %4, %5 m out", [
        groupId _group, _type, _target apply {round _x}, _spot apply {round _x}, round (_spot distance2D _target)
    ]] call AIC_fnc_log;
};

true
