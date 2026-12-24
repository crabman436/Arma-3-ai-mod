/*
    Function: AIC_fnc_groupLeader

    Description:
        Returns an alive leader unit for a group, falling back to the first
        alive unit when the engine's leader pointer lags behind a leader death.
        A leader who lies unconscious (ACE medical, a revive script) leads
        nobody: the squad would stand around him until he wakes up. The first
        man on his feet is taken for him, if there is one: an AI man before a
        player, who would keep the squad for good. A player stays leader.
        When _promote is true on the server, promotes that fallback unit via
        AIC_fnc_do ("selectLeader").

    Parameters:
        0: GROUP - group to inspect
        1: BOOL  - (optional) promote fallback unit via selectLeader, default false

    Returns:
        OBJECT - alive leader/fallback unit, or objNull if the group is null or empty

    Example:
        private _leader = [_group, true] call AIC_fnc_groupLeader;
*/

params [
    ["_group", grpNull, [grpNull]],
    ["_promote", false, [false]]
];

if (isNull _group) exitWith { objNull };

private _l = leader _group;
if (!isNull _l && { alive _l } && { (lifeState _l) isNotEqualTo "INCAPACITATED" || { isPlayer _l } }) exitWith { _l };

private _alive = (units _group) select { alive _x };
if (_alive isEqualTo []) exitWith { objNull };

private _i = _alive findIf { (lifeState _x) isNotEqualTo "INCAPACITATED" && { !isPlayer _x } };
if (_i < 0) then { _i = _alive findIf { (lifeState _x) isNotEqualTo "INCAPACITATED" }; };
if (_i < 0 && { alive _l }) exitWith { _l };
private _pick = _alive select (_i max 0);
if (_promote && { isServer }) then {
    [_group, "selectLeader", _pick] call AIC_fnc_do;
};

_pick
