/*
 * Name: AIC_fnc_droneWatch
 * Description:
 *   One scout drone from its start to its end (spawned by
 *   AIC_fnc_droneCycle, one script per drone). The man takes it out of his
 *   backpack, which is empty from then on, and it flies to the place by
 *   itself: AIC_DRONE_HEIGHT m up in a circle, above the helicopters. What
 *   its crew sees his squad reports (AIC_fnc_gatherIntel), as long as he is
 *   fit. The drone's group is not under command ("AIC_exclude"): it gets no
 *   orders, no transport job and no parking place, and it is not handed to
 *   a headless client.
 *   His squad comes first. The drone is called back when it boards, falls
 *   back, goes into an ambush or leaves command (AIC_fnc_letGo: excluded, or
 *   led by a player), also when the man is out of the fight, after
 *   AIC_DRONE_TIME s and with a low battery. It lands beside him, or where he
 *   was last on his feet, and he or a man of his squad puts it back
 *   (AIC_fnc_droneEnd, which also clears up after one that was shot down).
 *   Nobody waits for it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - the drone (entry of the commander key "drones")
 *
 * Returns:
 *   Nothing (spawned)
 *
 * Example:
 *   [_cmd, _drone] spawn AIC_fnc_droneWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_drone", createHashMap, [createHashMap]]];

if (!isServer || {count _drone == 0}) exitWith {};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _man = _drone get "man";
private _look = _drone get "look";
private _id = _drone get "id";
private _fnc_fit = {
    alive _man && {(_man getVariable ["AIC_down", -1]) < 0} && {!captive _man} && {isNull objectParent _man}
};

// ------------------------------------------------------------ the start
[_man, "playActionNow", "PutDown"] call AIC_fnc_do;
sleep 4;
// open sky near him: no tree or house beside it, nothing above
private _spot = [];
{
    private _r = _x;
    for "_a" from 0 to 315 step 45 do {
        private _p = _man getPos [_r, _a];
        _p = [_p select 0, _p select 1, 0];
        if (surfaceIsWater _p || {(nearestTerrainObjects [_p, ["TREE", "SMALL TREE", "HOUSE", "BUILDING", "CHURCH", "POWER LINES"], 6, false]) isNotEqualTo []}) then {continue};
        private _asl = (AGLToASL _p) vectorAdd [0, 0, 0.5];
        if ((lineIntersectsSurfaces [_asl, _asl vectorAdd [0, 0, 60], _man]) isEqualTo []) then {_spot = _p; break};
    };
    if (_spot isNotEqualTo []) then {break};
} forEach [5, 10, 16, 24, 34, 45];

private _veh = objNull;
private _grp = grpNull;
// (in one piece: the commander must not find the new group before it is marked)
isNil {
    if (_spot isEqualTo [] || {!(call _fnc_fit)} || {(backpack _man) isNotEqualTo (_drone get "bag")} || {_drone get "ended"}) exitWith {};
    _veh = createVehicle [_drone get "class", _spot, [], 0, "NONE"];
    _grp = createVehicleCrew _veh;
    private _crew = crew _veh;
    if (_crew isEqualTo [] || {([_veh] call AIC_fnc_vehicleWeapons) isNotEqualTo []}) exitWith {
        // (nobody can fly it, or it is made to attack: no scout, do not ask again)
        (AIC_ns get "droneBags") set [_drone get "bag", ""];
        {_veh deleteVehicleCrew _x} forEach _crew;
        deleteVehicle _veh;
        _veh = objNull;
    };
    // (a bag of another side: its crew joins ours)
    if (isNull _grp || {(side _grp) isNotEqualTo _side}) then {
        private _old = group (_crew select 0);
        _grp = createGroup [_side, true];
        _crew joinSilent _grp;
        if (!isNull _old && {(units _old) isEqualTo []}) then {deleteGroup _old};
    };
    _grp setVariable ["AIC_exclude", true, true];
    _grp deleteGroupWhenEmpty true;
    _drone set ["veh", _veh];
    _drone set ["grp", _grp];
    [_man, "removeBackpack"] call AIC_fnc_do;
};
if (isNull _veh) exitWith {[_cmd, _drone, "NONE"] call AIC_fnc_droneEnd};

_veh setDir (_spot getDir _look);
_veh engineOn true;
_veh flyInHeight AIC_DRONE_HEIGHT;
private _wp = _grp addWaypoint [_look, 0];
_wp setWaypointType "LOITER";
_wp setWaypointLoiterType "CIRCLE_L";
_wp setWaypointLoiterRadius AIC_DRONE_CIRCLE;
_wp setWaypointLoiterAltitude AIC_DRONE_HEIGHT;
_grp setCurrentWaypoint _wp;
(gunner _veh) doWatch _look;

// ------------------------------------------------------------ in the air
// why it has to come back, "" = it does not
private _fnc_recall = {
    private _g = group _man;
    private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _g, createHashMap];
    switch (true) do {
        case (time > (_drone get "until")): {"its time is over"};
        case ((fuel _veh) < AIC_DRONE_FUEL): {"the battery is low"};
        case (!alive _man || {captive _man} || {(_man getVariable ["AIC_down", -1]) >= 0}): {"nobody flies it"};
        case (!isNull objectParent _man || {(_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}): {"the squad boards"};
        case (isPlayer (leader _g) || {isPlayer _man} || {_g getVariable ["AIC_exclude", false]}): {"the squad left the command"};
        case ((_rec getOrDefault ["task", ""]) in ["RETREAT", "AMBUSH"] || {(_rec getOrDefault ["brokenUntil", -1]) > time}): {"the squad moves off"};
        default {""};
    }
};
private _home = getPosATL _man; // where it comes down: beside the man, or where he was last on his feet
private _started = time;
private _flew = false;
private _limit = 1e9;   // of the way home
private _to = [];       // where it was told to fly to
private _landBy = -1;
private _how = "";
while {_how isEqualTo ""} do {
    sleep 3;
    // (ended by somebody else: the commander is gone)
    if (_drone get "ended") exitWith {};
    if (!alive _veh || {!alive (driver _veh)}) exitWith {_how = "LOST"};
    private _h = (getPosATL _veh) select 2;
    private _down = isTouchingGround _veh || {_h < 1.5 && {abs (speed _veh) < 3}};
    if (_h > 15) then {_flew = true};
    if (call _fnc_fit) then {
        _home = getPosATL _man;
        _drone set ["squad", group _man];
    };

    if !(_drone get "home") then {
        // it did not get off the ground, or it came down where nobody wanted it
        if (_down && {_flew || {time - _started > AIC_DRONE_START}}) exitWith {_how = ["HOME", "LOST"] select _flew};
        private _why = call _fnc_recall;
        if (_why isNotEqualTo "") then {
            _drone set ["home", true];
            _limit = time + AIC_DRONE_START + (_veh distance2D _home) / 5;
            for "_i" from (count (waypoints _grp)) - 1 to 0 step -1 do {deleteWaypoint [_grp, _i]};
            ["%1: the drone over '%2' comes back: %3", [_side, _id, _why]] call AIC_fnc_log;
        };
    };
    if (_drone get "home") then {
        private _d = _veh distance2D _home;
        if (_down && {_landBy > 0 || {_d < AIC_DRONE_PICK}}) exitWith {_how = "HOME"};
        if (_down && {!canMove _veh}) exitWith {_how = "LOST"};
        if (time > _limit) exitWith {_how = "GONE"};
        if (_landBy > 0 && {_d < AIC_DRONE_PICK}) exitWith {
            // (hovers over him and does not find the ground: near enough)
            if (time > _landBy) then {_how = "HOME"};
        };
        if (_d < 60) then {
            _landBy = time + AIC_DRONE_LAND;
            _veh land "LAND";
        } else {
            // (he went on meanwhile)
            if (_landBy > 0) then {_landBy = -1; _to = []; _veh land "NONE"};
            if (_d < 300) then {_veh flyInHeight 30};
            if (_to isEqualTo [] || {(_to distance2D _home) > 30}) then {
                _to = [_home select 0, _home select 1, 0];
                (driver _veh) doMove _to;
            };
        };
    };
};
if (_how isNotEqualTo "") then {[_cmd, _drone, _how] call AIC_fnc_droneEnd};
