/*
 * Name: AIC_fnc_enemyBases
 * Description:
 *   The main bases of the other side as every staff knows them from the map
 *   (setting "knowEnemyBases"): where they are and how big, not who is there. A
 *   commander's own list of objectives has only his own bases, so without this
 *   he does not know where the enemy comes from until somebody has been seen. The main
 *   base is the enemy commander's "BASE_HQ", and only one the mission maker has
 *   put on the map with a base marker (commander key "hqOnMap"): an HQ worked
 *   out from where the troops stand would give those away.
 *   Left out: a base its owner has lost, and one that lies in an objective of the
 *   commander's own list whose owner is known (that one counts already, or is his).
 *   The records are for looking and going round (AIC_fnc_enemyPlaces, lookouts,
 *   ambushes, the side a place digs in on); nothing is attacked because of them.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   ARRAY - records with "id" (of the objective it lies in, else
 *           "HQ_<side>"), "name", "pos", "radius" and "owner", as in "objectives"
 *
 * Example:
 *   private _places = (_cmd get "objectives") + ([_cmd] call AIC_fnc_enemyBases);
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (count _cmd == 0 || {isNil "AIC_ns"} || {!(([_cmd, "knowEnemyBases"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {[]};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _out = [];
{
    private _foe = _x;
    if (_foe isEqualTo _side || {(_side getFriend _foe) >= AIC_HOSTILE_FRIEND} || {!((_y getOrDefault ["hqOnMap", false]) isEqualTo true)}) then {continue};
    private _base = [_y, AIC_BASE_ID] call AIC_fnc_getObjective;
    private _pos = _base getOrDefault ["pos", []];
    if (count _pos < 2 || {(_base getOrDefault ["owner", _foe]) isNotEqualTo _foe}) then {continue};
    private _radius = _base getOrDefault ["radius", 300];
    private _id = format ["HQ_%1", _foe];
    private _listed = false;
    {
        if (_x isEqualType createHashMap && {((_x getOrDefault ["pos", [-1e6, -1e6, 0]]) distance2D _pos) < (_radius max (_x getOrDefault ["radius", 300]))}) then {
            if ((_x getOrDefault ["owner", sideUnknown]) isNotEqualTo sideUnknown) then {_listed = true; break};
            _id = _x getOrDefault ["id", _id];
        };
    } forEach (_cmd getOrDefault ["objectives", []]);
    if (_listed) then {continue};
    _out pushBack createHashMapFromArray [["id", _id], ["name", _base getOrDefault ["name", _id]], ["pos", [_pos select 0, _pos select 1, 0]], ["radius", _radius], ["owner", _foe]];
} forEach (AIC_ns getOrDefault ["commanders", createHashMap]);
_out
