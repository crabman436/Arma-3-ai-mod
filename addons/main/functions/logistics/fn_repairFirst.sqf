/*
 * Name: AIC_fnc_repairFirst
 * Description:
 *   Does a group with vehicles wait for a repair before it is given to an
 *   attack (server; setting "repairBeforeAttack")? AIC_fnc_allocateForces
 *   plans no new attack, scout or operation with it then, and
 *   AIC_fnc_findTransport does not take it as a ride; it still defends. Yes for
 *   cars with guns, APCs and tanks that hold, patrol or wait when
 *     - one of their vehicles is damaged as badly as AIC_fnc_vehicleNeeds asks
 *       a repair for, or cannot move, and
 *     - the repair can really be had: every vehicle of the group can drive and
 *       a supply point that repairs, has something left and has no enemy near
 *       it lies within AIC_RESUPPLY_RADIUS m (AIC_fnc_resupplyCycle sends them
 *       there); or a free repair truck, or one on its way to them, within
 *       AIC_SUPPLY_RADIUS m (AIC_fnc_supplyCycle); or a tower is meant for it
 *       (AIC_fnc_towCycle). Not with a closed road between (AIC_fnc_roadClosed);
 *     - no enemy is known within AIC_SUPPLY_DANGER_RADIUS m of them (nobody
 *       repairs there), and neither their home nor the place they are at is
 *       attacked (AIC_fnc_placeAttacked);
 *     - for AIC_REPAIR_HOLD s from the first yes, and not again before
 *       AIC_REPAIR_AGAIN s are over (record "repairWait": when it began, gone
 *       with the damage). On the way to the point and there the group has a
 *       task of its own, which does not count.
 *   The answer is kept for AIC_REPAIR_LOOK s (record "repairLook").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - group record
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, _rec] call AIC_fnc_repairFirst) then {continue};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_rec", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!((_rec getOrDefault ["type", ""]) in ["MOTOR", "MECH", "ARMOR"])}
    || {!((_rec getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"])} || {(_rec getOrDefault ["transportOnly", false]) isEqualTo true}
    || {!(([_cmd, "repairBeforeAttack"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {false};
private _g = _rec getOrDefault ["group", grpNull];
if (isNull _g || {((units _g) findIf {isPlayer _x}) >= 0}) exitWith {false};
(_rec getOrDefault ["repairLook", [-1e6, false]]) params ["_at", "_was"];
if ((time - _at) < AIC_REPAIR_LOOK) exitWith {_was};

// (the crew may stand beside it: AIC_fnc_crewWatch)
private _vehs = [];
{
    private _v = objectParent _x;
    if (isNull _v) then {_v = _x getVariable ["AIC_dismounted", objNull]};
    if (isNull _v) then {_v = _x getVariable ["AIC_rest", objNull]};
    if (alive _x && {!isNull _v} && {alive _v} && {_v isKindOf "LandVehicle"} && {!(_v isKindOf "StaticWeapon")}) then {_vehs pushBackUnique _v};
} forEach units _g;
private _bad = _vehs select {(damage _x) > AIC_REPAIR_NEED || {!canMove _x}};
if (_bad isEqualTo []) exitWith {
    _rec deleteAt "repairWait";
    _rec set ["repairLook", [time, false]];
    false
};

private _began = _rec getOrDefault ["repairWait", -1e6];
private _new = (time - _began) > AIC_REPAIR_AGAIN;
private _wait = _new || {(time - _began) < AIC_REPAIR_HOLD};
if (_wait) then {
    private _pos = getPosATL (_bad select 0);
    private _fnc_calm = {params ["_p"]; ([_cmd, _p, AIC_SUPPLY_DANGER_RADIUS] call AIC_fnc_nearestThreat) isEqualTo []};
    // (a task of its own in the town, or on its way out of a lost fight: nobody sends it to be repaired)
    _wait = (_rec getOrDefault ["townJob", []]) isEqualTo [] && {count (_rec getOrDefault ["recover", createHashMap]) == 0}
        && {[_pos] call _fnc_calm}
        && {([_rec getOrDefault ["home", ""], _rec getOrDefault ["objective", ""]] findIf {[_cmd, _x] call AIC_fnc_placeAttacked}) < 0}
        && {
            private _drives = (_vehs findIf {!canMove _x || {(fuel _x) < 0.04} || {!alive ([_x] call AIC_fnc_driverOf)}}) < 0;
            private _points = if (_drives) then {
                ([_cmd] call AIC_fnc_supplyPoints) select {"repair" in (_x select 1) && {((_x select 0) distance2D _pos) < AIC_RESUPPLY_RADIUS}}
            } else {[]};
            // (with such a point about no truck comes: it is to drive there itself. One that carries supplies of its
            // own, an armoured recovery vehicle, is not sent there: AIC_fnc_resupplyCycle)
            if (_points isNotEqualTo []) exitWith {
                (_vehs findIf {([_x] call AIC_fnc_supplyRoles) isNotEqualTo []}) < 0 && {(_points findIf {
                    _x params ["_bay", "", "", "_kind", "_id"];
                    private _place = [_cmd, _id] call AIC_fnc_getObjective;
                    (_kind isEqualTo "TRUCK" || {!((_place getOrDefault ["isBase", false]) isEqualTo true)} || {([_cmd, _place, "repair", 0] call AIC_fnc_baseStock) > 0.05})
                        && {[_bay] call _fnc_calm} && {!([_cmd, _rec, _bay] call AIC_fnc_roadClosed)}
                }) >= 0}
            };
            if ((_bad findIf {!isNull (_x getVariable ["AIC_towBy", grpNull]) || {(time - (_x getVariable ["AIC_towWanted", -1e6])) < 120}}) >= 0) exitWith {true};
            if !(([_cmd, "useSupplyTrucks"] call AIC_fnc_getSetting) isEqualTo true) exitWith {false};
            // (none leaves a base that is threatened)
            private _garrisons = _cmd getOrDefault ["garrisons", createHashMap];
            ((values (_cmd getOrDefault ["groupData", createHashMap])) findIf {
                _x isEqualType createHashMap && {(_x getOrDefault ["transportOnly", false]) isEqualTo true} && {
                    private _task = _x getOrDefault ["task", ""];
                    _task in ["IDLE", "DEFEND"] || {_task isEqualTo "SUPPLY" && {(_x getOrDefault ["supplyTarget", objNull]) in _bad}}
                } && {
                    private _truck = [[_x getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
                    !isNull _truck && {(_truck distance2D _pos) < AIC_SUPPLY_RADIUS} && {canMove _truck} && {"repair" in ([_truck] call AIC_fnc_supplyRoles)}
                        && {(([_truck] call AIC_fnc_truckCargo) select 0) > 0.05} && {!([_cmd, _x, _pos] call AIC_fnc_roadClosed)}
                        && {((_garrisons getOrDefault [_x getOrDefault ["home", ""], createHashMap]) getOrDefault ["threat", 0]) <= 0}
                }
            }) >= 0
        };
    if (_wait && {_new}) then {
        _rec set ["repairWait", time];
        ["%1: group %2 waits for a repair before it joins another attack (%3, damage %4 %5)", [
            _cmd getOrDefault ["side", sideUnknown], groupId _g, typeOf (_bad select 0), round (100 * damage (_bad select 0)), "%"
        ]] call AIC_fnc_log;
    };
};
_rec set ["repairLook", [time, _wait]];
_wait
