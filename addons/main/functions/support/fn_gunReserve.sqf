/*
 * Name: AIC_fnc_gunReserve
 * Description:
 *   While an assault is forming up (state "STAGE"), the guns that reach its
 *   place keep the shells for the fire before it (setting
 *   "gunsKeepReserve"): AIC_PREP_FIRE_ROUNDS a gun, until that fire has come
 *   ("prepShot"). Without it a battery spent its last shells on whatever was
 *   seen, and the assault went in without any. The rest is free for other
 *   targets. AIC_fnc_supportCycle, AIC_fnc_counterBattery and
 *   AIC_fnc_airDefenceCycle ask; for the enemy at a place of ours the guns
 *   fire all they have. Counted over the battery: a gun that is nearly empty
 *   fires what it has, the others keep theirs.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - the battery
 *
 * Returns:
 *   NUMBER - high explosive rounds each of its guns can fire at something
 *            else, on average (whole rounds); 1e6 when nothing is kept
 *
 * Example:
 *   private _spare = [_cmd, _battery] call AIC_fnc_gunReserve;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]]];

if (count _cmd == 0 || {isNull _group} || {!(([_cmd, "gunsKeepReserve"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {1e6};
private _places = ((values (_cmd getOrDefault ["assaults", createHashMap])) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["state", ""]) isEqualTo "STAGE"} && {!("prepShot" in _x)} && {count (_x getOrDefault ["pos", []]) >= 2}
}) apply {_x get "pos"};
if (_places isEqualTo []) exitWith {1e6};
// (out of its range: that assault gets nothing from it anyway)
if ((_places findIf {([_group, false, "HE", _x] call AIC_fnc_artyGuns) isNotEqualTo []}) < 0) exitWith {1e6};
private _left = ([_group, false, "HE"] call AIC_fnc_artyGuns) apply {[_x select 0, "HE"] call AIC_fnc_gunRounds};
private _sum = 0;
{_sum = _sum + _x} forEach _left;
(floor (_sum / ((count _left) max 1)) - AIC_PREP_FIRE_ROUNDS) max 0
