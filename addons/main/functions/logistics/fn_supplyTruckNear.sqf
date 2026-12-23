/*
 * Name: AIC_fnc_supplyTruckNear
 * Description:
 *   Whether a supply truck can come to an aircraft on the ground: one that is
 *   free or on a supply job, able to drive, within AIC_SUPPLY_RADIUS, with
 *   one of the things asked for (settings "useSupplyTrucks" and
 *   "supplyPoints"). While there is one, aircraft wait for it instead of
 *   being serviced by the clock (AIC_fnc_rearmCycle, AIC_fnc_monitorOrders).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - position
 *   2: ARRAY   - what is needed: any of "repair", "fuel", "ammo"
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, getPosATL _plane, ["fuel"]] call AIC_fnc_supplyTruckNear) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_pos", [], [[]]], ["_needs", [], [[]]]];

if (count _pos < 2 || {_needs isEqualTo []}) exitWith {false};
if !(([_cmd, "useSupplyTrucks"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "supplyPoints"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {false};
((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
    _x isEqualType createHashMap
    && {(_x getOrDefault ["transportOnly", false]) isEqualTo true}
    && {(_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "SUPPLY"]}
    && {
        private _l = [_x getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader;
        private _v = [_l] call AIC_fnc_vehicleOf;
        !isNull _v && {!((group _l) getVariable ["AIC_hold", false])} && {alive _v} && {canMove _v} && {(fuel _v) > 0.02} && {(_v distance2D _pos) < AIC_SUPPLY_RADIUS}
        && {(([_v] call AIC_fnc_supplyRoles) arrayIntersect _needs) isNotEqualTo []}
    }
}) >= 0
