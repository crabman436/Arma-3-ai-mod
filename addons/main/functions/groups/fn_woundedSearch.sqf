/*
 * Name: AIC_fnc_woundedSearch
 * Description:
 *   Sends somebody from farther away to badly wounded men who have nobody
 *   within AIC_WOUND_HELP m (server; setting "woundedSearch"; from
 *   AIC_fnc_woundedCycle, which looks after all the others). In an attack
 *   the squads move on, and in a town the next squad of the garrison often
 *   stands 200 m away: without this those men bleed to death.
 *   For a man who has lain there for AIC_WOUND_FAR_AFTER s:
 *     - one of his own squad within AIC_WOUND_FAR_OWN m, whatever it does
 *       (not in an assault, only while it waits in the assembly area; not in
 *       a vehicle, not falling back), or
 *     - one of another squad within AIC_WOUND_FAR m that has no task but to
 *       hold, patrol or wait, and is not on its way to its place.
 *   Neither the wounded man nor the way to him may be in a place the enemy
 *   holds. One helper for one man at a time.
 *   A medic is worth AIC_WOUND_FAR_MEDIC m of way: he gets the man on his
 *   feet, anybody else can only bandage him (AIC_fnc_treatMan).
 *   Never from a squad hit in the last AIC_WOUND_FAR_CALM s, with fewer than
 *   AIC_WOUND_FAR_MEN men fit, with a man out helping already, or told to
 *   stay ("AIC_hold"), nor a man on his way to his post; never with an enemy
 *   seen in the last AIC_EST_FRESH s within AIC_WOUND_FAR_DANGER m of the
 *   wounded or of the middle of the way; AIC_WOUND_FAR_TRIES times for one man at most (entry keys "searchAt",
 *   "searches"). How each way ended: entry key "tripEnd" (AIC_fnc_treatMan).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *   1: ARRAY   - entries of the commander's "wounded" list, bleeding, nobody
 *                near them
 *
 * Returns:
 *   NUMBER - men sent
 *
 * Example:
 *   [_cmd, _alone] call AIC_fnc_woundedSearch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_alone", [], [[]]]];

if (!isServer || {_alone isEqualTo []}) exitWith {0};
if !(([_cmd, "woundedSearch"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};
private _now = time;
// (not AIC_fnc_nearestThreat: an enemy who has left stays at his last place there for minutes)
private _seen = ((_cmd getOrDefault ["knownEnemies", []]) select {
    (_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_EST_FRESH && {count (_x getOrDefault ["pos", []]) >= 2}
}) apply {_x get "pos"};
private _fnc_danger = {
    params ["_p"];
    (_seen findIf {(_x distance2D _p) < AIC_WOUND_FAR_DANGER}) >= 0
};
private _todo = _alone select {
    (_now - (_x get "since")) > AIC_WOUND_FAR_AFTER && {(_now - (_x getOrDefault ["searchAt", -1e6])) > AIC_WOUND_FAR_AFTER}
    && {(_x getOrDefault ["searches", 0]) < AIC_WOUND_FAR_TRIES} && {!([getPosATL (_x get "unit")] call _fnc_danger)}
};
if (_todo isEqualTo []) exitWith {0};

// the squads that can spare one: [group, where, men, only for its own wounded]
private _squads = [];
{
    private _rec = _x;
    private _g = _rec getOrDefault ["group", grpNull];
    private _type = _rec getOrDefault ["type", ""];
    // (a tank with a squad in its group: more men than its crews)
    if (isNull _g || {!(_type in ["INF", "MOTOR", "MECH"] || {_type isEqualTo "ARMOR" && {({alive _x} count (units _g)) > AIC_CREW_MEN * ((count (_rec getOrDefault ["ownVehicles", []])) max 1)}})}
        || {(_now - (_rec getOrDefault ["lastHit", -1e6])) < AIC_WOUND_FAR_CALM}
        || {(_rec getOrDefault ["cache", []]) isNotEqualTo []} || {(_rec getOrDefault ["task", ""]) in ["TRANSPORTED", "RETREAT"]}
        || {(_rec getOrDefault ["task", ""]) isEqualTo "ATTACK" && {!((_rec getOrDefault ["staged", false]) isEqualTo true)}}
        || {!([_g] call AIC_fnc_mayTake)} || {_g getVariable ["AIC_resettle", false]}) then {continue};
    private _l = [_g, false] call AIC_fnc_groupLeader;
    if (isNull _l || {(_todo findIf {((_x get "unit") distance2D _l) < AIC_WOUND_FAR + 100}) < 0}) then {continue};
    private _able = (units _g) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}};
    if (count _able < AIC_WOUND_FAR_MEN || {(_able findIf {_x getVariable ["AIC_helping", false] || {isPlayer _x}}) >= 0}) then {continue};
    private _own = !((_rec getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]) || {_g getVariable ["AIC_marching", false]};
    private _settled = (_rec getOrDefault ["garrisonDone", false]) isEqualTo true;
    // (not the man who takes up mines: AIC_fnc_clearMines)
    private _clears = if ((_rec getOrDefault ["task", ""]) isEqualTo "CLEAR") then {_rec getOrDefault ["clearMan", objNull]} else {objNull};
    _squads pushBack [_g, _able select {
        isNull objectParent _x && {_x isNotEqualTo _l} && {_x isNotEqualTo _clears} && {!(_x getVariable ["AIC_sentry", false])} && {isNull (_x getVariable ["AIC_gunnerOf", objNull])}
        && {_settled || {(_x getVariable ["AIC_garrisonPos", []]) isEqualTo (_x getVariable ["AIC_garrisonHalt", []])}}
    }, _own];
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));
if (_squads isEqualTo []) exitWith {0};

private _enemy = [_cmd] call AIC_fnc_enemyPlaces;
// does the way from one point to the other touch a place the enemy holds
private _fnc_through = {
    params ["_a", "_b"];
    private _way = [(_b select 0) - (_a select 0), (_b select 1) - (_a select 1), 0];
    private _len = (_way vectorDotProduct _way) max 1;
    (_enemy findIf {
        _x params ["_p", "_r"];
        private _to = [(_p select 0) - (_a select 0), (_p select 1) - (_a select 1), 0];
        private _k = (((_to vectorDotProduct _way) / _len) max 0) min 1;
        (_to distance2D (_way vectorMultiply _k)) < _r
    }) >= 0
};
private _sent = 0;
{
    private _e = _x;
    private _u = _e get "unit";
    private _best = objNull;
    private _bestScore = 1e9;
    {
        _x params ["_g", "_men", "_own"];
        private _his = _g isEqualTo (_e get "group");
        if (_own && {!_his}) then {continue};
        private _reach = [AIC_WOUND_FAR, AIC_WOUND_FAR_OWN] select _own;
        {
            private _d = _x distance2D _u;
            if (_d > _reach) then {continue};
            private _score = _d + ([AIC_WOUND_FAR_MEDIC, 0] select (_x getUnitTrait "medic")) + ([50, 0] select _his);
            if (_score < _bestScore) then {_bestScore = _score; _best = _x};
        } forEach _men;
    } forEach _squads;
    if (isNull _best || {[(getPosATL _best vectorAdd getPosATL _u) vectorMultiply 0.5] call _fnc_danger}
        || {[getPosATL _best, getPosATL _u] call _fnc_through}) then {continue};
    _e set ["searchAt", _now];
    _e set ["searches", (_e getOrDefault ["searches", 0]) + 1];
    private _from = group _best;
    _squads = _squads select {(_x select 0) isNotEqualTo _from};
    _best setVariable ["AIC_helping", true];
    ["%1: %2 of %3 goes %4 m to a wounded man of %5 at %6", [_cmd getOrDefault ["side", sideUnknown], ["a man", "the medic"] select (_best getUnitTrait "medic"), groupId _from,
        round (_best distance2D _u), _e getOrDefault ["squad", ""], mapGridPosition _u]] call AIC_fnc_log;
    [_cmd, _e, _best, _best getUnitTrait "medic"] spawn AIC_fnc_treatMan;
    _sent = _sent + 1;
} forEach _todo;
_sent
