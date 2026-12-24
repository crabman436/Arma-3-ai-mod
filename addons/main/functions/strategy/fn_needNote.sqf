/*
 * Name: AIC_fnc_needNote
 * Description:
 *   What the power an assault needs ("attackNeed") is made of, as a line for
 *   the log: AIC_fnc_assaultCycle writes it when an assault is not strong
 *   enough yet and when one starts, so that the log can be held against who
 *   was really there. Only reads.
 *   The enemy power the need was worked out from (objective "needFrom", set
 *   with "attackNeed" by AIC_fnc_buildTargets or AIC_fnc_helpCycle in the same
 *   cycle) is split into parts that add up to it:
 *     - seen within AIC_EST_FRESH s inside the objective's radius
 *     - the same within AIC_OBJ_THREAT_RANGE m around that
 *     - older sightings (and aircraft) within that range that are still counted
 *     - farther out, but of a group of enemies (AIC_fnc_clusterThreats) whose
 *       middle is within that range
 *     - remembered: what is left of what was seen before ("estPower")
 *     - assumed: a garrison nobody has seen (AIC_fnc_lostTo and the like)
 * Parameters:
 *   0: HASHMAP - commander
 *   1: HASHMAP - objective
 * Returns: STRING - the line without the side and the name, "" when nothing was worked out
 * Example: private _note = [_cmd, _obj] call AIC_fnc_needNote;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_obj", createHashMap, [createHashMap]]];

private _from = _obj getOrDefault ["needFrom", []];
if (count _from < 6) exitWith { "" };
_from params ["_who", "_known", "_threat", "_est", "_factor", "_inside"];

private _pos = _obj get "pos";
private _radius = _obj getOrDefault ["radius", 300];
private _in = 0;
private _near = 0;
private _old = 0;
{
    if (_x isEqualType createHashMap) then {
        private _p = _x getOrDefault ["power", 0];
        private _d = (_x getOrDefault ["pos", [-1e6, -1e6]]) distance2D _pos;
        // (what AIC_fnc_updateObjectives takes for a current sighting)
        private _fresh = (time - (_x getOrDefault ["lastSeen", -1e6])) <= AIC_EST_FRESH
            && { !((_x getOrDefault ["airborne", false]) isEqualTo true) } && { !((_x getOrDefault ["type", ""]) in ["HELI", "PLANE"]) };
        switch (true) do {
            case (_d > _radius + AIC_OBJ_THREAT_RANGE): {};
            case (!_fresh): { _old = _old + _p };
            case (_d <= _radius): { _in = _in + _p };
            default { _near = _near + _p };
        };
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);

// (the largest of them counts, so each part is what it adds to the ones before)
private _sum = _in + _near;
private _parts = [_threat min (_sum + _old), _threat, _est, _known] apply {
    private _more = (_x - _sum) max 0;
    _sum = _sum + _more;
    _more
};
format ["%1 needed for %2 known x %3%4: seen in it %5, near it %6, older %7, farther out %8, remembered %9, assumed %10 (%11)",
    (_obj getOrDefault ["attackNeed", 0]) toFixed 1, _known toFixed 1, _factor toFixed 2,
    ["", format [", less %1 for ours inside", _inside toFixed 1]] select (_inside > 0),
    _in toFixed 1, _near toFixed 1, (_parts select 0) toFixed 1, (_parts select 1) toFixed 1, (_parts select 2) toFixed 1, (_parts select 3) toFixed 1, _who
]
