/*
 * Name: AIC_fnc_secureCycle
 * Description:
 *   What happens at a place the side has just taken (server; setting
 *   "secureCaptured"; once per commander cycle, before
 *   AIC_fnc_recoverCycle). For AIC_SECURE_TIME s from the capture (objective
 *   key "takenTime", AIC_fnc_updateObjectives):
 *     - Facing: the way the enemy went (the middle of the enemies known
 *       between the place and AIC_SECURE_FLED m from it), else the nearest
 *       place the enemy holds, is kept in the objective key "enemyWay". The
 *       garrison faces it while no nearer threat is known
 *       (AIC_fnc_issueOrder, case DEFEND).
 *     - Search: up to AIC_SEARCH_SQUADS squads that hold there and have not
 *       met an enemy for AIC_SEARCH_CALM s go through the buildings, those
 *       nearest to where enemies were last seen first (task "SEARCH",
 *       AIC_fnc_searchHouses), AIC_SEARCH_HOUSES buildings each. Once.
 *     - Relief: a squad down to AIC_RELIEF_STRENGTH of its strength goes
 *       back to a base for new men (record "recover", phase WAIT,
 *       AIC_fnc_recoverCycle) once enough others are there. If there are
 *       not, one fresh squad is sent from a base for it (objective key
 *       "reliefFor": [fresh group, since]).
 *     Both wait while anybody there is under fire (record "lastHit") or an
 *     enemy is seen inside the place, not because somebody there sees an
 *     enemy a kilometre away: near the front somebody always does.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - places being secured
 *
 * Example:
 *   [_cmd] call AIC_fnc_secureCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
if !(([_cmd, "secureCaptured"] call AIC_fnc_getSetting) isEqualTo true) exitWith {0};

private _side = _cmd getOrDefault ["side", sideUnknown];
private _now = time;
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _objectives = _cmd getOrDefault ["objectives", []];
private _taken = _objectives select {
    (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side && {(_now - (_x getOrDefault ["takenTime", -1e6])) < AIC_SECURE_TIME}
};
if (_taken isEqualTo []) exitWith {0};

private _enemies = (_cmd getOrDefault ["knownEnemies", []]) select {
    _x isEqualType createHashMap && {count (_x getOrDefault ["pos", []]) >= 2}
    && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}
};
private _records = (values _groupData) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
private _status = _cmd getOrDefault ["garrisons", createHashMap];

{
    private _obj = _x;
    private _id = _obj get "id";
    private _pos = _obj get "pos";
    private _radius = _obj getOrDefault ["radius", 300];

    // ------------------------------------------------------------ facing
    private _far = _enemies select {
        private _d = (_x get "pos") distance2D _pos;
        _d > _radius && {_d < AIC_SECURE_FLED} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_SECURE_FRESH}
    };
    if (_far isNotEqualTo []) then {
        private _mid = [0, 0, 0];
        {private _p = _x get "pos"; _mid = _mid vectorAdd [_p select 0, _p select 1, 0]} forEach _far;
        _obj set ["enemyWay", _mid vectorMultiply (1 / count _far)];
    } else {
        if !("enemyWay" in _obj) then {
            private _best = AIC_SECURE_NEXT;
            {
                private _o = _x getOrDefault ["owner", sideUnknown];
                private _d = (_x get "pos") distance2D _pos;
                if (_d < _best && {_o in [west, east, independent]} && {(_side getFriend _o) < AIC_HOSTILE_FRIEND}) then {
                    _best = _d;
                    _obj set ["enemyWay", +(_x get "pos")];
                };
            } forEach (_objectives + ([_cmd] call AIC_fnc_enemyBases));
        };
    };

    // the squads that hold it
    private _there = _records select {
        (_x getOrDefault ["objective", ""]) isEqualTo _id && {(_x getOrDefault ["task", ""]) isEqualTo "DEFEND"}
        && {count (_x getOrDefault ["recover", createHashMap]) == 0}
        && {private _l = [_x get "group"] call AIC_fnc_groupLeader; !isNull _l && {(_l distance2D _pos) < _radius * 1.2}}
    };
    private _fnc_calm = {(_now - (_this getOrDefault ["lastEngaged", -1e6])) > AIC_SEARCH_CALM};
    private _quiet = (_there findIf {(_now - (_x getOrDefault ["lastHit", -1e6])) <= AIC_SEARCH_CALM}) < 0
        && {(_enemies findIf {(_now - (_x getOrDefault ["lastSeen", -1e6])) <= AIC_SEARCH_CALM && {((_x get "pos") distance2D _pos) < _radius}}) < 0};

    // ------------------------------------------------------------ search
    if !(_obj getOrDefault ["searched", false]) then {
        private _squads = _there select {
            private _g = _x get "group";
            // (not the garrison named for it, AIC_fnc_settleIn)
            (_x getOrDefault ["type", ""]) isEqualTo "INF" && {_x call _fnc_calm} && {(_x getOrDefault ["settles", -1]) <= _now}
            && {(_x getOrDefault ["townJob", []]) isEqualTo []}
            && {({alive _x && {isNull objectParent _x} && {!isPlayer _x}} count (units _g)) >= AIC_SEARCH_MEN}
            && {((units _g) findIf {isPlayer _x}) < 0}
        };
        // (who has to rest here anyway before who has heard of the next attack, AIC_fnc_settleIn)
        private _rank = [];
        {_rank pushBack [parseNumber ((_x getOrDefault ["consolidateUntil", -1]) <= _now), parseNumber ("briefed" in _x), _forEachIndex]} forEach _squads;
        _rank sort true;
        _squads = _rank apply {_squads select (_x select 2)};
        // (one squad always keeps watch, and nobody searches under fire)
        private _n = AIC_SEARCH_SQUADS min ((count _there) - 1);
        if (_squads isNotEqualTo [] && {_n > 0} && {_quiet}
            && {(_now - (_obj getOrDefault ["alarmTime", -1e6])) > AIC_SEARCH_CALM}) then {
            _obj set ["searched", true];
            // where the enemy was, else everywhere
            private _spots = (_enemies apply {_x get "pos"}) select {(_x distance2D _pos) < _radius};
            private _houses = [];
            {
                private _h = _x;
                if ((count (_h buildingPos -1)) >= AIC_SEARCH_ROOMS && {!isObjectHidden _h} && {damage _h < 1}) then {
                    private _d = if (_spots isEqualTo []) then {_h distance2D _pos} else {selectMin (_spots apply {_x distance2D _h})};
                    _houses pushBack [_d, _forEachIndex, _h];
                };
            } forEach (nearestObjects [_pos, ["House", "Building"], _radius min 400, true]);
            _houses sort true;
            _houses = (_houses select [0, _n * AIC_SEARCH_HOUSES]) apply {_x select 2};
            if (_houses isNotEqualTo []) then {
                // each squad the houses nearest to it
                private _sent = 0;
                {
                    if (_sent >= _n || {_houses isEqualTo []}) exitWith {};
                    private _g = _x get "group";
                    private _l = leader _g;
                    private _order = _houses apply {[_x distance2D _l, _houses find _x]};
                    _order sort true;
                    private _mine = (_order select [0, AIC_SEARCH_HOUSES]) apply {_houses select (_x select 1)};
                    _houses = _houses - _mine;
                    [_cmd, _g, false] call AIC_fnc_setGroupSim;
                    [_g] call AIC_fnc_clearWaypoints;
                    {_x set ["task", "SEARCH"]; _x set ["taskTime", _now]; _x set ["taskPos", +_pos]} forEach [_groupData get (hashValue _g)];
                    [_cmd, _g, _mine, _id] spawn AIC_fnc_searchHouses;
                    _sent = _sent + 1;
                } forEach _squads;
                ["%1: %2 squads search the buildings of '%3'", [_side, _sent, _id]] call AIC_fnc_log;
            };
        };
    };

    // ------------------------------------------------------------ relief
    // (once the search is over, and only when squads go back for new men at all)
    if ((_now - (_obj get "takenTime")) > AIC_RELIEF_AFTER && {_quiet}
        && {([_cmd, "recoverBroken"] call AIC_fnc_getSetting) isEqualTo true} && {([_cmd, "replaceLosses"] call AIC_fnc_getSetting) isEqualTo true}
        && {(_records findIf {(_x getOrDefault ["task", ""]) isEqualTo "SEARCH" && {(_x getOrDefault ["objective", ""]) isEqualTo _id}}) < 0}) then {
        private _worn = _there select {
            (_x getOrDefault ["type", ""]) isEqualTo "INF"
            && {(_x getOrDefault ["strength", 1]) < AIC_RELIEF_STRENGTH} && {(_x getOrDefault ["settles", -1]) <= _now}
            && {!((_x getOrDefault ["transportOnly", false]) isEqualTo true)}
            && {!((_x get "group") getVariable ["AIC_hold", false])}
        };
        if (_worn isEqualTo []) exitWith {};
        private _base = [_cmd, _pos] call AIC_fnc_nearestBase;
        if (_base isEqualTo "" || {_base isEqualTo _id}) exitWith {};
        private _strength = {private _s = 0; {_s = _s + (_x getOrDefault ["power", 0])} forEach _this; _s};
        private _desired = (_status getOrDefault [_id, createHashMap]) getOrDefault ["desired", 0];
        // the weakest first, one per cycle
        private _w = _worn select 0;
        {if ((_x getOrDefault ["strength", 1]) < (_w getOrDefault ["strength", 1])) then {_w = _x}} forEach _worn;
        private _stay = _there - [_w];
        (_obj getOrDefault ["reliefFor", [grpNull, -1e6]]) params ["_fresh", "_since"];
        private _come = !isNull _fresh && {(_stay findIf {(_x get "group") isEqualTo _fresh}) >= 0};
        if (_stay isNotEqualTo [] && {_come || {(_stay call _strength) >= _desired * AIC_RELIEF_ENOUGH}}) exitWith {
            if (_come) then {_obj deleteAt "reliefFor"};
            private _l = [_w get "group"] call AIC_fnc_groupLeader;
            _w set ["recover", createHashMapFromArray [
                ["phase", "WAIT"], ["spot", getPosATL _l], ["base", _base], ["place", _id], ["time", _now], ["tryTime", -1e6]
            ]];
            ["%1: %2 (%3 %4 of its strength) is relieved at '%5' and goes back to '%6' for new men", [
                _side, groupId (_w get "group"), round (100 * (_w getOrDefault ["strength", 1])), "%", _id, _base
            ]] call AIC_fnc_log;
        };
        // a fresh squad from a base for it
        if (!isNull _fresh && {(_now - _since) < AIC_RELIEF_WAIT}) exitWith {};
        private _best = AIC_RELIEF_RANGE;
        private _pick = createHashMap;
        private _queued = [_cmd] call AIC_fnc_queuedGroups;
        {
            private _g = _x get "group";
            private _home = _x getOrDefault ["home", ""];
            private _l = [_g] call AIC_fnc_groupLeader;
            if (!isNull _l && {(_x getOrDefault ["type", ""]) isEqualTo "INF"} && {!((hashValue _g) in _queued)} && {(_x getOrDefault ["strength", 1]) >= AIC_RELIEF_FRESH}
                && {(_x getOrDefault ["task", ""]) in ["IDLE", "DEFEND", "PATROL"]} && {(_x getOrDefault ["role", ""]) isEqualTo ""}
                && {!((_x getOrDefault ["opReserve", false]) isEqualTo true)} && {count (_x getOrDefault ["recover", createHashMap]) == 0}
                && {(([_cmd, _home] call AIC_fnc_getObjective) getOrDefault ["isBase", false]) isEqualTo true}
                && {((_status getOrDefault [_home, createHashMap]) getOrDefault ["threat", 0]) <= 0}
                && {(_l distance2D _pos) < _best} && {[_cmd, _g] call AIC_fnc_canLeaveGarrison}) then {
                _best = _l distance2D _pos;
                _pick = _x;
            };
        } forEach _records;
        if (count _pick == 0) exitWith {};
        private _g = _pick get "group";
        if ([_cmd, _g, "DEFEND", _pos, _id] call AIC_fnc_issueOrder) then {
            _obj set ["reliefFor", [_g, _now]];
            ["%1: %2 is sent to '%3' to relieve %4", [_side, groupId _g, _id, groupId (_w get "group")]] call AIC_fnc_log;
        };
    };
} forEach _taken;

count _taken
