/*
 * Name: AIC_fnc_surrenderCycle
 * Description:
 *   Squads that give up, and the prisoners (server; setting "surrender";
 *   once per commander cycle).
 *   A squad on foot surrenders when all of this has been so for
 *   AIC_SURRENDER_TIME s: it is broken (morale) or down to AIC_SURRENDER_LEFT
 *   of its men; its rifles are nearly empty (AIC_AMMO_OUT; setting
 *   "squadAmmo", without it: quite empty); the enemies seen within
 *   AIC_SURRENDER_RANGE m in the last AIC_SURRENDER_FRESH s are
 *   AIC_SURRENDER_ODDS times as strong and all round it (no way out wider
 *   than AIC_SURRENDER_GAP degrees); no other squad of its side is that
 *   near. Never one with a player, nor one with the variable "AIC_hold".
 *   Its men put their weapons down (AIC_fnc_manSurrender), form a group of
 *   their own that nobody commands ("AIC_exclude") and count as losses.
 *   They are listed in the commander key "prisoners" of the enemy who is
 *   strongest there (with no commander on that side: of their own), HashMaps
 *   with "group", "side", "captor", "pos", "since", "state":
 *     WAIT   - they stand there. A truck of the captor (AIC_fnc_errandStart,
 *              kind "PRISONERS") fetches them once no enemy of his is known
 *              near by. Men of their own side within AIC_PRISONER_FREE m,
 *              and no captor, free them: they join that squad. If it is a
 *              player's, or one with "AIC_exclude", and their side has a
 *              commander, they are a squad of their own again (his).
 *              After AIC_PRISONER_WAIT s without a truck they are led away
 *              on foot: taken off the map when no player is near.
 *     ABOARD - in the truck; at a base they are gone for good.
 *   A prisoner whom a player has tied up with ACE's cable ties (ACE's unit
 *   variable "ace_captives_isHandcuffed") is that player's: no truck takes
 *   him, nobody leads him away and his own side does not free him. ACE
 *   takes "captive" from him together with the ties: the next cycle after
 *   that makes him an ordinary prisoner again.
 *   Commander keys "surrendered" (own men who gave up) and
 *   "prisonersTaken" are counted for AIC_fnc_report.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   NUMBER - squads that gave up this time
 *
 * Example:
 *   [_cmd] call AIC_fnc_surrenderCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer || {count _cmd == 0}) exitWith {0};
private _now = time;
private _side = _cmd getOrDefault ["side", sideUnknown];
private _on = ([_cmd, "surrender"] call AIC_fnc_getSetting) isEqualTo true;
private _records = (values (_cmd getOrDefault ["groupData", createHashMap])) select {_x isEqualType createHashMap && {!isNull (_x getOrDefault ["group", grpNull])}};

// ---------------------------------------------------------------------------
// the prisoners
// ---------------------------------------------------------------------------
private _fnc_tied = {_this getVariable ["ace_captives_isHandcuffed", false]};
private _fnc_men = {(units (_this get "group")) select {alive _x && {!(_x call _fnc_tied)}}};
private _fnc_left = {((units (_this get "group")) findIf {alive _x}) >= 0}; // (tied ones too: they may be cut loose again)
private _list = (_cmd getOrDefault ["prisoners", []]) select {_x call _fnc_left};
private _fetching = [];
{
    private _errand = _x getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "PRISONERS") then {continue};
    ([_cmd, _x] call AIC_fnc_errandState) params ["_state", "_detail"];
    if (_state isEqualTo "LOST") then {
        _x deleteAt "errand";
        if ((_x getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_x, true] call AIC_fnc_setIdle};
        continue;
    };
    if (_state isEqualTo "BACK") then {[_cmd, _x] call AIC_fnc_errandEnd; continue};
    _fetching pushBack (_errand get "pos");
    if (_state isEqualTo "GO" || {_detail < AIC_EVAC_LOAD}) then {continue};
    private _truck = objectParent ([_x get "group", false] call AIC_fnc_groupLeader);
    private _room = _truck emptyPositions "cargo";
    private _taken = 0;
    {
        private _p = _x;
        if ((_p get "state") isNotEqualTo "WAIT" || {((_p get "pos") distance2D _truck) > AIC_EVAC_REACH}) then {continue};
        private _men = _p call _fnc_men;
        if (_men isEqualTo []) then {continue};
        // (all of them or none: they are one group)
        if (count _men > _room - _taken) then {_p set ["seats", count _men]; continue};
        {
            [_x, "enableAI", "MOVE"] call AIC_fnc_do;
            [_x, "moveInCargo", _truck] call AIC_fnc_do;
        } forEach _men;
        _p set ["state", "ABOARD"];
        _p set ["since", _now];
        // (men in the back get out once they see somebody they take for an enemy, armed or not)
        _p set ["truck", _truck];
        _taken = _taken + count _men;
    } forEach _list;
    if (_taken > 0) then {[_truck, "setUnloadInCombat", [false, false]] call AIC_fnc_do};
    ["%1: %2 takes %3 prisoners aboard", [_side, typeOf _truck, _taken]] call AIC_fnc_log;
    [_cmd, _x] call AIC_fnc_errandEnd;
} forEach _records;

private _bases = (_cmd getOrDefault ["objectives", []]) select {
    _x isEqualType createHashMap && {(_x getOrDefault ["isBase", false]) isEqualTo true} && {(_x getOrDefault ["owner", sideUnknown]) isEqualTo _side}
};
private _waiting = [];
{
    private _p = _x;
    private _men = _p call _fnc_men;
    if (_men isEqualTo []) then {continue};
    // (cut loose by a player: ACE knows nothing of our captives)
    {
        if (captive _x) then {continue};
        [_x, "setCaptive", true] call AIC_fnc_do;
        if (isNull objectParent _x) then {[_x, "playMoveNow", "AmovPercMstpSsurWnonDnon"] call AIC_fnc_do};
    } forEach _men;
    private _first = _men select 0;
    private _captor = _p get "captor";
    private _atBase = _captor isEqualTo _side && {(_bases findIf {((_x get "pos") distance2D _first) < ((_x getOrDefault ["radius", 300]) max 150)}) >= 0};
    if ((_p get "state") isEqualTo "ABOARD") then {
        private _fnc_truck = {
            private _t = _p getOrDefault ["truck", objNull];
            if (alive _t) then {[_t, "setUnloadInCombat", [true, false]] call AIC_fnc_do}; // (as it is by default)
            _p deleteAt "truck";
        };
        if (isNull objectParent _first) exitWith {
            // (the truck was lost and they got out)
            call _fnc_truck;
            _p set ["state", "WAIT"]; _p set ["since", _now]; _p set ["pos", getPosATL _first];
        };
        if (_atBase && {(abs (speed objectParent _first)) < 3}) then {
            call _fnc_truck;
            _p set ["state", "GONE"];
        } else {
            // nobody brings it home any more: they wait beside it for the next one
            private _t = objectParent _first;
            if ([_t, _p get "since"] call AIC_fnc_truckGivenUp) then {
                call _fnc_truck;
                {[_x, "moveOut", 0] call AIC_fnc_do; [_x, "disableAI", "MOVE"] call AIC_fnc_do} forEach _men;
                _p set ["state", "WAIT"]; _p set ["since", _now]; _p set ["pos", getPosATL _t];
            };
        };
    } else {
        // their own people are there
        private _near = (_first nearEntities ["CAManBase", AIC_PRISONER_FREE]) select {alive _x && {!captive _x} && {(_x getVariable ["AIC_down", -1]) < 0}};
        private _theirs = _p get "side";
        private _friends = _near select {(side group _x) isEqualTo _theirs && {(group _x) isNotEqualTo (_p get "group")}
            && {!((group _x) getVariable ["AIC_prisoners", false])}}; // (nor prisoners just cut loose beside them)
        if (_friends isNotEqualTo [] && {(_near findIf {(side group _x) isEqualTo _captor}) < 0}) exitWith {
            // (a player is not given men he did not ask for, while there is somebody else to lead them)
            private _friend = _friends findIf {!((group _x) getVariable ["AIC_exclude", false]) && {((units group _x) findIf {isPlayer _x}) < 0}};
            private _to = group (_friends select (_friend max 0));
            if (_friend < 0 && {count ([_theirs] call AIC_fnc_getCommander) > 0}) then {
                _to = _p get "group";
                if (((units _to) findIf {alive _x && {_x call _fnc_tied}}) >= 0) then {
                    // (it stays the group of those who are still tied)
                    _to = createGroup [_theirs, true];
                } else {
                    _to setVariable ["AIC_exclude", false, true];
                    _to setVariable ["AIC_prisoners", nil];
                };
            };
            {
                _x setVariable ["AIC_prisoner", nil];
                [_x, "surrender", false] call AIC_fnc_do;
            } forEach _men;
            if (_to isNotEqualTo (_p get "group")) then {[_men, "joinSilent", _to] call AIC_fnc_do};
            [_men, "doFollow", leader _to] call AIC_fnc_do;
            _p set ["state", "FREE"];
            ["%1: %2 prisoners are freed at %3", [_theirs, count _men, mapGridPosition _first]] call AIC_fnc_log;
        };
        if (_atBase) exitWith {_p set ["state", "GONE"]};
        if ((_now - (_p get "since")) > AIC_PRISONER_WAIT && {((allPlayers - entities "HeadlessClient_F") findIf {(_x distance2D _first) < 600}) < 0}) exitWith {_p set ["state", "GONE"]};
        if (_captor isEqualTo _side && {(_now - (_p get "since")) > 60}) then {_waiting pushBack _p};
    };
    if ((_p get "state") isEqualTo "GONE") then {
        if (_captor isEqualTo _side) then {_cmd set ["prisonersTaken", (_cmd getOrDefault ["prisonersTaken", 0]) + count _men]};
        private _g = _p get "group";
        {
            if (!isNull objectParent _x) then {(objectParent _x) deleteVehicleCrew _x} else {deleteVehicle _x};
        } forEach ((units _g) select {!(_x call _fnc_tied)});
        [_g] call AIC_fnc_deleteGroup; // (only once it is empty)
    };
    // those who are tied stay behind, and on the list
    if ((_p get "state") in ["GONE", "FREE"] && {((units (_p get "group")) findIf {alive _x && {_x call _fnc_tied}}) >= 0}) then {
        _p set ["state", "WAIT"]; _p set ["since", _now];
    };
} forEach _list;

// one more truck
{
    private _pos = _x get "pos";
    if ((_fetching findIf {(_x distance2D _pos) < AIC_EVAC_REACH}) >= 0 || {_bases isEqualTo []}) then {continue};
    if (([_cmd, _pos, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []) then {continue};
    ([_cmd, _pos, AIC_EVAC_RANGE, "", _x getOrDefault ["seats", 1]] call AIC_fnc_errandTruck) params [["_rec", createHashMap], ["_truck", objNull]];
    if (isNull _truck) then {continue};
    if ([_cmd, _rec, "PRISONERS", _pos, 60] call AIC_fnc_errandStart) then {
        ["%1: %2 fetches the prisoners at %3", [_side, typeOf _truck, mapGridPosition _pos]] call AIC_fnc_log;
    };
    break;
} forEach _waiting;
// (the other side's commander adds to the list while this runs: only what is finished is taken out, at once)
isNil {_cmd set ["prisoners", (_cmd getOrDefault ["prisoners", []]) select {!((_x get "state") in ["GONE", "FREE"]) && {_x call _fnc_left}}]; true};
if (!_on) exitWith {0};

// ---------------------------------------------------------------------------
// own squads that have had enough
// ---------------------------------------------------------------------------
private _enemies = [];
{
    private _g = _x getOrDefault ["group", grpNull];
    private _p = _x getOrDefault ["pos", []];
    if (count _p >= 2 && {(_x getOrDefault ["power", 0]) > 0} && {(_now - (_x getOrDefault ["lastSeen", -1e6])) < AIC_SURRENDER_FRESH}
        && {!((_x getOrDefault ["type", ""]) in ["HELI", "PLANE", "NAVAL"])}) then {
        _enemies pushBack [_p, _x get "power", _x getOrDefault ["side", if (isNull _g) then {sideUnknown} else {side _g}]];
    };
} forEach (_cmd getOrDefault ["knownEnemies", []]);
private _ammoOn = ([_cmd, "squadAmmo"] call AIC_fnc_getSetting) isEqualTo true;
private _gave = 0;
{
    private _rec = _x;
    private _g = _rec get "group";
    private _done = true;
    call {
        if (!((_rec getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH"]) || {(_rec getOrDefault ["cache", []]) isNotEqualTo []}
            || {_g getVariable ["AIC_hold", false]}) exitWith {};
        private _broken = (_rec getOrDefault ["brokenUntil", -1]) > _now || {(_rec getOrDefault ["strength", 1]) <= AIC_SURRENDER_LEFT};
        if (!_broken || {_enemies isEqualTo []}) exitWith {};
        private _men = (units _g) select {alive _x};
        // the last ones in a lost place, after a long quiet (AIC_fnc_holdOut)
        private _over = ((_rec getOrDefault ["holdOut", createHashMap]) getOrDefault ["giveUp", false]) isEqualTo true;
        // (nobody gives up in a vehicle; those last ones leave their static guns for it)
        if (_men isEqualTo [] || {(_men findIf {isPlayer _x || {!isNull objectParent _x && {!_over || {!((objectParent _x) isKindOf "StaticWeapon")}}}}) >= 0}) exitWith {};
        private _empty = _over || {if (_ammoOn) then {([_g] call AIC_fnc_squadAmmo) < AIC_AMMO_OUT} else {
            (_men findIf {private _u = _x; (_u ammo (primaryWeapon _u)) > 0 || {((magazines _u) findIf {_x in (compatibleMagazines [primaryWeapon _u, "this"])}) >= 0}}) < 0
        }};
        if (!_empty) exitWith {};
        private _pos = getPosATL ([_g, false] call AIC_fnc_groupLeader);
        // the enemies round it: how strong, and is there a way out
        private _sum = 0;
        private _dirs = [];
        private _bySide = createHashMap;
        {
            _x params ["_p", "_pw", "_s"];
            if ((_p distance2D _pos) > AIC_SURRENDER_RANGE) then {continue};
            _sum = _sum + _pw;
            _dirs pushBack (_pos getDir _p);
            _bySide set [str _s, (_bySide getOrDefault [str _s, 0]) + _pw];
        } forEach _enemies;
        if (_dirs isEqualTo [] || {!_over && {_sum < AIC_SURRENDER_ODDS * ((_rec getOrDefault ["power", 1]) max 0.5) || {count _dirs < 2}}}) exitWith {};
        _dirs sort true;
        private _gap = 360 - (_dirs select -1) + (_dirs select 0);
        for "_i" from 1 to (count _dirs - 1) do {_gap = _gap max ((_dirs select _i) - (_dirs select (_i - 1)))};
        if (!_over && {_gap > AIC_SURRENDER_GAP}) exitWith {};
        if (!_over && {(_records findIf {
            private _o = _x get "group";
            _o isNotEqualTo _g && {(_x getOrDefault ["type", ""]) in ["INF", "MOTOR", "MECH", "ARMOR"]} && {
                private _l = [_o, false] call AIC_fnc_groupLeader;
                !isNull _l && {(_l distance2D _pos) < AIC_SURRENDER_RANGE}
            }
        }) >= 0}) exitWith {};
        _done = false;
        // (disarmed and moved into a group of their own in one go: that takes men who are local)
        private _home = [_rec, 180] call AIC_fnc_callHome;
        if (_now - (_rec getOrDefault ["giveUpSince", _now, true]) < AIC_SURRENDER_TIME) exitWith {};
        if (!_home) exitWith {};

        // they do
        private _captor = sideUnknown;
        private _most = 0;
        {if ((_bySide getOrDefault [str _x, 0]) > _most) then {_most = _bySide get (str _x); _captor = _x}} forEach [west, east, independent];
        private _pow = createGroup [_side, true];
        _pow setVariable ["AIC_exclude", true, true];
        _pow setVariable ["AIC_prisoners", true];
        private _task = _rec getOrDefault ["task", ""];
        private _name = groupId _g; // (the group is gone once its men have left it)
        {
            _x setVariable ["AIC_prisoner", true];
            if (!isNull objectParent _x) then {[_x, "moveOut"] call AIC_fnc_do};
            [_x, "surrender", true] call AIC_fnc_do;
        } forEach _men;
        [_g] call AIC_fnc_clearWaypoints;
        [_g, false] call AIC_fnc_setMarch; // (their automatic combat mode back, before they leave it)
        private _log = (_cmd getOrDefault ["lossLog", []]) + (_men apply {[_now, "U", hashValue _g, ["", _rec getOrDefault ["objective", ""]] select (_task isEqualTo "ATTACK")]});
        if (count _log > AIC_LOSS_LOG_MAX) then {_log = _log select [count _log - AIC_LOSS_LOG_MAX]};
        _cmd set ["lossLog", _log];
        [_men, "joinSilent", _pow] call AIC_fnc_do;
        _cmd set ["surrendered", (_cmd getOrDefault ["surrendered", 0]) + count _men];
        private _holder = [_captor] call AIC_fnc_getCommander;
        if (count _holder == 0) then {_holder = _cmd};
        private _prisoners = createHashMapFromArray [
            ["group", _pow], ["side", _side], ["captor", _captor], ["pos", _pos], ["since", _now], ["state", "WAIT"]
        ];
        isNil {_holder set ["prisoners", (_holder getOrDefault ["prisoners", []]) + [_prisoners]]; true};
        _gave = _gave + 1;
        ["%1: %2 surrenders to %3 at %4: %5 men left, %6", [
            _side, _name, _captor, mapGridPosition _pos, count _men, ["no ammunition, enemies all round", "the place is lost and nobody comes"] select _over
        ]] call AIC_fnc_log;
    };
    if (_done) then {_rec deleteAt "giveUpSince"};
} forEach _records;

_gave
