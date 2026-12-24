/*
 * Name: AIC_fnc_postWatch
 * Description:
 *   Halts the men of a garrison the moment they reach the positions they were
 *   sent to (unit variable "AIC_garrisonPos", AIC_fnc_garrisonBuildings). The
 *   commander cycle comes round every 30 s, and a man whose move has ended
 *   goes back to his place in the formation meanwhile: he would have been in
 *   his window and left it again before AIC_fnc_monitorGarrison looked. Looks
 *   every AIC_POST_LOOK s while somebody is near, less often as long as all
 *   are far away; a man is there within 1.2 m, or within 3 m once his move is
 *   over, he stands still or comes no nearer for AIC_POST_BELOW s (not at
 *   once: on his way to the door he passes below his window). A man whose
 *   move has ended elsewhere, who stands still
 *   below his position for AIC_POST_BELOW s or within 30 m of it for
 *   AIC_POST_STILL s, cannot get there and is given
 *   another one at once (AIC_fnc_nextPost); not in a fight, where the engine
 *   takes the men where it likes, nor while he is down or helps a wounded man:
 *   after that he is sent to his position once more. In a fight he runs there
 *   (AIC_fnc_postRun, setting "runToPosts") unless he knows of an enemy
 *   within AIC_POST_RUN_FAR m of him, seen in the last AIC_POST_RUN_OLD s;
 *   once he runs, only one within AIC_POST_RUN_NEAR m stops him. AIC_fnc_monitorGarrison does the rest
 *   (stance, where he looks, "AIC_garrisonSpot") in the next cycle. Gunners
 *   go on to their guns, and the leader is only halted when he has a post of
 *   his own, as there. Spawned by whoever sends men to their positions, one
 *   watcher per group and order (group variable "AIC_postWatch", [script,
 *   order token]); it ends when nobody is on his way any more, with the
 *   order, or after AIC_POST_WATCH_MAX s.
 *
 * Parameters:
 *   0: GROUP - infantry group
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_group] spawn AIC_fnc_postWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]]];

if (!isServer || {!canSuspend} || {isNull _group}) exitWith {};
private _token = _group getVariable ["AIC_orderToken", 0];
// (the watcher of the last order may still sleep: it ends by itself)
private _mine = false;
isNil {
    (_group getVariable ["AIC_postWatch", [scriptNull, -1]]) params ["_script", "_its"];
    if (scriptDone _script || {_its isNotEqualTo _token}) then {
        _group setVariable ["AIC_postWatch", [_thisScript, _token]];
        _mine = true;
    };
};
if (!_mine) exitWith {};

private _cmd = [side _group] call AIC_fnc_getCommander;
private _runs = count _cmd > 0 && {([_cmd, "runToPosts"] call AIC_fnc_getSetting) isEqualTo true};
private _until = time + AIC_POST_WATCH_MAX;
private _next = AIC_POST_LOOK; // s until the next look, -1: the end
// man -> [position, how near he has been, when, since when his move is over, where he was last on the move, when, taken off his way, sent once more]
private _walks = createHashMap;
while {_next > 0 && {time < _until}} do {
    // in one piece: a new order between the look and the halt would leave men behind who have just been sent off
    isNil {
        if (isNull _group || {(_group getVariable ["AIC_orderToken", 0]) isNotEqualTo _token}) exitWith {_next = -1};
        _next = 1e6;
        private _leader = leader _group;
        private _halt = [];
        {
            private _pos = _x getVariable ["AIC_garrisonPos", []];
            if (_pos isEqualTo [] || {!alive _x} || {!isNull objectParent _x} || {!isNull (_x getVariable ["AIC_gunnerOf", objNull])}
                || {(_x getVariable ["AIC_garrisonHalt", []]) isEqualTo _pos}
                || {_x isEqualTo _leader && {!(_x getVariable ["AIC_sentry", false])} && {(_x getVariable ["AIC_buildingPos", []]) isEqualTo []}}) then {continue};
            private _d = (ASLToAGL getPosASL _x) distance _pos;
            private _asl = getPosASL _x;
            private _walk = _walks getOrDefault [hashValue _x, []];
            // (right after the order he is not on his way yet, it may take him 5 s to set off)
            private _new = _walk isEqualTo [] || {(_walk select 0) isNotEqualTo _pos};
            if (_new) then {
                _walk = [_pos, 1e6, time, -1, _asl, time + 5, false, 0];
                _walks set [hashValue _x, _walk];
            };
            _walk params ["", "_near", "_when", "_over", "_stood", "_moved", "_off", "_again"];
            // down, a prisoner, busy with a wounded man, frozen (AIC_fnc_setGroupSim): not on his way
            private _busy = (_x getVariable ["AIC_down", -1]) >= 0 || {captive _x} || {(lifeState _x) isEqualTo "INCAPACITATED"} || {_x getVariable ["AIC_helping", false]} || {!simulationEnabled _x};
            if (_d < _near - 0.1) then {_when = time; _walk set [1, _d]; _walk set [2, _when]};
            if ((_asl distance _stood) > 1) then {_moved = time; _walk set [4, _asl]; _walk set [5, _moved]};
            private _ready = !_new && {local _x} && {unitReady _x};
            private _fight = _x getVariable ["AIC_postRun", false] || {(behaviour _x) isEqualTo "COMBAT"};
            // (not while the squad changes its owner: the order is lost, the note of it stays)
            private _run = _runs && {_fight} && {!_busy} && {!(_group getVariable ["AIC_resettle", false])} && {
                private _enemy = [_x, _x] call AIC_fnc_nearestEnemy;
                // (where he was seen, not where he is by now)
                private _at = getPosATL _enemy;
                private _seen = time;
                if (!isNull _enemy && {local _x}) then {
                    private _k = _x targetKnowledge _enemy;
                    _at = _k select 6;
                    // (never seen, only heard or told: counts)
                    if ((_k select 2) >= 0) then {_seen = _k select 2};
                };
                isNull _enemy || {(time - _seen) > AIC_POST_RUN_OLD}
                || {(_at distance2D _x) > ([AIC_POST_RUN_FAR, AIC_POST_RUN_NEAR] select (_x getVariable ["AIC_postRun", false]))}
            };
            if (!_busy && {_d < 1.2 || {_d < 3 && {_ready || {(time - _moved) > 3} || {(time - _when) > AIC_POST_BELOW}}}}) then {
                // (the position, not a flag: a new one is a new walk)
                _x setVariable ["AIC_garrisonHalt", _pos];
                _halt pushBack _x;
                [_x, false] call AIC_fnc_postRun;
                // men do get up there
                if (_d < 1.2 && {(_x getVariable ["AIC_buildingPos", []]) isEqualTo _pos}) then {
                    [_x getVariable ["AIC_building", objNull], _pos, true] call AIC_fnc_postReach;
                };
                continue;
            };
            private _wait = (((_d - 3) / 6) max AIC_POST_LOOK) min 3; // (nobody runs faster than 6 m/s)
            if (_run && {!(_x getVariable ["AIC_postRun", false])}) then {
                [_x, true] call AIC_fnc_postRun;
                _off = true;
            };
            if (!_run) then {[_x, false] call AIC_fnc_postRun};
            // what goes wrong now says nothing about the position
            if (_busy || {_fight && {!_run}}) then {
                {_walk set _x} forEach [[1, 1e6], [2, time], [3, -1], [5, time], [6, true]];
                _next = _next min ([_wait, 2] select _busy);
                continue;
            };
            if (_off) then {
                _walk set [6, false];
                [_x, "doMove", _pos] call AIC_fnc_do;
                _next = _next min AIC_POST_LOOK;
                continue;
            };
            _over = if (_ready) then {[_over, time] select (_over < 0)} else {-1};
            _walk set [3, _over];
            // (some stop a few metres short for good and are never "ready"; one who
            // still moves may be on his way to the stairs: the building must not
            // get a bad name for that, AIC_fnc_postReach)
            private _still = time - _moved;
            private _stuck = (_over >= 0 && {(time - _over) >= 2}) || {local _x && {
                ((_x distance2D _pos) < 5 && {_still > AIC_POST_BELOW}) || {_d < 30 && {_still > AIC_POST_STILL}}
            }};
            // (in a fight that may have other reasons than the position: once more, twice at most)
            if (_stuck && {_run} && {_again < 2} && {(time - (_group getVariable ["AIC_engagedAt", -1e6])) < 30}) then {
                _walk set [7, _again + 1];
                {_walk set _x} forEach [[1, 1e6], [2, time], [3, -1], [5, time], [6, true]];
                _next = _next min _wait;
                continue;
            };
            if (_stuck && {!([_x] call AIC_fnc_nextPost)}) then {
                _x setVariable ["AIC_garrisonHalt", _pos];
                _halt pushBack _x;
                continue;
            };
            _next = _next min ([_wait, AIC_POST_LOOK] select (_ready || {_stuck}));
        } forEach (units _group);
        if (_halt isNotEqualTo []) then {[_halt, "doStop"] call AIC_fnc_do};
        if (_next > 1e5) then {
            _next = -1;
            _group setVariable ["AIC_postWatch", nil];
        };
    };
    if (_next > 0) then {sleep _next};
};
// (time is up: nobody runs any more; with a new order AIC_fnc_clearWaypoints has done it)
if (!isNull _group && {(_group getVariable ["AIC_orderToken", 0]) isEqualTo _token}) then {
    {[_x, false] call AIC_fnc_postRun} forEach (units _group);
};
if (!isNull _group && {((_group getVariable ["AIC_postWatch", [scriptNull, -1]]) select 0) isEqualTo _thisScript}) then {
    _group setVariable ["AIC_postWatch", nil];
};
