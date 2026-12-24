/*
 * Name: AIC_fnc_meetCycle
 * Description:
 *   Trucks that drive after squads on the march (server; errand "MEET",
 *   AIC_fnc_sendAfter; every commander cycle, first step of AIC_fnc_ridesAhead):
 *     - within AIC_MEET_HALT m of the squad: the squad halts and the ride is ordered
 *       (AIC_fnc_issueOrder, AIC_fnc_orderTransport); the other squads it was sent after
 *       join it (AIC_fnc_joinRide) or go on on foot;
 *     - there, and the squad does not come nearer, or the squad goes another way than
 *       thought (AIC_MEET_OFF m): it drives on (AIC_fnc_meetDrive);
 *     - enemies known near the squad, or the squad was in a fight in the last minute:
 *       the truck stops (out of their reach), the squad does not wait for it. After
 *       AIC_MEET_HOLD s it drives home, and the squad is not picked up for
 *       AIC_RIDE_ABORT_COOLDOWN s;
 *     - enemies known near the truck alone: it drives home at once;
 *     - its crew is lost, or it took another squad: the squad may join that ride
 *       (AIC_fnc_joinRide), else another truck may come;
 *     - it drives home as well when the squad has another order or is nearly there
 *       (sooner on foot than with the truck), and when it does not get to it.
 *
 * Parameters:
 *   0: HASHMAP - commander
 *
 * Returns:
 *   Nothing
 *
 * Example:
 *   [_cmd] call AIC_fnc_meetCycle;
 */

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]]];

private _side = _cmd getOrDefault ["side", sideUnknown];
private _groupData = _cmd getOrDefault ["groupData", createHashMap];
private _min = [_cmd, "transportMinDistance"] call AIC_fnc_getSetting;
private _fnc_rec = {_groupData getOrDefault [hashValue _this, createHashMap]};
// it is still on foot to where the truck was sent after it for
private _fnc_marches = {
    params ["_r", "_m"];
    _m params ["", "", "_task", "_pos", "_objective"];
    private _l = [_r get "group", false] call AIC_fnc_groupLeader;
    !isNull _l && {isNull objectParent _l} && {(_r getOrDefault ["task", ""]) isEqualTo _task} && {(_r getOrDefault ["objective", ""]) isEqualTo _objective}
        && {_objective isNotEqualTo "" || {((_r getOrDefault ["taskPos", _pos]) distance2D _pos) < AIC_ROAD_SAME}}
};
// squads whose truck is lost or carries others: another one may be sent after them
{
    if !(_x isEqualType createHashMap && {"rideMeet" in _x}) then {continue};
    private _m = _x get "rideMeet";
    private _group = _x get "group";
    private _tRec = (_m select 0) call _fnc_rec;
    private _errand = _tRec getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isEqualTo "MEET" && {_group in (_errand getOrDefault ["squads", []])}) then {continue};
    _x deleteAt "rideMeet";
    if ((_x getOrDefault ["task", ""]) isEqualTo "TRANSPORTED") then {continue};
    private _others = (_tRec getOrDefault ["task", ""]) isEqualTo "TRANSPORT";
    ["%1: %2 does not pick up %3 on the march any more: %4", [_side, groupId (_m select 0), groupId _group, ["it is lost or has another job", "it carries another squad"] select _others]] call AIC_fnc_log;
    // (perhaps there is room for both: AIC_fnc_joinRide)
    if (_others && {[_x, _m] call _fnc_marches}) then {[_cmd, _group, _m select 2, +(_m select 3), _m select 4, true] call AIC_fnc_issueOrder};
    // (after the order, which deletes it. AIC_fnc_lacksRide sees whether it rides now)
    _x set ["rideLack", true];
} forEach (values _groupData);
private _trucks = (values _groupData) select {_x isEqualType createHashMap && {((_x getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "MEET"}};
{
    private _tRec = _x;
    // (an order given for another truck in this pass may have used it up)
    private _errand = _tRec getOrDefault ["errand", createHashMap];
    if ((_errand getOrDefault ["kind", ""]) isNotEqualTo "MEET") then {continue};
    private _tGroup = _tRec get "group";
    private _v = [[_tGroup, false] call AIC_fnc_groupLeader] call AIC_fnc_vehicleOf;
    // the squads that still march to that place, with more than a short way to go
    private _squads = [];
    private _names = (_errand getOrDefault ["squads", []]) apply {groupId _x};
    private _why = "they have another order";
    {
        private _r = _x call _fnc_rec;
        private _l = [_x, false] call AIC_fnc_groupLeader;
        private _m = _r getOrDefault ["rideMeet", []];
        if (_m isEqualTo [] || {(_m select 0) isNotEqualTo _tGroup}) then {continue};
        private _pos = _m param [5, _m select 3];
        private _marches = [_r, _m] call _fnc_marches;
        if (_marches && {(_l distance2D _pos) > _min} && {isNull _v || {[_v, _l, _l distance2D _pos] call AIC_fnc_rideFaster}}) then {_squads pushBack _x; continue};
        _r deleteAt "rideMeet";
        // (nearly there: no other one is sent after it either)
        if (_marches) then {_r set ["aheadTried", time]; _why = "they are nearly there"};
    } forEach (_errand getOrDefault ["squads", []]);
    ([_cmd, _tRec] call AIC_fnc_errandState) params ["_state", "_detail"];
    // (it is no use any more: later = true, nobody tries for the squads again for a while)
    private _fnc_end = {
        params ["_why", ["_later", false]];
        {
            private _r = _x call _fnc_rec;
            _r deleteAt "rideMeet";
            _r set ["rideLack", true];
            if (_later) then {_r set ["aheadTried", time]};
        } forEach _squads;
        ["%1: %2 does not pick up %3 on the march any more: %4", [_side, groupId _tGroup, _names joinString ", ", _why]] call AIC_fnc_log;
        if (_state isEqualTo "LOST") then {
            _tRec deleteAt "errand";
            if ((_tRec getOrDefault ["task", ""]) isEqualTo "SUPPLY") then {[_tRec, true] call AIC_fnc_setIdle};
        } else {
            [_cmd, _tRec, _tRec getOrDefault ["frontHome", ""]] call AIC_fnc_errandEnd;
        };
    };
    if (_state isEqualTo "LOST") then {[_detail] call _fnc_end; continue};
    if (_squads isEqualTo []) then {[_why] call _fnc_end; continue};
    if ((time - (_errand getOrDefault ["began", time])) > AIC_CONVOY_TIMEOUT) then {["it does not get to them", true] call _fnc_end; continue};
    // the nearest one first
    private _near = _squads apply {[_v distance2D (leader _x), _squads find _x]};
    _near sort true;
    (_near select 0) params ["_d", "_n"];
    private _group = _squads select _n;
    _squads deleteAt _n;
    _squads = [_group] + _squads;
    _errand set ["squads", _squads];
    private _rec = _group call _fnc_rec;
    private _meet = _rec get "rideMeet";
    private _since = _meet select 1;
    private _pos = _meet param [5, _meet select 3];

    private _held = _errand getOrDefault ["holdSince", -1];
    private _close = _state isEqualTo "BACK" || {([_cmd, getPosATL _v, AIC_CONVOY_DANGER] call AIC_fnc_nearestThreat) isNotEqualTo []};
    // (once it has stopped, it stays until they are gone)
    private _hot = (_held >= 0 || {_d < AIC_MEET_NEAR}) && {
        (time - (_rec getOrDefault ["lastEngaged", -1e6])) < 60 || {([_cmd, getPosATL (leader _group), AIC_PICKUP_DANGER_RADIUS] call AIC_fnc_nearestThreat) isNotEqualTo []}
    };
    if (_hot) then {
        if (_held >= 0 && {(time - _held) > AIC_MEET_HOLD}) then {["enemies near", true] call _fnc_end; continue};
        // (away from them, once)
        if (_held < 0 || {_close && {!(_errand getOrDefault ["away", false])}}) then {
            [_cmd, _tRec, _squads, _pos, true] call AIC_fnc_meetDrive;
            private _now = _tRec getOrDefault ["errand", _errand];
            _now set ["holdSince", [_held, time] select (_held < 0)];
            _now set ["away", _close];
            if (_held < 0) then {["%1: %2 stops %3 m from group %4, enemies are near; the squad marches on", [_side, groupId _tGroup, round _d, groupId _group]] call AIC_fnc_log};
        };
        continue;
    };
    if (_close) then {[["enemies near", _detail] select (_state isEqualTo "BACK"), true] call _fnc_end; continue};

    // (in view of a place the enemy holds nobody halts: AIC_fnc_placeSees)
    if (_d <= AIC_MEET_HALT && {!([_cmd, getPosATL (leader _group)] call AIC_fnc_placeSees)}) then {
        ["%1: group %2 halts for its vehicle after %3 s on the march, it is %4 m away", [_side, groupId _group, round (time - _since), round _d]] call AIC_fnc_log;
        {
            private _r = _x call _fnc_rec;
            private _m = _r get "rideMeet";
            // (the others join its ride when they are near enough, else they do not stop)
            if (_forEachIndex == 0 || {((leader _x) distance2D (leader _group)) < AIC_RIDE_JOIN_RANGE && {(_rec getOrDefault ["task", ""]) isEqualTo "TRANSPORTED"}}) then {
                [_cmd, _x, _m select 2, +(_m select 3), _m select 4, true] call AIC_fnc_issueOrder;
            };
            // (kept until here: AIC_fnc_meetTruck looks for its own truck by it. A new one has another truck)
            if ((_r getOrDefault ["rideMeet", _m]) isEqualTo _m || {((_r get "rideMeet") select 0) isEqualTo _tGroup}) then {
                _r deleteAt "rideMeet";
                // (one that has to get out of view first is asked again soon)
                if ((_r getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" && {!("hiddenFirst" in _r)}) then {_r set ["aheadTried", time]};
            };
        } forEach _squads;
        if ((_rec getOrDefault ["task", ""]) isNotEqualTo "TRANSPORTED" && {((_tRec getOrDefault ["errand", createHashMap]) getOrDefault ["kind", ""]) isEqualTo "MEET"}) then {["the ride could not be ordered"] call _fnc_end};
        continue;
    };

    // (the squad comes to it: it waits)
    private _was = _errand getOrDefault ["lastD", 1e9];
    _errand set ["lastD", _d];
    private _new = "holdSince" in _errand || {"waits" in _errand} || {_state isEqualTo "THERE" && {_d > _was - 10}};
    if (!_new && {_state isEqualTo "GO"} && {(time - (_errand getOrDefault ["steered", 0])) > AIC_MEET_STEER}) then {
        // m the squad is off the line from the place where they meet to its target
        private _at = _errand get "pos";
        _new = ((leader _group) distance2D _pos) < (_at distance2D _pos) - AIC_MEET_OFF || {_d < (_v distance2D _at) - AIC_MEET_OFF};
    };
    if (_new) then {[_cmd, _tRec, _squads, _pos] call AIC_fnc_meetDrive};
} forEach _trucks;
