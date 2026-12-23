/*
    Function: AIC_fnc_playerEyes

    Description:
        Squads with a player that are not under command (he leads them, or
        "excludePlayerGroups"), and those he leads with High Command
        (AIC_fnc_highCommand), are no use to the plan, but what they see counts
        for the commander of their side (setting "playerSightings"): this
        gives AIC_fnc_gatherIntel their leaders as further observers. What a
        man on another machine knows is known only there: his machine is asked
        for it (AIC_fnc_playerLook) and the answer is used in the next cycle
        ("playerSeen" in AIC_ns, AIC_fnc_playerSeen), up to AIC_PLAYER_SEEN_OLD
        s or two cycles. A group with "AIC_exclude" is left alone here too, and
        a leader who lies unconscious or is a prisoner tells nothing.
        Only what they see: a place they look at and find empty is not taken
        for empty (AIC_fnc_updateObjectives), as it is not known how surely the
        game counts what a player looks at.
        Server only, once per commander cycle.

    Parameters:
        0: HASHMAP - commander
        1: ARRAY   - (optional, tests) groups instead of those led by players

    Returns:
        ARRAY - [group, leader] per squad

    Example:
        _observers append ([_cmd] call AIC_fnc_playerEyes);
*/

#include "\z\aic\addons\main\script_component.hpp"

params [["_cmd", createHashMap, [createHashMap]], ["_made", [], [[]]]];

if (!isServer || { count _cmd == 0 } || { ([_cmd, "playerSightings"] call AIC_fnc_getSetting) isNotEqualTo true }) exitWith { [] };
private _side = _cmd getOrDefault ["side", sideUnknown];
private _groups = if (_made isEqualTo []) then {
    private _all = (allPlayers select { alive _x && { !(_x isKindOf "HeadlessClient_F") } }) apply { group _x };
    _all append ((groups _side) select { [_x] call AIC_fnc_highCommand });
    private _under = _cmd getOrDefault ["groups", []];
    (_all arrayIntersect _all) select { (side _x) isEqualTo _side && { !(_x getVariable ["AIC_exclude", false]) } && { !(_x in _under) } }
} else { _made };
_groups = _groups select {
    private _man = leader _x;
    alive _man && { (lifeState _man) isNotEqualTo "INCAPACITATED" } && { (_man getVariable ["AIC_down", -1]) < 0 } && { !(_man getVariable ["AIC_prisoner", false]) }
};

private _seen = AIC_ns getOrDefault ["playerSeen", createHashMap, true];
// (an answer is used one cycle later, by the slowest of the commanders too)
private _old = AIC_PLAYER_SEEN_OLD;
{ _old = _old max (2 * ([_x, "loopInterval"] call AIC_fnc_getSetting)); } forEach (values (AIC_ns getOrDefault ["commanders", createHashMap]));
{
    if ((time - ((_seen get _x) select 0)) > _old) then { _seen deleteAt _x; };
} forEach (keys _seen);

_groups apply {
    private _leader = leader _x;
    if (!local _leader) then { [_x, _side] remoteExecCall ["AIC_fnc_playerLook", owner _leader]; };
    [_x, _leader]
}
