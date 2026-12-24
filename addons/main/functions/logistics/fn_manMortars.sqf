/*
 * Name: AIC_fnc_manMortars
 * Description:
 *   A mortar whose crew is dead gets another one (settings "keepGunsManned" and "useArtillery"; for a crew out
 *   of a squad also "dynamicSquads"). Commander key "mortars" remembers every mortar of his batteries and who
 *   mans it: [gun, group, empty since (-1 = manned), crews sent]. One is taken over when nobody has sat in it
 *   for AIC_MORTAR_EMPTY s, no enemy is known within AIC_MORTAR_CALM m of it and it is not in a place he holds
 *   (AIC_fnc_inEnemyPlace): by what is left of the crew
 *   itself, else by AIC_POST_STAFF men of the largest squad within AIC_MORTAR_NEAR m that is not fighting
 *   (AIC_fnc_splitGroup). They walk there as a battery that changes position does (group variable
 *   "AIC_gunsMoving": type "ARTY", no other orders) and are a battery from then on. Who has not got there in
 *   time is a team of his squad again. AIC_GUN_TRIES crews for each mortar, one a cycle.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   GROUP - the new crew, grpNull = none was sent
 *
 * Example:
 *   [_cmd] call AIC_fnc_manMortars;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0} || {(["keepGunsManned", "useArtillery"] findIf {!(([_cmd, _x] call AIC_fnc_getSetting) isEqualTo true)}) >= 0}) exitWith {grpNull};
private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _now = time;
private _notes = (_cmd getOrDefault ["mortars", []]) select {alive (_x select 0)};
{
    if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["type", ""]) isNotEqualTo "ARTY"}) then {continue};
    private _g = _x getOrDefault ["group", grpNull];
    {
        private _gun = objectParent _x;
        if (isNull _gun || {!alive _x} || {(gunner _gun) isNotEqualTo _x} || {!(_gun isKindOf "StaticWeapon")} || {getNumber (configOf _gun >> "artilleryScanner") != 1}) then {continue};
        private _i = _notes findIf {(_x select 0) isEqualTo _gun};
        if (_i < 0) then {_notes pushBack [_gun, _g, -1, 0]} else {(_notes select _i) set [1, _g]; (_notes select _i) set [2, -1]};
    } forEach (units _g);
} forEach (values _groupData);
_cmd set ["mortars", _notes];

private _new = grpNull;
{
    private _note = _x;
    _note params ["_gun", "_crew", "_since", "_sent"];
    private _rec = if (isNull _crew) then {createHashMap} else {_groupData getOrDefault [hashValue _crew, createHashMap]};
    private _left = if (isNull _crew) then {[]} else {(units _crew) select {alive _x && {(_x getVariable ["AIC_down", -1]) < 0} && {!captive _x}}};
    // (manned, carried to another place, or its crew is not ours to command any more)
    if (alive gunner _gun || {isObjectHidden _gun} || {(_gun getVariable ["AIC_gunBusy", -1]) > _now} || {(locked _gun) == 2}
        || {_left isNotEqualTo [] && {count _rec == 0 || {_crew getVariable ["AIC_gunsMoving", false]}}}) then {_note set [2, -1]; continue};
    if (_since < 0) then {_note set [2, _now]; continue};
    if ((_now - _since) < AIC_MORTAR_EMPTY || {_sent >= AIC_GUN_TRIES}) then {continue};
    private _pos = getPosATL _gun;
    if (([_cmd, _pos, AIC_MORTAR_CALM] call AIC_fnc_nearestThreat) isNotEqualTo [] || {[_cmd, _pos] call AIC_fnc_inEnemyPlace}) then {continue};

    private _team = grpNull;
    private _from = []; // what the squad does whose men they are
    if (_left isNotEqualTo [] && {count _left <= AIC_CREW_MEN} && {(_rec getOrDefault ["type", ""]) isEqualTo "INF"} && {(_rec getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"]}
        && {((leader _crew) distance2D _pos) < AIC_MORTAR_NEAR} && {[_crew] call AIC_fnc_mayTake} && {(_left findIf {isPlayer _x || {!isNull objectParent _x}}) < 0}) then {
        _team = _crew;
    } else {
        private _best = createHashMap;
        private _bestN = AIC_POST_STAFF + AIC_TEAM_MIN_SIZE;
        {
            if (!(_x isEqualType createHashMap) || {(_x getOrDefault ["type", ""]) isNotEqualTo "INF"} || {!((_x getOrDefault ["task", ""]) in ["DEFEND", "PATROL", "IDLE"])}
                || {(_x getOrDefault ["cache", []]) isNotEqualTo []}) then {continue};
            private _g = _x getOrDefault ["group", grpNull];
            private _l = [_g] call AIC_fnc_groupLeader;
            if (isNull _l || {(_l distance2D _pos) > AIC_MORTAR_NEAR} || {!([_g] call AIC_fnc_mayTake)} || {"holdOut" in _x}
                || {_g getVariable ["AIC_noSplit", false]} || {(_x getOrDefault ["outpost", []]) isNotEqualTo []} || {(_x getOrDefault ["teamId", 0]) > 0}
                || {(_x getOrDefault ["opReserve", false]) isEqualTo true} || {(_x getOrDefault ["brokenUntil", -1]) > _now} || {count (_x getOrDefault ["recover", createHashMap]) > 0}
                || {(_now - (_x getOrDefault ["lastEngaged", -1e6])) < 120} || {count ([_g] call AIC_fnc_spareMen) < AIC_POST_STAFF}) then {continue};
            private _n = [_x] call AIC_fnc_squadSize;
            if (_n >= _bestN) then {_bestN = _n; _best = _x};
        } forEach (values _groupData);
        // (a squad on a headless client cannot be split there: next cycle)
        if (count _best == 0 || {!([_best] call AIC_fnc_callHome)}) exitWith {};
        private _squad = _best get "group";
        _from = [_best get "task", +(_best getOrDefault ["taskPos", []]), _best getOrDefault ["objective", ""]];
        private _men = [];
        {
            _men pushBack [parseNumber (([_x] call AIC_fnc_manRole) in ["LAUNCHER", "MG", "MEDIC"]), _x distance2D _gun, _forEachIndex, _x];
        } forEach ([_squad] call AIC_fnc_spareMen);
        _men sort true;
        _team = ([_cmd, _squad, 2, (_men select [0, AIC_POST_STAFF]) apply {_x select 3}, true] call AIC_fnc_splitGroup) param [0, grpNull];
    };
    if (isNull _team) then {continue};

    _note set [1, _team];
    _note set [2, -1];
    _note set [3, _sent + 1];
    _new = _team;
    private _tRec = _groupData getOrDefault [hashValue _team, createHashMap];
    {_tRec set _x} forEach [
        ["type", "ARTY"], ["task", "IDLE"], ["taskPos", [_pos select 0, _pos select 1, 0]], ["taskTime", _now], ["objective", ""],
        ["lastPos", getPosATL leader _team], ["lastMoveTime", _now], ["vehPosts", false]
    ];
    _team setVariable ["AIC_gunsMoving", true];
    ["%1: %2 (%3 men) take over the mortar at %4, empty for %5 s", [_side, groupId _team, count units _team, _pos apply {round _x}, round (_now - _since)]] call AIC_fnc_log;
    [_cmd, _team, _gun, _from] spawn {
        params ["_cmd", "_team", "_gun", "_from"];
        private _hash = hashValue _team;
        private _fnc_ours = {!isNull _team && {_hash in (_cmd getOrDefault ["groupData", createHashMap])}};
        [_cmd, _team, false] call AIC_fnc_setGroupSim;
        [_team] call AIC_fnc_clearWaypoints;
        [_team, false] call AIC_fnc_setMarch;
        [_team, "setBehaviourStrong", "AWARE"] call AIC_fnc_do;
        private _wp = _team addWaypoint [getPosATL _gun, 0];
        _wp setWaypointType "MOVE";
        _wp setWaypointSpeed "FULL";
        _wp setWaypointCompletionRadius 5;
        [_team, "setCurrentWaypoint", _wp] call AIC_fnc_do;
        private _limit = time + 60 + ((leader _team) distance2D _gun);
        private _man = objNull;
        waitUntil {
            sleep 2;
            _man = ((units _team) select {alive _x && {isNull objectParent _x} && {(_x getVariable ["AIC_down", -1]) < 0} && {(_x distance _gun) < 12}}) param [0, objNull];
            !(call _fnc_ours) || {time > _limit} || {!alive _gun} || {alive gunner _gun} || {!isNull _man} || {((units _team) findIf {alive _x}) < 0}
        };
        if (!isNull _man && {call _fnc_ours} && {alive _gun} && {!alive gunner _gun}) then {
            // (a dead man in the seat would be in the way)
            {if (!alive _x) then {[_x, "moveOut"] call AIC_fnc_do}} forEach crew _gun;
            sleep 1;
            [_team] call AIC_fnc_clearWaypoints;
            [_man, "batch", [["assignAsGunner", _gun], ["moveInGunner", _gun]]] call AIC_fnc_do;
            sleep 5;
        };
        if (isNull _team) exitWith {};
        _team setVariable ["AIC_gunsMoving", nil];
        // (nobody got there: back to their squad, AIC_fnc_teamCycle)
        if (_from isNotEqualTo [] && {call _fnc_ours} && {((units _team) findIf {alive _x}) >= 0} && {(group gunner _gun) isNotEqualTo _team}) then {
            private _r = (_cmd get "groupData") get _hash;
            _r set ["type", "INF"];
            _from params ["_task", "_at", "_objId"];
            if (count _at >= 2 && {_task isNotEqualTo "IDLE"} && {[_cmd, _team, _task, _at, _objId, true] call AIC_fnc_issueOrder}) then {_r set ["rejoin", true]};
        };
    };
    break;
} forEach _notes;
_new
