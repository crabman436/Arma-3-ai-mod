/*
 * Name: AIC_fnc_mayTake
 * Description:
 *   May this group, man or vehicle be taken for something else than what it
 *   does where it is? Not when the mission maker told it to stay (group
 *   variable "AIC_hold") nor when it is not ours to command ("AIC_exclude").
 *   Everything that picks somebody for a job that leads away asks this:
 *   attacks, rides, errands, towing, patrols, watching, mines, hunting,
 *   fetching wounded, guns farther off. What a group does at its post it
 *   does without being asked: fight, man the guns beside it, look after its
 *   own wounded, fall back when it breaks (AIC_fnc_holdPost brings it back).
 *   Whether it is free (task, fight, players in it) is the caller's question.
 *   "AIC_hold" is for squads, vehicles and guns. Support flights and rides by
 *   air do not ask: an aircraft that is to stay on the ground gets "AIC_exclude".
 *
 * Parameters:
 *   0: GROUP or OBJECT - group, man or vehicle (a vehicle: its driver's
 *                        group, without a driver that of its commander)
 *
 * Returns:
 *   BOOL - true if it may be taken (false also for null, and for a vehicle
 *          nobody sits in)
 *
 * Example:
 *   if !([_group] call AIC_fnc_mayTake) then {continue};
 */

params [["_who", grpNull, [grpNull, objNull]]];

private _group = _who;
if (_who isEqualType objNull) then {
    private _man = if (_who isKindOf "CAManBase") then {_who} else {[_who] call AIC_fnc_driverOf};
    if (isNull _man && {!isNull _who}) then {_man = effectiveCommander _who};
    _group = group _man;
};
!isNull _group
&& {!((_group getVariable ["AIC_hold", false]) isEqualTo true)}
&& {!((_group getVariable ["AIC_exclude", false]) isEqualTo true)}
