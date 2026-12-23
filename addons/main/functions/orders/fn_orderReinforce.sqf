/*
 * Name: AIC_fnc_orderReinforce
 * Description:
 *   Orders a group to reinforce a position: clears waypoints, moves in
 *   AWARE behaviour at NORMAL speed for infantry or FULL speed for
 *   vehicles and helicopters (COLUMN and road-snapped staging point short
 *   of the fight for ground vehicles), then SEEK AND DESTROY at the
 *   position in COMBAT / RED (FULL for air, NORMAL for ground / naval).
 *   Planes fly direct. Naval groups only use water positions. Static
 *   weapons and artillery cannot move and are only set to combat mode RED.
 *
 * Parameters:
 *   0: GROUP  - group
 *   1: ARRAY  - position to reinforce
 *   2: STRING - (optional) group type from AIC_fnc_classifyGroup; "" = classify now
 *
 * Returns:
 *   BOOL - true if waypoints were created
 *
 * Example:
 *   [_group, getPosATL leader _friendlyGroup] call AIC_fnc_orderReinforce;
 */

params [
    ["_group", grpNull, [grpNull]],
    ["_pos", [], [[]]],
    ["_type", "", [""]]
];

if (isNull _group || {count _pos < 2}) exitWith {false};
private _leader = [_group] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};

if (_type isEqualTo "") then { _type = [_group] call AIC_fnc_classifyGroup; };
private _target = [_pos select 0, _pos select 1, 0];

if (_type in ["STATIC", "ARTY"]) exitWith {
    [_group, "setBehaviour", "AWARE"] call AIC_fnc_do;
    [_group, "setCombatMode", "RED"] call AIC_fnc_do;
    false
};

private _isGroundVeh = _type in ["MOTOR", "MECH", "ARMOR"];
private _isAir = _type in ["HELI", "PLANE"];

if (_type == "NAVAL" && {!surfaceIsWater _target}) then {
    private _water = [_target, _leader, 1000] call AIC_fnc_waterPos;
    if (_water isNotEqualTo []) then { _target = _water; };
};
if (_type == "NAVAL" && {!surfaceIsWater _target}) exitWith { false };

[_group] call AIC_fnc_clearWaypoints;
[_group, "allowFleeing", 0] call AIC_fnc_do;
[_group, "setCombatMode", "YELLOW"] call AIC_fnc_do;

private _first = [];
private _dist = (getPosATL _leader) distance2D _target;

// Fast move to a staging point short of the fight
private _stageDist = switch (true) do {
    case (_type == "INF"): {150};
    case (_isGroundVeh): {350};
    case (_type == "HELI"): {600};
    default {0};
};
if (_stageDist > 0 && {_dist > _stageDist + 150}) then {
    private _stage = _target getPos [_stageDist, (_target getDir _leader) + (if (_type == "INF") then {(random 60) - 30} else {0})];
    _stage = [_stage select 0, _stage select 1, 0];
    if (_isGroundVeh) then { _stage = [_stage, 200] call AIC_fnc_roadPos; };
    if (!_isAir && {_type != "NAVAL"} && {surfaceIsWater _stage}) then { _stage = _target; };
    private _wpM = _group addWaypoint [_stage, 0];
    _wpM setWaypointType "MOVE";
    _wpM setWaypointBehaviour "AWARE";
    _wpM setWaypointCombatMode "YELLOW";
    _wpM setWaypointSpeed (if (_type == "INF") then {"NORMAL"} else {"FULL"});
    _wpM setWaypointFormation (if (_isGroundVeh) then {"COLUMN"} else {"WEDGE"});
    _wpM setWaypointCompletionRadius (if (_type == "INF") then {25} else {60});
    _first = _wpM;
};

// infantry spreads out around the place it reinforces
if (_type == "INF") then {
    private _p = _target getPos [40 + random 100, random 360];
    if (!surfaceIsWater _p) then { _target = [_p select 0, _p select 1, 0]; };
};
private _wpS = _group addWaypoint [_target, 0];
_wpS setWaypointType "SAD";
// (infantry goes into COMBAT, RED with an enemy near: AIC_fnc_attackPace)
private _steady = _type == "INF" && {([[side _group] call AIC_fnc_getCommander, "steadyAssaults"] call AIC_fnc_getSetting) isEqualTo true};
_wpS setWaypointBehaviour (["COMBAT", "AWARE"] select _steady);
_wpS setWaypointCombatMode (["RED", "YELLOW"] select _steady);
_wpS setWaypointSpeed (if (_isAir) then {"FULL"} else {"NORMAL"});
_wpS setWaypointFormation (if (_type == "INF") then {"LINE"} else {"WEDGE"});
_wpS setWaypointCompletionRadius 75;

if (_first isEqualTo []) then { _first = _wpS; };
[_group, "setCurrentWaypoint", _first] call AIC_fnc_do;
true
