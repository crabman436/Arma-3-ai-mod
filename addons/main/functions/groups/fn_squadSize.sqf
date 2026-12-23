/*
 * Name: AIC_fnc_squadSize
 * Description:
 *   The living men of a group, with those of a stored squad (record "cache",
 *   AIC_fnc_cacheGroup). Only the leader of such a squad stands there, so
 *   counting its units takes the others for dead. Whoever needs the men
 *   themselves brings them back first (AIC_fnc_setGroupSim, or
 *   AIC_fnc_uncacheGroup when the squad may stay parked).
 *
 * Parameters:
 *   0: HASHMAP - group record
 *
 * Returns:
 *   NUMBER - men
 *
 * Example:
 *   private _n = [_rec] call AIC_fnc_squadSize;
 */

params [["_rec", createHashMap, [createHashMap]]];

({alive _x} count (units (_rec getOrDefault ["group", grpNull]))) + count (_rec getOrDefault ["cache", []])
