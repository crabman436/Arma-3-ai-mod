/*
 * Name: AIC_fnc_errandTruck
 * Description:
 *   The free truck best suited for an errand (server; AIC_fnc_errandStart):
 *   a group that is only a transport, idle or in garrison, its driver and
 *   nobody else aboard, no enemies known near it (it would turn back at
 *   once, AIC_fnc_errandState), and no closed road between them unless a man
 *   dies (AIC_fnc_roadClosed). Without a cargo asked for, trucks that carry none
 *   come first and a supply truck is only taken when the side has another
 *   with the same cargo; of those the nearest. While an attack needs the
 *   trucks (AIC_fnc_spareTruck) one that could carry a squad is not sent.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position it is needed at
 *   2: NUMBER  - how far away it may be (m)
 *   3: STRING  - (optional) cargo it must have left ("ammo", "fuel" or
 *                "repair"), default "" (any truck)
 *   4: NUMBER  - (optional) free seats it must have, default 0
 *   5: BOOL    - (optional) a man dies if it does not go, default false
 *
 * Returns:
 *   ARRAY - [group record, truck], or [] when there is none
 *
 * Example:
 *   private _found = [_cmd, _pos, 3000, "ammo"] call AIC_fnc_errandTruck;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]], ["_dist", 3000, [0]], ["_cargo", "", [""]], ["_seats", 0, [0]], ["_urgent", false, [false]]];

if (!isServer || {count _cmd == 0} || {count _pos < 2}) exitWith {[]};

private _spare = [_cmd, _urgent] call AIC_fnc_spareTruck;
private _trucks = [];
private _kinds = createHashMap;
{
    if (!(_x isEqualType createHashMap) || {!((_x getOrDefault ["transportOnly", false]) isEqualTo true)} || {isNull (_x getOrDefault ["group", grpNull])}) then {continue};
    private _g = _x get "group";
    // (told to stay where the mission maker placed it)
    if (!([_g] call AIC_fnc_mayTake)) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    private _v = if (isNull _l) then {objNull} else {objectParent _l};
    if (isNull _v || {!(_v isKindOf "Truck_F" || {_v isKindOf "Wheeled_APC_F"} || {_v isKindOf "Car_F"})} || {!alive _v} || {!canMove _v}
        || {(fuel _v) < 0.2} || {!alive (driver _v)}) then {continue};
    private _roles = [_v] call AIC_fnc_supplyRoles;
    {_kinds set [_x, (_kinds getOrDefault [_x, 0]) + 1]} forEach _roles;
    // (for a man who would die also one that waits with the squads: AIC_fnc_ridesAhead)
    private _ahead = _urgent && {(_x getOrDefault ["task", ""]) isEqualTo "SUPPLY"} && {((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "AHEAD"};
    if (!(_ahead || {(_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND"]}) || {(_v distance2D _pos) > _dist}
        || {((crew _v) findIf {isPlayer _x || {(group _x) isNotEqualTo _g}}) >= 0}
        || {_seats > 0 && {(_v emptyPositions "cargo") < _seats}}
        || {!_spare && {_roles isEqualTo []}}) then {continue};
    if (_cargo isNotEqualTo "" && {!(_cargo in _roles) || {(([_v] call AIC_fnc_truckCargo) select (["repair", "fuel", "ammo"] find _cargo)) < 0.2}}) then {continue};
    if (([_cmd, getPosATL _v, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};
    if (!_urgent && {[_cmd, _x, _pos] call AIC_fnc_roadClosed}) then {continue};
    _trucks pushBack [_x, _v, _roles];
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

private _order = [];
{
    _x params ["_r", "_v", "_roles"];
    if (_cargo isEqualTo "" && {(_roles findIf {(_kinds get _x) < 2}) >= 0}) then {continue};
    _order pushBack [[count _roles, 0] select (_cargo isNotEqualTo ""), 
        // (one that stands near the front waits for squads: only for a man who would die, or when there is no other)
        (_v distance2D _pos) + ([0, AIC_FRONT_FAR] select (!_urgent && {"frontHome" in _r})), _forEachIndex];
} forEach _trucks;
if (_order isEqualTo []) exitWith {[]};
_order sort true;
(_trucks select ((_order select 0) select 2)) select [0, 2]
