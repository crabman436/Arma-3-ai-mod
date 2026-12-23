/*
 * Name: AIC_fnc_ambushCycle
 * Description:
 *   Ambushes and mines (settings "ambushes", "layMines"). A place we hold
 *   with an enemy place (or an enemy seen in the last AIC_AMBUSH_SEEN s)
 *   within AIC_AMBUSH_RANGE m and no enemy known close by
 *   sends a team out to lie in wait at the road they would come by
 *   (AIC_fnc_wayIn, AIC_fnc_orderAmbush). It comes from the squads at home
 *   there when these are AIC_AMBUSH_SQUADS or more: half of the smallest one
 *   (AIC_fnc_spareMen, AIC_fnc_splitGroup), with one man in it who takes on a
 *   lorry by himself (AIC_fnc_stopsCars) - but the last one there with a
 *   launcher stays at home -, the others stay at their posts and static guns; or all of it when it is small and mans none. With an engineer
 *   among the men there the road is mined, once for each place. Stored squads
 *   (AIC_fnc_cacheGroup) count as well, and are brought back to go. The nearest
 *   to the enemy come first, one team a cycle, AIC_AMBUSH_MAX in all, and a
 *   place rests AIC_AMBUSH_AGAIN s after its last one. The first team of a
 *   place held from the start is put there (AIC_fnc_readyStart). Half of a
 *   squad goes back to it when it has had enough (record "sentOut",
 *   AIC_fnc_teamGoesHome).
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - teams out
 *
 * Example:
 *   [_cmd] call AIC_fnc_ambushCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _ambushes = _cmd getOrDefault ["ambushes", createHashMap, true];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
// (AIC_fnc_layMines starts it, but it may just have been ending then)
if ((_cmd getOrDefault ["minefields", []]) isNotEqualTo [] && {scriptDone (_cmd getOrDefault ["mineWatch", scriptNull])}) then {
    _cmd set ["mineWatch", [_cmd] spawn AIC_fnc_mineWatch];
};
if !(([_cmd, "ambushes"] call AIC_fnc_getSetting) isEqualTo true) exitWith {count _ambushes};
if (count _ambushes >= AIC_AMBUSH_MAX) exitWith {count _ambushes};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _objectives = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap};
private _enemy = (_objectives + ([_cmd] call AIC_fnc_enemyBases)) select {
    private _o = _x getOrDefault ["owner", sideUnknown];
    _o in [west, east, independent] && {_o isNotEqualTo _side} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}
};
// (a defender without a list of the enemy's places goes by where he has seen him)
{
    if ((time - (_x getOrDefault ["lastSeen", -1e6])) < AIC_AMBUSH_SEEN && {!(_x getOrDefault ["airborne", false])}) then {_enemy pushBack _x};
} forEach (_cmd getOrDefault ["knownEnemies", []]);
if (_enemy isEqualTo []) exitWith {count _ambushes};

// the squads at home at each place
private _home = createHashMap;
{
    if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["type", ""]) isNotEqualTo "INF"}) then {continue};
    if (!((_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"]) || {(_x getOrDefault ["settles", -1]) > time}) then {continue};
    private _id = _x getOrDefault ["home", ""];
    if (_id isEqualTo "") then {_id = _x getOrDefault ["objective", ""]};
    if (_id isEqualTo "") then {continue};
    (_home getOrDefault [_id, [], true]) pushBack _x;
} forEach (values _groupData);

private _teams = ([_cmd, "dynamicSquads"] call AIC_fnc_getSetting) isEqualTo true;
private _fnc_trained = {_x getUnitTrait "engineer" || {_x getUnitTrait "explosiveSpecialist"}};
// (one against vehicles, with a rocket for it)
private _fnc_tube = {([_x] call AIC_fnc_rocketsLeft) > 0 && {([group _x, [_x]] call AIC_fnc_airDefence) == 0}};
private _now = time;
private _order = [];
{
    private _id = _x getOrDefault ["id", ""];
    private _pos = _x getOrDefault ["pos", []];
    if ((_x getOrDefault ["owner", sideUnknown]) isNotEqualTo _side || {_id in _ambushes} || {count _pos < 2}) then {continue};
    if ((_now - (_x getOrDefault ["ambushAt", -1e6])) < AIC_AMBUSH_AGAIN || {(_x getOrDefault ["posture", ""]) isEqualTo "HOLD"}) then {continue};
    if (count (_home getOrDefault [_id, []]) < AIC_AMBUSH_SQUADS) then {continue};
    private _near = [1e9, []];
    {
        private _d = (_x get "pos") distance2D _pos;
        if (_d < (_near select 0)) then {_near = [_d, _x get "pos"]};
    } forEach _enemy;
    if ((_near select 0) > AIC_AMBUSH_RANGE) then {continue};
    _order pushBack [_near select 0, _forEachIndex, _near select 1];
} forEach _objectives;
_order sort true;

{
    _x params ["", "_i", "_from"];
    private _obj = _objectives select _i;
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];
    if (([_cmd, _pos, _radius + 900] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};

    // the smallest squad that can do it
    private _best = createHashMap;
    private _bestN = 1e9;
    private _part = 0; // (how many of it, 0 = all)
    private _engineer = objNull;
    private _engSquad = grpNull; // (a stored squad with one)
    private _mined = ((_cmd getOrDefault ["minefields", []]) findIf {(_x get "objective") isEqualTo _id}) >= 0
        || {count (_cmd getOrDefault ["minefields", []]) >= AIC_MINE_FIELDS} || {!(([_cmd, "layMines"] call AIC_fnc_getSetting) isEqualTo true)};
    {
        private _g = _x getOrDefault ["group", grpNull];
        private _l = [_g] call AIC_fnc_groupLeader;
        if (isNull _l || {(_l distance2D _pos) > _radius + 200}) then {continue};
        private _men = (units _g) select {alive _x};
        if (_men findIf {isPlayer _x} >= 0) then {continue};
        if (isNull _engineer && {isNull _engSquad} && {!_mined}) then {
            private _free = [_g, true] call AIC_fnc_spareMen;
            private _i = _free findIf _fnc_trained;
            if (_i >= 0) then {_engineer = _free select _i} else {
                if (((_x getOrDefault ["cache", []]) findIf {"engineer" in (_x select 9) || {"explosiveSpecialist" in (_x select 9)}}) >= 0) then {_engSquad = _g};
            };
        };
        if (_g getVariable ["AIC_hold", false] || {_g getVariable ["AIC_exclude", false]} || {_g getVariable ["AIC_noSplit", false]}
            || {(_x getOrDefault ["role", ""]) isEqualTo "QRF"} || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {_x getOrDefault ["opReserve", false]}
            || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {(_x getOrDefault ["strength", 1]) < 0.7} || {(_x getOrDefault ["teamId", 0]) > 0}) then {continue};
        private _n = [_x] call AIC_fnc_squadSize;
        if (_n < AIC_AMBUSH_MIN || {_n >= _bestN}) then {continue};
        // half of a big one and of one that mans static guns, from those who can leave their posts
        // (the men of a stored one man none: AIC_fnc_cacheGroup); a small one goes as it is
        private _guns = (_men findIf {!isNull objectParent _x || {!isNull (_x getVariable ["AIC_gunnerOf", objNull])}}) >= 0;
        private _go = 0;
        if (_teams && {_guns || {_n >= 2 * AIC_AMBUSH_MIN}}) then {
            _go = ((floor (_n / 2)) max AIC_AMBUSH_MIN) min (_n - AIC_TEAM_MIN_SIZE);
            if ((_x getOrDefault ["cache", []]) isEqualTo []) then {_go = _go min count ([_g, true] call AIC_fnc_spareMen)};
            if (_go < AIC_AMBUSH_MIN) then {_go = -1};
        } else {
            if (_guns) then {_go = -1};
        };
        if (_go >= 0) then {_bestN = _n; _best = _x; _part = _go};
    } forEach (_home get _id);
    if (count _best == 0) then {continue};

    private _way = [_pos, _radius, _from] call AIC_fnc_wayIn;
    if (_way isEqualTo []) then {
        // (nothing but fields: not asked again every cycle)
        _obj set ["ambushAt", _now];
        continue;
    };
    _way params ["_road", "_dir"];

    // (squads on a headless client cannot be split there, nor the engineer sent along: next cycle)
    private _here = _part == 0 || {[_best, 300] call AIC_fnc_callHome};
    if (!isNull _engineer && {(group _engineer) isNotEqualTo (_best get "group")} && {_engineer isNotEqualTo leader _engineer}) then {
        _here = ([_groupData getOrDefault [hashValue group _engineer, createHashMap], 300] call AIC_fnc_callHome) && {[_best, 300] call AIC_fnc_callHome};
    };
    if (!_here) then {continue};
    private _team = _best get "group";
    [_cmd, _team, false] call AIC_fnc_setGroupSim;
    if (!isNull _engSquad) then {
        [_cmd, _engSquad] call AIC_fnc_uncacheGroup;
        {
            if (alive _x && _fnc_trained) exitWith {_engineer = _x};
        } forEach (units _engSquad);
    };
    if (_part > 0) then {
        // an engineer, one man who takes on a lorry by himself (AIC_fnc_stopsCars, the best of them), then every
        // second man, the medic and sentries last; the others stay at their posts and guns
        private _men = [_team, true] call AIC_fnc_spareMen;
        // the last launcher of the place is as good as the medic: a town without one can do nothing about a
        // tank (stored squads do not count, their men are not there yet)
        private _tubes = [];
        {
            _tubes append ((units (_x getOrDefault ["group", grpNull])) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && _fnc_tube});
        } forEach (_home get _id);
        private _covered = (_tubes - _men) isNotEqualTo [];
        private _first = if (_mined) then {-1} else {_men findIf _fnc_trained};
        private _gunner = -1;
        private _most = if (_first < 0) then {0} else {[_men select _first] call AIC_fnc_stopsCars};
        private _pick = [];
        {
            private _stays = _x getVariable ["AIC_sentry", false] || {!_covered && {_tubes isEqualTo [_x]}};
            private _how = if (_stays) then {0} else {[_x] call AIC_fnc_stopsCars};
            if (_how > _most) then {_most = _how; _gunner = _forEachIndex};
        } forEach _men;
        {
            private _last = parseNumber (_x getVariable ["AIC_sentry", false]) + parseNumber (_x getUnitTrait "medic") + parseNumber (!_covered && {_x in _tubes});
            _pick pushBack [parseNumber (_forEachIndex != _first), parseNumber (_forEachIndex != _gunner), _last, _forEachIndex % 2, _forEachIndex];
        } forEach _men;
        _pick sort true;
        _team = if (count _pick < AIC_AMBUSH_MIN) then {grpNull} else {
            ([_cmd, _team, 2, (_pick select [0, _part]) apply {_men select (_x select 4)}, true] call AIC_fnc_splitGroup) param [0, grpNull]
        };
    };
    if (isNull _team) then {
        _obj set ["ambushAt", _now];
        continue;
    };
    if (!_mined) then {
        private _own = (units _team) findIf {alive _x && _fnc_trained};
        if (_own >= 0) then {_engineer = (units _team) select _own};
    };
    if (!isNull _engineer && {(group _engineer) isNotEqualTo _team}) then {
        // the engineer goes along
        private _old = _groupData getOrDefault [hashValue group _engineer, createHashMap];
        if (_engineer isEqualTo leader _engineer || {!local _engineer} || {!local _team}) exitWith {_engineer = objNull};
        // (his squad may be parked: he would stay frozen)
        [_cmd, group _engineer, false] call AIC_fnc_setGroupSim;
        [[_engineer], "joinSilent", _team] call AIC_fnc_do;
        // (as in AIC_fnc_splitGroup: his squad may be on the march, this one is not)
        [[_engineer], "batch", [["marchAutoCombat", false]]] call AIC_fnc_do;
        if ("initialSize" in _old) then {_old set ["initialSize", ((_old get "initialSize") - 1) max 1]};
        private _tr = _groupData getOrDefault [hashValue _team, createHashMap];
        if ("initialSize" in _tr) then {_tr set ["initialSize", (_tr get "initialSize") + 1]};
    };
    if (_part > 0) then {
        private _tr = _groupData getOrDefault [hashValue _team, createHashMap];
        _tr set ["sentOut", [_tr getOrDefault ["teamId", 0], _id, -1]];
    };
    if ([_cmd, _team, _id, _road, _dir, !isNull _engineer, (_obj getOrDefault ["readyUntil", -1]) > _now] call AIC_fnc_orderAmbush) exitWith {};
    _obj set ["ambushAt", _now];
} forEach _order;

count _ambushes
