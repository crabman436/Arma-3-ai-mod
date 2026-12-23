/*
 * Name: AIC_fnc_holdPost
 * Description:
 *   The place a group told to hold (group variable "AIC_hold") must not leave:
 *   where it stood when the commander first saw it (record "holdPost",
 *   AIC_fnc_holdPosts). AIC_fnc_issueOrder turns every order that would take it
 *   somewhere else into DEFEND there.
 *   None while the group has had enough: broken, being taken home
 *   (AIC_fnc_recoverCycle), or down to "retreatThreshold". It goes back to its
 *   post when it is fit again.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: GROUP   - group
 *   2: HASHMAP - its group record
 *
 * Returns:
 *   ARRAY - [x, y, 0], [] when it is not tied to a post (now)
 *
 * Example:
 *   private _post = [_cmd, _group, _record] call AIC_fnc_holdPost;
 */

params [["_cmd", createHashMap, [createHashMap]], ["_group", grpNull, [grpNull]], ["_rec", createHashMap, [createHashMap]]];

private _post = _rec getOrDefault ["holdPost", []];
if (_post isEqualTo [] || {isNull _group} || {!((_group getVariable ["AIC_hold", false]) isEqualTo true)}) exitWith {[]};
if (count (_rec getOrDefault ["recover", createHashMap]) > 0 || {"holdOut" in _rec}
    || {(_rec getOrDefault ["brokenUntil", -1]) > time}
    || {(_rec getOrDefault ["strength", 1]) <= ([_cmd, "retreatThreshold"] call AIC_fnc_getSetting)}) exitWith {[]};
+_post
