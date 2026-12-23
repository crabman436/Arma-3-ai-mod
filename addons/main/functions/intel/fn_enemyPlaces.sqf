/*
 * Name: AIC_fnc_enemyPlaces
 * Description:
 *   The places the commander knows an enemy holds (objective "owner", and
 *   the enemy's main base: AIC_fnc_enemyBases), as circles to keep out of. A place he attacks counts too while nobody has
 *   seen who holds it (owner unknown, an assault on it in "assaults"): the
 *   road to the assembly area on its far side would lead right through it.
 *   Squads are not set down and do not assemble in
 *   front of one on their way to another (AIC_fnc_orderTransport,
 *   AIC_fnc_assaultFor).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: NUMBER  - distance to keep from the edge of a place (m)
 *   2: STRING  - (optional) objective id left out: the target, default ""
 *
 * Returns:
 *   ARRAY - [position, radius + distance] each
 *
 * Example:
 *   private _places = [_cmd, AIC_PLACE_KEEP_OFF, _objective] call AIC_fnc_enemyPlaces;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_keep", 0, [0]], ["_but", "", [""]]];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _assaults = _cmd getOrDefault ["assaults", createHashMap];
private _out = [];
{
    if !(_x isEqualType createHashMap) then {continue};
    private _owner = _x getOrDefault ["owner", sideUnknown];
    private _pos = _x getOrDefault ["pos", []];
    if !(_owner isEqualTo sideUnknown && {(_x getOrDefault ["id", ""]) in _assaults}) then {
        if !(_owner in [west, east, independent]) then {continue};
        if (_owner isEqualTo _side || {(_side getFriend _owner) >= AIC_HOSTILE_FRIEND}) then {continue};
    };
    if ((_x getOrDefault ["id", ""]) isEqualTo _but || {count _pos < 2}) then {continue};
    _out pushBack [_pos, (_x getOrDefault ["radius", 300]) + _keep];
} forEach ((_cmd getOrDefault ["objectives", []]) + ([_cmd] call AIC_fnc_enemyBases));
_out
