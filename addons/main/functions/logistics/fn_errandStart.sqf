/*
 * Name: AIC_fnc_errandStart
 * Description:
 *   Sends a truck on an errand (server): task "SUPPLY" and the record key
 *   "errand", a HashMap with "kind", "pos", "radius" (it is there within
 *   that distance), "since" and what the caller adds. The truck stops on the
 *   road nearest to the place; with a key "via" (positions) it drives past
 *   these first, without one round the places the enemy holds
 *   (AIC_fnc_safeRoads sets "via" then). The caller follows it up with
 *   AIC_fnc_errandState and ends it with AIC_fnc_errandEnd;
 *   AIC_fnc_supplyCycle leaves it alone.
 *   Kinds: "CONVOY" (AIC_fnc_convoyCycle), "EVAC" (AIC_fnc_woundedCycle),
 *   "AMMO" (AIC_fnc_squadAmmoCycle), "PRISONERS" (AIC_fnc_surrenderCycle),
 *   "AHEAD" (AIC_fnc_ridesAhead), "MEET" (AIC_fnc_meetDrive).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record of the truck (AIC_fnc_errandTruck)
 *   2: STRING  - kind
 *   3: ARRAY   - position
 *   4: NUMBER  - radius (m)
 *   5: ARRAY   - (optional) more [key, value] pairs for the errand
 *
 * Returns:
 *   BOOL - true when it is on its way
 *
 * Example:
 *   [_cmd, _rec, "CONVOY", _pos, 150, [["to", "BASE_1"]]] call AIC_fnc_errandStart;
 */

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]], ["_kind", "", [""]], ["_pos", [], [[]]], ["_radius", 100, [0]], ["_more", [], [[]]]];

private _grp = _rec getOrDefault ["group", grpNull];
private _l = [_grp, false] call AIC_fnc_groupLeader;
if (!isServer || {isNull _l} || {count _pos < 2}) exitWith {false};
private _truck = [_l] call AIC_fnc_vehicleOf;
if (isNull _truck) exitWith {false};

[_cmd, _grp, false] call AIC_fnc_setGroupSim;
[_grp] call AIC_fnc_clearWaypoints;
private _drv = [_truck] call AIC_fnc_driverOf;
if ((leader _grp) isNotEqualTo _drv) then {[_grp, "selectLeader", _drv] call AIC_fnc_do};
[_grp, "setBehaviour", "SAFE"] call AIC_fnc_do;
[_grp, "setCombatMode", "YELLOW"] call AIC_fnc_do;
[_grp, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
private _road = [_pos, _radius * 0.8] call AIC_fnc_roadPos;
// (a meeting place out of the enemy's view, but the road beside it is not: setting "hiddenPickup")
if (_kind isEqualTo "MEET" && {[_cmd, _road] call AIC_fnc_placeSees}) then {_road = _pos};
private _to = [_road select 0, _road select 1, 0];
private _errand = createHashMapFromArray [["kind", _kind], ["pos", [_pos select 0, _pos select 1, 0]], ["radius", _radius], ["since", time]];
{_errand set _x} forEach _more;
private _first = [];
{
    private _w = _grp addWaypoint [_x, 0];
    _w setWaypointType "MOVE";
    _w setWaypointCompletionRadius 60;
    if (_first isEqualTo []) then {_first = _w};
} forEach (_errand getOrDefault ["via", []]);
private _wp = _grp addWaypoint [_to, 0];
_wp setWaypointType "MOVE";
_wp setWaypointCompletionRadius 20;
[_grp, "setCurrentWaypoint", [_first, _wp] select (_first isEqualTo [])] call AIC_fnc_do;
{_rec set _x} forEach [
    ["task", "SUPPLY"], ["taskPos", _to], ["taskTime", time], ["objective", ""],
    ["lastPos", getPosATL _truck], ["lastMoveTime", time], ["garrisonToken", -1], ["garrisonDone", false],
    ["defendPost", []], ["defendPostR", 0], ["vehPosts", false], ["inPark", false],
    ["supplyTarget", objNull], ["supplyWp", _wp select 1], ["supplyArrive", -1], ["errand", _errand]
];
_rec deleteAt "parkTry";
// (to notice one that is lost: AIC_fnc_errandPause)
if (_kind in ["EVAC", "AHEAD", "MEET"]) then {
    (_cmd getOrDefault ["errandsOut", createHashMap, true]) set [hashValue _grp, [_kind, (_errand getOrDefault ["squads", []]) param [0, _errand get "pos"], _truck, _grp]];
};
private _via = _errand getOrDefault ["via", []];
if (_via isEqualTo []) then {
    [_cmd, _grp, _to, [], "supplyWp"] call AIC_fnc_safeRoads;
} else {
    _rec set ["roadVia", [_grp getVariable ["AIC_orderToken", 0], +_via]];
};
true
