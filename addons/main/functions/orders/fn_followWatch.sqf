/*
 * Name: AIC_fnc_followWatch
 * Description:
 *   Keeps an armoured vehicle group behind the squad it goes into a town with
 *   (spawned once per group by AIC_fnc_closeSupport and
 *   AIC_fnc_orderAssault, flag "AIC_followWatch"), or the vehicle that carried
 *   a squad behind it on its way into a place without an assault
 *   (AIC_fnc_transportReturn).
 *   Every AIC_FOLLOW_PERIOD s: the vehicles go to a piece of road about
 *   AIC_FOLLOW_BEHIND m behind the squad, seen from where it is heading, and
 *   stop there. They stop at once when they would get ahead of the men, and
 *   wait while the squad waits. Within AIC_FOLLOW_SLOW m of the squad they go
 *   at AIC_FOLLOW_SPEED km/h.
 *   Armour in twos (AIC_fnc_armourPair): the second one of a pair keeps
 *   AIC_PAIR_GAP m more behind the squad, and near the objective only one of
 *   them moves while the other one stands and covers it. With a place instead
 *   of a squad (from AIC_fnc_orderAssault: on the way to overwatch, or in
 *   without infantry) the group goes there on its own waypoints and is only
 *   made to wait for its turn; it ends when the group is there. One that takes
 *   no turns (any more) is waited for AIC_PAIR_TURN s at most.
 *   The job is the group variable "AIC_follow" = [squad, objective position,
 *   group record, ends with the squad (default false: AIC_fnc_closeSupport finds
 *   another one), place, pair]; a new order (AIC_fnc_clearWaypoints) ends it.
 *   Behind a squad the record's "overwatchPos" follows the vehicles, so that
 *   waiting is not taken for being stuck. Vehicle variable "AIC_followHeld":
 *   stopped behind the squad, or for the other one's turn.
 *
 * Parameters:
 *   0: GROUP - the vehicle group
 *   1: BOOL  - only let its vehicles go again (default false)
 *
 * Returns:
 *   Nothing (spawned; with 1 true called)
 *
 * Example:
 *   [_group] spawn AIC_fnc_followWatch;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_release", false, [false]]];

private _fnc_vehicles = {
    params ["_g"];
    private _list = [];
    {
        private _v = objectParent _x;
        if (alive _x && {!isNull _v} && {alive _v} && {_v isKindOf "LandVehicle"} && {(driver _v) isEqualTo _x}) then {_list pushBackUnique _v};
    } forEach (units _g);
    _list
};
// vehicles this group holds or slows down (group variable "AIC_followVehs"): let go
// later whoever drives them then
private _fnc_note = {
    params ["_g", "_vs"];
    private _noted = _g getVariable ["AIC_followVehs", []];
    _g setVariable ["AIC_followVehs", _noted + (_vs - _noted)];
};
private _fnc_go = {
    params ["_v", "_kmh"];
    if (_v getVariable ["AIC_followHeld", false]) then {
        _v setVariable ["AIC_followHeld", nil];
        [_v, "forceSpeed", -1] call AIC_fnc_do;
    };
    if ((_v getVariable ["AIC_followSpeed", 0]) isNotEqualTo _kmh) then {
        if (_kmh > 0) then {_v setVariable ["AIC_followSpeed", _kmh]} else {_v setVariable ["AIC_followSpeed", nil]};
        private _max = getNumber (configOf _v >> "maxSpeed");
        [_v, "limitSpeed", [_kmh, 2 * (_max max 50)] select (_kmh <= 0)] call AIC_fnc_do;
    };
};

if (_release) exitWith {
    {if (alive _x) then {[_x, 0] call _fnc_go}} forEach (_group getVariable ["AIC_followVehs", []]);
    _group setVariable ["AIC_followVehs", nil];
};
if (!isServer || {isNull _group}) exitWith {};

private _held = [];
private _fnc_step = {
    (_group getVariable ["AIC_follow", []]) params [["_squad", grpNull], ["_target", []], ["_rec", createHashMap], ["_ends", false], ["_place", []], ["_pair", createHashMap]];
    private _vehs = [_group] call _fnc_vehicles;
    if (_vehs isEqualTo []) exitWith {};
    [_group, _vehs] call _fnc_note;
    _held = +(_group getVariable ["AIC_followVehs", []]);
    private _lead = vehicle (leader _group);
    if !(_lead in _vehs) then {_lead = _vehs select 0};

    private _fnc_stop = {
        {
            if !(_x getVariable ["AIC_followHeld", false]) then {
                _x setVariable ["AIC_followHeld", true];
                [_x, "forceSpeed", 0] call AIC_fnc_do;
            };
        } forEach _vehs;
    };

    // the other one of the pair
    private _other = if (count _pair == 0) then {grpNull} else {((_pair get "groups") - [_group]) param [0, grpNull]};
    private _otherVeh = if (isNull _other) then {objNull} else {([_other] call _fnc_vehicles) param [0, objNull]};
    // may this one move now? While it asks it has a turn of AIC_PAIR_BOUND m or
    // AIC_PAIR_TURN s if the other one waits for his (to a place of its own: of so
    // many m that it is not the one behind any more, else the way between them would
    // grow with every turn, and no farther than AIC_PAIR_AHEAD m ahead of the other);
    // without a wish to move (false) it gives its turn away
    private _fnc_turn = {
        params ["_wants"];
        private _mine = (_pair getOrDefault ["mover", grpNull]) isEqualTo _group;
        if (!_wants) exitWith {if (_mine) then {_pair set ["mover", grpNull]}; false};
        // alone, or far from the place or from each other
        if (isNull _otherVeh || {!canMove _otherVeh}) exitWith {true};
        private _range = _pair getOrDefault ["range", 300 + AIC_PAIR_RANGE];
        if ((_lead distance2D _otherVeh) > AIC_PAIR_APART || {(_lead distance2D _target) > _range && {(_otherVeh distance2D _target) > _range}}) exitWith {true};
        private _stands = (abs (speed _otherVeh)) < 3;
        // (it is where it was to go, has another order or by now another partner: it takes no
        // turns with this one and is not told to stop. This one lets it pass, for a turn at most)
        private _theirs = (_other getVariable ["AIC_follow", []]) param [5, createHashMap];
        if !(_group in (_theirs getOrDefault ["groups", []])) exitWith {
            if (_stands) exitWith {_pair deleteAt "alone"; true};
            (time - (_pair getOrDefault ["alone", time, true])) > AIC_PAIR_TURN
        };
        private _fnc_give = {
            params ["_to", "_v"];
            {_pair set _x} forEach [["mover", _to], ["since", time], ["from", getPosATL _v], ["waits", grpNull]];
        };
        // (it goes on as fast as now until the next look)
        private _fnc_far = {
            private _look = (abs (speed _lead)) / 3.6 * AIC_FOLLOW_PERIOD;
            private _far = (_lead distance2D (_pair get "from")) + _look > AIC_PAIR_BOUND;
            private _his = (_other getVariable ["AIC_follow", []]) param [4, []];
            if (_place isEqualTo [] || {_his isEqualTo []}) exitWith {_far};
            // who is ahead: by the way to the middle between their places, not by the way each has to his
            // own. The two lie side by side as the objective sees them: for vehicles that come from the
            // side one lies farther along the way, and "level" would be that much ahead
            private _mid = [((_place select 0) + (_his select 0)) / 2, ((_place select 1) + (_his select 1)) / 2];
            private _ahead = (_otherVeh distance2D _mid) - (_lead distance2D _mid);
            (_far && {_ahead >= 0}) || {_ahead + _look > AIC_PAIR_AHEAD}
        };
        if (_mine && {(_pair getOrDefault ["waits", grpNull]) isEqualTo _other}
            && {(time - (_pair get "since")) > AIC_PAIR_TURN || {call _fnc_far}}) then {
            [_other, _otherVeh] call _fnc_give;
            _mine = false;
        };
        if (!_mine && {isNull (_pair getOrDefault ["mover", grpNull])}) then {
            [_group, _lead] call _fnc_give;
            _mine = true;
        };
        if (_mine) exitWith {_stands};
        _pair set ["waits", _group];
        false
    };

    // to a place of its own, on the waypoints it has
    if (_place isNotEqualTo []) exitWith {
        if (_other isEqualTo grpNull || {(_lead distance2D _place) < 45} || {(currentWaypoint _group) >= count (waypoints _group)}) exitWith {
            [false] call _fnc_turn;
            _group setVariable ["AIC_follow", nil];
            {[_x, 0] call _fnc_go} forEach _vehs;
        };
        if ([true] call _fnc_turn) then {{[_x, 0] call _fnc_go} forEach _vehs} else {call _fnc_stop};
    };

    // the middle of the squad, without stragglers
    private _chief = leader _squad;
    private _men = (units _squad) select {alive _x && {isNull objectParent _x} && {(_x distance2D _chief) < 75}};
    private _fnc_hold = {
        call _fnc_stop;
        private _p = getPosATL _lead;
        _rec set ["overwatchPos", [_p select 0, _p select 1, 0]];
    };
    // (nothing to do for it: the other one may move)
    private _fnc_rest = {[false] call _fnc_turn; call _fnc_hold};
    // (the next cycle finds another squad or sends them back out)
    if (_men isEqualTo []) exitWith {
        if (_ends) then {
            _group setVariable ["AIC_follow", nil];
            _rec set ["overwatch", false];
        } else {call _fnc_rest};
    };
    private _mid = [0, 0, 0];
    {_mid = _mid vectorAdd (getPosATL _x)} forEach _men;
    _mid = _mid vectorMultiply (1 / count _men);
    _mid set [2, 0];

    // where the squad is going: its waypoint, else the middle of the place
    private _aim = _target;
    private _i = currentWaypoint _squad;
    if (_i < count (waypoints _squad)) then {
        private _w = waypointPosition [_squad, _i];
        if ((_w distance2D _mid) > 30) then {_aim = _w};
    };
    // (a squad that stands at its waypoint or in the middle keeps the direction it came in)
    private _front = _group getVariable ["AIC_followDir", _mid getDir _aim];
    if (_aim isNotEqualTo _target || {(_mid distance2D _target) > 100}) then {
        _front = _mid getDir _aim;
        _group setVariable ["AIC_followDir", _front];
    };
    // how far a place is ahead of the squad on its way (behind: below 0)
    private _fnc_ahead = {(_mid distance2D _this) * cos ((_mid getDir _this) - _front)};

    // the second one of a pair keeps farther back
    private _behind = AIC_FOLLOW_BEHIND;
    if (!isNull _otherVeh && {((_pair get "groups") find _group) == 1} && {(_lead distance2D _otherVeh) < AIC_PAIR_APART}) then {_behind = _behind + AIC_PAIR_GAP};

    private _d = _lead distance2D _mid;
    private _kmh = [[AIC_FOLLOW_SPEED * 3, AIC_FOLLOW_SPEED] select (_d < AIC_FOLLOW_SLOW), 0] select (_d > 400);
    // level with the men or ahead of them: wait until they have gone on
    if (_d < AIC_FOLLOW_SLOW && {((getPosATL _lead) call _fnc_ahead) > -(_behind * 0.4)}) exitWith {call _fnc_rest};

    // a piece of road behind them, clear of the men, else open ground there
    private _p = _mid getPos [_behind, _front + 180];
    private _spot = [];
    private _best = 1e9;
    {
        private _q = getPosATL _x;
        private _cost = (_q distance2D _p) + ([0, 100] select (!isNull _otherVeh && {(_q distance2D _otherVeh) < 20}));
        if (_cost < _best && {(_q call _fnc_ahead) < -(_behind * 0.5)}) then {_best = _cost; _spot = [_q select 0, _q select 1, 0]};
    } forEach (_p nearRoads AIC_FOLLOW_ROAD);
    if (_spot isEqualTo []) then {
        private _e = _p findEmptyPosition [0, 25, typeOf _lead];
        _spot = if (_e isEqualTo []) then {[]} else {[_e select 0, _e select 1, 0]};
    };
    if (_spot isEqualTo [] || {(_lead distance2D _spot) < 15}) exitWith {call _fnc_rest};
    if !([true] call _fnc_turn) exitWith {call _fnc_hold};

    {[_x, _kmh] call _fnc_go} forEach _vehs;
    private _last = _group getVariable ["AIC_followSpot", []];
    if (_last isEqualTo [] || {(_last distance2D _spot) > (15 max (0.2 * (_lead distance2D _spot)))} || {(currentWaypoint _group) >= count (waypoints _group)}) then {
        _group setVariable ["AIC_followSpot", _spot];
        _rec set ["overwatchPos", _spot];
        // (one waypoint that moves along: the garrison and march state of the
        // order stays as it is)
        for "_k" from ((count waypoints _group) - 1) to 0 step -1 do {deleteWaypoint [_group, _k]};
        private _wp = _group addWaypoint [_spot, 0];
        _wp setWaypointType "MOVE";
        _wp setWaypointBehaviour "AWARE";
        _wp setWaypointCombatMode "YELLOW";
        _wp setWaypointSpeed "LIMITED";
        _wp setWaypointFormation "COLUMN";
        _wp setWaypointCompletionRadius 12;
        [_group, "setCurrentWaypoint", _wp] call AIC_fnc_do;
    };
};

while {
    !isNull _group && {(_group getVariable ["AIC_follow", []]) isNotEqualTo []}
    && {((units _group) findIf {alive _x}) >= 0}
} do {
    // (in one piece: an order that arrives in between would be overwritten)
    isNil {if ((_group getVariable ["AIC_follow", []]) isNotEqualTo []) then {call _fnc_step}};
    sleep AIC_FOLLOW_PERIOD;
};
if (!isNull _group) then {
    _group setVariable ["AIC_followWatch", nil];
    _group setVariable ["AIC_followSpot", nil];
    _group setVariable ["AIC_followDir", nil];
    [_group, true] call AIC_fnc_followWatch;
} else {
    // (the whole crew is gone: whoever takes them later can drive them)
    {if (alive _x) then {[_x, 0] call _fnc_go}} forEach _held;
};
