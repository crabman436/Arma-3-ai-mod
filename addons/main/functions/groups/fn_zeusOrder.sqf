/*
    Function: AIC_fnc_zeusOrder

    Description:
        Server: Zeus has given a group a waypoint (AIC_fnc_zeusInit). The
        group follows him and not its commander for as long as the way takes,
        and "zeusOrders" seconds after that (group variable "AIC_zeusUntil");
        AIC_fnc_registerGroups releases it for that time, and
        AIC_fnc_issueOrder gives it nothing until then. With the first order
        the commander's own waypoints go, and the men leave their posts
        (AIC_fnc_clearWaypoints); what the group has lost so far is kept for
        its new record ("AIC_zeusKept"). Zeus is told so in his chat. A
        group in the middle of a ride (task TRANSPORT / TRANSPORTED) is not
        given to him: the squad would sit in the vehicle he sends away. A
        group nobody commands, one with a player as leader and one with
        "AIC_exclude" are left as they are.
        A call from another machine counts only when it is a Zeus' own.

    Parameters:
        0: GROUP  - group
        1: NUMBER - index of the waypoint

    Returns:
        BOOL - true: the group follows Zeus now

    Example:
        [_group, 1] call AIC_fnc_zeusOrder;
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_group", grpNull, [grpNull]], ["_index", -1, [0]]];

if (!isServer || { isNull _group } || { isNil "AIC_ns" }) exitWith { false };
private _from = [0, remoteExecutedOwner] select isRemoteExecuted;
if (_from != 0 && { (allCurators findIf { private _u = getAssignedCuratorUnit _x; !isNull _u && { (owner _u) == _from } }) < 0 }) exitWith { false };

private _leader = leader _group;
private _cmd = (AIC_ns get "commanders") getOrDefault [side _group, createHashMap];
if (count _cmd == 0 || { isNull _leader } || { isPlayer _leader } || { _group getVariable ["AIC_exclude", false] }) exitWith { false };
private _hold = [_cmd, "zeusOrders"] call AIC_fnc_getSetting;
if (_hold <= 0) exitWith { false };

private _fnc_tell = {
    if (_from == 0) then { if (hasInterface) then { systemChat _this; }; } else { _this remoteExec ["systemChat", _from]; };
};
private _rec = (_cmd getOrDefault ["groupData", createHashMap]) getOrDefault [hashValue _group, createHashMap];
if ((_rec getOrDefault ["group", grpNull]) isNotEqualTo _group) then { _rec = createHashMap; };
if ((_rec getOrDefault ["task", ""]) in ["TRANSPORT", "TRANSPORTED"]) exitWith {
    (format ["[AIC] %1 is on a ride and stays with its commander until everybody is out. Give it the waypoint again then.", groupId _group]) call _fnc_tell;
    false
};

private _first = (_group getVariable ["AIC_zeusUntil", 0]) <= time;
private _way = if (_index >= 0 && { _index < count (waypoints _group) }) then { _leader distance2D (waypointPosition [_group, _index]) } else { 0 };
private _until = time + _hold + _way / ([AIC_ZEUS_WALK, AIC_ZEUS_DRIVE] select (!isNull objectParent _leader));
_group setVariable ["AIC_zeusUntil", _until max (_group getVariable ["AIC_zeusUntil", 0])];

if (_first) then {
    if (count _rec > 0) then {
        // (its new record would take what is left of it for the whole squad)
        _group setVariable ["AIC_zeusKept", ["initialSize", "roster", "morale", "home"] select { _x in _rec } apply { [_x, _rec get _x] }];
        private _n = count (waypoints _group);
        [_group, _index max 0] call AIC_fnc_clearWaypoints;
        _index = _index - (_n - count (waypoints _group));
        if (_index >= 0 && { _index < count (waypoints _group) }) then { [_group, "setCurrentWaypoint", [_group, _index]] call AIC_fnc_do; };
        // (released at once and not at the end of the interval)
        [_cmd, "a group follows Zeus", true] call AIC_fnc_requestReplan;
    };
    (format ["[AIC] %1 follows your orders for about %2 min now, then those of its commander again.", groupId _group, ceil ((_until - time) / 60)]) call _fnc_tell;
};
true
