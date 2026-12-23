/*
    Function: AIC_fnc_playerMapCycle

    Description:
        The places of the commander on the map of his side's players, with the
        side that holds each as far as he knows (setting "playerMap"; not
        while "debugMarkers" shows all of it to everybody). Each machine is
        told with AIC_fnc_playerMap, but only when something is new: what was
        told last is kept for each connection (AIC_ns "playerMaps": owner ->
        [side, places]), so who joins later or changes sides gets the map of
        his side. Server only, once per commander cycle.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: the places go, the commander does
        2: ARRAY   - (optional, tests) [[owner, side], ...] instead of the
                     players; nothing is sent

    Returns:
        ARRAY - [[owner, places], ...] of the machines that were told now

    Example:
        [_cmd] call AIC_fnc_playerMapCycle;
*/

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]], ["_made", [], [[]]]];

if (!isServer || { count _cmd == 0 }) exitWith { [] };
private _told = AIC_ns getOrDefault ["playerMaps", createHashMap, true];
private _list = _made;
if (_made isEqualTo []) then {
    // (a dead man has no group, and he looks at the map to choose where he comes back: the side he had)
    _list = (allPlayers select { !(_x isKindOf "HeadlessClient_F") }) apply {
        [owner _x, if (alive _x) then { side group _x } else { (_told getOrDefault [owner _x, [sideUnknown]]) select 0 }]
    };
    { _told deleteAt _x; } forEach ((keys _told) - (_list apply { _x select 0 }));
};
if (_list isEqualTo []) exitWith { [] };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _places = [];
if (!_end && { ([_cmd, "playerMap"] call AIC_fnc_getSetting) isEqualTo true } && { ([_cmd, "debugMarkers"] call AIC_fnc_getSetting) isNotEqualTo true }) then {
    {
        private _p = _x getOrDefault ["pos", []];
        if (count _p < 2) then { continue };
        // (the map has the name of a town already)
        private _text = if ((_x getOrDefault ["source", ""]) isEqualTo "LOCATION") then { "" } else { _x getOrDefault ["name", ""] };
        _places pushBack [[round (_p select 0), round (_p select 1)], round (_x getOrDefault ["radius", 0]), _x getOrDefault ["owner", sideUnknown], _text];
    } forEach (_cmd getOrDefault ["objectives", []]);
};
// (who has gone to a side without a commander loses the map too)
private _led = keys (AIC_ns getOrDefault ["commanders", createHashMap]);

private _sent = [];
{
    _x params ["_owner", "_his"];
    if (_his isNotEqualTo _side && { _his in _led }) then { continue };
    private _new = [[], _places] select (_his isEqualTo _side);
    // (who never had one need not be told that there is none)
    private _old = _told getOrDefault [_owner, [_his, []]];
    if ((_old select 1) isEqualTo _new) then { continue };
    _told set [_owner, [_his, _new]];
    _sent pushBack [_owner, _new];
    if (_made isEqualTo []) then {
        if (_owner == clientOwner) then { [_new] call AIC_fnc_playerMap; } else { [_new] remoteExecCall ["AIC_fnc_playerMap", _owner]; };
    };
} forEach _list;
_sent
