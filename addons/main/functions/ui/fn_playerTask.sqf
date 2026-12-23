/*
    Function: AIC_fnc_playerTask

    Description:
        The main attack of the commander's operation as a task on the map of
        the players of his side (server only; settings "playerTasks" and
        "reportToPlayers"), with the game's own task system: who joins later
        sees it too. Nobody has to follow it, a squad led by a player is free.
          a new main attack            -> new task "Attack <place>"
          the place is ours            -> done
          the attack goes elsewhere,
          is called off, or has no
          commander any more           -> cancelled
        The task stays while the same place is attacked again. No task is
        made while no player is on the side, and none without "operations".
        Commander key "playerTask" = [task id, objective id]; "playerTaskN"
        in AIC_ns counts them for all sides: a second commander of a side
        must not get the ids, and with them the closed tasks, of the first.

    Parameters:
        0: HASHMAP - commander
        1: BOOL    - (optional) true: end the task, the commander goes
        2: BOOL    - (optional) true: also without a player (tests)

    Returns:
        STRING - id of the task that is open now ("" = none)

    Example:
        [_cmd] call AIC_fnc_playerTask;
*/

params [["_cmd", createHashMap, [createHashMap]], ["_end", false, [true]], ["_always", false, [true]]];

if (!isServer || { count _cmd == 0 }) exitWith { "" };

private _side = _cmd getOrDefault ["side", sideUnknown];
private _open = _cmd getOrDefault ["playerTask", []];
private _on = !_end && { ([_cmd, "playerTasks"] call AIC_fnc_getSetting) isEqualTo true } && { ([_cmd, "reportToPlayers"] call AIC_fnc_getSetting) isEqualTo true };
private _op = _cmd getOrDefault ["operation", createHashMap];
private _main = if (_on) then { _op getOrDefault ["main", ""] } else { "" };

if (_open isNotEqualTo []) then {
    _open params ["_task", "_id"];
    private _taken = (([_cmd, _id] call AIC_fnc_getObjective) getOrDefault ["owner", sideUnknown]) isEqualTo _side;
    if (_taken || { _id isNotEqualTo _main }) then {
        [_task, ["CANCELED", "SUCCEEDED"] select _taken, true] call BIS_fnc_taskSetState;
        _open = [];
        _cmd deleteAt "playerTask";
    };
};

if (_open isEqualTo [] && { _main isNotEqualTo "" }) then {
    private _obj = [_cmd, _main] call AIC_fnc_getObjective;
    if (count _obj == 0 || { (_obj getOrDefault ["owner", sideUnknown]) isEqualTo _side }) exitWith {};
    if (!_always && { (allPlayers findIf { (side group _x) isEqualTo _side && { !(_x isKindOf "HeadlessClient_F") } }) < 0 }) exitWith {};
    private _n = (AIC_ns getOrDefault ["playerTaskN", 0]) + 1;
    AIC_ns set ["playerTaskN", _n];
    private _task = format ["AIC_%1_%2", _side, _n];
    private _name = _obj getOrDefault ["name", _main];
    private _also = (_op getOrDefault ["supports", []]) apply { ([_cmd, _x] call AIC_fnc_getObjective) getOrDefault ["name", _x] };
    private _text = format ["The main attack of our side goes to %1.%2 Your squad is free to join it, or to help where you think it is needed.",
        _name, if (_also isEqualTo []) then { "" } else { format [" Supporting attacks go to %1.", _also joinString ", "] }];
    private _p = _obj getOrDefault ["pos", [0, 0, 0]];
    [_side, _task, [_text, format ["Attack %1", _name], ""], [_p select 0, _p select 1, 0], "CREATED", -1, true, "attack"] call BIS_fnc_taskCreate;
    _open = [_task, _main];
    _cmd set ["playerTask", _open];
};

_open param [0, ""]
