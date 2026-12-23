/*
    Function: AIC_fnc_playerMenu

    Description:
        On a player's machine: what he can ask the commander for in his
        support menu (keys 0-8), as entries of CfgCommunicationMenu. Sent by
        the server (AIC_fnc_playerMenuCycle); a call from another player is
        ignored. The entries belong to a unit: ours are taken away first, also
        from an earlier unit ("playerMenu" in AIC_ns: [unit, ids]), so a second
        call does no harm.

    Parameters:
        0: ARRAY - class names, [] = none

    Returns:
        NUMBER - entries there now

    Example:
        [["AIC_FireHE", "AIC_FireSmoke"]] remoteExecCall ["AIC_fnc_playerMenu", _owner];
*/

params [["_entries", [], [[]]]];

if (!hasInterface || { isMultiplayer && { isRemoteExecuted } && { remoteExecutedOwner != 2 } }) exitWith { 0 };
// (still joining: as soon as he has a unit)
if (isNull player) exitWith {
    [_entries] spawn { waitUntil { sleep 1; !isNull player }; _this call AIC_fnc_playerMenu; };
    0
};
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
(AIC_ns getOrDefault ["playerMenu", [objNull, []]]) params ["_unit", "_ids"];
if (!isNull _unit) then {
    // (only those still in its menu: the game reports an error for others)
    private _there = (_unit getVariable ["BIS_fnc_addCommMenuItem_menu", []]) apply { _x select 0 };
    { [_unit, _x] call BIS_fnc_removeCommMenuItem; } forEach (_ids select { _x in _there });
};
// (one notice is enough for all of them)
private _items = [];
{
    _items pushBack ([player, _x, [], [], ["", "CommunicationMenuItemAdded"] select (_forEachIndex == 0)] call BIS_fnc_addCommMenuItem);
} forEach _entries;
AIC_ns set ["playerMenu", [player, _items select { _x >= 0 }]];
count _items
