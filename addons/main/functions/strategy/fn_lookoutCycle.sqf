/*
 * Name: AIC_fnc_lookoutCycle
 * Description:
 *   Lookouts (setting "lookouts"; once per commander cycle). A place we hold
 *   with an enemy place (his main base too: AIC_fnc_enemyBases), or an enemy seen in the last AIC_AMBUSH_SEEN s,
 *   within AIC_LOOKOUT_RANGE m and nobody known close by sends
 *   AIC_LOOKOUT_MEN men to high ground AIC_LOOKOUT_OUT m outside of it on
 *   that side, from where they see the approach (AIC_fnc_lookoutWatch). They
 *   come from the biggest squad at home there; two squads or more have to
 *   be there. The others of that squad stay at their posts and static guns
 *   (AIC_fnc_spareMen). The places nearest to the enemy come first, one team a cycle
 *   (or one search for ground that finds none), AIC_LOOKOUT_MAX in all; a
 *   place rests AIC_LOOKOUT_AGAIN s after its last one. The first ones of a
 *   place held from the start are put there (AIC_fnc_readyStart). Commander
 *   key "lookouts": objective id -> group.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - teams out
 *
 * Example:
 *   [_cmd] call AIC_fnc_lookoutCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _out = _cmd getOrDefault ["lookouts", createHashMap, true];
{
    if (isNull _y) then {_out deleteAt _x};
} forEach (+_out);
if (!(([_cmd, "lookouts"] call AIC_fnc_getSetting) isEqualTo true) || {count _out >= AIC_LOOKOUT_MAX}) exitWith {count _out};

private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _objectives = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap};
private _enemy = ((_objectives + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
}) apply {_x get "pos"};
{
    if ((_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_AMBUSH_SEEN && {!(_x getOrDefault ["airborne", false])}) then {_enemy pushBack (_x get "pos")};
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_enemy isEqualTo []) exitWith {count _out};

// the squads at home at each place
private _home = createHashMap;
{
    if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["type", ""]) isNotEqualTo "INF"} || {!((_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])}
        // (the garrison named for a place just taken, AIC_fnc_settleIn)
        || {(_x getOrDefault ["settles", -1]) > _now}) then {continue};
    private _id = _x getOrDefault ["home", ""];
    if (_id isEqualTo "") then {_id = _x getOrDefault ["objective", ""]};
    if (_id isNotEqualTo "") then {(_home getOrDefault [_id, [], true]) pushBack _x};
} forEach (values (_cmd getOrDefault ["groupData", createHashMap]));

private _order = [];
{
    private _id = _x getOrDefault ["id", ""];
    private _pos = _x getOrDefault ["pos", []];
    if ((_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side || {_id in _out} || {count _pos < 2} || {count (_home getOrDefault [_id, []]) < 2}
        || {(_now - (_x getOrDefault ["lookoutAt", -1e6])) < AIC_LOOKOUT_AGAIN} || {(_x getOrDefault ["givenUntil", -1]) > _now}) then {continue};
    private _far = _enemy apply {_x distance2D _pos};
    private _near = selectMin _far;
    if (_near < AIC_LOOKOUT_RANGE) then {_order pushBack [_near, _forEachIndex, _enemy select (_far find _near)]};
} forEach _objectives;
if (_order isEqualTo []) exitWith {count _out};
_order sort true;

{
    _x params ["", "_i", "_from"];
    private _obj = _objectives select _i;
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    if (([_cmd, _pos, _radius + AIC_LOOKOUT_OUT] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};

    // the biggest squad that can spare them
    private _best = createHashMap;
    private _bestN = AIC_LOOKOUT_MEN + AIC_TEAM_MIN_SIZE;
    {
        private _g = _x getOrDefault ["group", grpNull];
        private _l = [_g] call AIC_fnc_groupLeader;
        if (isNull _l || {(_l distance2D _pos) > _radius + 200} || {_g getVariable ["AIC_hold", false]} || {_g getVariable ["AIC_exclude", false]}
            || {_g getVariable ["AIC_noSplit", false]} || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {_x getOrDefault ["opReserve", false]}
            || {(_x getOrDefault ["role", ""]) isEqualTo "QRF"} || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {(_x getOrDefault ["teamId", 0]) > 0}
            || {count (_x getOrDefault ["recover", createHashMap]) > 0}
            || {(_x getOrDefault ["cache", []]) isEqualTo [] && {count ([_g, true] call AIC_fnc_spareMen) < AIC_LOOKOUT_MEN}}) then {continue};
        private _n = [_x] call AIC_fnc_squadSize;
        if (_n >= _bestN) then {_bestN = _n; _best = _x};
    } forEach (_home get _id);
    if (count _best == 0) then {continue};
    // (a squad on a headless client cannot be split there: next cycle)
    if !([_best, 300] call AIC_fnc_callHome) then {continue};

    // the place on that side that sees most of the ground the enemy comes over: high
    // ground is mostly, but not always, the best (it may look at the back of a ridge)
    private _dir = _pos getDir _from;
    private _ground = [];
    {
        private _d = _x;
        {
            private _p = _pos getPos [_d, _dir + _x];
            if (!surfaceIsWater _p) then {_ground pushBack [_p select 0, _p select 1, (getTerrainHeightASL _p) + 1.5]};
        } forEach [-60, -40, -20, 0, 20, 40, 60];
    } forEach ([1, 1.75, 2.5, 3.25] apply {_radius + _x * AIC_LOOKOUT_OUT});
    private _spot = [];
    private _top = -1e9;
    {
        private _a = _dir + _x;
        private _off = abs _x;
        {
            private _view = _x;
            private _to = if (_view > 0) then {_pos getPos [_radius + _view * AIC_LOOKOUT_OUT, _a]} else {[]};
            private _p = [_pos getPos [_radius + AIC_LOOKOUT_OUT, _a], 200, "1 + 3*hills + trees + forest - 3*houses - 10*sea", 0, _to] call AIC_fnc_bestPlace;
            if (_p isEqualTo [] || {isOnRoad _p} || {(_p distance2D _pos) < _radius + 100}) then {continue};
            private _eye = [_p select 0, _p select 1, (getTerrainHeightASL _p) + 1];
            private _sees = ({!(terrainIntersectASL [_eye, _x])} count _ground) / ((count _ground) max 1);
            private _score = 100 * _sees + 0.2 * (((getTerrainHeightASL _p) - (getTerrainHeightASL _pos)) min 50) - 0.1 * _off;
            if (_score > _top) then {_top = _score; _spot = _p};
        } forEach [2, 0];
    } forEach [0, 30, -30, 55, -55];
    // (10 searches of the terrain: the next place in the next cycle)
    if (_spot isEqualTo []) then {_obj set ["lookoutAt", _now]; break};

    // not the ones the squad needs most: sentries, medic, engineer, launchers
    private _squad = _best get "group";
    [_cmd, _squad, false] call AIC_fnc_setGroupSim;
    private _men = ([_squad, true] call AIC_fnc_spareMen) apply {
        [parseNumber (_x getVariable ["AIC_sentry", false]), parseNumber (_x getUnitTrait "medic") + parseNumber (_x getUnitTrait "engineer") + parseNumber (secondaryWeapon _x isNotEqualTo ""), random 1, _x]
    };
    _men sort true;
    // (the others stay where they are)
    private _team = [_cmd, _squad, 2, (_men select [0, AIC_LOOKOUT_MEN]) apply {_x select 3}, true] call AIC_fnc_splitGroup;
    _obj set ["lookoutAt", _now];
    if (_team isEqualTo []) then {continue};
    private _g = _team select 0;
    private _rec = (_cmd get "groupData") getOrDefault [hashValue _g, createHashMap];
    [_g, false] call AIC_fnc_setMarch;
    [_g, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
    [_g, "setCombatMode", "GREEN"] call AIC_fnc_do;
    [_g, "setSpeedMode", "NORMAL"] call AIC_fnc_do;
    // (as AIC_fnc_lookoutWatch places them)
    private _there = (_obj getOrDefault ["readyUntil", -1]) > _now
        && {[_g, (units _g) apply {_spot getPos [4 * ((units _g) find _x), (_spot getDir _from) + 90]}, _from] call AIC_fnc_putInPlace};
    private _wp = _g addWaypoint [_spot, 0];
    _wp setWaypointType "MOVE";
    _wp setWaypointCompletionRadius 10;
    [_g, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    {_rec set _x} forEach [
        ["task", "LOOKOUT"], ["taskPos", _spot], ["taskTime", _now], ["objective", _id], ["home", _id],
        ["lastPos", getPosATL leader _g], ["lastMoveTime", _now], ["vehPosts", false],
        // (they go back to their squad when they have had enough: AIC_fnc_teamGoesHome)
        ["sentOut", [_rec getOrDefault ["teamId", 0], _id, -1]]
    ];
    _out set [_id, _g];
    [_cmd, _g, _id, _spot, _from] spawn AIC_fnc_lookoutWatch;
    ["%1: %2 men %6 as lookouts %3 m from '%4', %5 m above it", [
        _side, count units _g, round (_spot distance2D _pos), _id, round ((getTerrainHeightASL _spot) - (getTerrainHeightASL _pos)),
        ["go out", "are there from the start"] select _there
    ]] call AIC_fnc_log;
    break;
} forEach _order;

count _out
