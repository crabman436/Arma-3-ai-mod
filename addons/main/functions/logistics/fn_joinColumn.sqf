/*
 * Name: AIC_fnc_joinColumn
 * Description:
 *   Puts a vehicle group into a column (server; setting "orderOfMarch"; see
 *   AIC_fnc_columnWatch, which leads it): the vehicles that set out from one
 *   place for the same attack leave together, armour first. Called when a
 *   ride for an attack is ordered (AIC_fnc_orderTransport), when vehicles are
 *   sent to the assembly area of an assault (AIC_fnc_issueOrder), and without
 *   an objective for vehicles on their way home (AIC_fnc_transportReturn).
 *   Not once the assault is on or has its hour (AIC_fnc_hHour): what is still
 *   coming then is in a hurry.
 *   The columns are the commander key "columns", an array of HashMaps:
 *     "id"        - its own number
 *     "objective" - objective id, "" = the way home
 *     "start"     - where it forms up
 *     "goal"      - where its first vehicle is going
 *     "state"     - "FORM" (it gathers) or "GO"
 *     "time", "joined", "loaded" - when it was made, when the last one joined,
 *                   when the first squad was aboard (-1)
 *     "members"   - array of HashMaps: "group", "veh", "rec", "goal", "token"
 *                   (group variable "AIC_orderToken": another order ends it),
 *                   "ride" (it carries a squad), "out" (when it left, -1)
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the vehicle group, its order already given
 *   2: ARRAY   - where it is going
 *   3: STRING  - (optional) objective id of the attack, default "" = home
 *
 * Returns:
 *   BOOL - it is in a column
 *
 * Example:
 *   [_cmd, _group, _dropPos, _objective] call AIC_fnc_joinColumn;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_goal", [], [[]]], ["_objective", "", [""]]];

if (!isServer || {count _cmd == 0} || {isNull _group} || {count _goal < 2}) exitWith {false};
if !(([_cmd, "orderOfMarch"] call AIC_fnc_getSetting) isEqualTo true) exitWith {false};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
private _veh = [leader _group] call AIC_fnc_vehicleOf;
if (count _rec == 0 || {isNull _veh} || {!(_veh isKindOf "LandVehicle")} || {_veh isKindOf "StaticWeapon"} || {!canMove _veh}
    || {(group ([_veh] call AIC_fnc_driverOf)) isNotEqualTo _group} || {((crew _veh) findIf {isPlayer _x}) >= 0}
    || {(_veh distance2D _goal) < AIC_COLUMN_LEAST}) exitWith {false};
private _home = _objective isEqualTo "";
private _ride = !_home && {(_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORT"};
private _assault = (_cmd getOrDefault ["assaults", createHashMap]) getOrDefault [_objective, createHashMap];
if (!_home && {(_assault getOrDefault ["state", ""]) isEqualTo "GO" || {"hHour" in _assault}}) exitWith {false};

private _at = if (_ride) then {_rec getOrDefault ["pickupPos", getPosATL _veh]} else {getPosATL _veh};
private _columns = _cmd getOrDefault ["columns", [], true];
// (one it was in before lets it go by itself: it has another order)
private _i = _columns findIf {
    (_x get "objective") isEqualTo _objective && {count (_x get "members") < AIC_COLUMN_MAX}
    && {((_x get "start") distance2D _at) < ([AIC_COLUMN_AREA, AIC_COLUMN_AREA_HOME] select _home)}
    && {if (_home) then {(time - (_x get "time")) < AIC_COLUMN_HOME_TIME && {((_x get "goal") distance2D _goal) < 500}} else {(_x get "state") isEqualTo "FORM"}}
};
private _column = if (_i >= 0) then {_columns select _i} else {
    private _number = (_cmd getOrDefault ["columnCounter", 0]) + 1;
    _cmd set ["columnCounter", _number];
    createHashMapFromArray [["id", _number], ["objective", _objective], ["start", +_at], ["goal", +_goal], ["state", ["FORM", "GO"] select _home], ["time", time], ["loaded", -1], ["members", []]]
};
_column set ["joined", time];
(_column get "members") pushBack createHashMapFromArray [
    ["group", _group], ["veh", _veh], ["rec", _rec], ["goal", +_goal], ["token", _group getVariable ["AIC_orderToken", 0]],
    ["ride", _ride], ["out", [-1, time] select _home]
];
if (_i < 0) then {
    _columns pushBack _column;
    [_cmd, _column] spawn AIC_fnc_columnWatch;
};
true
