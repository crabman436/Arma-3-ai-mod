/*
    Function: AIC_fnc_highCommand

    Description:
        Is this squad one a player leads from the map with the game's High
        Command (setting "leaveHighCommand", AIC_fnc_registerGroups)? The
        mission maker has linked it to him with the module "High Command -
        Subordinate", or a script with hcSetGroup. The commander leaves it
        alone, both would give it waypoints.
        Not when the High Command module stands there without a Subordinate:
        the game then gives the player all squads of his side, and none would
        be left (AIC_fnc_checkMission tells the mission maker).
        In the first seconds a squad linked with a Subordinate counts as his
        already: the game may hand it over only after the commander has started.

    Parameters:
        0: GROUP - the squad

    Returns:
        BOOL

    Example:
        private _his = [_group] call AIC_fnc_highCommand;
*/

params [["_group", grpNull, [grpNull]]];

if (time < 5 && { ((units _group) findIf { ((synchronizedObjects _x) findIf { typeOf _x == "HighCommandSubordinate" }) >= 0 }) >= 0 }) exitWith { true };
private _man = hcLeader _group;
// (a mission maker's camera man counts as a player, as in AIC_fnc_unseen)
if (isNull _man || { !isPlayer _man && { !(_man in (missionNamespace getVariable ["AIC_watchers", []])) } }) exitWith { false };
private _module = _man getVariable ["BIS_HC_scope", objNull];
isNull _module || { (_module getVariable ["addAllGroups", false]) isNotEqualTo true }
