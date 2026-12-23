/*
 * Name: AIC_fnc_availableGroups
 * Description:
 *   Returns the commander's groups that can be given a manoeuvre task:
 *     - group not null and has alive units
 *     - record task is not "RETREAT", "TRANSPORT", "TRANSPORTED", "RTB" or
 *       "RECON" (retreating groups, groups owned by the transport system,
 *       groups watching an objective)
 *     - not broken: with setting "useMorale", record "brokenUntil" is not
 *       later than now (a group whose morale broke stays out of the fight)
 *     - record strength is above setting "retreatThreshold"
 *     - it does not hold a place it has just taken (record
 *       "consolidateUntil"), nor is it still on its way (task ATTACK) into
 *       one taken less than AIC_CONSOLIDATE s ago (unless the place has its
 *       garrison and the group is still outside: record "passes"), nor is it one
 *       of the garrison named for it (record "settles", AIC_fnc_settleIn; the others
 *       there, "rests", are free, also on their way in)
 *     - record "transportOnly" is not true (unarmed vehicle crews are left
 *       to the transport system)
 *     - type filter: if a non-empty types array is given, only groups whose
 *       record type is in it; otherwise every type except "STATIC" and "ARTY".
 *     - not a base's quick-reaction force (record "role" "QRF", set by
 *       AIC_fnc_garrisonCycle while settings "useQRF" and "manageGarrisons"
 *       are on), unless param 2 is true: AIC_fnc_allocateForces takes the
 *       QRF only for DEFEND targets near its base and filters it itself.
 *     - no broken group on its way home (record "recover", unless it is fit
 *       again: "fit", AIC_fnc_backToFight), none that is out of
 *       ammunition, no help that gathers outside a place that is fought over
 *       (record "helpFor", AIC_fnc_helpCycle)
 *   Groups without a record are ignored.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - (optional) allowed type strings, e.g. ["HELI","PLANE"]. Default: []
 *   2: BOOL    - (optional) include quick-reaction forces. Default: false
 *
 * Returns:
 *   ARRAY - groups, sorted by descending power
 *
 * Example:
 *   private _ground = [_commander] call AIC_fnc_availableGroups;
 *   private _air = [_commander, ["HELI", "PLANE"]] call AIC_fnc_availableGroups;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_commander", createHashMap, [createHashMap]],
    ["_types", [], [[]]],
    ["_includeQRF", false, [false]]
];

if (count _commander == 0) exitWith {[]};

private _groups = _commander getOrDefault ["groups", []];
private _groupData = _commander getOrDefault ["groupData", createHashMap];
if (_groups isEqualTo [] || {!(_groupData isEqualType createHashMap)}) exitWith {[]};

private _threshold = [_commander, "retreatThreshold"] call AIC_fnc_getSetting;

private _excludedTasks = ["RETREAT", "TRANSPORT", "TRANSPORTED", "RTB", "RECON", "SUPPORT", "SUPPLY", "RESUPPLY", "TOW", "AMBUSH", "FEINT", "COVER", "SEARCH", "ESCORT", "LOOKOUT", "STAFF", "PURSUE", "CLEAR"];
private _useMorale = ([_commander, "useMorale"] call AIC_fnc_getSetting) isEqualTo true;
// a base's quick-reaction force is kept for the base (AIC_fnc_garrisonCycle)
private _skipQRF = !_includeQRF
    && {([_commander, "useQRF"] call AIC_fnc_getSetting) isEqualTo true}
    && {([_commander, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true};

private _upperTypes = _types apply {toUpperANSI _x};
private _useFilter = _upperTypes isNotEqualTo [];

private _result = [];
{
    private _grp = _x;
    if (!isNull _grp && {({alive _x} count (units _grp)) > 0}) then {
        private _record = _groupData getOrDefault [hashValue _grp, createHashMap];
        if (count _record > 0) then {
            private _type = _record getOrDefault ["type", "INF"];
            private _task = _record getOrDefault ["task", "IDLE"];
            private _strength = _record getOrDefault ["strength", 1];

            private _typeOk = if (_useFilter) then {
                _type in _upperTypes
            } else {
                !(_type in ["STATIC", "ARTY"])
            };

            // transport-only crews (trucks, transport helicopters) carry others, they never attack or defend
            private _transportOnly = (_record getOrDefault ["transportOnly", false]) isEqualTo true;
            // neither do anti-air vehicles
            private _antiAir = (_record getOrDefault ["antiAir", false]) isEqualTo true;
            // a broken group (AIC_fnc_updateGroups) is out of the fight for a while
            private _broken = _useMorale && {
                private _until = _record getOrDefault ["brokenUntil", -1];
                _until isEqualType 0 && {_until > time}
            };
            private _qrf = _skipQRF && {(_record getOrDefault ["role", ""]) isEqualTo "QRF"};
            // a broken group on its way home (AIC_fnc_recoverCycle) is nobody's
            // (unless it is fit again and waits for an order: AIC_fnc_backToFight)
            private _recover = _record getOrDefault ["recover", createHashMap];
            private _recovering = (count _recover > 0 && {!("fit" in _recover)})
                // nor is one that has hardly a round left (AIC_fnc_squadAmmoCycle)
                || {(_record getOrDefault ["ammo", 1]) < AIC_AMMO_OUT}
                // nor help that gathers outside a place that is fought over (AIC_fnc_helpCycle)
                || {(_record getOrDefault ["helpFor", ""]) isNotEqualTo ""}
                // nor one that holds out in its houses (AIC_fnc_holdOut)
                || {"holdOut" in _record};
            // just took a place (or is taking it this very cycle): it holds it first.
            // One still far out by then need not walk in before it gets another job,
            // unless it is to be the garrison ("stays", AIC_fnc_briefHolders). One outside a place
            // that has its garrison goes on at once ("passes", there too)
            private _consolidating = (_record getOrDefault ["consolidateUntil", -1]) > time || {(_record getOrDefault ["settles", -1]) > time}
                || {_task isEqualTo "ATTACK" && {(_record getOrDefault ["passes", ""]) isNotEqualTo (_record getOrDefault ["objective", ""])} && {(_record getOrDefault ["rests", -1]) <= time} && {
                    private _obj = [_commander, _record getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
                    (_obj getOrDefault ["owner", sideUnknown]) isEqualTo (_commander getOrDefault ["side", sideUnknown])
                        && {(time - (_obj getOrDefault ["takenTime", -1e6])) < ([AIC_CONSOLIDATE, AIC_CONSOLIDATE_WORN] select ((_record getOrDefault ["stays", ""]) isEqualTo (_record getOrDefault ["objective", ""])))}
                }};
            if (_typeOk && {!_qrf} && {!_recovering} && {!_consolidating} && {!_transportOnly} && {!_antiAir} && {!_broken} && {!(_task in _excludedTasks)} && {_strength > _threshold}) then {
                _result pushBack [_record getOrDefault ["power", 0], _forEachIndex];
            };
        };
    };
} forEach _groups;

// Sort [power, index] pairs only (numbers), then map back to groups
_result sort false;

_result apply {_groups select (_x select 1)}
