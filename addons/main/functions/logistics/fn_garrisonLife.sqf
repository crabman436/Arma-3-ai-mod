/*
 * Name: AIC_fnc_garrisonLife
 * Description:
 *   Off duty in a garrison (server; setting "garrisonLife"; once per
 *   commander cycle, after AIC_fnc_garrisonCycle). A squad that holds a
 *   place where it has been quiet for AIC_LIFE_CALM s, with no enemy known
 *   within AIC_LIFE_THREAT m, keeps half of its men at their posts; the
 *   others are off duty for AIC_LIFE_SHIFT s, then they change over. Sentries,
 *   gunners and the leader always stay. Of each place one pair walks the
 *   streets (objective key "lifePatrol": its script). What the men do and
 *   how they get back to their posts at an alarm: AIC_fnc_lifeWatch.
 *   Only for places with a player within "garrisonLifeRange" m (0: all of
 *   them); nobody else would see it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - squads that sent men off duty in this cycle
 *
 * Example:
 *   [_cmd] call AIC_fnc_garrisonLife;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {!(([_cmd, "garrisonLife"] call AIC_fnc_getSetting) isEqualTo true)}) exitWith {0};
private _range = [_cmd, "garrisonLifeRange"] call AIC_fnc_getSetting;
private _players = [];
if (_range > 0 && {allPlayers isNotEqualTo []}) then {
    _players = ((allPlayers - (entities "HeadlessClient_F")) select {alive _x}) apply {getPosATL _x};
};
if (_range > 0 && {_players isEqualTo []}) exitWith {0};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _calmAt = createHashMap;
private _queued = createHashMap;
private _sent = 0;
{
    private _rec = _x;
    if (!(_rec isEqualType createHashMap) || {(_rec getOrDefault ["type", ""]) isNotEqualTo "INF"} || {(_rec getOrDefault ["task", ""]) isNotEqualTo "DEFEND"}
        || {!((_rec getOrDefault ["garrisonDone", false]) isEqualTo true)} || {(_rec getOrDefault ["townJob", []]) isNotEqualTo []}
        || {count (_rec getOrDefault ["recover", createHashMap]) > 0}
        || {(_now - (_rec getOrDefault ["lastEngaged", -1e6])) < AIC_LIFE_CALM}
        || {(_now - (_rec getOrDefault ["lifeTime", -1e6])) < AIC_LIFE_PAUSE}) then {continue};
    private _g = _rec getOrDefault ["group", grpNull];
    if (isNull _g || {!isNull (_g getVariable ["AIC_life", scriptNull])} || {_g getVariable ["AIC_hold", false]}
        || {(_rec getOrDefault ["garrisonToken", -1]) isNotEqualTo (_g getVariable ["AIC_orderToken", 0])}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {!simulationEnabled _l}) then {continue};
    if (_range > 0 && {(_players findIf {(_x distance2D _l) < _range}) < 0}) then {continue};
    private _id = _rec getOrDefault ["objective", ""];
    if !(_id in _calmAt) then {
        private _obj = [_cmd, _id] call AIC_fnc_getObjective;
        _calmAt set [_id, count _obj > 0 && {(_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side}
            && {(_now - (_obj getOrDefault ["alarmTime", -1e6])) > AIC_LIFE_CALM} && {(_now - (_obj getOrDefault ["alertTime", -1e6])) > AIC_LIFE_CALM}
            && {([_cmd, _obj get "pos", AIC_LIFE_THREAT] call AIC_fnc_nearestThreat) isEqualTo []}];
        if (count _queued == 0) then {_queued = [_cmd] call AIC_fnc_queuedGroups};
    };
    if (!(_calmAt get _id) || {(hashValue _g) in _queued}) then {continue};

    // the men at their posts, every second one is off duty, the other half next time
    private _men = (units _g) select {
        alive _x && {isNull objectParent _x} && {_x isNotEqualTo _l} && {!isPlayer _x} && {!captive _x}
        && {!(_x getVariable ["AIC_sentry", false])} && {(_x getVariable ["AIC_garrisonSpot", []]) isNotEqualTo []}
        && {(_x getVariable ["AIC_garrisonPos", []]) isEqualTo []} && {(_x getVariable ["AIC_down", -1]) < 0}
        && {!(_x getVariable ["AIC_helping", false])}
    };
    if (count _men < 2) then {continue};
    private _shift = _rec getOrDefault ["lifeShift", 0];
    _rec set ["lifeShift", 1 - _shift];
    private _off = [];
    {if (_forEachIndex % 2 == _shift) then {_off pushBack _x}} forEach _men;
    private _obj = [_cmd, _id] call AIC_fnc_getObjective;
    private _pair = [];
    if (count _off >= 3 && {isNull (_obj getOrDefault ["lifePatrol", scriptNull])}) then {
        _pair = _off select [0, 2];
        _off = _off - _pair;
    };
    private _script = [_cmd, _g, _off, _pair, _id, _g getVariable ["AIC_orderToken", 0]] spawn AIC_fnc_lifeWatch;
    _g setVariable ["AIC_life", _script];
    if (_pair isNotEqualTo []) then {_obj set ["lifePatrol", _script]};
    _sent = _sent + 1;
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

if (_sent > 0) then {["%1: the watch changes in %2 garrison squads", [_side, _sent]] call AIC_fnc_log};
_sent
