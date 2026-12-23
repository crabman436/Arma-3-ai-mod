/*
 * Name: AIC_fnc_orderAmbush
 * Description:
 *   Sends a small infantry group to lie in wait at a road (task "AMBUSH"):
 *   a covered spot AIC_AMBUSH_NEAR to AIC_AMBUSH_FAR m beside it that sees
 *   it. AIC_fnc_ambushWatch does the rest.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the group (infantry)
 *   2: STRING  - objective it belongs to
 *   3: ARRAY   - road position
 *   4: NUMBER  - direction of the road
 *   5: BOOL    - (optional) mines on the road, default false
 *   6: BOOL    - (optional) from the start of the commander (AIC_fnc_readyStart):
 *                they are put there, and the mines with them, unless somebody
 *                could see it (AIC_fnc_putInPlace); default false
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   [_cmd, _group, _objId, _road, _dir, true] call AIC_fnc_orderAmbush;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_objId", "", [""]], ["_road", [], [[]]], ["_dir", 0, [0]], ["_mines", false, [false]], ["_ready", false, [false]]];

private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _leader = [_group] call AIC_fnc_groupLeader;
if (!isServer || {count _rec == 0} || {isNull _leader} || {count _road < 2}) exitWith {false};

private _spot = [];
private _mid = (AIC_AMBUSH_NEAR + AIC_AMBUSH_FAR) / 2;
{
    private _c = _road getPos [_mid, _dir + _x];
    private _p = [_c, _mid - AIC_AMBUSH_NEAR, "2*forest + 2*trees + hills - 2*houses - 10*sea", 0, _road] call AIC_fnc_bestPlace;
    if (_p isNotEqualTo [] && {!isOnRoad _p} && {(_p distance2D _road) >= AIC_AMBUSH_NEAR - 5}) exitWith {_spot = _p};
} forEach (selectRandom [[90, -90], [-90, 90]]);
if (_spot isEqualTo []) then {
    {
        private _p = _road getPos [_mid, _dir + _x];
        if (!surfaceIsWater _p && {!isOnRoad _p}) exitWith {_spot = [_p select 0, _p select 1, 0]};
    } forEach [90, -90, 60, -60];
};
if (_spot isEqualTo []) exitWith {false};

[_cmd, _group, false] call AIC_fnc_setGroupSim;
[_group] call AIC_fnc_clearWaypoints;
[_group, false] call AIC_fnc_setMarch;
[_group, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
[_group, "setCombatMode", "GREEN"] call AIC_fnc_do;
[_group, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
private _wp = _group addWaypoint [_spot, 0];
_wp setWaypointType "MOVE";
_wp setWaypointFormation "STAG COLUMN";
_wp setWaypointCompletionRadius 15;
[_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
if (_ready) then {
    // (as AIC_fnc_ambushWatch lines them up)
    private _look = _spot getDir _road;
    private _places = [];
    for "_n" from 0 to (count units _group) do {_places pushBack (_spot getPos [AIC_AMBUSH_GAP * ceil (_n / 2), _look + ([90, -90] select (_n % 2))])};
    _ready = [_group, _places, _road] call AIC_fnc_putInPlace;
};
{_rec set _x} forEach [
    ["task", "AMBUSH"], ["taskPos", _spot], ["taskTime", time], ["objective", _objId],
    ["lastPos", getPosATL _leader], ["lastMoveTime", time], ["vehPosts", false]
];
[_cmd, _group, _objId, _spot, _road, _dir, _mines, _ready] spawn AIC_fnc_ambushWatch;
["%1: %2 lies in wait at the road %3 m from '%4'%5%6", [
    _cmd getOrDefault ["side", sideUnknown], groupId _group,
    round (_road distance2D (([_cmd, _objId] call AIC_fnc_getObjective) getOrDefault ["pos", _road])), _objId, ["", ", with mines"] select _mines,
    ["", ", there from the start"] select _ready
]] call AIC_fnc_log;

true
