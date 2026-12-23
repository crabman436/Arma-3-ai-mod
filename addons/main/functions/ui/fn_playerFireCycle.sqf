/*
    Function: AIC_fnc_playerFireCycle

    Description:
        Which players of the commander's side can ask his guns for fire
        (AIC_fnc_playerFire): who leads a group while he has artillery and
        the setting "playerFire" is above 0. Their machines are told with
        AIC_fnc_playerMenu, but only what is new. What was told last is kept
        for each connection and not on the unit (AIC_ns "fireMenus": owner ->
        [unit, can]): so a new unit after a respawn and a player who lost the
        connection and is back in his old unit are told again.
        Server only, once per commander cycle.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: nobody any more, the commander goes
        2: ARRAY   - (optional, tests) [[owner, unit, can], ...] instead of
                     the players; nothing is sent

    Returns:
        ARRAY - [[owner, can], ...] of the machines that were told now

    Example:
        [_cmd] call AIC_fnc_playerFireCycle;
*/

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]], ["_made", [], [[]]]];

if (!isServer || { count _cmd == 0 }) exitWith { [] };
private _told = AIC_ns getOrDefault ["fireMenus", createHashMap, true];
private _list = _made;
if (_made isEqualTo []) then {
    private _players = allPlayers select { !(_x isKindOf "HeadlessClient_F") };
    private _here = _players apply { owner _x };
    { _told deleteAt _x; } forEach ((keys _told) - _here);
    private _side = _cmd getOrDefault ["side", sideUnknown];
    private _guns = !_end && { _players isNotEqualTo [] } && { ([_cmd, "playerFire"] call AIC_fnc_getSetting) > 0 }
        && { ((values (_cmd getOrDefault ["groupData", createHashMap])) findIf { (_x getOrDefault ["type", ""]) isEqualTo "ARTY" }) >= 0 };
    // (who has gone to a side without a commander loses the menu too)
    private _led = keys (AIC_ns getOrDefault ["commanders", createHashMap]);
    _list = (_players select { !((side group _x) in _led) }) apply { [owner _x, _x, false] };
    _list append ((_players select { (side group _x) isEqualTo _side }) apply { [owner _x, _x, _guns && { alive _x } && { (leader group _x) isEqualTo _x }] });
};

private _sent = [];
{
    _x params ["_owner", "_unit", "_can"];
    // (who never had the menu need not be told that he has none)
    if ((_told getOrDefault [_owner, [_unit, false]]) isEqualTo [_unit, _can]) then { continue };
    _told set [_owner, [_unit, _can]];
    _sent pushBack [_owner, _can];
    if (_made isEqualTo []) then {
        if (local _unit) then { [_can] call AIC_fnc_playerMenu; } else { [_can] remoteExecCall ["AIC_fnc_playerMenu", _owner]; };
    };
} forEach _list;
_sent
