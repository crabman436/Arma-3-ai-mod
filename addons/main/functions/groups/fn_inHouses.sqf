/*
 * Name: AIC_fnc_inHouses
 * Description:
 *   Whether an infantry squad fights from the houses of its own place
 *   (setting "holdHouses"): it DEFENDs a place its side holds, or that is
 *   fought over and was its side's, and at least AIC_HOLDOUT_POSTS of its
 *   living men are at their position in a building or on a static weapon,
 *   or were within the last AIC_HOLDOUT_MOVE s (record "housedAt": the way
 *   from one block to the next).
 *   Such a squad takes losses better (AIC_fnc_updateGroups) and does not
 *   run over the fields when it breaks (AIC_fnc_holdOut). Never for a squad
 *   with a player in it or one the mission maker holds ("AIC_hold").
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the squad
 *   2: HASHMAP - its record
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   private _housed = [_cmd, _group, _rec] call AIC_fnc_inHouses;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [
    ["_cmd", createHashMap, [createHashMap]],
    ["_group", grpNull, [grpNull]],
    ["_rec", createHashMap, [createHashMap]]
];

if (isNull _group || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"} || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"}
    || {_group getVariable ["AIC_hold", false]}) exitWith {false};
if !(([_cmd, "holdHouses"] call AIC_fnc_getSetting) isEqualTo true) exitWith {false};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _obj = [_cmd, _rec getOrDefault ["objective", ""]] call AIC_fnc_getObjective;
private _owner = _obj getOrDefault ["owner", sideUnknown];
if (count _obj == 0 || {
    !(_owner isEqualTo _side || {_owner isEqualTo sideUnknown && {(_obj getOrDefault ["prevOwner", sideUnknown]) isEqualTo _side}})
}) exitWith {false};

private _men = (units _group) select {alive _x};
if (_men isEqualTo [] || {(_men findIf {isPlayer _x}) >= 0}) exitWith {false};
private _in = {
    private _v = objectParent _x;
    if (isNull _v) then {
        private _p = _x getVariable ["AIC_buildingPos", []];
        count _p >= 3 && {((getPosATL _x) vectorDistance _p) < AIC_HOLDOUT_AT_POST}
    } else {
        _v isKindOf "StaticWeapon"
    }
} count _men;

if (_in >= AIC_HOLDOUT_POSTS * count _men) exitWith {_rec set ["housedAt", time]; true};
(time - (_rec getOrDefault ["housedAt", -1e6])) < AIC_HOLDOUT_MOVE
