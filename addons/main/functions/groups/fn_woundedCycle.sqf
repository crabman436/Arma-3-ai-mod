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
 *   1. A medic within AIC_WOUND_HELP m gets him on his feet, else anybody
 *      of his side stops the bleeding; own squad first, not while the
 *      helper's squad was hit in the last AIC_WOUND_CALM s.
 *   2. Those left lying are fetched: a truck (AIC_fnc_errandStart, kind
 *      "EVAC") drives there when no enemy is known near by, takes all it
 *      has room for and brings them to a base.
 *   3. At a base he goes back to his squad if it is there, else he counts as
 *      a man in store (AIC_fnc_baseStock) and comes back as a replacement.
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
{
    private _errand = _x getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "EVAC") then {continue};
    ([_cmd, _x] call AIC_fnc_errandState) params ["_state", "_detail"];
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
    private _truck = objectParent ([_x get "group", false] call AIC_fnc_groupLeader);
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
    [_cmd, _x] call AIC_fnc_errandEnd;
} forEach _records;
if (_list isEqualTo []) exitWith {0};

// ---------------------------------------------------------------------------
// each man
// ---------------------------------------------------------------------------
private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
};
// helpers: [unit, medic] of the squads on foot that are not under fire
private _helpers = [];
if (_on && {(_list findIf {(_x get "state") in ["BLEED", "STABLE"]}) >= 0}) then {
    {
        if (!((_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH"]) || {(_now - (_x getOrDefault ["lastHit", -1e6])) < AIC_WOUND_CALM}
            || {(_x getOrDefault ["cache", []]) isNotEqualTo []} || {(_x getOrDefault ["task", ""]) in ["TRANSPORTED", "RETREAT"]}) then {continue};
        private _l = [_x get "group", false] call AIC_fnc_groupLeader;
        if ((_list findIf {(_x get "state") in ["BLEED", "STABLE"] && {((_x get "unit") distance2D _l) < 2 * AIC_WOUND_HELP}}) < 0) then {continue};
        {
            if (alive _x && {isNull objectParent _x} && {!isPlayer _x} && {_x isNotEqualTo _l || {_x getUnitTrait "medic"}}
                && {!(_x getVariable ["AIC_helping", false])} && {(_x getVariable ["AIC_down", -1]) < 0}) then {
                _helpers pushBack [_x, _x getUnitTrait "medic"];
            };
        } forEach (units (_x get "group"));
    } forEach _records;
};
private _waiting = [];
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
    if (_state isEqualTo "TREAT") then {
        if ((_now - (_e getOrDefault ["treatAt", _now])) > 240) then {_e set ["state", "BLEED"]};
        continue;
    };
    private _pos = getPosATL _u;
    private _i = _bases findIf {((_x get "pos") distance2D _u) < ((_x getOrDefault ["radius", 300]) max 150)};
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
        deleteVehicle _u;
        continue;
    };
    if ((_now - (_e get "since")) > ([AIC_WOUND_BLEED, AIC_WOUND_WAIT] select (_state isEqualTo "STABLE"))) then {
        _u setDamage 1;
        continue;
    };
    // somebody to help him: a medic, else (bleeding) anybody; own squad first
    private _best = [];
    private _bestScore = 1e9;
    if ((_now - (_e getOrDefault ["tryAt", -1e6])) > 45) then {
        {
            _x params ["_h", "_medic"];
            private _d = _h distance2D _u;
            if (_d > AIC_WOUND_HELP || {!_medic && {_state isEqualTo "STABLE"}} || {_h getVariable ["AIC_helping", false]}) then {continue};
            private _score = _d + ([150, 0] select _medic) + ([50, 0] select ((group _h) isEqualTo (_e get "group")));
            if (_score < _bestScore) then {_bestScore = _score; _best = _x};
        } forEach _helpers;
    };
    if (_best isNotEqualTo []) then {
        (_best select 0) setVariable ["AIC_helping", true];
        [_cmd, _e, _best select 0, _best select 1] spawn AIC_fnc_treatMan;
        continue;
    };
    if (_i < 0 && {_state isEqualTo "STABLE" || {(_now - (_e get "since")) > 120}}) then {_waiting pushBack _e};
} forEach _list;

// ---------------------------------------------------------------------------
// one more truck for those left lying
// ---------------------------------------------------------------------------
if (_waiting isNotEqualTo [] && {_bases isNotEqualTo []}) then {
    private _open = _waiting select {
        private _u = _x get "unit";
        (_fetching findIf {(_x distance2D _u) < AIC_EVAC_REACH}) < 0
    };
    {
        private _pos = getPosATL (_x get "unit");
        if (([_cmd, _pos, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};
        ([_cmd, _pos, AIC_EVAC_RANGE, "", 1] call AIC_fnc_errandTruck) params [["_rec", createHashMap], ["_truck", objNull]];
        if (isNull _truck) exitWith {};
        if ([_cmd, _rec, "EVAC", _pos, 60] call AIC_fnc_errandStart) then {
            ["%1: %2 fetches the wounded at %3, %4 m away", [_side, typeOf _truck, mapGridPosition _pos, round (_truck distance2D _pos)]] call AIC_fnc_log;
        };
        break;
    } forEach _open;
};

// (men go down while this runs: only what is finished is taken out, at once)
isNil {_cmd set ["wounded", (_cmd getOrDefault ["wounded", []]) select {!((_x get "state") in ["UP", "GONE"])}]};
count (_cmd get "wounded")
