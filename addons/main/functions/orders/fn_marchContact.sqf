/*
 * Name: AIC_fnc_marchContact
 * Description:
 *   Is this contact a reason for a squad on foot to end its march (setting
 *   "steadyMarch")? Being seen, or shot at from far away, is none: a squad
 *   that stops for it lies in the open under that fire and crawls the rest of
 *   the way, one that goes on is out of it in a minute. It is real contact
 *   when
 *     - somebody hostile shot from close by (group variable "AIC_closeAt",
 *       the FiredNear handler: the engine tells it up to about 70 m), whether
 *       the squad knows him or not, or
 *     - an enemy its leader knows of is within AIC_MARCH_CONTACT m, or an
 *       armed ground vehicle or helicopter of his within AIC_MARCH_CONTACT_VEH
 *       m, where he was seen and in the last AIC_MARCH_HALT s (three times as
 *       long, or only heard, while the squad is shot at; a scout drone overhead
 *       is none), or
 *     - the squad lost a man in the last AIC_MARCH_LOSS s (group variable
 *       "AIC_lossAt", AIC_fnc_groupEvent): that fire is aimed too well to walk
 *       through.
 *   Called for squads on the march by AIC_fnc_groupEngaged (at once) and
 *   AIC_fnc_monitorOrders (every cycle, also to see when it is over). Cheap:
 *   one engine query. A squad on a headless client: its last report counts, and
 *   what the client's own handlers say (AIC_fnc_hcAttach asks this function there,
 *   where the squad's knowledge is).
 *
 * Parameters:
 *   0: GROUP - infantry squad
 *
 * Returns:
 *   BOOL - true for real contact
 *
 * Example:
 *   [_group] call AIC_fnc_marchContact;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]]];

if (isNull _group) exitWith {false};
if ((time - (_group getVariable ["AIC_lossAt", -1e6])) < AIC_MARCH_LOSS) exitWith {true};

if ((time - (_group getVariable ["AIC_closeAt", -1e6])) < AIC_MARCH_HALT) exitWith {true};

private _leader = [_group] call AIC_fnc_groupLeader;
if (isNull _leader) exitWith {false};
private _rows = if (local _leader) then {[_leader, side _group, AIC_MARCH_CONTACT_VEH] call AIC_fnc_hostileTargets} else {
    (([] call AIC_fnc_hcKnown) getOrDefault [hashValue _group, [[]]]) select 0
};
private _shot = (time - (_group getVariable ["AIC_hitAt", -1e6])) < AIC_MARCH_HALT;
private _since = time - AIC_MARCH_HALT * ([1, 3] select _shot);
(_rows findIf {
    _x params [["_at", [], [[]]], "", "", "", ["_who", objNull, [objNull]], "", ["_seen", -1, [0]]];
    // (under fire also one they only heard: seen never)
    if (count _at < 2 || {!alive _who} || {_seen < _since && {_seen >= 0 || {!_shot}}}) then {false} else {
        private _m = _at distance2D _leader;
        private _veh = vehicle _who;
        _m < AIC_MARCH_CONTACT || {_m < AIC_MARCH_CONTACT_VEH
            && {(_veh isKindOf "LandVehicle" && {!(_veh isKindOf "StaticWeapon")}) || {_veh isKindOf "Helicopter"}}
            && {([_veh, true] call AIC_fnc_vehicleWeapons) isNotEqualTo []}}
    }
}) >= 0
