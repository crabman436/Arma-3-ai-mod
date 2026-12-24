/*
 * Name: AIC_fnc_woundedCycle
 * Description:
 *   Looks after the badly wounded (server; setting "woundedCare"; once per
 *   commander cycle). The commander key "wounded" lists them, one HashMap
 *   each: "unit", "group" (his squad), "since", "state":
 *     BLEED  - untreated. After AIC_WOUND_BLEED s he dies.
 *     TREAT  - somebody is with him (AIC_fnc_treatMan).
 *     STABLE - bandaged, but only a medic, a truck or a base can help him.
 *              After AIC_WOUND_WAIT s without one he dies.
 *     ABOARD - in a truck on the way to a base.
 *   One whom somebody else heals (a player, Zeus, a script: his damage goes
 *   down, entry key "hurt" is the highest seen) gets up at once.
 *   1. A medic within AIC_WOUND_HELP m gets him on his feet, else anybody
 *      of his side stops the bleeding; own squad first, not while the
 *      helper's squad was hit in the last AIC_WOUND_CALM s. A bleeding man
 *      with nobody that near: AIC_fnc_woundedSearch (setting "woundedSearch").
 *   2. Those left lying are fetched: a truck (AIC_fnc_errandStart, kind
 *      "EVAC") drives there when no enemy is known near by and it is no place
 *      he holds (AIC_fnc_inEnemyPlace), takes all it
 *      has room for and brings them to a base. With setting "woundedPoint"
 *      the wounded near each other share a collecting point behind the fight
 *      (entry key "point", AIC_fnc_woundedPoint): men of the squads carry
 *      them there (AIC_fnc_treatMan), one bearer a squad. The truck sets out
 *      for AIC_POINT_MEN men there or AIC_POINT_WAIT s after the first one,
 *      waits for one who is still being carried (not with the enemy near),
 *      and goes on to others lying within AIC_POINT_NEXT m as long as it has
 *      room, three places at most.
 *      Men nobody carries are fetched where they lie after AIC_POINT_WAIT s.
 *      While an attack needs the trucks (AIC_fnc_spareTruck) only those are
 *      fetched who have less than AIC_RIDES_DYING s to live.
 *   3. At a base he goes back to his squad if it is there, else he counts as
 *      a man in store (AIC_fnc_baseStock) and comes back as a replacement.
 *   What became of each stands in the commander key "woundedLog", the last
 *   AIC_NEED_LOG_MAX: [squad, time he went down, time it was over, "up" /
 *   "store" / "bled" (untreated) / "waited" (bandaged, nobody fetched him) /
 *   "killed"].
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - wounded men looked after
 *
 * Example:
 *   [_cmd] call AIC_fnc_woundedCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _list = _cmd getOrDefault ["wounded", []];
private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _on = ([_cmd, "woundedCare"] call AIC_fnc_getSetting) isEqualTo true;
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};
// the group of the wounded, beforehand: one made at the moment a man falls may not be known yet on his headless client
if (_on && {isNull (_cmd getOrDefault ["casualties", grpNull])}) then {
    private _group = createGroup [_side, false];
    _group setVariable ["AIC_exclude", true];
    _group setVariable ["AIC_keep", true];
    _cmd set ["casualties", _group];
};
private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
};
private _fnc_base = {
    params ["_u"];
    _bases findIf {((_x get "pos") distance2D _u) < ((_x getOrDefault ["radius", 300]) max 150)}
};
// collecting points nobody has needed for a while, or with the enemy near, are given up
private _usePoint = _on && {([_cmd, "woundedPoint"] call AIC_fnc_getSetting) isEqualTo true};
// no place for a truck: an enemy known near it, or a town he holds. (Whom nobody has seen for a while is not
// known any more: a truck drove into the middle of such a town for one man, and was shot)
private _fnc_safe = {
    params ["_p"];
    ([_cmd, _p, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isEqualTo [] && {!([_cmd, _p, AIC_ROAD_OFF] call AIC_fnc_inEnemyPlace)}
};
private _points = if (_usePoint) then {
    (_cmd getOrDefault ["woundedPoints", []]) select {
        (_now - (_x get "used")) < AIC_POINT_KEEP && {[_x get "pos"] call _fnc_safe}
    }
} else {[]};
_cmd set ["woundedPoints", _points];

// who goes down instead of dying (AIC_fnc_manHit): the men of all squads while the setting is on,
// also of one that was out of command for a while
private _care = _on && {!isClass (configFile >> "CfgPatches" >> "ace_medical")};
{
    private _g = _x get "group";
    if ((_g getVariable ["AIC_wounds", false]) isNotEqualTo _care) then {_g setVariable ["AIC_wounds", _care, true]};
} forEach _records;

// ---------------------------------------------------------------------------
// trucks under way to wounded
// ---------------------------------------------------------------------------
private _fetching = [];
[_cmd] call AIC_fnc_errandPause;
{
    private _errand = _x getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "EVAC") then {continue};
    ([_cmd, _x] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "GO" && {[_cmd, _errand get "pos", AIC_ROAD_OFF] call AIC_fnc_inEnemyPlace}) then {
        _state = "BACK";
        _detail = "the enemy holds the place";
    };
    if (_state isEqualTo "LOST") then {
        _x deleteAt "errand";
        if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_x, true] call AIC_fnc_setIdle};
        continue;
    };
    if (_state isEqualTo "BACK" || {!_on}) then {
        ["%1: the truck for the wounded turns back: %2", [_side, _detail]] call AIC_fnc_log;
        [_cmd, _x] call AIC_fnc_errandEnd;
        continue;
    };
    _fetching pushBack (_errand get "pos");
    if (_state isEqualTo "GO" || {_detail < AIC_EVAC_LOAD}) then {continue};
    // somebody is still being carried here
    private _at = _errand get "pos";
    if (_usePoint && {_detail < AIC_POINT_LOAD} && {(_list findIf {
        private _p = _x getOrDefault ["point", []];
        (_x get "state") isEqualTo "TREAT" && {_p isNotEqualTo []} && {(_p distance2D _at) < 30} && {((_x get "unit") distance2D _at) < 250}
    }) >= 0} && {([_cmd, _at, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isEqualTo []}) then {continue};
    private _truck = [[_x get "group", false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    private _room = _truck emptyPositions "cargo";
    private _taken = 0;
    {
        private _u = _x get "unit";
        if (_taken < _room && {(_x get "state") in ["BLEED", "STABLE"]} && {alive _u} && {(_u distance2D _truck) < AIC_EVAC_REACH}) then {
            [_u, "moveInCargo", _truck] call AIC_fnc_do;
            _x set ["state", "ABOARD"];
            _x set ["since", _now];
            _x set ["truck", _truck];
            _taken = _taken + 1;
        };
    } forEach _list;
    ["%1: %2 takes %3 wounded aboard", [_side, typeOf _truck, _taken]] call AIC_fnc_log;
    // room for more, and others lie not far away
    private _stops = _errand getOrDefault ["stops", 1];
    private _next = if (_usePoint && {_taken < _room} && {_stops < 3}) then {
        _list findIf {
            private _u = _x get "unit";
            (_x get "state") in ["BLEED", "STABLE"] && {alive _u} && {(_u distance2D _truck) < AIC_POINT_NEXT}
            && {(_fetching findIf {(_x distance2D _u) < AIC_EVAC_REACH}) < 0} && {([_u] call _fnc_base) < 0}
            && {[getPosATL _u] call _fnc_safe} && {!([_cmd, "EVAC", getPosATL _u] call AIC_fnc_errandPause)}
        }
    } else {-1};
    if (_next >= 0) then {
        private _to = getPosATL ((_list select _next) get "unit");
        if ([_cmd, _x, "EVAC", _to, 60, [["stops", _stops + 1]]] call AIC_fnc_errandStart) then {
            _fetching pushBack _to;
            ["%1: %2 goes on to the wounded at %3", [_side, typeOf _truck, mapGridPosition _to]] call AIC_fnc_log;
            continue;
        };
    };
    [_cmd, _x] call AIC_fnc_errandEnd;
} forEach _records;
if (_list isEqualTo []) exitWith {0};
// (kept for "woundedLog": "since" starts again with every state)
{
    if !("downAt" in _x) then {_x set ["downAt", _x get "since"]; _x set ["squad", groupId (_x get "group")]};
} forEach _list;

// ---------------------------------------------------------------------------
// each man
// ---------------------------------------------------------------------------
// helpers: [unit, medic, may carry somebody away] of the squads on foot that are not under fire
private _helpers = [];
if (_on && {(_list findIf {(_x get "state") in ["BLEED", "STABLE"]}) >= 0}) then {
    {
        private _type = _x getOrDefault ["type", ""];
        // (a tank with a squad in its group: more men than its crews)
        if (!(_type in ["INF", "MOTOR", "MECH"] || {_type isEqualTo "ARMOR" && {({alive _x} count (units (_x get "group"))) > AIC_CREW_MEN * ((count (_x getOrDefault ["ownVehicles", []])) max 1)}})
            || {(_now - (_x getOrDefault ["lastHit", -1e6])) < AIC_WOUND_CALM}
            || {(_x getOrDefault ["cache", []]) isNotEqualTo []} || {(_x getOrDefault ["task", ""]) in ["TRANSPORTED", "RETREAT"]}) then {continue};
        private _l = [_x get "group", false] call AIC_fnc_groupLeader;
        if ((_list findIf {(_x get "state") in ["BLEED", "STABLE"] && {((_x get "unit") distance2D _l) < 2 * AIC_WOUND_HELP}}) < 0) then {continue};
        private _able = (units (_x get "group")) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}};
        private _bears = _usePoint && {[_x get "group"] call AIC_fnc_mayTake} && {count _able >= AIC_POINT_SQUAD} && {(_able findIf {_x getVariable ["AIC_bearer", false]}) < 0};
        // (the man who takes up mines goes on with that, the men who cover him may help: AIC_fnc_clearMines)
        private _clears = if ((_x getOrDefault ["task", ""]) isEqualTo "CLEAR") then {_x getOrDefault ["clearMan", objNull]} else {objNull};
        {
            if (isNull objectParent _x && {!isPlayer _x} && {_x isNotEqualTo _l || {_x getUnitTrait "medic"}} && {_x isNotEqualTo _clears} && {!(_x getVariable ["AIC_helping", false])}) then {
                _helpers pushBack [_x, _x getUnitTrait "medic", _bears];
            };
        } forEach _able;
    } forEach _records;
};
private _waiting = [];
private _alone = [];
{
    private _e = _x;
    private _u = _e get "unit";
    private _state = _e get "state";
    if (_state in ["UP", "GONE"]) then {continue};
    if (isNull _u) then {_e set ["state", "GONE"]; continue};
    if (!alive _u) then {
        _e set ["state", "GONE"];
        _u setVariable ["AIC_killedAt", _now];
        if (([_cmd, "manageCleanup"] call AIC_fnc_getSetting) isEqualTo true) then {
            private _queue = _cmd getOrDefault ["deadQueue", []];
            _queue pushBack _u;
            _cmd set ["deadQueue", _queue];
        };
        continue;
    };
    // somebody who does not ask us has healed him (nothing here lowers the damage of a man who stays down)
    private _hurt = (damage _u) max (_e getOrDefault ["hurt", 0]);
    _e set ["hurt", _hurt];
    if (_state in ["BLEED", "STABLE"] && {(damage _u) < _hurt - 0.01} && {[_cmd, _e, damage _u, grpNull, true] call AIC_fnc_manUp}) then {
        ["%1: a wounded man of %2 was treated by somebody else at %3, he is up again", [_side, _e get "squad", mapGridPosition _u]] call AIC_fnc_log;
        continue;
    };
    if (_state isEqualTo "TREAT") then {
        if ((_now - (_e getOrDefault ["treatAt", _now])) > 240) then {_e set ["state", "BLEED"]};
        continue;
    };
    private _pos = getPosATL _u;
    private _i = [_u] call _fnc_base;
    private _base = if (_i < 0) then {createHashMap} else {_bases select _i};
    if (_state isEqualTo "ABOARD") then {
        private _truck = objectParent _u;
        if (isNull _truck) exitWith {_e set ["state", "STABLE"]; _e set ["since", _now]};
        if (_i < 0 || {(abs (speed _truck)) > 3}) exitWith {
            // nobody brings it home any more: he gets out, for the next truck
            if ([_truck, _e get "since"] call AIC_fnc_truckGivenUp) then {
                [_u, "moveOut"] call AIC_fnc_do;
                _e set ["state", "STABLE"];
                _e set ["since", _now];
            };
            continue;
        };
        [_u, "moveOut"] call AIC_fnc_do;
        _e set ["state", "STABLE"];
        _e set ["since", _now - AIC_WOUND_CALM];
        // (the aid station has him in the next cycle: he is just getting out)
        continue;
    };
    if (!_on) then {
        if !([_cmd, _e, 0.25] call AIC_fnc_manUp) then {_u setDamage 1};
        continue;
    };
    // at a base: the aid station has him
    if (_i >= 0 && {_state isEqualTo "STABLE"} && {(_now - (_e get "since")) >= AIC_WOUND_CALM}) then {
        private _g = _e get "group";
        private _l = [_g, false] call AIC_fnc_groupLeader;
        if (!isNull _l && {(_l distance2D _u) < 400} && {[_cmd, _e, 0] call AIC_fnc_manUp}) then {continue};
        [_cmd, _base, "men", -1] call AIC_fnc_baseStock;
        _cmd set ["broughtBack", (_cmd getOrDefault ["broughtBack", 0]) + 1];
        _e set ["state", "GONE"];
        _e set ["end", "store"];
        deleteVehicle _u;
        continue;
    };
    if ((_now - (_e get "since")) > ([AIC_WOUND_BLEED, AIC_WOUND_WAIT] select (_state isEqualTo "STABLE"))) then {
        _u setDamage 1;
        _e set ["end", ["bled", "waited"] select (_state isEqualTo "STABLE")];
        private _far = selectMin ([1e9] + (_records apply {
            private _l = [_x get "group", false] call AIC_fnc_groupLeader;
            if (isNull _l || {!isNull objectParent _l}) then {1e9} else {_l distance2D _u}
        }));
        private _enemy = [_cmd, _pos, 1000] call AIC_fnc_nearestThreat;
        ["%1: a wounded man of %2 dies at %3, %4 for %5 s; nearest squad on foot %6 m away, nearest known enemy %7", [_side, _e get "squad", mapGridPosition _pos,
            ["untreated", "bandaged, but nobody fetched him,"] select (_state isEqualTo "STABLE"), round (_now - (_e get "since")), round _far,
            if (_enemy isEqualTo []) then {"more than 1000 m"} else {format ["%1 m", round (_enemy distance2D _pos)]}]] call AIC_fnc_log;
        continue;
    };
    // where the wounded near him are brought together
    private _point = _e getOrDefault ["point", []];
    if (_usePoint && {_i < 0}) then {
        private _k = _points findIf {(_x get "pos") isEqualTo _point};
        if (_k < 0 && {(_now - (_e getOrDefault ["pointAt", -1e6])) > 30}) then {
            _e set ["pointAt", _now];
            _point = [_cmd, _pos] call AIC_fnc_woundedPoint;
            _k = _points findIf {(_x get "pos") isEqualTo _point};
        };
        if (_k < 0) then {_point = []} else {(_points select _k) set ["used", _now]};
        _e set ["point", _point];
    } else {
        _point = [];
        _e deleteAt "point";
    };
    // (a bandaged man lies apart from it: anybody who can be spared carries him there)
    private _carry = _point isNotEqualTo [] && {_state isEqualTo "STABLE"} && {(_u distance2D _point) > 25} && {(_e getOrDefault ["carried", 0]) < 3};
    // somebody to help him: a medic, else (bleeding) anybody; own squad first
    private _best = [];
    private _bestScore = 1e9;
    if ((_now - (_e getOrDefault ["tryAt", -1e6])) > 45) then {
        {
            _x params ["_h", "_medic", "_bears"];
            private _d = _h distance2D _u;
            if (_d > AIC_WOUND_HELP || {!_medic && {_state isEqualTo "STABLE"} && {!(_carry && _bears)}} || {_h getVariable ["AIC_helping", false]}) then {continue};
            private _score = _d + ([150, 0] select _medic) + ([50, 0] select ((group _h) isEqualTo (_e get "group")));
            if (_score < _bestScore) then {_bestScore = _score; _best = _x};
        } forEach _helpers;
    };
    if (_best isNotEqualTo []) then {
        (_best select 0) setVariable ["AIC_helping", true];
        [_cmd, _e, _best select 0, _best select 1] spawn AIC_fnc_treatMan;
        continue;
    };
    // (somebody near him who has just tried it tries again)
    if (_state isEqualTo "BLEED" && {(_helpers findIf {((_x select 0) distance2D _u) < AIC_WOUND_HELP}) < 0}) then {_alone pushBack _e};
    if (_i < 0 && {_state isEqualTo "STABLE" || {(_now - (_e get "since")) > 120}}) then {_waiting pushBack _e};
} forEach _list;
[_cmd, _alone] call AIC_fnc_woundedSearch;

// ---------------------------------------------------------------------------
// one more truck for those left lying
// ---------------------------------------------------------------------------
if (_bases isNotEqualTo []) then {
    private _places = []; // [position, men, somebody there has not long to live]
    private _fnc_dying = {([AIC_WOUND_BLEED, AIC_WOUND_WAIT] select ((_x get "state") isEqualTo "STABLE")) - (_now - (_x get "since")) < AIC_RIDES_DYING};
    {
        // (at a point: enough of them, or the first one has waited long enough)
        private _pos = _x get "pos";
        private _fnc_here = {((_x get "unit") distance2D _pos) < (AIC_EVAC_REACH * 0.5)};
        private _n = {call _fnc_here} count _waiting;
        if (_n == 0) then {_x deleteAt "first"; continue};
        if (_n >= AIC_POINT_MEN || {(_now - (_x getOrDefault ["first", _now, true])) >= AIC_POINT_WAIT}) then {
            _places pushBack [_pos, _n, (_waiting findIf {call _fnc_here && _fnc_dying}) >= 0];
        };
        _waiting = _waiting select {!(call _fnc_here)};
    } forEach _points;
    {
        if (!_usePoint || {(_now - (_x get "since")) > AIC_POINT_WAIT}) then {_places pushBack [getPosATL (_x get "unit"), 1, call _fnc_dying]};
    } forEach _waiting;
    private _open = _places select {
        private _p = _x select 0;
        (_fetching findIf {(_x distance2D _p) < AIC_EVAC_REACH}) < 0
    };
    // (those first for whom an attack does not keep the trucks: AIC_fnc_spareTruck)
    _open = (_open select {_x select 2}) + (_open select {!(_x select 2)});
    private _none = 0;
    {
        _x params ["_pos", "_n", "_dying"];
        // (nor to where the last one was lost)
        if (!([_pos] call _fnc_safe) || {[_cmd, "EVAC", _pos] call AIC_fnc_errandPause}) then {continue};
        private _found = [_cmd, _pos, AIC_EVAC_RANGE, "", _n, _dying] call AIC_fnc_errandTruck;
        if (_found isEqualTo [] && {_n > 1}) then {_found = [_cmd, _pos, AIC_EVAC_RANGE, "", 1, _dying] call AIC_fnc_errandTruck};
        _found params [["_rec", createHashMap], ["_truck", objNull]];
        // (perhaps only the road to these is closed)
        if (isNull _truck) then {
            _none = _none + 1;
            if (_none > 2) then {break};
            continue;
        };
        if ([_cmd, _rec, "EVAC", _pos, 60, [["urgent", _dying]]] call AIC_fnc_errandStart) then {
            ["%1: %2 fetches the wounded at %3, %4 m away%5", [_side, typeOf _truck, mapGridPosition _pos, round (_truck distance2D _pos), ["", ", one would die"] select _dying]] call AIC_fnc_log;
        };
        break;
    } forEach _open;
};

// (men go down while this runs: only what is finished is taken out, at once)
isNil {
    private _log = _cmd getOrDefault ["woundedLog", [], true];
    _cmd set ["wounded", (_cmd getOrDefault ["wounded", []]) select {
        private _over = (_x get "state") in ["UP", "GONE"];
        if (_over) then {_log pushBack [_x getOrDefault ["squad", ""], _x getOrDefault ["downAt", _x get "since"], _now, _x getOrDefault ["end", ["killed", "up"] select ((_x get "state") isEqualTo "UP")]]};
        !_over
    }];
    if (count _log > AIC_NEED_LOG_MAX) then {_log deleteRange [0, (count _log) - AIC_NEED_LOG_MAX]};
};
count (_cmd get "wounded")
