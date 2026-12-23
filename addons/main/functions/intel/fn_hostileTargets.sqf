/*
    Function: AIC_fnc_hostileTargets

    Description:
        What a unit knows about hostile sides within a range, one row per
        target. The engine picks the hostile ones ("targets"): the list of
        nearTargets also holds every friend the unit knows, which in a base
        of a hundred groups is hundreds of rows per leader to throw away in
        script, every cycle. Runs where the unit is local (AI knowledge
        exists only there). Dead targets and those the unit ignores
        (targetKnowledge, Arma 3 2.18+) are left out, and so are small unarmed
        drones (AIC_fnc_scoutDrone): the men see one and may shoot at it, but
        it is no contact that an army is sent after.

    Parameters:
        0: OBJECT - the observer
        1: SIDE   - its side (hostile: friendship below AIC_HOSTILE_FRIEND)
        2: NUMBER - (optional) range (m), default AIC_INTEL_RANGE

    Returns:
        ARRAY - rows [perceived position (use x and y only), "", perceived
                side, 0, object, position error (m), time last seen (-1
                never)]: the nearTargets form with the time appended

    Example:
        private _rows = [leader _group, west, 1500] call AIC_fnc_hostileTargets;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_observer", objNull, [objNull]],
    ["_side", sideUnknown, [sideUnknown]],
    ["_range", AIC_INTEL_RANGE, [0]]
];

private _hostile = [west, east, independent, civilian] select { _x != _side && { (_side getFriend _x) < AIC_HOSTILE_FRIEND } };
if (isNull _observer || { _hostile isEqualTo [] }) exitWith { [] };

private _rows = [];
{
    if (!alive _x || { [_x] call AIC_fnc_scoutDrone }) then { continue };
    // [knownByGroup, knownByUnit, lastSeen, lastThreat, side, errorMargin, position, ignoreTarget (2.18+)]
    private _k = _observer targetKnowledge _x;
    if ((_k param [7, false, [false]]) isEqualTo true) then { continue };
    _rows pushBack [_k select 6, "", _k select 4, 0, _x, _k select 5, _k select 2];
    // (not "enemies only": that leaves out who was revealed but not seen yet)
} forEach (_observer targets [false, _range, _hostile]);
_rows
