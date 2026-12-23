/*
    Function: AIC_fnc_playerMenuCycle

    Description:
        What the players of the commander's side can ask him for in their
        support menu (keys 0-8), if they lead a group: fire and smoke while he
        has artillery (setting "playerFire", AIC_fnc_playerFire), a truck with
        ammunition, one with medical supplies and a ride while he has trucks
        (setting "playerTrucks", AIC_fnc_playerTruck), and what their squad can
        do (setting "playerJobs", AIC_fnc_playerJob). Their machines are told with AIC_fnc_playerMenu,
        but only what is new. What was told last is kept for each connection
        and not on the unit (AIC_ns "playerMenus": owner -> [unit, entries]):
        so a new unit after a respawn and a player who lost the connection and
        is back in his old unit are told again.
        Server only, once per commander cycle.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: nothing any more, the commander goes
        2: ARRAY   - (optional, tests) [[owner, unit, entries], ...] instead of
                     the players; nothing is sent

    Returns:
        ARRAY - [[owner, entries], ...] of the machines that were told now

    Example:
        [_cmd] call AIC_fnc_playerMenuCycle;
*/

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]], ["_made", [], [[]]]];

if (!isServer || { count _cmd == 0 }) exitWith { [] };
private _told = AIC_ns getOrDefault ["playerMenus", createHashMap, true];
private _list = _made;
if (_made isEqualTo []) then {
    private _players = allPlayers select { !(_x isKindOf "HeadlessClient_F") };
    private _here = _players apply { owner _x };
    { _told deleteAt _x; } forEach ((keys _told) - _here);
    if (_players isEqualTo []) exitWith { _list = []; };
    private _side = _cmd getOrDefault ["side", sideUnknown];
    private _entries = [];
    if (!_end) then {
        if (([_cmd, "playerJobs"] call AIC_fnc_getSetting) isEqualTo true) then { _entries pushBack "AIC_Job"; };
        private _recs = values (_cmd getOrDefault ["groupData", createHashMap]);
        if (([_cmd, "playerFire"] call AIC_fnc_getSetting) > 0 && { (_recs findIf { (_x getOrDefault ["type", ""]) isEqualTo "ARTY" }) >= 0 }) then {
            _entries append ["AIC_FireHE", "AIC_FireSmoke"];
        };
        if (([_cmd, "playerTrucks"] call AIC_fnc_getSetting) isEqualTo true && { (_recs findIf { (_x getOrDefault ["transportOnly", false]) isEqualTo true }) >= 0 }) then {
            _entries append ["AIC_TruckAmmo", "AIC_TruckMedic", "AIC_TruckRide"];
        };
    };
    // (who has gone to a side without a commander loses the menu too)
    private _led = keys (AIC_ns getOrDefault ["commanders", createHashMap]);
    _list = (_players select { !((side group _x) in _led) }) apply { [owner _x, _x, []] };
    _list append ((_players select { (side group _x) isEqualTo _side }) apply { [owner _x, _x, [[], _entries] select (alive _x && { (leader group _x) isEqualTo _x })] });
};

private _sent = [];
{
    _x params ["_owner", "_unit", "_can"];
    // (who never had the menu need not be told that he has none)
    if ((_told getOrDefault [_owner, [_unit, []]]) isEqualTo [_unit, _can]) then { continue };
    _told set [_owner, [_unit, +_can]];
    _sent pushBack [_owner, _can];
    if (_made isEqualTo []) then {
        if (local _unit) then { [_can] call AIC_fnc_playerMenu; } else { [_can] remoteExecCall ["AIC_fnc_playerMenu", _owner]; };
    };
} forEach _list;
_sent
