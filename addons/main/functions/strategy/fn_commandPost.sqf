/*
 * Name: AIC_fnc_commandPost
 * Description:
 *   The commander's headquarters as a real place (setting "commandPost"; once
 *   per commander cycle). At the base the commander's "hq" stands for: a camo
 *   net, a table with a radio, a mast and a generator (AIC_fnc_postPlace, AIC_fnc_postBuild)
 *   and AIC_POST_STAFF men from a squad at home there (task "STAFF").
 *   It is down when the mast or the generator is destroyed, its base is lost,
 *   the enemy stands in it (AIC_POST_NEAR m, nobody of ours there) or its staff
 *   is dead. While it is down (commander key "postDown") orders take
 *   AIC_POST_SLOW_ORDERS times as long (AIC_fnc_queueOrder) and reports
 *   AIC_POST_SLOW_REPORTS times (AIC_fnc_gatherIntel).
 *   A new one is set up at the base that is the headquarters by then, once
 *   it has been quiet there (no known enemy within AIC_POST_CALM m) with somebody of ours
 *   on the spot for AIC_POST_SETUP s. The first one stands from the start.
 *   Where there is no room for it the headquarters works without a tent, and
 *   without a squad that can spare men it works without a staff.
 *   Commander key "commandPost": HashMap "pos", "base" (objective id),
 *   "objects", "vital" (those that must stand), "staff" (group), "staffMen",
 *   "calmSince", "why".
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   BOOL - true when it works
 *
 * Example:
 *   [_cmd] call AIC_fnc_commandPost;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {true};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _post = _cmd getOrDefault ["commandPost", createHashMap, true];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];

private _fnc_staffHome = {
    private _g = _post getOrDefault ["staff", grpNull];
    _post set ["staff", grpNull];
    _post set ["staffMen", []];
    if (isNull _g) exitWith {};
    private _rec = _groupData getOrDefault [hashValue _g, createHashMap];
    if ([_rec, _g] call AIC_fnc_letGo) then {[_rec, true] call AIC_fnc_setIdle};
};
private _fnc_clear = {
    // (and the ruin a mast leaves)
    {
        {deleteVehicle _x} forEach (nearestObjects [_x, ["Ruins", "Ruins_F"], 6]);
    } forEach ((_post getOrDefault ["vital", []]) select {!isNull _x && {!alive _x}});
    {if (!isNull _x) then {deleteVehicle _x}} forEach (_post getOrDefault ["objects", []]);
    _post set ["objects", []];
    _post set ["vital", []];
};

if !(([_cmd, "commandPost"] call AIC_fnc_getSetting) isEqualTo true) exitWith {
    if (count _post > 0) then {
        call _fnc_staffHome;
        call _fnc_clear;
        _cmd set ["commandPost", createHashMap];
    };
    _cmd set ["postDown", false];
    true
};

private _now = time;
private _hq = _cmd getOrDefault ["hq", []];
private _objectives = (_cmd getOrDefault ["objectives", []]) select {_x isEqualType createHashMap && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}};
private _hostile = {
    private _s = side group _this;
    alive _this && {!captive _this} && {_s in [west, east, independent]} && {(_side getFriend _s) < AIC_HOSTILE_FRIEND}
};
private _first = count _post == 0;
private _down = (_cmd getOrDefault ["postDown", false]) isEqualTo true;
// (led from the field: a post is set up as soon as there is a place for one again)
private _field = !_first && {!_down} && {(_post get "base") isEqualTo ""};

// ---------------------------------------------------------------- does it still work?
if (!_first && {!_down}) then {
    private _pos = _post get "pos";
    private _why = "";
    if ((_post get "base") isNotEqualTo "" && {(_objectives findIf {(_x getOrDefault ["id", ""]) isEqualTo (_post get "base")}) < 0}) then {_why = "its base is lost"};
    if (_why isEqualTo "" && {((_post get "vital") findIf {!alive _x}) >= 0}) then {_why = "its radio mast or generator is destroyed"};
    if (_why isEqualTo "" && {(_post get "vital") isNotEqualTo []}) then {
        private _men = _pos nearEntities ["CAManBase", AIC_POST_NEAR];
        if ((_men findIf {_x call _hostile}) >= 0 && {(_men findIf {alive _x && {!captive _x} && {(side group _x) isEqualTo _side}}) < 0}) then {_why = "the enemy is in it"};
    };
    private _men = _post getOrDefault ["staffMen", []];
    if (_why isEqualTo "" && {_men isNotEqualTo []} && {(_men findIf {alive _x}) < 0}) then {_why = "its staff is dead"};
    if (_why isNotEqualTo "") then {
        _down = true;
        _cmd set ["postDown", true];
        _post set ["why", _why];
        _post deleteAt "calmSince";
        _post set ["downSince", _now];
        // (what is left of the radio is no use to the enemy either)
        if (_why isNotEqualTo "its staff is dead") then {{if (alive _x) then {_x setDamage 1}} forEach (_post get "vital")};
        call _fnc_staffHome;
        ["%1: the command post at %2 is out of action, %3", [_side, mapGridPosition _pos, _why]] call AIC_fnc_log;
        if (([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true) then {
            [_side, format ["Command post at grid %1 is out of action (%2). Orders and reports will be slow.", mapGridPosition _pos, _why]] call AIC_fnc_sideMessage;
        };
    };
};

// ---------------------------------------------------------------- a new one
if ((_first || {_down} || {_field}) && {count _hq >= 2}) then {
    private _i = _objectives findIf {((_x getOrDefault ["pos", [0, 0]]) distance2D _hq) < 60};
    private _ready = _first;
    private _base = if (_i >= 0) then {_objectives select _i} else {createHashMap};
    if (!_first) then {
        private _calm = _i >= 0
            && {([_cmd, _hq, AIC_POST_CALM] call AIC_fnc_nearestThreat) isEqualTo []}
            && {
                private _r = (_base getOrDefault ["radius", 300]) + 100;
                ((values _groupData) findIf {
                    private _l = if (_x isEqualType createHashMap) then {[_x getOrDefault ["group", grpNull]] call AIC_fnc_groupLeader} else {objNull};
                    !isNull _l && {(_l distance2D _hq) < _r} && {!((vehicle _l) isKindOf "Air")}
                }) >= 0
            };
        if (_calm) then {_ready = (_now - (_post getOrDefault ["calmSince", _now, true])) >= AIC_POST_SETUP} else {_post deleteAt "calmSince"};
    };
    // no place left to set one up at: slow for ever would leave such a side no way back
    if (!_ready && {_down} && {_i < 0} && {(_now - (_post getOrDefault ["downSince", _now, true])) > AIC_POST_FIELD}) then {
        call _fnc_clear;
        _post set ["base", ""];
        _post set ["pos", [_hq select 0, _hq select 1, 0]];
        _cmd set ["postDown", false];
        _down = false;
        ["%1: holds no place for a command post, is led from the field", [_side]] call AIC_fnc_log;
    };
    if (_ready) then {
        call _fnc_clear;
        private _place = if (_i >= 0) then {[_cmd, _base] call AIC_fnc_postPlace} else {[]};
        _post set ["base", _base getOrDefault ["id", ""]];
        _post deleteAt "askedAt"; // (its staff comes at once)
        if (_place isEqualTo []) then {
            _post set ["pos", [_hq select 0, _hq select 1, 0]];
        } else {
            _place params ["_pos", "_dir"];
            _post set ["pos", _pos];
            ([_side, _pos, _dir] call AIC_fnc_postBuild) params ["_objects", "_vital"];
            _post set ["objects", _objects];
            _post set ["vital", _vital];
            _post set ["seats", [0.9, -0.9] apply {(_pos getPos [1.3, _dir + 180]) getPos [_x, _dir + 90]}];
            _post set ["dir", _dir];
        };
        _cmd set ["postDown", false];
        ["%1: command post at '%2' (%3), %4", [_side, _base getOrDefault ["name", ""], mapGridPosition (_post get "pos"),
            [format ["%1 objects", count (_post get "objects")], "no room for a tent"] select (_place isEqualTo [])]] call AIC_fnc_log;
        if (!_first && {([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true}) then {
            [_side, format ["Command post is working again at grid %1.", mapGridPosition (_post get "pos")]] call AIC_fnc_sideMessage;
        };
        _down = false;
    };
};

// ---------------------------------------------------------------- its staff
if (!_down && {count _post > 0} && {(_post getOrDefault ["vital", []]) isNotEqualTo []}) then {
    private _pos = _post get "pos";
    private _seats = _post get "seats";
    private _staff = _post getOrDefault ["staff", grpNull];
    if (isNull _staff) then {
        if ((_now - (_post getOrDefault ["askedAt", -1e6])) < AIC_POST_ASK) exitWith {};
        _post set ["askedAt", _now];
        private _best = createHashMap;
        private _bestN = AIC_POST_STAFF + AIC_TEAM_MIN_SIZE;
        {
            if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["type", ""]) isNotEqualTo "INF"} || {!((_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])}) then {continue};
            private _g = _x getOrDefault ["group", grpNull];
            private _l = [_g] call AIC_fnc_groupLeader;
            if (isNull _l || {(_l distance2D _pos) > 400} || {_g getVariable ["AIC_hold", false]} || {_g getVariable ["AIC_exclude", false]}
                || {_g getVariable ["AIC_noSplit", false]} || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {(_x getOrDefault ["teamId", 0]) > 0}
                || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {count (_x getOrDefault ["recover", createHashMap]) > 0} || {(_x getOrDefault ["cache", []]) isNotEqualTo []}
                || {((units _g) findIf {isPlayer _x || {!isNull objectParent _x}}) >= 0}) then {continue};
            private _n = {alive _x} count (units _g);
            if (_n >= _bestN) then {_bestN = _n; _best = _x};
        } forEach (values _groupData);
        if (count _best == 0) exitWith {};
        // (a squad on a headless client cannot be split there: next cycle)
        if !([_best, 300] call AIC_fnc_callHome) exitWith {_post set ["askedAt", -1e6]};
        private _squad = _best get "group";
        private _order = [_best getOrDefault ["task", ""], +(_best getOrDefault ["taskPos", []]), _best getOrDefault ["objective", ""]];
        [_cmd, _squad, false] call AIC_fnc_setGroupSim;
        // an officer or the highest rank after the leader, never medics, engineers or launchers first
        private _men = ((units _squad) select {alive _x && {_x isNotEqualTo leader _squad} && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}}) apply {
            [parseNumber (_x getUnitTrait "medic") + parseNumber (_x getUnitTrait "engineer") + parseNumber (secondaryWeapon _x isNotEqualTo ""), -(rankId _x), random 1, _x]
        };
        _men sort true;
        private _team = [_cmd, _squad, 2, (_men select [0, AIC_POST_STAFF]) apply {_x select 3}] call AIC_fnc_splitGroup;
        if (_team isEqualTo []) exitWith {};
        // the others stay what they were
        _order params ["_task", "_to", "_id"];
        if (_task isEqualTo "IDLE" || {count _to < 2} || {!([_cmd, _squad, _task, _to, _id, true] call AIC_fnc_issueOrder)}) then {[_best, true] call AIC_fnc_setIdle};
        _staff = _team select 0;
        _post set ["staff", _staff];
        _post set ["staffMen", units _staff];
        private _rec = _groupData getOrDefault [hashValue _staff, createHashMap];
        {_rec set _x} forEach [
            ["task", "STAFF"], ["taskPos", _pos], ["taskTime", _now], ["objective", _post get "base"], ["home", _post get "base"],
            ["lastPos", getPosATL leader _staff], ["lastMoveTime", _now], ["vehPosts", false]
        ];
        [_staff, false] call AIC_fnc_setMarch;
        [_staff, "setBehaviourStrong", "SAFE"] call AIC_fnc_do;
        [_staff, "setCombatMode", "YELLOW"] call AIC_fnc_do;
        ["%1: %2 men of %3 are the staff of the command post", [_side, count units _staff, groupId _squad]] call AIC_fnc_log;
    };
    // at the table; after a scare back to it
    if (!isNull _staff) then {
        private _rec = _groupData getOrDefault [hashValue _staff, createHashMap];
        private _men = (units _staff) select {alive _x};
        // (they left command, or lie wounded with the others: somebody else takes over)
        if (_men isEqualTo [] || {(_rec getOrDefault ["task", ""]) isNotEqualTo "STAFF"}) exitWith {_post set ["staff", grpNull]; _post set ["staffMen", []]};
        if ((_now - (_rec getOrDefault ["lastEngaged", -1e6])) < 60) exitWith {};
        {
            private _seat = _seats select (_forEachIndex % count _seats);
            private _d = _x distance2D _seat;
            // (between table and sandbags some stop a few metres short for good)
            private _short = [0, (_x getVariable ["AIC_seatShort", 0]) + 1] select (_d < 6 && {(abs (speed _x)) < 1});
            _x setVariable ["AIC_seatShort", _short];
            if (_d > 2 && {_short < 3}) then {
                [_x, "batch", [["setUnitPos", "UP"], ["doMove", _seat]]] call AIC_fnc_do;
            } else {
                [_x, "batch", [["doStop"], ["doWatch", _pos getPos [20, _post get "dir"]]]] call AIC_fnc_do;
            };
        } forEach (_men select {!(_x getVariable ["AIC_helping", false])}); // (not away from a wounded man: AIC_fnc_treatMan)
        _rec set ["lastMoveTime", _now];
    };
};

!_down
