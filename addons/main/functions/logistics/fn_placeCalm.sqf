/*
 * Name: AIC_fnc_placeCalm
 * Description:
 *   Has it been quiet at a place of ours for long enough to go off duty?
 *   The side holds it, no alarm there for AIC_LIFE_CALM s and no enemy known
 *   within AIC_LIFE_THREAT m.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: STRING  - objective id
 *
 * Returns:
 *   BOOL
 *
 * Example:
 *   if ([_cmd, "MARKER_Neochori"] call AIC_fnc_placeCalm) then {...};
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_id", "", [""]]];

private _obj = [_cmd, _id] call AIC_fnc_getObjective;
count _obj > 0 && {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo (_cmd getOrDefault ["side", civilian])}
&& {(time - (_obj getOrDefault ["alarmTime", -1e6])) > AIC_LIFE_CALM} && {(time - (_obj getOrDefault ["alertTime", -1e6])) > AIC_LIFE_CALM}
&& {([_cmd, _obj get "pos", AIC_LIFE_THREAT] call AIC_fnc_nearestThreat) isEqualTo []}
