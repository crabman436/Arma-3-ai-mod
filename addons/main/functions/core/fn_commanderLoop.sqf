/*
    Function: AIC_fnc_commanderLoop

    Description:
        Main scheduled loop of a commander. While the commander is
        "enabled" it runs AIC_fnc_commanderCycle and then waits for the
        remaining part of "loopInterval" (read every iteration so changes
        apply live). Must be spawned.

        The first cycle runs in pieces, each in one go (unscheduled, a few
        long frames at the start of the mission, short ones between them),
        its orders in slices of "openingSlice" s (AIC_fnc_commanderCycle,
        AIC_fnc_garrisonCycle):
        scheduled scripts get about 3 ms per frame,
        which stretched it to 15-28 s for a hundred groups while the whole
        army stood idle. It is the "opening" (commander key, only during
        that cycle): its orders are given at once, without "orderDelay"
        (AIC_fnc_queueOrder); the plan was made before the battle.
        What depends on the ground only (AIC_fnc_garrisonLayout of every
        place, AIC_fnc_parkPlaces of its own bases) is worked out just
        before it, one place a frame, so that these frames are shorter:
        own bases, own places, then the others from the nearest on, for
        AIC_OPENING_GROUND s at most. The cycle works out what is left.
        (Only with "manageGarrisons"; parking places only with
        "useVehicleParks" and "spreadParking".)

        While it waits, orders that fall due (AIC_fnc_queueOrder) go out
        within AIC_REPLAN_POLL s, not at the start of the next cycle.

        Commanders take turns (AIC_ns "thinking": side): all
        scheduled scripts share about 3 ms a frame, so two cycles at the same
        time take twice as long each. One after the other, the first is done
        in half the time and the second no later. Nobody waits longer than
        AIC_TURN_WAIT s; the opening does not wait.

        The wait ends early when a replan has been requested
        (AIC_fnc_requestReplan, commander key "replanRequested", e.g. a
        group met the enemy) and at least "replanMinInterval" seconds have
        passed since the last cycle ended, so a fight is answered within
        seconds without the cycle ever running back to back. The request
        is cleared at the start of every cycle. The wait checks every
        AIC_REPLAN_POLL s and also ends when the commander is disabled.

    Parameters:
        0: HASHMAP - commander

    Returns:
        Nothing

    Example:
        private _h = [_cmd] spawn AIC_fnc_commanderLoop;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

if (!isServer) exitWith {};
if (count _cmd == 0) exitWith {};

private _side = _cmd getOrDefault ["side", sideUnknown];

// let the mission finish initialising before the first think step
waitUntil { time > 0 };
sleep 1;

// what the mission maker should know: the map now, the troops once scripts have made theirs
[_cmd] call AIC_fnc_checkMission;
private _troopsAt = time + AIC_CHECK_GROUPS;
private _attackAt = time + AIC_CHECK_ATTACK;

// what the ground says about each place, for the first cycle: it is kept for good, and shared (each
// in one piece, so that the other commander, who asks for the same places, finds it done)
private _hq = _cmd getOrDefault ["hq", []];
private _places = if (([_cmd, "manageGarrisons"] call AIC_fnc_getSetting) isEqualTo true) then { _cmd getOrDefault ["objectives", []] } else { [] };
private _parks = ([_cmd, "useVehicleParks"] call AIC_fnc_getSetting) isEqualTo true && { ([_cmd, "spreadParking"] call AIC_fnc_getSetting) isEqualTo true };
private _ground = [];
{
    if !(_x isEqualType createHashMap) then { continue };
    private _own = (_x getOrDefault ["owner", sideUnknown]) isEqualTo _side;
    private _base = _own && { (_x getOrDefault ["isBase", false]) isEqualTo true };
    private _at = _x getOrDefault ["pos", []];
    private _far = if (_hq isEqualType [] && { count _hq >= 2 } && { _at isEqualType [] } && { count _at >= 2 }) then { _at distance2D _hq } else { 0 };
    _ground pushBack [[[2, 1] select _own, 0] select _base, _far, _forEachIndex];
} forEach _places;
_ground sort true;
private _until = diag_tickTime + AIC_OPENING_GROUND;
{
    _x params ["_class", "", "_i"];
    private _place = _places select _i;
    {
        if (diag_tickTime > _until) then { break };
        private _t0 = diag_tickTime;
        isNil { [_place] call _x };
        if ((diag_tickTime - _t0) > 0.002) then { sleep 0.001 };
    } forEach ([[AIC_fnc_garrisonLayout], [AIC_fnc_garrisonLayout, AIC_fnc_parkPlaces]] select (_parks && { _class == 0 }));
    if (diag_tickTime > _until) then { break };
} forEach _ground;

["Commander loop started for %1", [_side]] call AIC_fnc_log;

private _cycle = 0;
private _earlyReason = "";
// (after a saved game was loaded there may be another one in his place: AIC_fnc_afterLoad)
private _fnc_replaced = {
    private _now = ((AIC_ns getOrDefault ["commanders", createHashMap]) getOrDefault [_side, createHashMap]) getOrDefault ["born", -1];
    _now >= 0 && { _now isNotEqualTo (_cmd getOrDefault ["born", -1]) }
};
while { (_cmd getOrDefault ["enabled", false]) isEqualTo true && { !(call _fnc_replaced) } } do {
    if (_cycle > 0) then {
        private _latest = diag_tickTime + AIC_TURN_WAIT;
        waitUntil {
            private _go = true;
            isNil {
                _go = (AIC_ns getOrDefault ["thinking", _side]) isEqualTo _side || { diag_tickTime > _latest };
                if (_go) then { AIC_ns set ["thinking", _side]; };
            };
            _go
        };
    };
    private _start = diag_tickTime;
    private _startTime = time;

    // cleared before the cycle reads the battlefield: a group that meets the
    // enemy while this cycle runs asks for the next one
    _cmd set ["replanRequested", false];
    _cmd set ["replanReason", ""];
    _cmd set ["replanUrgent", false];

    if (_cycle == 0) then {
        _cmd set ["opening", true];
        private _frame = diag_frameNo;
        [_cmd] call AIC_fnc_commanderCycle;
        _cmd deleteAt "opening";
        ["%1: the opening took %2 ms, %3 frames", [_side, round (1000 * (diag_tickTime - _start)), diag_frameNo - _frame + 1]] call AIC_fnc_log;
    } else {
        [_cmd] call AIC_fnc_commanderCycle;
    };
    if ((AIC_ns getOrDefault ["thinking", sideUnknown]) isEqualTo _side) then { AIC_ns deleteAt "thinking"; };
    _cycle = _cycle + 1;
    if (_troopsAt >= 0 && { time >= _troopsAt }) then {
        _troopsAt = -1;
        [_cmd, true] call AIC_fnc_checkMission;
    };
    // has he attacked a place by now? If not, the mission maker is told why
    if (_attackAt >= 0) then {
        if (((_cmd getOrDefault ["plan", []]) findIf { (_x getOrDefault ["task", ""]) isEqualTo "ATTACK" && { (_x getOrDefault ["objective", ""]) isNotEqualTo "" } }) >= 0) exitWith { _attackAt = -1; };
        if (time >= _attackAt) then {
            _attackAt = -1;
            [_cmd] call AIC_fnc_checkAttack;
        };
    };
    private _cycleEnd = time;

    private _elapsed = diag_tickTime - _start;
    if (!isNil "AIC_ns" && { AIC_ns getOrDefault ["debug", false] isEqualTo true }) then {
        private _why = ["", format [" (early: %1)", _earlyReason]] select (_earlyReason != "");
        ["%1 cycle %2 took %3 ms%4", [_side, _cycle, round (_elapsed * 1000), _why]] call AIC_fnc_log;
    };

    private _interval = ([_cmd, "loopInterval"] call AIC_fnc_getSetting) max 5;
    private _minReplan = ([_cmd, "replanMinInterval"] call AIC_fnc_getSetting) max 5;
    // the schedule is game time: subtract the cycle's game-time length (wall
    // time is only for the log; it differs under setTimeMultiplier)
    // (at least 5 s between cycles, also after one that ran over the interval)
    private _nextCycle = _cycleEnd + ((_interval - (_cycleEnd - _startTime)) max 5);
    private _replanAt = _cycleEnd + _minReplan;
    private _urgentAt = _cycleEnd + 5;

    waitUntil {
        sleep AIC_REPLAN_POLL;
        if (((_cmd getOrDefault ["orderQueue", []]) findIf { count _x >= 5 && { (_x select 0) <= time } }) >= 0) then {
            [_cmd] call AIC_fnc_drainOrders;
        };
        !((_cmd getOrDefault ["enabled", false]) isEqualTo true)
        || { time >= _nextCycle }
        || {
            (_cmd getOrDefault ["replanRequested", false]) isEqualTo true
            && { time >= _replanAt || { (_cmd getOrDefault ["replanUrgent", false]) isEqualTo true && { time >= _urgentAt } } }
        }
    };

    _earlyReason = "";
    if (time < _nextCycle && { (_cmd getOrDefault ["replanRequested", false]) isEqualTo true }) then {
        _earlyReason = _cmd getOrDefault ["replanReason", ""];
        if (_earlyReason isEqualTo "") then { _earlyReason = "requested"; };
    };
};

["Commander loop stopped for %1", [_side]] call AIC_fnc_log;
