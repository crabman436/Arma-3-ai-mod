/*
    Function: AIC_fnc_playerMenu

    Description:
        On a player's machine: puts the two entries for fire support
        (CfgCommunicationMenu, AIC_FireHE and AIC_FireSmoke) into his support
        menu (keys 0-8), or takes them out again. Sent by the server
        (AIC_fnc_playerFireCycle); a call from another player is ignored.
        The entries belong to a unit: those of an earlier one are taken away
        first ("fireMenu" in AIC_ns: [unit, ids]), so a second call does no
        harm.

    Parameters:
        0: BOOL - true: there, false: gone

    Returns:
        BOOL - true when the entries are there now

    Example:
        [true] remoteExecCall ["AIC_fnc_playerMenu", _player];
*/

params [["_on", false, [true]]];

if (!hasInterface || { isMultiplayer && { isRemoteExecuted } && { remoteExecutedOwner != 2 } }) exitWith { false };
// (still joining: as soon as he has a unit)
if (isNull player) exitWith {
    [_on] spawn { waitUntil { sleep 1; !isNull player }; _this call AIC_fnc_playerMenu; };
    _on
};
if (isNil "AIC_ns") then { call AIC_fnc_preInit; };
(AIC_ns getOrDefault ["fireMenu", [objNull, []]]) params ["_unit", "_ids"];
if (!isNull _unit) then {
    // (only those still in its menu: the game reports an error for others)
    private _there = (_unit getVariable ["BIS_fnc_addCommMenuItem_menu", []]) apply { _x select 0 };
    { [_unit, _x] call BIS_fnc_removeCommMenuItem; } forEach (_ids select { _x in _there });
};
private _items = [];
if (_on) then {
    // (one notice is enough for the two)
    _items pushBack ([player, "AIC_FireHE"] call BIS_fnc_addCommMenuItem);
    _items pushBack ([player, "AIC_FireSmoke", [], [], ""] call BIS_fnc_addCommMenuItem);
};
AIC_ns set ["fireMenu", [player, _items select { _x >= 0 }]];
_on
