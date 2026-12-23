/*
 * Name: AIC_fnc_spareTruck
 * Description:
 *   May an empty transport truck go on an errand now (setting
 *   "ridesForAttack")? Not while the attack needs the trucks
 *   (AIC_fnc_ridesWanted, also when it will soon), but no longer than
 *   AIC_RIDES_HOLD s per operation: after that one truck at a time may go
 *   again. The same, with its own AIC_RIDES_HOLD s, when a place of ours is
 *   attacked and help has to get there (AIC_fnc_helpWanted).
 *   A man who would die is always fetched. Asked by
 *   AIC_fnc_errandTruck and AIC_fnc_towCycle; supply trucks, which carry no
 *   squads, are not meant.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: BOOL    - (optional) a man would die otherwise, default false
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd] call AIC_fnc_spareTruck) then { ... };
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_urgent", false, [false]]];

if (_urgent) exitWith {true};
if !(([_cmd, "ridesForAttack"] call AIC_fnc_getSetting) isEqualTo true && {([_cmd, "useTransport"] call AIC_fnc_getSetting) isEqualTo true}) exitWith {true};
private _attack = [_cmd, true] call AIC_fnc_ridesWanted;
private _help = ([_cmd] call AIC_fnc_helpWanted) isNotEqualTo [[], []];
if (!_attack && {!_help}) exitWith {true};
if (_attack && {(time - ((_cmd getOrDefault ["ridesNeed", [0, time, time]]) select 1)) < AIC_RIDES_HOLD}) exitWith {false};
if (_help && {(time - ((_cmd getOrDefault ["helpRides", [time, time]]) select 0)) < AIC_RIDES_HOLD}) exitWith {false};
// one at a time
((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
    _x isEqualType createHashMap && {(_x getOrDefault ["transportOnly", false]) isEqualTo true} && {(_x getOrDefault ["task", ""]) in ["SUPPLY", "TOW"]}
        && {!(((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) in ["AHEAD", "MEET"])} && {
        private _truck = [[_x getOrDefault ["group", grpNull], false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
        !isNull _truck && {([_truck] call AIC_fnc_supplyRoles) isEqualTo []}
    }
}) < 0
